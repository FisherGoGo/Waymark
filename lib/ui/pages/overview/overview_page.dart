import 'portfolio_dialog.dart';
import '../study/study_page.dart';
import '../../../models/progress_models.dart';
import '../../widgets/quick_add_sheet.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/learning_models.dart';
import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/status_badge.dart';

class OverviewPage extends ConsumerWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final program = store.activeProgram;
    final progProgress = store.progressFor(program.id);
    final activePrograms = store.programs.where((p) => !p.isArchived).toList();

    final programMetrics = computeProgramProgress(program, progProgress);
    final currentStage = computeEffectiveCurrentStage(program, progProgress);
    final nextTarget = computeNextTarget(program, progProgress, store.tasks);

    final allCourses = program.allItems.whereType<CourseItem>().toList();
    final activeCourses = allCourses
        .where((c) => progProgress.item(c.id).status == ItemStatus.inProgress)
        .toList();

    final allProjects = program.allItems.whereType<ProjectItem>().toList();
    final pendingProjects = allProjects.where((p) {
      final st = progProgress.item(p.id).status;
      return st != ItemStatus.completed && st != ItemStatus.skipped;
    }).toList();

    final recentActivities = store.activities
        .where((a) => a.programId == program.id)
        .take(5)
        .toList();
    final pendingTasks =
        store.tasks.where((t) => !t.done && t.programId == program.id).toList()
          ..sort(comparePlanTasks);

    return SingleChildScrollView(
      key: PageStorageKey('overview-${program.id}'),
      padding: MediaQuery.sizeOf(context).width < 600
          ? const EdgeInsets.fromLTRB(14, 14, 14, 36)
          : const EdgeInsets.fromLTRB(40, 22, 40, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            transitionBuilder: waymarkTransitionBuilder,
            child: Column(
              key: ValueKey(program.id),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (activePrograms.length >= 2) ...[
                  _MultiProgramBar(
                    programs: activePrograms,
                    activeId: program.id,
                  ),
                  const SizedBox(height: 16),
                ],
                _HeroCard(
                  program: program,
                  currentStage: currentStage,
                  nextTarget: nextTarget,
                ),
                const SizedBox(height: 28),
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.symmetric(
                      horizontal: BorderSide(color: wm.borderStrong),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        InkWell(
                          onTap: () => ref
                              .read(uiNavigationProvider.notifier)
                              .jumpToRoadmap(showAllStages: true),
                          child: Wrap(
                            spacing: 16,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '大项目总体进度',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: wm.textMuted,
                                ),
                              ),
                              Text(
                                '${programMetrics.percent}%',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                  color: wm.textPrimary,
                                ),
                              ),
                              Text(
                                '主线 ${programMetrics.done} / ${programMetrics.total}   ·   已跳过 ${programMetrics.skipped}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: wm.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Wrap(
                          spacing: 12,
                          children: [
                            TextButton(
                              onPressed: () => ref
                                  .read(uiNavigationProvider.notifier)
                                  .jumpToRoadmap(
                                    showAllStages: true,
                                    typeFilter: StageItemKind.course,
                                    statusFilter: ItemStatus.inProgress,
                                  ),
                              child: Text('进行中课程  ${activeCourses.length}'),
                            ),
                            TextButton(
                              onPressed: () => ref
                                  .read(uiNavigationProvider.notifier)
                                  .jumpToRoadmap(
                                    showAllStages: true,
                                    typeFilter: StageItemKind.project,
                                  ),
                              child: Text('待完成作业  ${pendingProjects.length}'),
                            ),
                            TextButton.icon(
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) => const PortfolioDialog(),
                              ),
                              icon: const Icon(
                                Icons.auto_stories_outlined,
                                size: 17,
                              ),
                              label: const Text('学习档案'),
                            ),
                            for (final item in program.allItems.where(
                              (i) => progProgress.pausedItems.contains(i.id),
                            ))
                              TextButton.icon(
                                icon: const Icon(
                                  Icons.play_circle_outline,
                                  size: 17,
                                ),
                                label: Text('恢复推荐 · ${item.title}'),
                                onPressed: () => ref
                                    .read(waymarkControllerProvider.notifier)
                                    .setPaused(program.id, item.id, false),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final twoCols = constraints.maxWidth >= 900;
                    final stagesPanel = _StagesProgressPanel(
                      program: program,
                      currentStageId: currentStage?.id,
                    );
                    final activityPanel = _ActivityAndPlanColumn(
                      program: program,
                      activities: recentActivities,
                      tasks: pendingTasks,
                    );

                    if (twoCols) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: stagesPanel),
                          const SizedBox(width: 72),
                          Expanded(flex: 5, child: activityPanel),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        stagesPanel,
                        const SizedBox(height: 16),
                        activityPanel,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MultiProgramBar extends ConsumerWidget {
  const _MultiProgramBar({required this.programs, required this.activeId});

  final List<Program> programs;
  final String activeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: programs.map((p) {
          final isSelected = p.id == activeId;
          final metrics = computeProgramProgress(p, store.progressFor(p.id));
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => ref
                  .read(waymarkControllerProvider.notifier)
                  .switchProgram(p.id),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? wm.accentBg : wm.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: isSelected ? wm.accent : wm.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: Color(p.colorValue),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      p.name,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected ? wm.accent : wm.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      '${metrics.percent}%',
                      style: WaymarkTheme.tabular(
                        TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? wm.accent : wm.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _HeroCard extends ConsumerWidget {
  const _HeroCard({
    required this.program,
    required this.currentStage,
    required this.nextTarget,
  });

  final Program program;
  final Stage? currentStage;
  final RecommendedTarget? nextTarget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final progress = store.progressFor(program.id);
    final finished = computeProgramProgress(program, progress).isFinished;
    final first =
        (store.tasks.where((t) => !t.done && t.programId == program.id).toList()
              ..sort(comparePlanTasks))
            .firstOrNull;
    final source = first?.source;
    final target = nextTarget;
    final step = target?.subTask;
    final resume =
        step != null &&
        target?.item.id == progress.resumeItem &&
        step.id == progress.resumeStep;
    final same =
        target != null &&
        source != null &&
        source.itemId == target.item.id &&
        (source.subTaskId == null || source.subTaskId == step?.id);
    final controller = ref.read(waymarkControllerProvider.notifier);
    final nav = ref.read(uiNavigationProvider.notifier);
    final queued =
        target != null &&
        (step == null
            ? controller.isItemQueued(program.id, target.item.id)
            : controller.isSubTaskQueued(program.id, target.item.id, step.id));
    final stage = target?.stage ?? currentStage;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final lead = Padding(
      padding: EdgeInsets.only(top: narrow ? 6 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              program.name,
              if (stage != null) '${stage.codeLabel}  ${stage.name}',
            ].join('     /     '),
            style: TextStyle(
              color: wm.accent,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            finished ? '主线已完成' : target?.item.title ?? '查看学习路线',
            style: TextStyle(
              fontSize: narrow ? 28 : 44,
              fontWeight: FontWeight.w600,
              letterSpacing: -1.1,
              height: 1.17,
              color: wm.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            finished
                ? (target == null ? '回顾学习成果' : '可选方向 · ${target.label}')
                : step?.title ?? stage?.focus ?? program.subtitle,
            style: TextStyle(color: wm.textMuted, fontSize: narrow ? 15 : 18),
          ),
          if (target != null) ...[
            const SizedBox(height: 8),
            Text(
              target.reason,
              style: TextStyle(color: wm.textQuiet, fontSize: 13),
            ),
          ],
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (finished)
                FilledButton.icon(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const PortfolioDialog(),
                  ),
                  icon: const Icon(Icons.auto_stories_outlined),
                  label: const Text('查看学习档案'),
                ),
              FilledButton.icon(
                onPressed: () => target == null
                    ? nav.jumpToRoadmap(stageId: stage?.id)
                    : openStudy(
                        context,
                        ref,
                        program,
                        target.item.id,
                        step?.id,
                      ),
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: Text(
                  target == null
                      ? '查看路线'
                      : resume
                      ? '继续学习'
                      : '开始学习',
                ),
              ),
              if (first != null && !same)
                OutlinedButton(
                  onPressed: () {
                    if (source == null ||
                        progress.pausedItems.contains(source.itemId) ||
                        program.findItem(source.itemId) == null) {
                      nav.openPendingPlan();
                    } else {
                      openStudy(
                        context,
                        ref,
                        program,
                        source.itemId,
                        source.subTaskId,
                      );
                    }
                  },
                  child: Text(
                    '计划首项 · ${first.title}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () {
                  if (target == null || queued) {
                    nav.openPendingPlan();
                    return;
                  }
                  if (step == null) {
                    controller.enqueueWholeItem(
                      program: program,
                      stage: target.stage,
                      item: target.item,
                    );
                  } else {
                    controller.enqueueSubTask(
                      program: program,
                      stage: target.stage,
                      item: target.item,
                      subTask: step,
                    );
                  }
                },
                icon: Icon(
                  queued
                      ? Icons.check_rounded
                      : target == null
                      ? Icons.list_alt
                      : Icons.add_rounded,
                  size: 18,
                ),
                label: Text(
                  queued
                      ? '已加入 · 查看计划'
                      : target == null
                      ? '查看计划'
                      : '加入计划',
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (target == null || step == null) return lead;
    final steps = target.item.subTasks;
    final current = steps.indexWhere((e) => e.id == step.id);
    final completed = ref.watch(
      waymarkControllerProvider.select(
        (s) => s.store
            .progressFor(program.id)
            .item(target.item.id)
            .completedSubTaskIds,
      ),
    );
    final offset = (current - 1).clamp(
      0,
      (steps.length - 4).clamp(0, steps.length),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 840) return lead;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(flex: 6, child: lead),
            const SizedBox(width: 72),
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.only(top: 26),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          target.item is CourseItem ? '课程小节' : '实施步骤',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: wm.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${steps.where((s) => completed.contains(s.id)).length} / ${steps.length}',
                          style: TextStyle(
                            fontFamily: 'Consolas',
                            color: wm.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    for (
                      var i = offset;
                      i < steps.length && i < offset + 4;
                      i++
                    )
                      InkWell(
                        onTap: () => openStudy(
                          context,
                          ref,
                          program,
                          target.item.id,
                          steps[i].id,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 36,
                                child: Text(
                                  (i + 1).toString().padLeft(2, '0'),
                                  style: TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 13,
                                    color: i == current
                                        ? wm.accent
                                        : wm.textQuiet,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  steps[i].title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: i == current
                                        ? wm.accent
                                        : wm.textMuted,
                                  ),
                                ),
                              ),
                              if (completed.contains(steps[i].id))
                                Icon(Icons.check, size: 17, color: wm.success)
                              else if (i == current)
                                Icon(
                                  Icons.arrow_forward,
                                  size: 17,
                                  color: wm.accent,
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StagesProgressPanel extends ConsumerWidget {
  const _StagesProgressPanel({
    required this.program,
    required this.currentStageId,
  });

  final Program program;
  final String? currentStageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final progProgress = store.progressFor(program.id);

    return Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '阶段目录',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: wm.textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => ref
                    .read(uiNavigationProvider.notifier)
                    .jumpToRoadmap(showAllStages: true),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const Text('全部路线'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final stage in program.stages) ...[
            Builder(
              builder: (context) {
                final m = computeStageProgress(stage, progProgress);
                final isCurrent = stage.id == currentStageId;
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => ref
                      .read(uiNavigationProvider.notifier)
                      .jumpToRoadmap(stageId: stage.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isCurrent ? wm.accentBg : wm.surfaceAlt,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isCurrent ? wm.accent : wm.border,
                                ),
                              ),
                              child: Text(
                                stage.codeLabel,
                                style: WaymarkTheme.tabular(
                                  TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: isCurrent ? wm.accent : wm.textMuted,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                stage.name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: wm.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${m.done}/${m.total}'
                              '${m.skipped > 0 ? ' (跳过${m.skipped})' : ''}',
                              style: WaymarkTheme.tabular(
                                TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: m.isFinished
                                      ? wm.success
                                      : wm.textMuted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 17,
                              color: wm.textQuiet,
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        WaymarkProgressBar(value: m.ratio, height: 3),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _ActivityAndPlanColumn extends ConsumerWidget {
  const _ActivityAndPlanColumn({
    required this.program,
    required this.activities,
    required this.tasks,
  });

  final Program program;
  final List<ActivityEntry> activities;
  final List<PlanTask> tasks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '待办计划 · ${tasks.length}',
                      style: TextStyle(
                        color: wm.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: ref
                        .read(uiNavigationProvider.notifier)
                        .openPendingPlan,
                    child: const Text('查看全部'),
                  ),
                  IconButton(
                    tooltip: '添加任务',
                    onPressed: () => showQuickAddTaskSheet(context),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
              if (tasks.isEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '还没有待办，可以把当前小节加入计划。',
                    style: TextStyle(color: wm.textMuted),
                  ),
                ),
              for (final task in tasks.take(3))
                CheckboxListTile(
                  key: ValueKey(task.id),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: false,
                  secondary: task.source == null
                      ? null
                      : IconButton(
                          tooltip: '进入学习',
                          icon: const Icon(Icons.play_arrow),
                          onPressed: () => openStudy(
                            context,
                            ref,
                            program,
                            task.source!.itemId,
                            task.source!.subTaskId,
                          ),
                        ),
                  title: Text(
                    task.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                  onChanged: (_) => ref
                      .read(waymarkControllerProvider.notifier)
                      .togglePlanTaskDone(task.id, true),
                ),
            ],
          ),
        ),
        Divider(color: wm.border, height: 46),
        Material(
          color: Colors.transparent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '学习动态',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: wm.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (activities.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 20,
                        color: wm.textQuiet,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '完成课程小节或作业步骤后，记录会显示在这里。',
                          style: TextStyle(fontSize: 12.5, color: wm.textMuted),
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (final act in activities)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: act.itemId != null
                        ? () => ref
                              .read(uiNavigationProvider.notifier)
                              .jumpToRoadmap(
                                stageId: act.stageId,
                                expandItemId: act.itemId,
                              )
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 4,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Icon(
                              Icons.circle,
                              size: 7,
                              color: wm.success,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  act.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                    color: wm.textPrimary,
                                  ),
                                ),
                                Text(
                                  act.description,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: wm.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
