import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/importers.dart';
import '../../../providers/outline.dart';
import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/status_badge.dart';

const _sampleMarkdown = '''# 阶段 01 窗边静物
> 阶段重点：观察光线和影子的变化
> 阶段产出：一组同一件物品的对照照片

## [课程] 观察光线
> 必学：光的方向、影子的边缘
> 练手：在窗边用同一个杯子拍两张照片
- 比较明暗 | 拍一张晴窗下的杯子，再隔着薄窗帘拍一次
- 改变机位 | 分别从侧面和背光方向拍摄

## [作业] 窗边双联照
> 目标：用两张照片表现光线的变化
> 前置：观察光线
- 并排选片 | 选两张照片放在一起 | 杯子的位置一致，投影的边缘有明显区别''';

const _presetColors = [
  0xFF2563EB,
  0xFF4F46E5,
  0xFF0F7651,
  0xFF6D28D9,
  0xFF0E7490,
  0xFFB45309,
];

Future<void> showMarkdownImportDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880, maxHeight: 720),
        child: const _MarkdownImportDialogBody(),
      ),
    ),
  );
}

class _MarkdownImportDialogBody extends ConsumerStatefulWidget {
  const _MarkdownImportDialogBody();

  @override
  ConsumerState<_MarkdownImportDialogBody> createState() =>
      _MarkdownImportDialogBodyState();
}

class _MarkdownImportDialogBodyState
    extends ConsumerState<_MarkdownImportDialogBody> {
  final _nameController = TextEditingController(text: '窗边摄影练习');
  final _subtitleController = TextEditingController(text: '由 Markdown 大纲快速导入');
  final _mdController = TextEditingController();
  int _selectedColor = _presetColors.first;

  @override
  void dispose() {
    _nameController.dispose();
    _subtitleController.dispose();
    _mdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final parsed = _mdController.text.trim().isEmpty
        ? null
        : MarkdownOutlineParser.parse(
            markdown: _mdController.text,
            programName: _nameController.text,
            programSubtitle: _subtitleController.text,
            colorValue: _selectedColor,
          );

    final cycle = parsed == null
        ? const <String>[]
        : prerequisiteCycle(parsed.program);
    final canImport =
        parsed != null &&
        parsed.courseCount + parsed.projectCount > 0 &&
        cycle.isEmpty;
    return LayoutBuilder(
      builder: (context, bounds) {
        final compact = bounds.maxWidth < 740;
        return SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 14 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.description_outlined, color: wm.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Markdown 大纲快速导入',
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
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        const ClipboardData(text: aiOutlinePrompt),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('已复制 AI 生成提示词，可直接粘贴给外部 AI 生成大纲'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text('复制 AI 生成提示词'),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _mdController.text = _sampleMarkdown;
                      });
                    },
                    child: const Text('填入示例'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    child: TextField(
                      controller: _nameController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: '大项目名称'),
                    ),
                  ),
                  SizedBox(
                    width: 280,
                    child: TextField(
                      controller: _subtitleController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: '一句话简介'),
                    ),
                  ),
                  Wrap(
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '主题色：',
                        style: TextStyle(fontSize: 12.5, color: wm.textMuted),
                      ),
                      for (final c in _presetColors)
                        GestureDetector(
                          onTap: () => setState(() => _selectedColor = c),
                          child: Container(
                            width: 22,
                            height: 22,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: _selectedColor == c
                                  ? Border.all(
                                      color: wm.textPrimary,
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: compact ? 450 : 340,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final sideBySide = constraints.maxWidth >= 680;
                    final editor = TextField(
                      controller: _mdController,
                      expands: true,
                      maxLines: null,
                      textAlignVertical: TextAlignVertical.top,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(
                        fontFamily: 'Consolas',
                        fontSize: 12.5,
                      ),
                      decoration: const InputDecoration(
                        hintText: '# 阶段名\n## [课程] 课程名\n- 第 1 节：标题 | 重点\n\n## [作业] 作业名\n- 步骤 1：标题 | 动作 | 验收标准',
                        alignLabelWithHint: true,
                      ),
                    );
                    final preview = _MarkdownPreviewPane(
                      parsed: parsed,
                      cycle: cycle,
                    );
                    if (sideBySide) {
                      return Row(
                        children: [
                          Expanded(child: editor),
                          const SizedBox(width: 14),
                          Expanded(child: preview),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Expanded(child: editor),
                        const SizedBox(height: 12),
                        Expanded(child: preview),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  FilledButton.icon(
                    onPressed: !canImport
                        ? null
                        : () {
                            final navigation = ref.read(
                              uiNavigationProvider.notifier,
                            );
                            final messenger = ScaffoldMessenger.of(context);
                            ref
                                .read(waymarkControllerProvider.notifier)
                                .addOrUpdateProgram(
                                  parsed.program,
                                  activate: true,
                                );
                            Navigator.of(context).pop();
                            navigation.jumpToRoadmap(showAllStages: false);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text('已导入并激活「${parsed.program.name}」'),
                              ),
                            );
                          },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(compact ? '导入并激活' : '导入并设为当前大项目'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MarkdownPreviewPane extends StatelessWidget {
  const _MarkdownPreviewPane({required this.parsed, required this.cycle});

  final MarkdownParseResult? parsed;
  final List<String> cycle;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: wm.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: wm.border),
      ),
      child: parsed == null
          ? Center(
              child: Text(
                '粘贴或填写 Markdown 大纲后，在这里预览课程和作业。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: wm.textMuted),
              ),
            )
          : ListView(
              primary: false,
              children: [
                if (cycle.isNotEmpty)
                  Text(
                    '前置关系成环，请修改后导入\n${cycle.join(" → ")}',
                    style: TextStyle(color: wm.danger),
                  ),
                if (parsed!.courseCount + parsed!.projectCount == 0)
                  Text('请至少添加一门课程或一项作业。', style: TextStyle(color: wm.danger)),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    WaymarkPill(
                      label: '${parsed!.stageCount} 阶段',
                      foreground: wm.accent,
                      background: wm.accentBg,
                    ),
                    WaymarkPill(
                      label:
                          '${parsed!.courseCount} 课程 / ${parsed!.lectureCount} 节',
                      foreground: wm.success,
                      background: wm.successBg,
                    ),
                    WaymarkPill(
                      label:
                          '${parsed!.projectCount} 作业 / ${parsed!.stepCount} 步',
                      foreground: wm.violet,
                      background: wm.violetBg,
                    ),
                  ],
                ),
                if (parsed!.warnings.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final w in parsed!.warnings)
                    Text(
                      '提示：$w',
                      style: TextStyle(fontSize: 11.5, color: wm.warning),
                    ),
                ],
                const SizedBox(height: 10),
                for (final stage in parsed!.program.stages) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 4),
                    child: Text(
                      '${stage.codeLabel} · ${stage.name}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: wm.textPrimary,
                      ),
                    ),
                  ),
                  for (final item in stage.items)
                    Padding(
                      padding: const EdgeInsets.only(left: 10, bottom: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ItemKindBadge(kind: item.itemKind),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: wm.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '${item.subTasks.length} 项',
                                style: WaymarkTheme.tabular(
                                  TextStyle(
                                    fontSize: 11.5,
                                    color: wm.textQuiet,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
