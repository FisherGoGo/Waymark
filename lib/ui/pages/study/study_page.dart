import 'package:flutter/services.dart';

import 'dart:async';

import '../overview/portfolio_dialog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/learning_models.dart';
import '../../../providers/waymark_providers.dart';
import '../../shell/window_frame.dart';
import '../../theme/waymark_theme.dart';

void openStudy(
  BuildContext context,
  WidgetRef ref,
  Program program,
  String itemId, [
  String? stepId,
]) {
  final entry = program.findItem(itemId);
  if (entry == null) return;
  final item = entry.item;
  final p = ref.read(waymarkControllerProvider).store.progressFor(program.id);
  final steps = item.subTasks;
  if (steps.isEmpty) {
    ref
        .read(uiNavigationProvider.notifier)
        .jumpToRoadmap(stageId: entry.stage.id, expandItemId: itemId);
    return;
  }
  final selected =
      stepId ??
      (p.resumeItem == itemId &&
              !p.item(itemId).completedSubTaskIds.contains(p.resumeStep)
          ? p.resumeStep
          : null);
  final step =
      steps.where((s) => s.id == selected).firstOrNull ??
      steps
          .where((s) => !p.item(itemId).completedSubTaskIds.contains(s.id))
          .firstOrNull ??
      steps.first;
  ref
      .read(waymarkControllerProvider.notifier)
      .rememberStep(program.id, itemId, step.id);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => StudyPage(
        program: program,
        stage: entry.stage,
        item: item,
        initial: steps.indexOf(step),
      ),
    ),
  );
}

class StudyPage extends ConsumerStatefulWidget {
  const StudyPage({
    super.key,
    required this.program,
    required this.stage,
    required this.item,
    required this.initial,
  });
  final Program program;
  final Stage stage;
  final StageItem item;
  final int initial;
  @override
  ConsumerState<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends ConsumerState<StudyPage> {
  late int index = widget.initial;
  bool focus = false;
  StageItem get item => widget.item;
  String get pid => widget.program.id;
  List<SubTask> get steps => item.subTasks;
  SubTask get step => steps[index];
  WaymarkController get controller =>
      ref.read(waymarkControllerProvider.notifier);
  Timer? undoTimer;
  VoidCallback? undo;
  @override
  void dispose() {
    undoTimer?.cancel();
    super.dispose();
  }

  void advance(int next) {
    final original = index;
    final revert = controller.advanceStep(
      programId: pid,
      stage: widget.stage,
      item: item,
      subTask: step,
      nextStepId: steps[next].id,
    );
    undoTimer?.cancel();
    undoTimer = Timer(
      const Duration(seconds: 5),
      () => setState(() => undo = null),
    );
    setState(() {
      index = next;
      undo = () {
        revert();
        setState(() {
          index = original;
          undo = null;
        });
      };
    });
  }

  void select(int i) {
    undo = null;
    FocusScope.of(context).unfocus();
    setState(() => index = i);
    controller.rememberStep(pid, item.id, step.id);
  }

  void mark(bool done) {
    undo = null;
    controller.toggleSubTask(
      programId: pid,
      stage: widget.stage,
      item: item,
      subTask: step,
      done: done,
    );
  }

  Future<void> editLink(String initial) async {
    final form = GlobalKey<FormState>();
    var value = initial;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('本节资料链接'),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: initial,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(hintText: 'https://…'),
            onChanged: (v) => value = v.trim(),
            validator: (_) {
              final uri = Uri.tryParse(value);
              return uri != null &&
                      ['http', 'https'].contains(uri.scheme) &&
                      uri.host.isNotEmpty
                  ? null
                  : '请输入有效的 http 或 https 地址';
            },
          ),
        ),
        actions: [
          if (initial.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Text('移除'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, value);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (result != null && mounted) {
      controller.updateStepLink(pid, item.id, step.id, result);
    }
  }

  Future<void> openLink(String link) async {
    final ok = await ref.read(repositoryProvider).openExternalUrl(link);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('无法打开资料，请检查 http 或 https 链接。')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final state = ref.watch(waymarkControllerProvider);
    final p = state.store.progressFor(pid);
    final record = p.item(item.id);
    final done = record.completedSubTaskIds;
    final checked = done.contains(step.id);
    final paused = p.pausedItems.contains(item.id);
    final unlocked = checked && done.length == steps.length
        ? unlocks(widget.program, p, item.id)
        : <StageItem>[];
    final suggestion = unlocked
        .where((i) => !p.pausedItems.contains(i.id))
        .firstOrNull;
    final width = MediaQuery.sizeOf(context).width;
    final showList = width >= 800 && !focus;
    final muted = TextStyle(fontSize: 13, color: wm.textMuted, height: 1.6);
    final remaining = [
      for (int i = 1; i < steps.length; i++) (index + i) % steps.length,
    ].where((i) => !done.contains(steps[i].id)).firstOrNull;
    final link = record.stepLinks[step.id] ?? '';
    final queued = controller.isSubTaskQueued(pid, item.id, step.id);
    final materials = switch (item) {
      CourseItem(:final url) => [
        if (url.isNotEmpty) ReferenceLink(title: '打开课程资料', url: url),
      ],
      ProjectItem(:final references) => references,
    };
    final missing = item.prerequisites
        .where((id) => !satisfied(p, id))
        .map((id) => widget.program.findItem(id)?.item.title ?? id);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 15,
          color: wm.textPrimary,
        ),
      ),
    );
    Widget directory({bool sheet = false}) => ListView(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: heading(item is CourseItem ? '课程目录' : '实施步骤'),
        ),
        for (var i = 0; i < steps.length; i++)
          ListTile(
            selected: i == index,
            selectedColor: wm.accent,
            selectedTileColor: wm.accentBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
            minLeadingWidth: 22,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 4,
            ),
            leading: done.contains(steps[i].id)
                ? Icon(Icons.check, size: 18, color: wm.success)
                : Text((i + 1).toString().padLeft(2, '0'), style: muted),
            title: Text(
              steps[i].title,
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
            onTap: () {
              if (sheet) Navigator.pop(context);
              select(i);
            },
          ),
      ],
    );
    final body = ListView(
      key: ValueKey('study-${step.id}-${checked && remaining == null}'),
      padding: EdgeInsets.symmetric(
        horizontal: width < 600 ? 20 : 38,
        vertical: width < 600 ? 24 : 40,
      ),
      children: [
        if (checked && remaining == null) ...[
          heading('已完成全部小节'),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: record.mastered,
            title: const Text('我能独立完成这一项'),
            subtitle: const Text('自评会收录到学习档案'),
            onChanged: (v) => controller.setMastered(pid, item.id, v ?? false),
          ),
          for (final next in unlocked)
            Text('已解锁 · ${next.title}', style: muted),
          const Divider(height: 42),
        ],
        Text(
          '${widget.stage.codeLabel}   /   ${widget.stage.name}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: wm.accent,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          step.title,
          style: TextStyle(
            fontSize: width < 600 ? 25 : 32,
            fontWeight: FontWeight.w700,
            height: 1.32,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '第 ${index + 1} 节   /   共 ${steps.length} 节     ·     已完成 ${steps.where((s) => done.contains(s.id)).length} 节',
          style: muted,
        ),
        const SizedBox(height: 12),
        LinearProgressIndicator(
          value: steps.where((s) => done.contains(s.id)).length / steps.length,
          color: wm.accent,
          backgroundColor: wm.border,
          minHeight: 3,
        ),
        const SizedBox(height: 32),
        heading(item is ProjectItem ? '动手实施' : '学习目标'),
        SelectableText(switch (step) {
          LectureTask(:final focus) => focus,
          ProjectStep(:final action) => action,
        }, style: TextStyle(fontSize: 16, height: 1.85, color: wm.textPrimary)),
        if (step case ProjectStep(:final acceptance)) ...[
          const SizedBox(height: 26),
          heading('验收标准'),
          SelectableText(
            acceptance,
            style: const TextStyle(fontSize: 16, height: 1.7),
          ),
        ],
        if (missing.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('建议先学 · ${missing.join("、")}', style: muted),
        ],
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final m in materials)
              Tooltip(
                message: width >= 800 && link.isEmpty && m == materials.first
                    ? '打开资料 · Ctrl + O'
                    : m.title,
                child: OutlinedButton.icon(
                  onPressed: () => openLink(m.url),
                  icon: const Icon(Icons.north_east, size: 16),
                  label: Text(m.title),
                ),
              ),
            if (link.isNotEmpty)
              Tooltip(
                message: '打开资料 · Ctrl + O',
                child: OutlinedButton.icon(
                  onPressed: () => openLink(link),
                  icon: const Icon(Icons.link, size: 16),
                  label: const Text('本节资料'),
                ),
              ),
            IconButton(
              onPressed: () => editLink(link),
              tooltip: link.isEmpty ? '添加本节资料' : '编辑本节资料',
              icon: Icon(
                link.isEmpty ? Icons.add_link : Icons.edit_outlined,
                size: 20,
              ),
            ),
            if (!checked)
              TextButton.icon(
                onPressed: queued
                    ? null
                    : () => controller.enqueueSubTask(
                        program: widget.program,
                        stage: widget.stage,
                        item: item,
                        subTask: step,
                      ),
                icon: Icon(queued ? Icons.check : Icons.add, size: 17),
                label: Text(queued ? '已加入计划' : '加入计划'),
              ),
          ],
        ),
        if (item case CourseItem(:final practice)
            when practice.isNotEmpty && !focus) ...[
          const Divider(height: 48),
          heading('整门课的练习'),
          SelectableText(practice, style: muted.copyWith(fontSize: 15)),
        ],
        if (!focus && remaining != null) ...[
          const Divider(height: 46),
          Text('接下来', style: muted),
          const SizedBox(height: 6),
          Text(
            steps[remaining].title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 22),
      ],
    );

    final primaryLink = link.isNotEmpty ? link : materials.firstOrNull?.url;
    final bindings = <SingleActivator, VoidCallback>{
      if (index > 0)
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () =>
            select(index - 1),
      if (index + 1 < steps.length)
        const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true): () =>
            select(index + 1),
      if (primaryLink != null)
        const SingleActivator(LogicalKeyboardKey.keyO, control: true): () =>
            openLink(primaryLink),
      if (focus)
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            setState(() => focus = false),
    };
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        final target = FocusManager.instance.primaryFocus?.context;
        if (target?.widget is EditableText ||
            target?.findAncestorWidgetOfExactType<EditableText>() != null) {
          return KeyEventResult.ignored;
        }
        for (final entry in bindings.entries) {
          if (entry.key.accepts(event, HardwareKeyboard.instance)) {
            entry.value();
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: wm.canvas,
          body: SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: '返回',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    Expanded(
                      child: WindowDragArea(
                        child: Container(
                          height: 58,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            item.title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    if (!satisfied(p, item.id))
                      IconButton(
                        tooltip: paused ? '恢复推荐' : '暂时搁置',
                        icon: Icon(
                          paused
                              ? Icons.play_circle_outline
                              : Icons.pause_circle_outline,
                        ),
                        onPressed: () {
                          controller.setPaused(pid, item.id, !paused);
                          if (!paused) Navigator.pop(context);
                        },
                      ),
                    IconButton(
                      tooltip: focus
                          ? (width >= 800 ? '退出专注 · Esc' : '退出专注')
                          : '专注模式',
                      icon: Icon(
                        focus ? Icons.fullscreen_exit : Icons.fullscreen,
                      ),
                      onPressed: () => setState(() => focus = !focus),
                    ),
                    SizedBox(
                      width: usesWindowFrame && width >= 600
                          ? captionWidth + 12
                          : 8,
                    ),
                  ],
                ),
                const Divider(height: 1),
                if (state.saveFailed)
                  Text('进度保存失败，请检查存储空间。', style: TextStyle(color: wm.danger)),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showList) ...[
                        SizedBox(
                          width: width >= 1200 ? 310 : 240,
                          child: directory(),
                        ),
                        const VerticalDivider(width: 1),
                      ],
                      Expanded(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 820),
                            child: body,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                if (undo != null)
                  TextButton(onPressed: undo, child: const Text('已完成上一节 · 撤销')),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (!showList)
                        IconButton(
                          tooltip: '小节目录',
                          icon: const Icon(Icons.format_list_bulleted),
                          onPressed: () => showModalBottomSheet<void>(
                            context: context,
                            useSafeArea: true,
                            builder: (_) => directory(sheet: true),
                          ),
                        ),
                      if (width < 800 && primaryLink != null)
                        IconButton(
                          tooltip: '打开资料',
                          onPressed: () => openLink(primaryLink),
                          icon: const Icon(Icons.open_in_new),
                        ),
                      if (width >= 800) ...[
                        Tooltip(
                          message: '上一节 · Alt + ←',
                          child: TextButton(
                            onPressed: index == 0
                                ? null
                                : () => select(index - 1),
                            child: const Text('上一节'),
                          ),
                        ),
                        IconButton(
                          tooltip: '下一节 · Alt + →',
                          onPressed: index + 1 < steps.length
                              ? () => select(index + 1)
                              : null,
                          icon: const Icon(Icons.skip_next_outlined),
                        ),
                      ],
                      if (checked)
                        TextButton(
                          onPressed: () => mark(false),
                          child: const Text('撤销完成'),
                        ),
                      if (checked && remaining == null) ...[
                        if (suggestion != null)
                          FilledButton(
                            onPressed: () {
                              Navigator.pop(context);
                              openStudy(
                                context,
                                ref,
                                widget.program,
                                suggestion.id,
                              );
                            },
                            child: Text('开始 · ${suggestion.title}'),
                          )
                        else ...[
                          TextButton(
                            onPressed: () {
                              ref
                                  .read(uiNavigationProvider.notifier)
                                  .jumpToRoadmap(stageId: widget.stage.id);
                              Navigator.pop(context);
                            },
                            child: const Text('返回路线'),
                          ),
                          FilledButton(
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) => const PortfolioDialog(),
                            ),
                            child: const Text('查看学习档案'),
                          ),
                        ],
                      ] else
                        FilledButton.icon(
                          icon: Icon(
                            checked ? Icons.arrow_forward : Icons.check,
                            size: 17,
                          ),
                          onPressed: () {
                            if (remaining == null) {
                              mark(true);
                            } else if (checked) {
                              select(remaining);
                            } else {
                              advance(remaining);
                            }
                          },
                          label: Text(
                            checked
                                ? '下一节'
                                : (remaining == null ? '完成本节' : '完成并继续'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
