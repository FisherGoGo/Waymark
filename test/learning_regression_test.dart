import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waymark/data/local_repository.dart';
import 'package:waymark/models/learning_models.dart';
import 'package:waymark/models/progress_models.dart';
import 'package:waymark/providers/outline.dart';
import 'package:waymark/providers/waymark_providers.dart';

const course = CourseItem(
  id: 'a',
  title: 'A',
  url: 'https://course.example/',
  lectures: [
    LectureTask(id: '1', title: 'first', focus: ''),
    LectureTask(id: '2', title: 'second', focus: ''),
  ],
);
const middle = CourseItem(id: 'b', title: 'B', prerequisites: ['a']);
const goal = ProjectItem(
  id: 'c',
  title: 'C',
  prerequisites: ['b'],
  references: [ReferenceLink(title: 'Handbook', url: 'https://docs.example/')],
);
const stage = Stage(
  id: 's',
  name: 'S',
  order: 1,
  items: [course, middle, goal],
);
const program = Program(id: 'p', name: 'P', stages: [stage]);
const initial = WaymarkStore(activeProgramId: 'p', programs: [program]);

class _Memory extends LocalRepository {
  @override
  Future<WaymarkStore> loadOrCreateDefault() async => initial;

  @override
  Future<bool> saveStore(WaymarkStore store) async => true;
}

void main() {
  test('Deep prerequisite chains preserve order and report a nested cycle', () {
    const count = 12000;
    final items = [
      for (var i = 0; i < count; i++)
        CourseItem(
          id: '$i',
          title: 'C$i',
          prerequisites: [if (i + 1 < count) '${i + 1}'],
        ),
    ];
    final deep = program.copyWith(stages: [stage.copyWith(items: items)]);
    final path = GoalPath(deep, '0');
    expect(path.ids, hasLength(count));
    expect(path.ids.first, '11999');
    expect(path.ids.last, '0');
    expect(path.incomplete, isFalse);
    expect(prerequisiteCycle(deep), isEmpty);
    final cyclic = program.copyWith(
      stages: [
        stage.copyWith(
          items: [
            ...items.take(count - 1),
            items.last.copyWith(prerequisites: ['11998', 'unknown']),
          ],
        ),
      ],
    );
    expect(prerequisiteCycle(cyclic), ['C11998', 'C11999', 'C11998']);
    expect(GoalPath(cyclic, '0').incomplete, isTrue);
  });

  test(
    'Satisfied branches stop recommendations without hiding shared parents',
    () {
      final byId = {for (final item in program.allItems) item.id: item};
      for (final status in [ItemStatus.skipped, ItemStatus.completed]) {
        final progress = ProgramProgress(
          goalId: goal.id,
          resumeItem: course.id,
          resumeStep: '2',
          items: {middle.id: ItemProgress(status: status)},
        );
        expect(GoalPath(program, goal.id).ids.toList(), ['a', 'b', 'c']);
        expect(remainingGoalPath(byId, progress, goal.id).toList(), ['c']);
        expect(computeNextTarget(program, progress)?.item.id, 'c');
        final shared = {
          ...byId,
          goal.id: goal.copyWith(prerequisites: ['b', 'a']),
        };
        expect(remainingGoalPath(shared, progress, goal.id).toList(), [
          'a',
          'c',
        ]);
      }
    },
  );

  test('A paused goal releases its recommendation until resumed', () {
    const progress = ProgramProgress(goalId: 'a', pausedItems: {'a'});
    expect(computeNextTarget(program, progress)?.item.id, 'b');
    expect(
      computeNextTarget(program, progress.copyWith(pausedItems: {}))?.item.id,
      'a',
    );
  });

  test(
    'The earliest valid local priority task wins, regardless of list order',
    () {
      PlanTask priority(int order, String step, {String pid = 'p'}) => PlanTask(
        id: '$order',
        title: 'T',
        priority: TaskPriority.high,
        done: false,
        order: order,
        programId: 'p',
        source: TaskSource(
          programId: pid,
          stageId: 's',
          itemId: 'a',
          subTaskId: step,
          displayLabel: '',
        ),
      );
      final target = computeNextTarget(program, const ProgramProgress(), [
        priority(8, '1'),
        priority(0, 'missing'),
        priority(-1, '1', pid: 'other'),
        priority(2, '2'),
        priority(4, '1'),
      ]);
      expect(target?.subTask?.id, '2');
    },
  );

  test('Course and project materials can be found by link or title', () {
    expect(searchProgramEntries(program, 'COURSE.EXAMPLE').single.itemId, 'a');
    expect(searchProgramEntries(program, 'docs.example').single.itemId, 'c');
    expect(searchProgramEntries(program, 'handbook').single.itemId, 'c');
  });

  test('Removing the last unfinished lesson also clears the course pause', () {
    const progress = ProgramProgress(
      pausedItems: {'a'},
      items: {
        'a': ItemProgress(
          status: ItemStatus.inProgress,
          completedSubTaskIds: {'1'},
        ),
      },
    );
    final updated = reviseOutline(
      initial.copyWith(progressByProgram: {'p': progress}),
      program.copyWith(
        stages: [
          stage.copyWith(
            items: [
              course.copyWith(lectures: [course.lectures.first]),
            ],
          ),
        ],
      ),
      activate: true,
    ).progressFor('p');
    expect(updated.item('a').status, ItemStatus.completed);
    expect(updated.pausedItems, isEmpty);
  });

  group('Undo', () {
    late ProviderContainer container;
    late WaymarkController controller;
    WaymarkStore read() => container.read(waymarkControllerProvider).store;
    void queue(LectureTask step) => controller.enqueueSubTask(
      program: program,
      stage: stage,
      item: course,
      subTask: step,
    );
    void Function() advance() => controller.advanceStep(
      programId: 'p',
      stage: stage,
      item: course,
      subTask: course.lectures.first,
      nextStepId: '2',
    );

    setUp(() async {
      container = ProviderContainer(
        overrides: [repositoryProvider.overrideWithValue(_Memory())],
      );
      addTearDown(container.dispose);
      controller = container.read(waymarkControllerProvider.notifier);
      await controller.ensureLoaded();
    });

    test('Undo preserves edits and tasks added on the next step', () {
      controller.rememberStep('p', 'a', '1');
      queue(course.lectures.first);
      final undo = advance();
      expect(read().tasks.single.done, isTrue);
      queue(course.lectures.last);
      controller.updateStepLink('p', 'a', '2', 'https://example.org/');
      undo();
      final progress = read().progressFor('p');
      expect(progress.resumeStep, '1');
      expect(progress.item('a').status, ItemStatus.notStarted);
      expect(progress.item('a').stepLinks['2'], 'https://example.org/');
      expect(read().tasks.map((t) => t.done), [false, false]);
      expect(read().activities, isEmpty);
    });

    test(
      'Undo restores a full activity history and cannot undo a later reset',
      () {
        final history = [
          for (var i = 0; i < 40; i++)
            ActivityEntry(
              id: 'e$i',
              programId: 'p',
              title: 'A',
              description: '',
              sequence: i,
            ),
        ];
        controller.importFullArchive(initial.copyWith(activities: history));
        final undo = advance();
        undo();
        expect(read().activities, history);
        final stale = advance();
        controller.resetAllProgress();
        stale();
        expect(read().progressFor('p').items, isEmpty);
        expect(read().activities, isEmpty);
      },
    );

    test('A previous completed task does not block restoring a new task', () {
      void enqueue() => controller.enqueueWholeItem(
        program: program,
        stage: stage,
        item: course,
      );
      enqueue();
      controller.togglePlanTaskDone(read().tasks.single.id, true);
      enqueue();
      final current = read().tasks.last;
      controller.removePlanTask(current.id);
      controller.restorePlanTask(current);
      expect(read().tasks.map((t) => t.done), [true, false]);
    });
  });
}
