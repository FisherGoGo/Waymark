import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:waymark/app.dart';
import 'package:waymark/data/example_program.dart';
import 'package:waymark/data/importers.dart';
import 'package:waymark/data/local_repository.dart';
import 'package:waymark/models/learning_models.dart';
import 'package:waymark/models/progress_models.dart';
import 'package:waymark/providers/outline.dart';
import 'package:waymark/providers/waymark_providers.dart';

class _WidgetRepository extends LocalRepository {
  @override
  Future<WaymarkStore> loadOrCreateDefault() async {
    final program = buildExampleProgram();
    return WaymarkStore(
      activeProgramId: program.id,
      programs: [program],
      progressByProgram: const {},
    );
  }

  @override
  Future<bool> saveStore(WaymarkStore store) async => true;
}

void main() {
  group('City photography template & models', () {
    test('Example has three stages and valid prerequisites', () {
      final program = buildExampleProgram();
      expect(program.stages.length, 3);
      expect(prerequisiteCycle(program), isEmpty);
      final allIds = program.allItems.map((e) => e.id).toSet();
      expect(allIds, hasLength(program.allItems.length));
      for (final item in program.allItems) {
        for (final pid in item.prerequisites) {
          expect(
            allIds.contains(pid),
            isTrue,
            reason: '${item.id} references missing prereq $pid',
          );
        }
        expect(
          item.subTasks.isNotEmpty,
          isTrue,
          reason: '${item.id} should have subtasks',
        );
      }
      // Stage 1 has both CourseItem and ProjectItem as peers
      final stage1 = program.stages.first;
      expect(stage1.items.whereType<CourseItem>().isNotEmpty, isTrue);
      expect(stage1.items.whereType<ProjectItem>().isNotEmpty, isTrue);
    });

    test('MarkdownOutlineParser parses 4-level hierarchy accurately', () {
      const md = '''
# 阶段 01 街角观察
> 阶段重点：光线与构图
> 阶段产出：完成街角三联照

## [课程] 观察光线
> 链接：https://example.org/light
- 窗边的光 | 对比早晚光线
- 改变方向 | 练习侧光拍摄

## [作业][选做] 街角三联照
> 目标：用一组照片记录街景
> 前置：观察光线
- 选择照片 | 依次排好照片 | 三张照片表现不同的景别
''';
      final parsed = MarkdownOutlineParser.parse(
        markdown: md,
        programName: '测试计划',
      );
      expect(parsed.stageCount, 1);
      expect(parsed.courseCount, 1);
      expect(parsed.lectureCount, 2);
      expect(parsed.projectCount, 1);
      expect(parsed.stepCount, 1);

      final stage = parsed.program.stages.first;
      expect(stage.result, '完成街角三联照');
      final course = stage.items[0] as CourseItem;
      expect(course.url, 'https://example.org/light');
      final project = stage.items[1] as ProjectItem;
      expect(project.isOptional, isTrue);
      expect(project.prerequisites, contains(course.id));
    });

    test('JsonArchiveCodec validates and round-trips Program & Store', () {
      final program = buildExampleProgram();
      final encodedProgram = JsonArchiveCodec.encodeProgram(program);
      final preview = JsonArchiveCodec.inspectJson(encodedProgram);
      expect(preview, isA<ProgramJsonPreview>());
      final pPreview = preview as ProgramJsonPreview;
      expect(pPreview.stageCount, 3);
      expect(pPreview.projectCount, 3);
      expect(pPreview.program.toJson(), program.toJson());

      final invalid = JsonArchiveCodec.inspectJson('{bad json');
      expect(invalid, isA<JsonImportError>());
    });
  });

  group('WaymarkController bottom-up linkage & bidirectional sync', () {
    late Directory tempDir;
    late LocalRepository repo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('waymark_test_');
      repo = LocalRepository(overridePath: '${tempDir.path}/store.json');
    });

    tearDown(() async {
      await repo.flush();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('A fresh archive starts with only the photography example', () async {
      final store = await repo.loadOrCreateDefault();
      expect(store.activeProgramId, exampleProgramId);
      expect(store.programs.single.name, '城市摄影入门');
      expect(store.activeProgram.isBuiltIn, isTrue);
      expect(store.progressByProgram.keys, [exampleProgramId]);
      expect(store.tasks, isEmpty);
      expect(store.activities, isEmpty);
    });

    test(
      'Opening an existing archive and adding examples preserves progress',
      () async {
        final path = repo.resolveStoragePath();
        await File('test/fixtures/archive_v1.json').copy(path);
        final container = ProviderContainer(
          overrides: [repositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);
        final controller = container.read(waymarkControllerProvider.notifier);
        await controller.ensureLoaded();
        final before = container.read(waymarkControllerProvider).store;
        final original = before.programs.single;
        expect(original.id, isNot(exampleProgramId));
        expect(before.activeProgramId, original.id);

        controller.restoreExampleTemplate();
        expect(
          container.read(waymarkControllerProvider).store.activeProgramId,
          exampleProgramId,
        );
        controller.restoreExampleTemplate();
        await repo.flush();
        final saved = await LocalRepository(overridePath: path)
            .loadOrCreateDefault();
        expect(saved.programs.map((p) => p.id).toSet(), hasLength(3));
        expect(saved.activeProgramId, isNot(exampleProgramId));
        expect(saved.activeProgram.name, '城市摄影入门');
        expect(
          saved.programs.singleWhere((p) => p.id == original.id).toJson(),
          original.toJson(),
        );
        expect(
          saved.progressFor(original.id).toJson(),
          before.progressFor(original.id).toJson(),
        );
        expect(saved.tasks.single.toJson(), before.tasks.single.toJson());
      },
    );

    test(
      'completing all subtasks auto-completes StageItem and advances stage',
      () async {
        final container = ProviderContainer(
          overrides: [repositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        final controller = container.read(waymarkControllerProvider.notifier);
        await controller.ensureLoaded();
        final program = container
            .read(waymarkControllerProvider)
            .store
            .activeProgram;
        final stage1 = program.stages.first;
        final firstCourse = stage1.items.first as CourseItem;

        // Check first lecture -> item becomes inProgress
        controller.toggleSubTask(
          programId: program.id,
          stage: stage1,
          item: firstCourse,
          subTask: firstCourse.lectures.first,
          done: true,
        );
        var progProgress = container
            .read(waymarkControllerProvider)
            .store
            .progressFor(program.id);
        expect(progProgress.item(firstCourse.id).status, ItemStatus.inProgress);

        // Check remaining lectures -> item auto-completes
        for (final lec in firstCourse.lectures.skip(1)) {
          controller.toggleSubTask(
            programId: program.id,
            stage: stage1,
            item: firstCourse,
            subTask: lec,
            done: true,
          );
        }
        progProgress = container
            .read(waymarkControllerProvider)
            .store
            .progressFor(program.id);
        expect(progProgress.item(firstCourse.id).status, ItemStatus.completed);

        // Mark all remaining mainline items in stage1 as skipped -> stage advances to stage-2
        for (final item in stage1.items.where(
          (i) => !i.isOptional && i.id != firstCourse.id,
        )) {
          controller.setItemStatus(
            program.id,
            stage1,
            item,
            ItemStatus.skipped,
          );
        }
        progProgress = container
            .read(waymarkControllerProvider)
            .store
            .progressFor(program.id);
        final currentStage = computeEffectiveCurrentStage(
          program,
          progProgress,
        );
        expect(currentStage?.id, 'stage-2');
      },
    );

    test(
      'Unreadable local JSON is preserved before a default store is written',
      () async {
        final file = File(repo.resolveStoragePath());
        await file.writeAsString('{"partial":');
        final fallback = await repo.loadOrCreateDefault();
        expect(fallback.programs, isNotEmpty);
        final backup = tempDir.listSync().whereType<File>().singleWhere(
          (entry) => entry.path.contains('.recovery-'),
        );
        expect(await backup.readAsString(), '{"partial":');
        expect(repo.recoveryNotice, isNotNull);
      },
    );

    test('Filtered reordering preserves hidden slots and survives a burst of writes', () async {
      final container = ProviderContainer(
        overrides: [repositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      final controller = container.read(waymarkControllerProvider.notifier);
      await controller.ensureLoaded();
      final id = container
          .read(waymarkControllerProvider)
          .store
          .activeProgramId;
      for (final title in ['A', 'hidden', 'B', 'C']) {
        controller.addCustomTask(programId: id, title: title);
      }
      final visible = container
          .read(waymarkControllerProvider)
          .store
          .tasks
          .where((t) => t.title != 'hidden')
          .toList();
      controller.reorderFilteredTasks(visible, 2, 0);
      final current = container
          .read(waymarkControllerProvider)
          .store
          .tasks
          .singleWhere((t) => t.id == visible.first.id);
      controller.removePlanTask(current.id);
      controller.restorePlanTask(current);
      await repo.flush();
      final saved = await repo.loadOrCreateDefault();
      final ordered = [...saved.tasks]
        ..sort((a, b) => a.order.compareTo(b.order));
      expect(ordered.map((t) => t.title), ['C', 'hidden', 'A', 'B']);
    });

    test('Whole course follows the last completed and reopened step', () async {
      final container = ProviderContainer(
        overrides: [repositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      final controller = container.read(waymarkControllerProvider.notifier);
      await controller.ensureLoaded();
      final program = container
          .read(waymarkControllerProvider)
          .store
          .activeProgram;
      final stage = program.stages.first;
      final item = stage.items.first;
      controller.enqueueWholeItem(program: program, stage: stage, item: item);
      for (final sub in item.subTasks) {
        controller.enqueueSubTask(
          program: program,
          stage: stage,
          item: item,
          subTask: sub,
        );
        controller.togglePlanTaskDone(
          container.read(waymarkControllerProvider).store.tasks.last.id,
          true,
        );
      }
      expect(
        container
            .read(waymarkControllerProvider)
            .store
            .tasks
            .every((t) => t.done),
        isTrue,
      );
      controller.togglePlanTaskDone(
        container.read(waymarkControllerProvider).store.tasks.last.id,
        false,
      );
      expect(
        container.read(waymarkControllerProvider).store.tasks.first.done,
        isFalse,
      );
    });

    test('Plan task completion syncs back to Roadmap subtask', () async {
      final container = ProviderContainer(
        overrides: [repositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final controller = container.read(waymarkControllerProvider.notifier);
      await controller.ensureLoaded();
      final program = container
          .read(waymarkControllerProvider)
          .store
          .activeProgram;
      final stage1 = program.stages.first;
      final firstCourse = stage1.items.first as CourseItem;
      final lec1 = firstCourse.lectures.first;

      final added = controller.enqueueSubTask(
        program: program,
        stage: stage1,
        item: firstCourse,
        subTask: lec1,
      );
      expect(added, isTrue);

      final task = container.read(waymarkControllerProvider).store.tasks.single;
      controller.togglePlanTaskDone(task.id, true);

      final storeAfter = container.read(waymarkControllerProvider).store;
      expect(storeAfter.tasks.single.done, isTrue);
      expect(
        storeAfter
            .progressFor(program.id)
            .item(firstCourse.id)
            .completedSubTaskIds,
        contains(lec1.id),
      );
      expect(
        storeAfter.progressFor(program.id).item(firstCourse.id).status,
        ItemStatus.inProgress,
      );
    });
  });

  group('Responsive Shell & Pages widget tests', () {
    final repo = _WidgetRepository();

    testWidgets(
      'Windows caption controls share the header and send native actions',
      (tester) async {
        const channel = MethodChannel('waymark/window');
        final messages = <String>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          messages.add(call.method);
          return call.method == 'isMaximized' ? false : null;
        });
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          messenger.setMockMethodCallHandler(channel, null);
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        try {
          tester.view.physicalSize = const Size(1280, 820);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [repositoryProvider.overrideWithValue(repo)],
              child: const WaymarkApp(),
            ),
          );
          await tester.pumpAndSettle();
          for (final width in [1280, 1024, 800, 600, 390]) {
            tester.view.physicalSize = Size(width.toDouble(), 820);
            await tester.pumpAndSettle();
            expect(find.byTooltip('关闭窗口'), findsOneWidget);
            expect(
              tester.getRect(find.byTooltip('关闭窗口')).right,
              width.toDouble(),
            );
          }
          tester.view.physicalSize = const Size(1280, 820);
          await tester.pumpAndSettle();
          await tester.drag(find.text('途标 Waymark'), const Offset(50, 20));
          await tester.pumpAndSettle();
          for (final label in ['最小化', '最大化', '关闭窗口']) {
            await tester.tap(find.byTooltip(label));
            await tester.pumpAndSettle();
          }
          expect(
            messages,
            containsAllInOrder([
              'isMaximized',
              'drag',
              'minimize',
              'toggle',
              'close',
            ]),
          );
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets(
      'Desktop navigation switches tabs and zooms the dependency graph',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [repositoryProvider.overrideWithValue(repo)],
            child: const WaymarkApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('途标 Waymark'), findsOneWidget);
        expect(find.text('开始学习'), findsOneWidget);
        expect(find.text('大项目总体进度'), findsOneWidget);

        // Navigate to Roadmap
        await tester.tap(find.text('路线').first);
        await tester.pumpAndSettle();
        expect(find.text('全部阶段'), findsOneWidget);
        expect(find.text('依赖图'), findsOneWidget);

        // Switch to DAG view
        await tester.tap(find.text('依赖图'));
        await tester.pumpAndSettle();
        expect(find.textContaining('交互式前置依赖图'), findsOneWidget);
        final view = tester.widget<InteractiveViewer>(
          find.byType(InteractiveViewer),
        );
        final initial = view.transformationController!.value
            .getMaxScaleOnAxis();
        await tester.tap(find.byTooltip('放大'));
        await tester.pumpAndSettle();
        expect(
          view.transformationController!.value.getMaxScaleOnAxis(),
          greaterThan(initial),
        );
        await tester.tap(find.byTooltip('适应画布'));
        await tester.pumpAndSettle();
        expect(
          view.transformationController!.value.getMaxScaleOnAxis(),
          lessThanOrEqualTo(1),
        );

        // Navigate to Plan
        await tester.tap(find.text('计划').first);
        await tester.pumpAndSettle();
        expect(find.textContaining('建议上限 5 项'), findsOneWidget);
      },
    );

    testWidgets(
      'Narrow screen queues the suggestion, removes and restores it, then opens a deep link',
      (tester) async {
        tester.view.physicalSize = const Size(350, 650);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [repositoryProvider.overrideWithValue(repo)],
            child: const WaymarkApp(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('加入计划'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('已加入 · 查看计划'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byTooltip('操作'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('操作'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('移出计划').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('撤销'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('操作'), findsOneWidget);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(WaymarkApp)),
        );
        final nav = container.read(uiNavigationProvider.notifier);
        final stage = container
            .read(waymarkControllerProvider)
            .store
            .activeProgram
            .stages
            .first;
        nav.setRoadmapRequiredFilter(RequiredFilter.optionalOnly);
        nav.jumpToRoadmap(stageId: stage.id, expandItemId: stage.items.last.id);
        await tester.pumpAndSettle();
        expect(find.text(stage.items.last.title).hitTestable(), findsWidgets);
        expect(
          container.read(uiNavigationProvider).roadmapRequiredFilter,
          RequiredFilter.all,
        );
      },
    );

    testWidgets('Mobile shell renders bottom NavigationBar', (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [repositoryProvider.overrideWithValue(repo)],
          child: const WaymarkApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('总览'), findsWidgets);
      expect(find.text('路线'), findsWidgets);
      expect(find.text('计划'), findsWidgets);

      // Navigate to Roadmap on narrow mobile width and verify compact stage selector opens
      await tester.tap(find.text('路线').last);
      await tester.pumpAndSettle();
      expect(find.text('全部阶段'), findsOneWidget);
      await tester.tap(find.byType(DropdownButton<String>).first);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(buildExampleProgram().stages.last.name),
        findsWidgets,
      );
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      // Expand first item card smoothly
      await tester.tap(find.text('观察光线'));
      await tester.pumpAndSettle();
      expect(find.text('学习目录'), findsOneWidget);
    });
  });
}
