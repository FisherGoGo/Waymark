import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:waymark/data/importers.dart';
import 'package:waymark/data/local_repository.dart';
import 'package:waymark/models/learning_models.dart';
import 'package:waymark/models/progress_models.dart';

WaymarkStore _store(String id) => WaymarkStore(
  activeProgramId: id,
  programs: [Program(id: id, name: id)],
);

void main() {
  group('Local archive', () {
    late Directory dir;
    late File file;
    late LocalRepository repo;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('waymark-archive-');
      file = File('${dir.path}/store.json');
      repo = LocalRepository(overridePath: file.path);
    });

    tearDown(() async {
      await repo.flush();
      await dir.delete(recursive: true);
    });

    test(
      'rapid replacements keep both restore points and the final save',
      () async {
        final a = _store('a');
        final b = _store('b');
        final c = _store('c');
        expect(await repo.saveStore(a), isTrue);
        repo.beforeReplacement(a);
        final first = repo.saveStore(b);
        repo.beforeReplacement(b);
        final second = repo.saveStore(c);
        await repo.flush();
        expect(await first, isTrue);
        expect(await second, isTrue);
        final versions = await repo.history();
        expect(versions, hasLength(2));
        final ids = [
          for (final time in versions)
            jsonDecode(await repo.readBackup(time))['activeProgramId'],
        ];
        expect(ids, ['b', 'a']);
        expect((await repo.loadOrCreateDefault()).activeProgramId, 'c');
      },
    );

    test('flush waits for a new snapshot queued during the write', () async {
      final first = repo.saveStore(_store('first'));
      final flushing = repo.flush();
      await Future<void>.microtask(() {});
      final second = repo.saveStore(_store('last'));
      await flushing;
      expect(jsonDecode(await file.readAsString())['activeProgramId'], 'last');
      expect(await first, isTrue);
      expect(await second, isTrue);
    });

    test(
      'a failed backup is retried when the folder becomes writable',
      () async {
        final blocked = File('${dir.path}/blocked');
        await blocked.create();
        repo = LocalRepository(overridePath: '${blocked.path}/store.json');
        repo.beforeReplacement(_store('original'));
        expect(await repo.saveStore(_store('new')), isFalse);
        await blocked.delete();
        expect(await repo.saveStore(_store('retry')), isTrue);
        final raw = await repo.readBackup((await repo.history()).single);
        expect(jsonDecode(raw)['activeProgramId'], 'original');
      },
    );

    test(
      'invalid rows cannot disappear from a local file without recovery',
      () async {
        final raw = jsonEncode(_store('a').toJson()..['tasks'] = [null]);
        await file.writeAsString(raw);
        await repo.loadOrCreateDefault();
        expect(repo.recoveryNotice, isNotNull);
        final recovery = dir.listSync().whereType<File>().singleWhere(
          (f) => f.path.contains('.recovery-'),
        );
        expect(await recovery.readAsString(), raw);
      },
    );

    test('out-of-range timestamp suffixes are ignored', () async {
      await File('${file.path}.backup-9223372036854775807').create();
      expect(await repo.history(), isEmpty);
    });
  });

  test('duplicate course and lesson IDs are rejected in their own scope', () {
    final lesson = {'id': 'lesson'};
    final course = {
      'id': 'course',
      'lectures': [lesson],
    };
    final outline = {
      'id': 'p',
      'name': 'Project',
      'stages': [
        {
          'id': 'one',
          'items': [course],
        },
        {
          'id': 'two',
          'items': [course],
        },
      ],
    };
    expect(
      JsonArchiveCodec.inspectJson(jsonEncode(outline)),
      isA<JsonImportError>(),
    );
    outline['stages'] = [
      {
        'id': 'stage',
        'items': [
          {
            'id': 'a',
            'lectures': [lesson, lesson],
          },
        ],
      },
    ];
    final raw = jsonEncode({
      'programs': [outline],
    });
    expect(JsonArchiveCodec.inspectJson(raw), isA<JsonImportError>());
  });

  test('same lesson ID in distinct courses is valid and missing active ID falls back', () {
    final raw = jsonEncode({
      'activeProgramId': 'missing',
      'programs': [
        {
          'id': 'p',
          'name': 'Project',
          'stages': [
            {
              'id': 'stage',
              'items': [
                for (final id in ['a', 'b'])
                  {
                    'id': id,
                    'lectures': [
                      {'id': 'lesson'},
                    ],
                  },
              ],
            },
          ],
        },
      ],
    });
    final preview = JsonArchiveCodec.inspectJson(raw) as ArchiveJsonPreview;
    expect(preview.store.activeProgramId, 'p');
    expect(preview.courseCount, 2);
  });

  test('invalid task and progress records block archive replacement', () {
    for (final fields in [
      {
        'tasks': [null],
      },
      {
        'tasks': [
          {'id': 'task'},
          {'id': 'task'},
        ],
      },
      {
        'progressByProgram': {'p': null},
      },
      {
        'progressByProgram': {
          'p': {
            'items': {'course': 1},
          },
        },
      },
    ]) {
      final raw = jsonEncode({..._store('p').toJson(), ...fields});
      expect(JsonArchiveCodec.inspectJson(raw), isA<JsonImportError>());
    }
  });
}
