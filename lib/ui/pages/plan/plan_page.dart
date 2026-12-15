import '../study/study_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/progress_models.dart';
import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/quick_add_sheet.dart';
import '../../widgets/status_badge.dart';

class PlanPage extends ConsumerWidget {
  const PlanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final nav = ref.watch(uiNavigationProvider);
    final navNotifier = ref.read(uiNavigationProvider.notifier);
    final controller = ref.read(waymarkControllerProvider.notifier);
    final store = ref.watch(waymarkControllerProvider).store;

    final activeProgram = store.activeProgram;
    final activeProgramsCount = store.programs
        .where((p) => !p.isArchived)
        .length;
    final softLimit = store.settings.concurrencySoftLimit;

    final scopedTasks = store.tasks
        .where(
          (t) =>
              nav.planScopeFilter == PlanScopeFilter.allPrograms ||
              t.programId == activeProgram.id,
        )
        .toList();

    final activeParallelCount = scopedTasks.where((t) => !t.done).length;
    final overSoftLimit = softLimit > 0 && activeParallelCount > softLimit;

    final filtered =
        scopedTasks.where((t) {
          if (nav.planStatusFilter == PlanStatusFilter.active && t.done) {
            return false;
          }
          if (nav.planStatusFilter == PlanStatusFilter.completed && !t.done) {
            return false;
          }
          if (nav.planPriorityFilter != null &&
              t.priority != nav.planPriorityFilter) {
            return false;
          }
          return true;
        }).toList()..sort(comparePlanTasks);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: MediaQuery.sizeOf(context).width < 600
            ? const EdgeInsets.fromLTRB(12, 12, 12, 0)
            : const EdgeInsets.fromLTRB(24, 18, 24, 0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '学习计划',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                                color: wm.textPrimary,
                              ),
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () => showQuickAddTaskSheet(context),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('添加任务'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      // Top controls
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (activeProgramsCount > 1)
                            SegmentedButton<PlanScopeFilter>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                  value: PlanScopeFilter.currentProgram,
                                  label: Text('仅 ${activeProgram.name}'),
                                ),
                                const ButtonSegment(
                                  value: PlanScopeFilter.allPrograms,
                                  label: Text('全部大项目汇总'),
                                ),
                              ],
                              selected: {nav.planScopeFilter},
                              onSelectionChanged: (sel) =>
                                  navNotifier.setPlanScopeFilter(sel.first),
                            )
                          else
                            Text(
                              '${activeProgram.name}   /   ${scopedTasks.length} 项任务',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: wm.textPrimary,
                              ),
                            ),
                          if (scopedTasks.isNotEmpty ||
                              nav.planStatusFilter != PlanStatusFilter.active)
                            SegmentedButton<PlanStatusFilter>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: PlanStatusFilter.active,
                                  label: Text('进行中'),
                                ),
                                ButtonSegment(
                                  value: PlanStatusFilter.completed,
                                  label: Text('已完成'),
                                ),
                                ButtonSegment(
                                  value: PlanStatusFilter.all,
                                  label: Text('全部'),
                                ),
                              ],
                              selected: {nav.planStatusFilter},
                              onSelectionChanged: (sel) =>
                                  navNotifier.setPlanStatusFilter(sel.first),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Divider(color: wm.border, height: 26),
                      Wrap(
                        spacing: 16,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (scopedTasks.isNotEmpty ||
                              nav.planPriorityFilter != null)
                            Wrap(
                              spacing: 4,
                              children: [
                                for (final p in <TaskPriority?>[
                                  null,
                                  ...TaskPriority.values,
                                ])
                                  TextButton(
                                    onPressed: () =>
                                        navNotifier.setPlanPriorityFilter(p),
                                    style: TextButton.styleFrom(
                                      foregroundColor:
                                          nav.planPriorityFilter == p
                                          ? wm.accent
                                          : wm.textMuted,
                                    ),
                                    child: Text(p?.label ?? '全部优先级'),
                                  ),
                              ],
                            ),
                          Text(
                            '待办 $activeParallelCount 项${softLimit > 0 ? '    /    建议上限 $softLimit 项' : ''}',
                            style: TextStyle(
                              color: overSoftLimit ? wm.warning : wm.textMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      if (overSoftLimit)
                        Text(
                          '同时进行的任务较多，可以先完成一项。',
                          style: TextStyle(color: wm.warning),
                        ),
                      Divider(color: wm.border, height: 20),
                    ],
                  ),
                ),
                if (filtered.isEmpty)
                  SliverToBoxAdapter(
                    child: _EmptyPlanState(
                      filtered:
                          nav.planPriorityFilter != null ||
                          nav.planStatusFilter != PlanStatusFilter.active,
                      onReset: () {
                        navNotifier.setPlanPriorityFilter(null);
                        navNotifier.setPlanStatusFilter(
                          PlanStatusFilter.active,
                        );
                      },
                      onAdd: () => showQuickAddTaskSheet(context),
                    ),
                  )
                else
                  SliverReorderableList(
                    itemCount: filtered.length,
                    onReorderItem: (oldIndex, newIndex) => controller
                        .reorderFilteredTasks(filtered, oldIndex, newIndex),
                    itemBuilder: (rowContext, index) {
                      final task = filtered[index];
                      return Padding(
                        key: ValueKey(task.id),
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Dismissible(
                          key: ValueKey('dismiss-${task.id}'),
                          background: Container(
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.only(left: 20),
                            decoration: BoxDecoration(
                              color: wm.successBg,
                              borderRadius: BorderRadius.circular(
                                WaymarkTheme.cardRadius,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.check_rounded, color: wm.success),
                                const SizedBox(width: 8),
                                Text(
                                  task.done ? '标记为未完成' : '标为已完成',
                                  style: TextStyle(
                                    color: wm.success,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          secondaryBackground: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            decoration: BoxDecoration(
                              color: wm.dangerBg,
                              borderRadius: BorderRadius.circular(
                                WaymarkTheme.cardRadius,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '移出计划',
                                  style: TextStyle(
                                    color: wm.danger,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.delete_outline_rounded,
                                  color: wm.danger,
                                ),
                              ],
                            ),
                          ),
                          confirmDismiss: (direction) async {
                            if (direction == DismissDirection.startToEnd) {
                              controller.togglePlanTaskDone(
                                task.id,
                                !task.done,
                              );
                              return false;
                            }
                            return true;
                          },
                          onDismissed: (_) =>
                              _removeWithUndo(context, controller, task),
                          child: _PlanTaskRow(
                            task: task,
                            index: index,
                            onEdit: () =>
                                _showEditTaskDialog(context, ref, task),
                          ),
                        ),
                      );
                    },
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showEditTaskDialog(
    BuildContext context,
    WidgetRef ref,
    PlanTask task,
  ) async {
    final titleController = TextEditingController(text: task.title);
    final detailController = TextEditingController(text: task.detail);
    var priority = task.priority;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          scrollable: true,
          title: const Text('编辑计划任务'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: '任务标题'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: detailController,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: '具体动作 / 备注'),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: TaskPriority.values.map((p) {
                    return ChoiceChip(
                      label: Text(p.label),
                      selected: priority == p,
                      onSelected: (_) => setState(() => priority = p),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (titleController.text.trim().isEmpty) return;
                ref
                    .read(waymarkControllerProvider.notifier)
                    .updateTask(
                      taskId: task.id,
                      title: titleController.text.trim(),
                      detail: detailController.text.trim(),
                      priority: priority,
                    );
                Navigator.of(context).pop();
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );

    titleController.dispose();
    detailController.dispose();
  }
}

class _PlanTaskRow extends ConsumerWidget {
  const _PlanTaskRow({
    required this.task,
    required this.index,
    required this.onEdit,
  });

  final PlanTask task;
  final int index;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final controller = ref.read(waymarkControllerProvider.notifier);

    return WaymarkCard(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      borderColor: task.done
          ? wm.border
          : wm.borderStrong.withValues(alpha: 0.6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.only(top: 10, left: 4, right: 2),
              child: Icon(
                Icons.drag_indicator_rounded,
                size: 19,
                color: wm.textQuiet,
              ),
            ),
          ),
          Checkbox(
            value: task.done,
            onChanged: (val) =>
                controller.togglePlanTaskDone(task.id, val ?? false),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          decoration: task.done
                              ? TextDecoration.lineThrough
                              : null,
                          color: task.done ? wm.textMuted : wm.textPrimary,
                        ),
                      ),
                      PriorityBadge(
                        priority: task.priority,
                        onTap: () {
                          final next = switch (task.priority) {
                            TaskPriority.high => TaskPriority.normal,
                            TaskPriority.normal => TaskPriority.low,
                            TaskPriority.low => TaskPriority.high,
                          };
                          controller.updateTask(
                            taskId: task.id,
                            priority: next,
                          );
                        },
                      ),
                    ],
                  ),
                  if (task.detail.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      task.detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: wm.textMuted),
                    ),
                  ],
                  if (task.source != null) ...[
                    const SizedBox(height: 7),
                    WaymarkPill(
                      label: task.source!.displayLabel,
                      foreground: wm.accent,
                      background: wm.accentBg,
                      icon: Icons.alt_route_rounded,
                      onTap: () {
                        final src = task.source!;
                        final currentProgramId = ref
                            .read(waymarkControllerProvider)
                            .store
                            .activeProgramId;
                        if (src.programId != currentProgramId) {
                          controller.switchProgram(src.programId);
                        }
                        final program = ref
                            .read(waymarkControllerProvider)
                            .store
                            .activeProgram;
                        openStudy(
                          context,
                          ref,
                          program,
                          src.itemId,
                          src.subTaskId,
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: '操作',
            onSelected: (action) {
              if (action == 'pin') controller.pinTaskToTop(task.id);
              if (action == 'edit') onEdit();
              if (action == 'delete') {
                _removeWithUndo(context, controller, task);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'pin',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.vertical_align_top_rounded, size: 18),
                  title: Text('置顶并设为高优先级'),
                ),
              ),
              const PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.edit_outlined, size: 18),
                  title: Text('编辑任务'),
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: wm.danger,
                  ),
                  title: Text('移出计划', style: TextStyle(color: wm.danger)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void _removeWithUndo(
  BuildContext context,
  WaymarkController controller,
  PlanTask task,
) {
  controller.removePlanTask(task.id);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          '已移出「${task.title}」',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        action: SnackBarAction(
          label: '撤销',
          onPressed: () => controller.restorePlanTask(task),
        ),
      ),
    );
}

class _EmptyPlanState extends ConsumerWidget {
  const _EmptyPlanState({
    required this.onAdd,
    required this.filtered,
    required this.onReset,
  });
  final bool filtered;
  final VoidCallback onReset;

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final program = store.activeProgram;
    final next = computeNextTarget(
      program,
      store.progressFor(program.id),
      store.tasks,
    );
    if (!filtered && next != null) {
      final step = next.subTask;
      final controller = ref.read(waymarkControllerProvider.notifier);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '下一步建议',
              style: TextStyle(
                fontSize: 14,
                color: wm.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              next.item.title,
              style: TextStyle(
                fontSize: 24,
                color: wm.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              [step?.title ?? next.stage.name, next.reason].join('   ·   '),
              style: TextStyle(fontSize: 15, color: wm.textMuted),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 14,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('加入计划'),
                  onPressed: () {
                    if (step == null) {
                      controller.enqueueWholeItem(
                        program: program,
                        stage: next.stage,
                        item: next.item,
                      );
                    } else {
                      controller.enqueueSubTask(
                        program: program,
                        stage: next.stage,
                        item: next.item,
                        subTask: step,
                      );
                    }
                  },
                ),
                TextButton(onPressed: onAdd, child: const Text('选择其他任务')),
              ],
            ),
          ],
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.checklist_outlined, size: 40, color: wm.accent),
              const SizedBox(height: 12),
              Text(
                filtered ? '没有符合条件的任务' : '暂无待办任务',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: wm.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                filtered ? '试试其他优先级或任务状态。' : '从当前阶段选取下一步，或添加自己的任务。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: wm.textMuted),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: filtered ? onReset : onAdd,
                icon: Icon(
                  filtered ? Icons.clear_all_rounded : Icons.add_rounded,
                ),
                label: Text(filtered ? '重置筛选' : '选取推荐任务'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
