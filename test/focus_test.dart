import 'package:waymark/ui/pages/program_hub/outline_editor_page.dart';
import 'package:waymark/ui/widgets/restore_dialog.dart';
import 'package:waymark/data/project_restore.dart';
import 'package:waymark/data/importers.dart';
import 'package:flutter/services.dart';
import 'package:waymark/data/exchange.dart';

import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waymark/app.dart';
import 'package:waymark/data/example_program.dart';
import 'package:waymark/data/local_repository.dart';
import 'package:waymark/data/portfolio.dart';
import 'package:waymark/models/learning_models.dart';
import 'package:waymark/models/progress_models.dart';
import 'package:waymark/providers/waymark_providers.dart';
import 'package:waymark/providers/outline.dart';
import 'package:waymark/ui/shell/command_search_dialog.dart';
import 'package:waymark/ui/pages/study/study_page.dart';

class _Memory extends LocalRepository {
  @override
  Future<WaymarkStore> loadOrCreateDefault() async => initial();
  @override
  Future<bool> saveStore(WaymarkStore store) async => true;
}

class _TransferMemory extends LocalRepository {
  _TransferMemory(this.raw);
  String raw;
  String? opened;
  @override
  Future<WaymarkStore> loadOrCreateDefault() async =>
      (JsonArchiveCodec.inspectJson(raw) as ArchiveJsonPreview).store;
  @override
  Future<bool> saveStore(WaymarkStore store) async {
    raw = JsonArchiveCodec.encodeStore(store);
    return true;
  }

  @override
  Future<bool> openExternalUrl(String rawUrl) async {
    opened = rawUrl;
    return true;
  }
}

WaymarkStore initial() => WaymarkStore(
  activeProgramId: exampleProgramId,
  programs: [buildExampleProgram()],
);

void main() {
  final program = buildExampleProgram();
  final first = program.stages.first;
  final course = first.items.first as CourseItem;
  const p = ProgramProgress(
    resumeItem: 'light',
    resumeStep: 'light-3',
    items: {
      'light': ItemProgress(stepLinks: {'light-3': 'https://example.org/'}),
    },
  );
  test('Legacy archive migrates and future archives are rejected', () {
    final store = WaymarkStore.fromJson(
      initial().toJson()..['schemaVersion'] = 1,
    );
    expect(store.schemaVersion, 2);
    expect(store.progressFor(program.id).resumeStep, isEmpty);
    expect(
      () => WaymarkStore.fromJson(initial().toJson()..['schemaVersion'] = 3),
      throwsFormatException,
    );
  });
  test('Target traces ancestors once and ignores a completed bookmark', () {
    final path = GoalPath(program, 'corner');
    expect(path.ids, {'light', 'framing', 'timing', 'corner'});
    expect(path.incomplete, isFalse);
    expect(computeNextTarget(program, p)?.subTask?.id, 'light-3');
    final active = p.copyWith(
      goalId: 'corner',
      items: {'light': const ItemProgress(status: ItemStatus.completed)},
    );
    expect(computeNextTarget(program, active)?.item.id, 'framing');
    expect(
      unlocks(program, active, 'timing').map((i) => i.id),
      isNot(contains('corner')),
    );
    expect(
      GoalPath(
        program.copyWith(
          stages: [
            first.copyWith(
              items: [
                course.copyWith(prerequisites: ['light', 'unknown']),
              ],
            ),
          ],
        ),
        'light',
      ).incomplete,
      isTrue,
    );
  });
  test('Each step link survives JSON, search, export and outline changes', () {
    final store = WaymarkStore.fromJson(
      jsonDecode(
        jsonEncode(
          initial()
              .copyWith(
                progressByProgram: {program.id: p},
                tasks: [
                  PlanTask(
                    id: 'q',
                    title: '光影',
                    priority: TaskPriority.normal,
                    done: false,
                    order: 0,
                    programId: program.id,
                    source: TaskSource(
                      programId: program.id,
                      stageId: first.id,
                      itemId: 'light',
                      subTaskId: 'light-3',
                      displayLabel: '光影',
                    ),
                  ),
                ],
              )
              .toJson(),
        ),
      ),
    );
    final saved = store.progressFor(program.id);
    expect(
      searchProgramEntries(
        program,
        'https://example.org/',
        saved,
      ).single.subTaskId,
      'light-3',
    );
    expect(portfolio(program, saved), contains('https://example.org/'));
    final next = reviseOutline(
      store,
      program.copyWith(
        stages: [
          first.copyWith(
            items: [
              course.copyWith(lectures: course.lectures.take(2).toList()),
            ],
          ),
        ],
      ),
      activate: true,
    );
    expect(next.tasks.single.source, isNull);
    expect(next.progressFor(program.id).resumeStep, isEmpty);
    expect(
      next.progressFor(program.id).item('light').stepLinks['light-3'],
      'https://example.org/',
    );
  });
  test(
    'Backups rotate, restoration is reversible and newer files are protected',
    () async {
      final dir = await Directory.systemTemp.createTemp('waymark-rotation');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/store.json');
      final repo = LocalRepository(overridePath: file.path);
      var store = await repo.loadOrCreateDefault();
      for (int i = 1; i <= 7; i++) {
        repo.beforeReplacement(store);
        store = store.copyWith(
          settings: store.settings.copyWith(concurrencySoftLimit: i),
        );
        expect(await repo.saveStore(store), isTrue);
      }
      final history = await repo.history();
      expect(history.length, 5);
      final previous = WaymarkStore.fromJson(
        jsonDecode(await repo.readBackup(history.first)),
      );
      expect(previous.settings.concurrencySoftLimit, 6);
      repo.beforeReplacement(store);
      expect(await repo.saveStore(previous), isTrue);
      expect(
        jsonDecode(
          await repo.readBackup((await repo.history()).first),
        )['settings']['concurrencySoftLimit'],
        7,
      );
      await file.writeAsString('{"schemaVersion":99}');
      await repo.loadOrCreateDefault();
      expect(await repo.saveStore(store), isFalse);
      expect(await file.readAsString(), '{"schemaVersion":99}');
    },
  );
  test('Self assessment stays independent of course completion', () {
    final record = ItemProgress.fromJson(
      const ItemProgress(mastered: true).toJson(),
    );
    expect(record.mastered, isTrue);
    expect(record.status, ItemStatus.notStarted);
    expect(
      portfolio(program, ProgramProgress(items: {'light': record})),
      contains('可独立完成'),
    );
  });
  test(
    'Shared folder keeps both device versions and ignores unrelated files',
    () async {
      final dir = await Directory.systemTemp.createTemp('waymark-transfer');
      addTearDown(() => dir.delete(recursive: true));
      final folder = ArchiveFolder(dir);
      await File('${dir.path}/private.json').writeAsString('not an archive');
      await Future.wait([
        folder.publish(initial()),
        folder.publish(initial().copyWith(progressByProgram: {program.id: p})),
      ]);
      final versions = await folder.versions();
      expect(versions, hasLength(2));
      final resumes = <String>{};
      for (final version in versions) {
        final store = WaymarkStore.fromJson(
          jsonDecode(await version.file.readAsString()),
        );
        resumes.add(store.progressFor(program.id).resumeStep);
      }
      expect(resumes, {'', 'light-3'});
    },
  );

  Future<ProviderContainer> mount(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(_Memory())],
        child: const WaymarkApp(),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(WaymarkApp)));
  }

  testWidgets('Review, goal and a different plan entry preserve the bookmark', (
    tester,
  ) async {
    final c = await mount(tester, const Size(1360, 830));
    final ctl = c.read(waymarkControllerProvider.notifier);
    ctl.toggleSubTask(
      programId: program.id,
      stage: first,
      item: course,
      subTask: course.subTasks.first,
      done: true,
    );
    ctl.rememberStep(program.id, course.id, 'light-3');
    ctl.rememberStep(program.id, course.id, 'light-1');
    ctl.setGoal(program.id, 'corner');
    ctl.setGoal(program.id, '');
    final restored = WaymarkStore.fromJson(
      jsonDecode(jsonEncode(c.read(waymarkControllerProvider).store.toJson())),
    );
    expect(
      computeNextTarget(program, restored.progressFor(program.id))?.subTask?.id,
      'light-3',
    );
    ctl.enqueueSubTask(
      program: program,
      stage: first,
      item: course,
      subTask: course.subTasks[1],
    );
    ctl.pinTaskToTop(c.read(waymarkControllerProvider).store.tasks.single.id);
    await tester.pumpAndSettle();
    expect(find.text('继续学习'), findsOneWidget);
    await tester.tap(find.textContaining('计划首项'));
    await tester.pumpAndSettle();
    expect(find.textContaining('第 2 节'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.textContaining('计划首项'), findsNothing);
  });

  testWidgets('Phone completion, undo, handoff to framing and pause', (
    tester,
  ) async {
    final c = await mount(tester, const Size(390, 844));
    WaymarkStore store() => c.read(waymarkControllerProvider).store;
    Future<void> tapLabel(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tapLabel('开始学习');
    await tapLabel('加入计划');
    await tapLabel('完成并继续');
    await tapLabel('已完成上一节 · 撤销');
    expect(store().tasks.single.done, isFalse);
    expect(
      store().progressFor(program.id).item(course.id).status,
      ItemStatus.notStarted,
    );
    for (var i = 0; i < 3; i++) {
      await tapLabel('完成并继续');
    }
    await tapLabel('完成本节');
    await tapLabel('开始 · 构图与取景');
    await tapLabel('完成并继续');
    await tapLabel('加入计划');
    await tester.tap(find.byTooltip('暂时搁置'));
    await tester.pumpAndSettle();
    final saved = WaymarkStore.fromJson(
      jsonDecode(jsonEncode(store().toJson())),
    );
    final progress = saved.progressFor(program.id);
    expect(progress.pausedItems, contains('framing'));
    expect(satisfied(progress, 'framing'), isFalse);
    expect(
      computeNextTarget(program, progress, saved.tasks)?.item.id,
      isNot('framing'),
    );
    expect(saved.tasks.last.done, isFalse);
    await tapLabel('恢复推荐 · 构图与取景');
    final resumed = store().progressFor(program.id);
    expect(computeNextTarget(program, resumed)?.item.id, 'framing');
    expect(resumed.item('framing').completedSubTaskIds, hasLength(1));
  });

  testWidgets('Continue, queue, advance, resume and search the exact lesson', (
    tester,
  ) async {
    final c = await mount(tester, const Size(1360, 830));
    await tester.tap(find.text('开始学习'));
    await tester.pumpAndSettle();
    expect(find.byType(StudyPage), findsOneWidget);
    await tester.tap(find.text('加入计划'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成并继续'));
    await tester.pumpAndSettle();
    expect(c.read(waymarkControllerProvider).store.tasks.single.done, isTrue);
    expect(
      c
          .read(waymarkControllerProvider)
          .store
          .progressFor(program.id)
          .resumeStep,
      'light-2',
    );
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('继续学习'));
    await tester.pumpAndSettle();
    expect(find.textContaining('第 2 节'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    showCommandSearch(tester.element(find.byType(Scaffold).first));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '同一扇窗');
    await tester.pumpAndSettle();
    await tester.tap(find.text('分步').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('第 1 节'), findsOneWidget);
  });
  testWidgets(
    'Desktop details can set a goal and jump to all its prerequisites',
    (tester) async {
      final c = await mount(tester, const Size(1280, 820));
      c
          .read(uiNavigationProvider.notifier)
          .jumpToRoadmap(stageId: first.id, expandItemId: 'corner');
      await tester.pumpAndSettle();
      expect(find.byTooltip('关闭详情'), findsOneWidget);
      await tester.tap(find.text('设为目标并查看路径'));
      await tester.pumpAndSettle();
      expect(find.textContaining('交互式前置依赖图   ·   4 项'), findsOneWidget);
    },
  );

  testWidgets('A goal filters the DAG, full view can be restored', (
    tester,
  ) async {
    final c = await mount(tester, const Size(1280, 820));
    c.read(waymarkControllerProvider.notifier).setGoal(program.id, 'corner');
    c
        .read(uiNavigationProvider.notifier)
        .jumpToRoadmap(showAllStages: true, viewMode: RoadmapViewMode.dag);
    await tester.pumpAndSettle();
    expect(find.textContaining('交互式前置依赖图   ·   4 项'), findsOneWidget);
    await tester.tap(find.text('显示全图'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('交互式前置依赖图   ·   ${program.allItems.length} 项'),
      findsOneWidget,
    );
  });
  testWidgets('Narrow settings, portfolio and restore work with no data', (
    tester,
  ) async {
    final c = await mount(tester, const Size(350, 650));
    await tester.ensureVisible(find.text('学习档案'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('学习档案'));
    await tester.pumpAndSettle();
    expect(find.text('导出 Markdown'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    c.read(uiNavigationProvider.notifier).setTab(AppRouteTab.settings);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('粘贴 JSON'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('粘贴 JSON'));
    await tester.pumpAndSettle();
    expect(find.text('比较与恢复'), findsOneWidget);
  });

  testWidgets('Phone study and project acceptance remain navigable', (
    tester,
  ) async {
    final c = await mount(tester, const Size(350, 650));
    c
        .read(waymarkControllerProvider.notifier)
        .rememberStep(program.id, 'corner', 'corner-2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('继续学习'));
    await tester.pumpAndSettle();
    expect(find.text('验收标准'), findsOneWidget);
    await tester.tap(find.byTooltip('小节目录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('选定一个街角'));
    await tester.pumpAndSettle();
    expect(find.textContaining('第 1 节'), findsOneWidget);
    await tester.tap(find.byTooltip('专注模式'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('退出专注'), findsOneWidget);
  });

  test(
    'Project restore keeps unrelated data and can recover the original',
    () async {
      final dir = await Directory.systemTemp.createTemp('waymark-transfer');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/store.json';
      final repo = LocalRepository(overridePath: path);
      final b = program.copyWith(id: 'b', name: 'B');
      const task = PlanTask(
        id: 'task',
        title: 'B task',
        priority: TaskPriority.normal,
        done: false,
        order: 0,
        programId: 'b',
      );
      final local = initial().copyWith(
        programs: [program, b],
        progressByProgram: {'b': p},
        tasks: [task],
        settings: const AppSettings(concurrencySoftLimit: 9),
      );
      await repo.saveStore(local);
      final incoming = initial().copyWith(
        progressByProgram: {program.id: p},
        tasks: [
          task.copyWith(
            programId: program.id,
            source: TaskSource(
              programId: program.id,
              stageId: first.id,
              itemId: course.id,
              subTaskId: 'light-3',
              displayLabel: 'item',
            ),
          ),
        ],
        activities: [
          ActivityEntry(
            id: 'event',
            programId: program.id,
            title: 'activity',
            description: '',
            sequence: 1,
          ),
        ],
      );
      final transferred = (JsonArchiveCodec.inspectJson(
        JsonArchiveCodec.encodeStore(incoming),
      ) as ArchiveJsonPreview).store;
      final result = restoreProjects(local, transferred, {
        program.id: RestoreChoice.replace,
      });
      repo.beforeReplacement(local);
      expect(await repo.saveStore(result), isTrue);
      final reopened = await LocalRepository(overridePath: path)
          .loadOrCreateDefault();
      expect(reopened.progressFor('b').toJson(), p.toJson());
      expect(reopened.tasks.first.toJson(), task.toJson());
      expect(reopened.tasks.last.id, isNot(task.id));
      expect(reopened.progressFor(program.id).resumeStep, 'light-3');
      expect(reopened.settings.concurrencySoftLimit, 9);
      final backup = WaymarkStore.fromJson(
        jsonDecode(await repo.readBackup((await repo.history()).first)),
      );
      expect(backup.progressFor(program.id).resumeStep, isEmpty);
      final copy = restoreProjects(local, transferred, {
        program.id: RestoreChoice.copy,
      });
      expect(copy.programs.length, 3);
      expect(copy.tasks.last.source!.programId, copy.programs.last.id);
      expect(copy.activities.single.programId, copy.programs.last.id);
      expect(copy.progressFor(program.id).resumeStep, isEmpty);
      expect(restoreProjects(local, transferred, {}), same(local));
      final outline = JsonArchiveCodec.inspectJson(
        JsonArchiveCodec.encodeProgram(b),
      ) as ProgramJsonPreview;
      expect(outline.program.id, b.id);
    },
  );
  test('Cycle reports names in traversal order', () {
    final sample = program.copyWith(
      stages: [
        first.copyWith(
          items: [
            course.copyWith(id: 'a', title: 'A', prerequisites: ['b']),
            course.copyWith(id: 'b', title: 'B', prerequisites: ['a']),
          ],
        ),
      ],
    );
    expect(prerequisiteCycle(sample), ['A', 'B', 'A']);
  });
  for (final size in [
    const Size(390, 844),
    const Size(1280, 720),
    const Size(1550, 1050),
  ]) {
    testWidgets(
      'Photo editing detail, preview and exact step at $size',
      (tester) async {
        final c = await mount(tester, size);
        final ctl = c.read(waymarkControllerProvider.notifier);
        ctl.setGoal(program.id, 'corner');
        final nav = c.read(uiNavigationProvider.notifier);
        nav.jumpToRoadmap(
          stageId: program.findItem('editing')!.stage.id,
          expandItemId: 'editing',
        );
        await tester.pumpAndSettle();
        expect(find.text('照片的筛选与排序').hitTestable(), findsWidgets);
        Future<void> tap(Finder f) async {
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          await tester.tap(f);
          await tester.pumpAndSettle();
        }

        await tap(find.text('预览路径'));
        expect(find.textContaining('与当前目标比较'), findsOneWidget);
        await tap(find.text('关闭'));
        expect(
          c
              .read(waymarkControllerProvider)
              .store
              .progressFor(program.id)
              .goalId,
          'corner',
        );
        await tap(find.text('前置与后续'));
        expect(find.text('直接前置'), findsOneWidget);
        await tap(find.text('学习目录'));
        if (size.width < 600) {
          await tap(find.byTooltip('小节操作').at(1));
          await tap(find.text('加入计划'));
        } else {
          await tap(find.byTooltip('加入计划').at(1));
        }
        expect(
          c
              .read(waymarkControllerProvider)
              .store
              .tasks
              .single
              .source!
              .subTaskId,
          'editing-2',
        );
        await tap(find.byTooltip('学习本节').at(1));
        expect(find.textContaining('第 2 节'), findsOneWidget);
        if (size.width >= 800) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await tester.pumpAndSettle();
          expect(find.textContaining('第 1 节'), findsOneWidget);
        }
        await tap(find.byTooltip('返回'));
        await tap(find.byTooltip('关闭详情'));
        expect(find.text('照片的筛选与排序').hitTestable(), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(
        size.width < 600 ? TargetPlatform.android : TargetPlatform.windows,
      ),
    );
  }
  testWidgets('Search, zoom and switch stages in a 400-item outline', (
    tester,
  ) async {
    final c = await mount(tester, const Size(1280, 820));
    final large = program.copyWith(
      stages: [
        for (int i = 0; i < 8; i++)
          first.copyWith(
            id: 's$i',
            name: 'Stage $i',
            items: [
              for (int j = 0; j < 50; j++)
                course.copyWith(
                  id: 'i$i-$j',
                  title: 'Course $i-$j',
                  prerequisites: [if (i > 0) 'i${i - 1}-$j'],
                ),
            ],
          ),
      ],
    );
    c.read(waymarkControllerProvider.notifier).addOrUpdateProgram(large);
    final nav = c.read(uiNavigationProvider.notifier);
    nav.jumpToRoadmap(showAllStages: true, viewMode: RoadmapViewMode.dag);
    final timer = Stopwatch()..start();
    await tester.pumpAndSettle();
    debugPrint(
      '400 nodes, initial graph in test runner: ${timer.elapsedMilliseconds} ms',
    );
    expect(find.textContaining('交互式前置依赖图   ·   400 项'), findsOneWidget);
    await tester.tap(find.byTooltip('放大'));
    await tester.pumpAndSettle();
    nav.selectStage('s7');
    await tester.pumpAndSettle();
    expect(find.textContaining('交互式前置依赖图   ·   50 项'), findsOneWidget);
    nav.toggleRoadmapFilters();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Course 7-49');
    await tester.pumpAndSettle();
    expect(find.textContaining('交互式前置依赖图   ·   1 项'), findsOneWidget);
  });

  testWidgets('Phone restore requires explicit selection and supports copy', (
    tester,
  ) async {
    await mount(tester, const Size(390, 844));
    final result = chooseRestore(
      tester.element(find.byType(Scaffold).first),
      initial(),
      initial().copyWith(progressByProgram: {program.id: p}),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '恢复所选项目'))
          .onPressed,
      isNull,
    );
    await tester.ensureVisible(find.text('保留本机'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保留本机'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('另存副本').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('恢复所选项目'));
    await tester.pumpAndSettle();
    final restored = (await result)!;
    expect(restored.programs.length, 2);
    expect(
      restored.progressFor(restored.programs.last.id).resumeStep,
      'light-3',
    );
  });

  testWidgets('Edit prerequisites by name on phone and show a concrete cycle', (
    tester,
  ) async {
    await mount(tester, const Size(390, 844));
    final sample = program.copyWith(
      stages: [
        first.copyWith(
          items: [
            course.copyWith(id: 'a', title: 'Alpha', prerequisites: []),
            course.copyWith(id: 'b', title: 'Beta', prerequisites: ['a']),
          ],
        ),
      ],
    );
    Navigator.of(tester.element(find.byType(Scaffold).first)).push(
      MaterialPageRoute<void>(
        builder: (_) => OutlineEditorPage(initialProgram: sample),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('编辑').first);
    await tap(find.text('前置学习项 · 0'));
    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == '按名称搜索前置项',
      ),
      'bet',
    );
    await tester.pumpAndSettle();
    await tap(find.text('Beta').last);
    await tap(find.text('保存'));
    await tap(find.text('保存并启用'));
    expect(find.text('Alpha → Beta → Alpha'), findsOneWidget);
  });

  test(
    'Version 1 fixture keeps completion and linked task across a save',
    () async {
      final dir = await Directory.systemTemp.createTemp('waymark-v1');
      addTearDown(() => dir.delete(recursive: true));
      final file = await File('test/fixtures/archive_v1.json')
          .copy('${dir.path}/store.json');
      final repo = LocalRepository(overridePath: file.path);
      final loaded = await repo.loadOrCreateDefault();
      expect(await repo.saveStore(loaded), isTrue);
      expect(jsonDecode(await file.readAsString())['schemaVersion'], 2);
      final saved = await LocalRepository(overridePath: file.path)
          .loadOrCreateDefault();
      final source = saved.tasks.single.source!;
      expect(saved.tasks.single.done, isTrue);
      final item = saved.activeProgram.findItem(source.itemId)!.item;
      expect(item.subTasks.single.id, source.subTaskId);
      expect(
        saved.progressFor(source.programId).item(item.id).completedSubTaskIds,
        contains(source.subTaskId),
      );
    },
  );

  testWidgets(
    'Simulated phone reopens desktop JSON and sends completion back',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final desktop = initial().copyWith(progressByProgram: {program.id: p});
      final phone = _TransferMemory(JsonArchiveCodec.encodeStore(desktop));
      Future<void> launch() async {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [repositoryProvider.overrideWithValue(phone)],
            child: const WaymarkApp(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('继续学习'));
        await tester.pumpAndSettle();
      }

      await launch();
      expect(find.textContaining('第 3 节'), findsOneWidget);
      await tester.tap(find.byTooltip('打开资料'));
      await tester.pumpAndSettle();
      expect(phone.opened, 'https://example.org/');
      await tester.tap(find.text('完成并继续'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await launch();
      expect(find.textContaining('第 4 节'), findsOneWidget);
      final incoming = await phone.loadOrCreateDefault();
      final received = restoreProjects(desktop, incoming, {
        program.id: RestoreChoice.replace,
      });
      expect(
        received.progressFor(program.id).item(course.id).completedSubTaskIds,
        contains('light-3'),
      );
      expect(
        computeNextTarget(
          program,
          received.progressFor(program.id),
          received.tasks,
        )?.subTask?.id,
        'light-4',
      );
    },
  );
}
