import '../study/study_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/learning_models.dart';

import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/status_badge.dart';

import 'path_preview.dart';

String itemSource(StageItem item) => switch (item) {
  CourseItem() => [
    item.institution,
    item.kind,
  ].where((s) => s.isNotEmpty).join(' · '),
  ProjectItem() => '项目作业',
};

class StageItemCard extends ConsumerStatefulWidget {
  const StageItemCard({
    super.key,
    required this.program,
    required this.stage,
    required this.item,
    required this.onToggleExpand,
    required this.onJumpToItem,
  });

  final Program program;
  final Stage stage;
  final StageItem item;
  final VoidCallback onToggleExpand;
  final void Function(String itemId) onJumpToItem;

  @override
  ConsumerState<StageItemCard> createState() => _StageItemCardState();
}

class _StageItemCardState extends ConsumerState<StageItemCard> {
  int tab = 0;
  String? expanded;
  bool _notesOpen = false;
  late TextEditingController _urlController;
  late TextEditingController _noteController;
  late TextEditingController _reflectionController;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController();
    _noteController = TextEditingController();
    _reflectionController = TextEditingController();
    _syncControllersFromStore();

    _followBookmark();
  }

  void _followBookmark() {
    final progress = ref
        .read(waymarkControllerProvider)
        .store
        .progressFor(widget.program.id);
    final done = progress.item(widget.item.id).completedSubTaskIds;
    final pending = widget.item.subTasks.where((s) => !done.contains(s.id));
    expanded =
        pending
            .where(
              (s) =>
                  widget.item.id == progress.resumeItem &&
                  s.id == progress.resumeStep,
            )
            .firstOrNull
            ?.id ??
        pending.firstOrNull?.id;
  }

  void _syncControllersFromStore() {
    final prog = ref
        .read(waymarkControllerProvider)
        .store
        .progressFor(widget.program.id)
        .item(widget.item.id);
    if (_urlController.text != prog.noteUrl) {
      _urlController.text = prog.noteUrl;
    }
    if (_noteController.text != prog.noteText) {
      _noteController.text = prog.noteText;
    }
    if (_reflectionController.text != prog.reflection) {
      _reflectionController.text = prog.reflection;
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _noteController.dispose();
    _reflectionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      waymarkControllerProvider.select((state) {
        final p = state.store.progressFor(widget.program.id);
        return (
          p.resumeItem,
          p.resumeStep,
          p.item(widget.item.id).completedSubTaskIds,
        );
      }),
      (_, _) => _followBookmark(),
    );
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final progProgress = store.progressFor(widget.program.id);
    final itemProgress = progProgress.item(widget.item.id);
    final isGoal = progProgress.goalId == widget.item.id;

    final item = widget.item;
    final program = widget.program;
    final controller = ref.read(waymarkControllerProvider.notifier);
    final steps = item.subTasks;
    final done = itemProgress.completedSubTaskIds;
    final count = steps.where((s) => done.contains(s.id)).length;
    final resume =
        progProgress.resumeItem == item.id &&
        steps.any(
          (s) => s.id == progProgress.resumeStep && !done.contains(s.id),
        );
    final missing = item.prerequisites
        .where((id) => !satisfied(progProgress, id))
        .length;
    final description = switch (item) {
      CourseItem() => item.summary,
      ProjectItem() => item.goal,
    };
    final unit = item is CourseItem ? '节' : '步';
    Widget section(String title, String body) => body.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: wm.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                SelectableText(
                  body,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: wm.textPrimary,
                  ),
                ),
              ],
            ),
          );
    Widget relation(String id, String label) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(program.findItem(id)?.item.title ?? id),
      subtitle: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => widget.onJumpToItem(id),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                itemSource(item),
                style: TextStyle(color: wm.textMuted),
              ),
            ),
            IconButton(
              tooltip: '更多操作',
              icon: const Icon(Icons.more_horiz),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                useSafeArea: true,
                builder: (ctx) => SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: _ItemBottomBar(
                      program: program,
                      stage: widget.stage,
                      item: item,

                      externalUrl: switch (item) {
                        CourseItem() => item.url,
                        ProjectItem() => item.references.firstOrNull?.url ?? '',
                      },
                      externalUrlLabel: '打开资料',
                      queueWholeLabel: '整项加入计划',
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: '关闭详情',
              onPressed: widget.onToggleExpand,
              icon: Icon(
                MediaQuery.sizeOf(context).width < 1000
                    ? Icons.arrow_back
                    : Icons.close,
              ),
            ),
          ],
        ),
        Text(
          item.title,
          style: TextStyle(
            fontSize: 29,
            height: 1.24,
            fontWeight: FontWeight.w700,
            color: wm.textPrimary,
          ),
        ),
        if (description.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              description,
              style: TextStyle(fontSize: 15, height: 1.6, color: wm.textMuted),
            ),
          ),
        const SizedBox(height: 12),
        Text('${itemProgress.status.label}  ·  $count / ${steps.length} $unit'),
        const SizedBox(height: 8),
        WaymarkProgressBar(
          value: steps.isEmpty ? 0 : count / steps.length,
          height: 4,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (steps.isNotEmpty)
              FilledButton(
                onPressed: () => openStudy(context, ref, program, item.id),
                child: Text(
                  resume
                      ? '继续学习'
                      : count == steps.length
                      ? '回顾学习'
                      : '开始学习',
                ),
              ),
            TextButton(
              onPressed: () {
                if (isGoal) {
                  controller.setGoal(program.id, '');
                } else {
                  setPathGoal(ref, program, item);
                }
              },
              child: Text(isGoal ? '取消目标' : '设为目标并查看路径'),
            ),
            TextButton(
              onPressed: () => previewPath(context, ref, program, item),
              child: const Text('预览路径'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          children: [
            for (final (i, name) in ['学习目录', '学习范围', '前置与后续'].indexed)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: tab == i ? wm.accent : wm.textMuted,
                  backgroundColor: tab == i ? wm.accentBg : null,
                ),
                onPressed: () => setState(() => tab = i),
                child: Text(name),
              ),
          ],
        ),
        if (tab == 0) ...[
          if (item.prerequisites.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => tab = 2),
                child: Text(
                  missing == 0 ? '前置已满足 ›' : '还缺 $missing 项前置 · 可提前学习 ›',
                ),
              ),
            ),
          if (steps.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('暂无步骤，可在更多操作中更新状态'),
            ),
          for (final (i, step) in steps.indexed)
            _StepLine(
              key: ValueKey(step.id),
              number: i + 1,
              step: step,
              checked: done.contains(step.id),
              expanded: expanded == step.id,
              toggle: () =>
                  setState(() => expanded = expanded == step.id ? '' : step.id),
              open: () => openStudy(context, ref, program, item.id, step.id),
              check: () => controller.toggleSubTask(
                programId: program.id,
                stage: widget.stage,
                item: item,
                subTask: step,
                done: !done.contains(step.id),
              ),
              queued: ref.watch(queuedStepsProvider).contains((
                program.id,
                item.id,
                step.id,
              )),
              queue: () => controller.enqueueSubTask(
                program: program,
                stage: widget.stage,
                item: item,
                subTask: step,
              ),
            ),
        ] else if (tab == 1) ...[
          if (item is CourseItem) ...[
            section('课程内容', item.sections.join('\n')),
            section('核心必学', item.core),
            section('按需选学', item.optional),
            section('暂缓内容', item.defer),
            section('实践要求', item.practice),
          ] else if (item is ProjectItem) ...[
            section('技术栈', item.stack.join(' · ')),
            section('环境提示', item.environment ?? ''),
            section('建议目录结构', item.layout),
            section('总体验收标准', item.acceptance),
            section('扩展实践', item.extensions),
          ],
          const SizedBox(height: 20),
          _CollapsibleNotesSection(
            title: item is CourseItem ? '学习笔记 / 进度书签' : '个人作业记录',
            urlLabel: '资料或笔记链接',
            noteLabel: '个人记录',
            reflectionLabel: item is ProjectItem ? '完成后复盘反思' : null,
            isOpen: _notesOpen,
            onToggle: () => setState(() => _notesOpen = !_notesOpen),
            urlController: _urlController,
            noteController: _noteController,
            reflectionController: item is ProjectItem
                ? _reflectionController
                : null,
            onChanged: () => controller.updateItemNotes(
              programId: program.id,
              itemId: item.id,
              noteUrl: _urlController.text,
              noteText: _noteController.text,
              reflection: _reflectionController.text,
            ),
          ),
        ] else ...[
          const SizedBox(height: 16),
          Text(item.prerequisites.isEmpty ? '无直接前置' : '直接前置'),
          for (final id in item.prerequisites)
            relation(id, satisfied(progProgress, id) ? '已满足' : '未满足'),
          const Divider(),
          const Text('后续学习'),
          if (!program.allItems.any((i) => i.prerequisites.contains(item.id)))
            const Text('暂无后续学习项'),
          for (final next in program.allItems.where(
            (i) => i.prerequisites.contains(item.id),
          ))
            relation(
              next.id,
              satisfied(progProgress, next.id)
                  ? '已满足'
                  : next.prerequisites.every(
                      (id) => id == item.id || satisfied(progProgress, id),
                    )
                  ? satisfied(progProgress, item.id)
                        ? '现在可学'
                        : '完成后解锁'
                  : '仍缺其他前置',
            ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }
}

class _StepLine extends StatefulWidget {
  const _StepLine({
    super.key,
    required this.step,
    required this.number,
    required this.checked,
    required this.queued,
    required this.expanded,
    required this.toggle,
    required this.open,
    required this.queue,
    required this.check,
  });
  final SubTask step;
  final int number;
  final bool checked, queued, expanded;
  final VoidCallback toggle, open, queue, check;
  @override
  State<_StepLine> createState() => _StepLineState();
}

class _StepLineState extends State<_StepLine> {
  bool hover = false, focused = false;
  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final step = widget.step;
    final mobile =
        MediaQuery.sizeOf(context).width < 800 ||
        [
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(Theme.of(context).platform);
    return Focus(
      canRequestFocus: false,
      onFocusChange: (v) => setState(() => focused = v),
      child: MouseRegion(
        onEnter: (_) => setState(() => hover = true),
        onExit: (_) => setState(() => hover = false),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 1),
            Row(
              children: [
                Checkbox(
                  value: widget.checked,
                  onChanged: (_) => widget.check(),
                ),
                Expanded(
                  child: InkWell(
                    onTap: widget.toggle,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      child: Text(
                        '${widget.number.toString().padLeft(2, '0')}   ${step.title}',
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          fontWeight: FontWeight.w600,
                          color: widget.checked
                              ? wm.textQuiet
                              : widget.expanded
                              ? wm.accent
                              : wm.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                if (!widget.checked)
                  if (widget.queued)
                    Tooltip(
                      message: '已在计划',
                      child: Icon(Icons.playlist_add_check, color: wm.success),
                    )
                  else if (mobile)
                    PopupMenuButton<int>(
                      tooltip: '小节操作',
                      onSelected: (_) => widget.queue(),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 1, child: Text('加入计划')),
                      ],
                    )
                  else
                    Opacity(
                      opacity: hover || focused ? 1 : 0,
                      child: IconButton(
                        tooltip: '加入计划',
                        onPressed: widget.queue,
                        icon: const Icon(Icons.playlist_add),
                      ),
                    ),
                IconButton(
                  tooltip: widget.checked ? '回顾本节' : '学习本节',
                  onPressed: widget.open,
                  icon: const Icon(Icons.play_arrow_rounded),
                ),
              ],
            ),
            if (widget.expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(42, 0, 12, 16),
                child: Text(
                  switch (step) {
                    LectureTask() => step.focus,
                    ProjectStep() =>
                      '${step.action}\n验收标准 · ${step.acceptance}',
                  },
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: wm.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CollapsibleNotesSection extends StatelessWidget {
  const _CollapsibleNotesSection({
    required this.title,
    required this.urlLabel,
    required this.noteLabel,
    this.reflectionLabel,
    required this.isOpen,
    required this.onToggle,
    required this.urlController,
    required this.noteController,
    this.reflectionController,
    required this.onChanged,
  });

  final String title;
  final String urlLabel;
  final String noteLabel;
  final String? reflectionLabel;
  final bool isOpen;
  final VoidCallback onToggle;
  final TextEditingController urlController;
  final TextEditingController noteController;
  final TextEditingController? reflectionController;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Container(
      decoration: BoxDecoration(
        color: wm.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: wm.border),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.edit_note_rounded, size: 18, color: wm.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$title（自动保存）',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: wm.textPrimary,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 18,
                      color: wm.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: isOpen
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      children: [
                        TextField(
                          controller: urlController,
                          onChanged: (_) => onChanged(),
                          decoration: InputDecoration(
                            labelText: urlLabel,
                            hintText: 'https://...',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: noteController,
                          minLines: 2,
                          maxLines: 4,
                          onChanged: (_) => onChanged(),
                          decoration: InputDecoration(labelText: noteLabel),
                        ),
                        if (reflectionLabel != null &&
                            reflectionController != null) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: reflectionController,
                            minLines: 2,
                            maxLines: 4,
                            onChanged: (_) => onChanged(),
                            decoration: InputDecoration(
                              labelText: reflectionLabel,
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _ItemBottomBar extends ConsumerWidget {
  const _ItemBottomBar({
    required this.program,
    required this.stage,
    required this.item,

    required this.externalUrl,
    this.externalUrlLabel = '打开官方材料',
    required this.queueWholeLabel,
  });

  final Program program;
  final Stage stage;
  final StageItem item;

  final String externalUrl;
  final String externalUrlLabel;
  final String queueWholeLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final controller = ref.read(waymarkControllerProvider.notifier);
    final status = ref
        .watch(waymarkControllerProvider)
        .store
        .progressFor(program.id)
        .item(item.id)
        .status;
    final isQueued = ref
        .watch(waymarkControllerProvider)
        .store
        .tasks
        .any(
          (t) =>
              !t.done &&
              t.source != null &&
              t.source!.programId == program.id &&
              t.source!.itemId == item.id &&
              t.source!.subTaskId == null,
        );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (externalUrl.trim().isNotEmpty)
              OutlinedButton.icon(
                onPressed: () async {
                  final opened = await ref
                      .read(repositoryProvider)
                      .openExternalUrl(externalUrl);
                  if (!context.mounted) return;
                  if (!opened) {
                    await Clipboard.setData(ClipboardData(text: externalUrl));
                  }
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        opened
                            ? '已打开外部链接：$externalUrl'
                            : '已复制链接到剪贴板：$externalUrl',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: Text(externalUrlLabel),
              ),
            OutlinedButton.icon(
              onPressed: isQueued
                  ? null
                  : () {
                      controller.enqueueWholeItem(
                        program: program,
                        stage: stage,
                        item: item,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('已将「${item.title}」整项加入计划')),
                      );
                    },
              icon: Icon(
                isQueued ? Icons.check_rounded : Icons.playlist_add_rounded,
                size: 16,
              ),
              label: Text(isQueued ? '整项已在计划' : queueWholeLabel),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ItemStatus.values.map((st) {
            final selected = st == status;
            return ChoiceChip(
              label: Text(st.label, style: const TextStyle(fontSize: 12)),
              selected: selected,
              selectedColor: st == ItemStatus.completed
                  ? wm.successBg
                  : st == ItemStatus.inProgress
                  ? wm.warningBg
                  : wm.accentBg,
              onSelected: (_) =>
                  controller.setItemStatus(program.id, stage, item, st),
            );
          }).toList(),
        ),
      ],
    );
  }
}
