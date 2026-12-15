import '../../widgets/restore_dialog.dart';
import '../../widgets/files.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/example_program.dart';
import '../../../data/importers.dart';
import '../../../models/learning_models.dart';
import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/status_badge.dart';
import 'markdown_import_dialog.dart';
import 'outline_editor_page.dart';

class ProgramHubPage extends ConsumerStatefulWidget {
  const ProgramHubPage({super.key});

  @override
  ConsumerState<ProgramHubPage> createState() => _ProgramHubPageState();
}

class _ProgramHubPageState extends ConsumerState<ProgramHubPage> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final controller = ref.read(waymarkControllerProvider.notifier);

    final programs = store.programs
        .where((p) => _showArchived ? true : !p.isArchived)
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 4 ways to create / import
              WaymarkCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '新建或导入大项目',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: wm.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '支持内置模板、Markdown 大纲快速解析（附 AI 提示词）、JSON 校验导入，以及四级树状可视化编辑器。',
                      style: TextStyle(fontSize: 13, color: wm.textMuted),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: () => showMarkdownImportDialog(context),
                          icon: const Icon(
                            Icons.description_outlined,
                            size: 18,
                          ),
                          label: const Text('Markdown 大纲快速导入'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const OutlineEditorPage(),
                            ),
                          ),
                          icon: const Icon(
                            Icons.account_tree_outlined,
                            size: 18,
                          ),
                          label: const Text('四级树状大纲编辑器'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _showJsonImportDialog(context),
                          icon: const Icon(Icons.data_object_rounded, size: 17),
                          label: const Text('JSON 导入与校验'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            controller.restoreExampleTemplate();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('已添加示例路线「$exampleProgramName」'),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.auto_awesome_mosaic_outlined,
                            size: 17,
                          ),
                          label: const Text('添加示例路线 · $exampleProgramName'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '我的大项目（${programs.length}）',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: wm.textPrimary,
                      ),
                    ),
                  ),
                  FilterChip(
                    label: const Text('显示已归档'),
                    selected: _showArchived,
                    onSelected: (v) => setState(() => _showArchived = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final p in programs) ...[
                _ProgramCard(
                  program: p,
                  isActive: p.id == store.activeProgramId,
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showJsonImportDialog(BuildContext context) async {
    final jsonCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final wm = context.wm;
          final raw = jsonCtrl.text.trim();
          final preview = raw.isEmpty
              ? null
              : JsonArchiveCodec.inspectJson(raw);

          return AlertDialog(
            scrollable: true,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            title: const Text('导入大项目 / 完整档案 JSON'),
            content: SizedBox(
              width: 580,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.folder_open, size: 17),
                    label: const Text('选择 JSON 文件'),
                    onPressed: () async {
                      final raw = await pickArchive(context);
                      if (context.mounted && raw != null) {
                        setDialogState(() => jsonCtrl.text = raw);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        '或直接粘贴 JSON 内容：',
                        style: TextStyle(fontSize: 12.5, color: wm.textMuted),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final clip = await Clipboard.getData('text/plain');
                          if (context.mounted && clip?.text != null) {
                            setDialogState(() {
                              jsonCtrl.text = clip!.text!;
                            });
                          }
                        },
                        icon: const Icon(Icons.paste_rounded, size: 15),
                        label: const Text('从剪贴板粘贴'),
                      ),
                    ],
                  ),
                  TextField(
                    controller: jsonCtrl,
                    maxLines: 7,
                    onChanged: (_) => setDialogState(() {}),
                    style: const TextStyle(
                      fontFamily: 'Consolas',
                      fontSize: 12,
                    ),
                    decoration: const InputDecoration(
                      hintText: '{ "name": "...", "stages": [...] }',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (preview != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: preview is JsonImportError
                            ? wm.dangerBg
                            : wm.successBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: switch (preview) {
                        JsonImportError(:final message) => Text(
                          message,
                          style: TextStyle(
                            color: wm.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        ProgramJsonPreview(
                          :final program,
                          :final stageCount,
                          :final courseCount,
                          :final lectureCount,
                          :final projectCount,
                          :final stepCount,
                        ) =>
                          Text(
                            '校验通过 · 大项目「${program.name}」\n'
                            '包含 $stageCount 个阶段、$courseCount 门课程（$lectureCount 节）、'
                            '$projectCount 个项目作业（$stepCount 步）',
                            style: TextStyle(
                              color: wm.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ArchiveJsonPreview(
                          :final programCount,
                          :final stageCount,
                          :final courseCount,
                          :final projectCount,
                          :final taskCount,
                        ) =>
                          Text(
                            '校验通过 · 完整备份档案\n'
                            '包含 $programCount 个大项目、$stageCount 个阶段、$courseCount 门课程、'
                            '$projectCount 个项目作业及 $taskCount 条待办',
                            style: TextStyle(
                              color: wm.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      },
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
                onPressed: preview == null || preview is JsonImportError
                    ? null
                    : () async {
                        final ctrl = ref.read(
                          waymarkControllerProvider.notifier,
                        );
                        if (preview is ProgramJsonPreview) {
                          ctrl.addOrUpdateProgram(
                            preview.program.copyWith(
                              id: 'prog-${DateTime.now().millisecondsSinceEpoch}',
                            ),
                            activate: true,
                          );
                        } else if (preview is ArchiveJsonPreview) {
                          final selected = await chooseRestore(
                            context,
                            ref.read(waymarkControllerProvider).store,
                            preview.store,
                          );
                          if (selected == null || !context.mounted) return;
                          ctrl.importFullArchive(selected);
                        }
                        Navigator.of(context).pop();
                      },
                child: Text(
                  preview is ArchiveJsonPreview ? '比较与恢复' : '确认导入并激活',
                ),
              ),
            ],
          );
        },
      ),
    );
    jsonCtrl.dispose();
  }
}

class _ProgramCard extends ConsumerWidget {
  const _ProgramCard({required this.program, required this.isActive});

  final Program program;
  final bool isActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final controller = ref.read(waymarkControllerProvider.notifier);
    final progProgress = store.progressFor(program.id);
    final metrics = computeProgramProgress(program, progProgress);
    final currentStage = computeEffectiveCurrentStage(program, progProgress);

    final coursesCount = program.allItems.whereType<CourseItem>().length;
    final projectsCount = program.allItems.whereType<ProjectItem>().length;

    return WaymarkCard(
      padding: const EdgeInsets.all(18),
      borderColor: isActive ? wm.accent : wm.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 14,
                height: 44,
                decoration: BoxDecoration(
                  color: Color(program.colorValue),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          program.name,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: wm.textPrimary,
                          ),
                        ),
                        if (isActive)
                          WaymarkPill(
                            label: '当前激活',
                            foreground: wm.accent,
                            background: wm.accentBg,
                          ),
                        if (program.isBuiltIn)
                          WaymarkPill(
                            label: '内置标杆模板',
                            foreground: wm.violet,
                            background: wm.violetBg,
                          ),
                        if (program.isArchived)
                          WaymarkPill(
                            label: '已归档',
                            foreground: wm.textMuted,
                            background: wm.surfaceAlt,
                            borderColor: wm.border,
                          ),
                      ],
                    ),
                    if (program.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        program.subtitle,
                        style: TextStyle(fontSize: 13, color: wm.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                '${metrics.percent}%',
                style: WaymarkTheme.tabular(
                  TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: metrics.isFinished ? wm.success : wm.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          WaymarkProgressBar(value: metrics.ratio),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              Text(
                '当前阶段：${currentStage?.name ?? '-'}',
                style: TextStyle(fontSize: 12.5, color: wm.textMuted),
              ),
              Text(
                '${program.stages.length} 阶段 · $coursesCount 课程 · $projectsCount 项目作业',
                style: WaymarkTheme.tabular(
                  TextStyle(fontSize: 12.5, color: wm.textQuiet),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!isActive && !program.isArchived)
                FilledButton.tonalIcon(
                  onPressed: () {
                    controller.switchProgram(program.id);
                    ref
                        .read(uiNavigationProvider.notifier)
                        .setTab(AppRouteTab.overview);
                  },
                  icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                  label: const Text('切换并进入'),
                ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => OutlineEditorPage(initialProgram: program),
                  ),
                ),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('编辑大纲'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final json = JsonArchiveCodec.encodeProgram(program);
                  await Clipboard.setData(ClipboardData(text: json));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('已复制「${program.name}」JSON 到剪贴板')),
                  );
                },
                icon: const Icon(Icons.ios_share_rounded, size: 16),
                label: const Text('复制 JSON'),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.save_alt),
                label: const Text('另存为 JSON'),
                onPressed: () => saveDocument(
                  context,
                  'waymark-outline.json',
                  JsonArchiveCodec.encodeProgram(program),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.duplicateProgramAsTemplate(program),
                icon: const Icon(Icons.copy_all_rounded, size: 16),
                label: const Text('复制为模板'),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.toggleArchiveProgram(program.id),
                icon: Icon(
                  program.isArchived
                      ? Icons.unarchive_outlined
                      : Icons.archive_outlined,
                  size: 16,
                ),
                label: Text(program.isArchived ? '取消归档' : '归档'),
              ),
              if (store.programs.length > 1)
                TextButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('删除大项目？'),
                        content: Text(
                          '确定删除「${program.name}」及其关联进度和待办任务吗？此操作不可撤销。',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(false),
                            child: const Text('取消'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(context).pop(true),
                            child: const Text('确认删除'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      controller.deleteProgram(program.id);
                    }
                  },
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: wm.danger,
                  ),
                  label: Text('删除', style: TextStyle(color: wm.danger)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
