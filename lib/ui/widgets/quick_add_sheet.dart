import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/learning_models.dart';
import '../../models/progress_models.dart';
import '../../providers/waymark_providers.dart';
import '../theme/waymark_theme.dart';
import 'status_badge.dart';

Future<void> showQuickAddTaskSheet(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= 600) {
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
          child: const QuickAddTaskSheetContent(),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        expand: false,
        builder: (_, controller) =>
            QuickAddTaskSheetContent(scrollController: controller),
      ),
    ),
  );
}

class QuickAddTaskSheetContent extends ConsumerStatefulWidget {
  const QuickAddTaskSheetContent({super.key, this.scrollController});
  final ScrollController? scrollController;

  @override
  ConsumerState<QuickAddTaskSheetContent> createState() =>
      _QuickAddTaskSheetContentState();
}

class _QuickAddTaskSheetContentState
    extends ConsumerState<QuickAddTaskSheetContent> {
  final _titleController = TextEditingController();
  final _detailController = TextEditingController();
  TaskPriority _priority = TaskPriority.normal;
  int _tabIndex = 0; // 0: 推荐下一项, 1: 自定义待办

  @override
  void dispose() {
    _titleController.dispose();
    _detailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final state = ref.watch(waymarkControllerProvider);
    final store = state.store;
    final program = store.activeProgram;
    final progProgress = store.progressFor(program.id);
    final suggestions = _tabIndex == 0
        ? computeSuggestedPlanTasks(program, progProgress, store.tasks)
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: CustomScrollView(
        controller: widget.scrollController,
        slivers: [
          SliverToBoxAdapter(
            child: Row(
              children: [
                Icon(Icons.playlist_add_rounded, color: wm.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '加入推进计划',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: wm.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 14),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 0,
                    icon: Icon(Icons.auto_awesome_rounded, size: 16),
                    label: Text('当前阶段推荐'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: Icon(Icons.edit_note_rounded, size: 16),
                    label: Text('自定义待办'),
                  ),
                ],
                selected: {_tabIndex},
                onSelectionChanged: (sel) =>
                    setState(() => _tabIndex = sel.first),
              ),
            ),
          ),
          if (suggestions != null)
            suggestions.isEmpty
                ? SliverToBoxAdapter(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.done_all_rounded,
                              size: 36,
                              color: wm.success,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '当前阶段待办已全部入队或完成',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: wm.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '你可以切换到「自定义待办」或前往「路线」挑选其他阶段的小节。',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: wm.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : SliverList.separated(
                    itemCount: suggestions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final rec = suggestions[index];
                      final subDetail = switch (rec.subTask) {
                        LectureTask(:final focus) => focus,
                        ProjectStep(:final action) => action,
                      };
                      return WaymarkCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      ItemKindBadge(kind: rec.item.itemKind),
                                      WaymarkPill(
                                        label:
                                            '${rec.stage.codeLabel} · ${rec.item.title}',
                                        foreground: wm.textMuted,
                                        background: wm.surfaceAlt,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    rec.subTask.title,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: wm.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    subDetail,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: wm.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton.tonalIcon(
                              onPressed: () {
                                ref
                                    .read(waymarkControllerProvider.notifier)
                                    .enqueueSubTask(
                                      program: program,
                                      stage: rec.stage,
                                      item: rec.item,
                                      subTask: rec.subTask,
                                    );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('已加入队列：${rec.subTask.title}'),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: const Text('入队'),
                            ),
                          ],
                        ),
                      );
                    },
                  )
          else
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '所属大项目：${program.name}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: wm.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _titleController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: '任务标题',
                      hintText: '例如：整理本周的练习成果',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _detailController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: '具体动作 / 备注（可选）',
                      hintText: '写明这一步完成后的验收动作，不估算时间',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '优先级',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: wm.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: TaskPriority.values.map((p) {
                      final selected = _priority == p;
                      return ChoiceChip(
                        label: Text(p.label),
                        selected: selected,
                        onSelected: (_) => setState(() => _priority = p),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  ValueListenableBuilder(
                    valueListenable: _titleController,
                    builder: (_, value, _) => FilledButton.icon(
                      onPressed: value.text.trim().isEmpty
                          ? null
                          : () {
                              ref
                                  .read(waymarkControllerProvider.notifier)
                                  .addCustomTask(
                                    programId: program.id,
                                    title: _titleController.text,
                                    detail: _detailController.text,
                                    priority: _priority,
                                  );
                              Navigator.of(context).pop();
                            },
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('添加到推进队列'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
