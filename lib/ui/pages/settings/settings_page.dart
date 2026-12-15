import '../../widgets/restore_dialog.dart';

import 'dart:io';

import 'package:file_picker/file_picker.dart';

import '../../../data/exchange.dart';
import '../../widgets/files.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/importers.dart';
import '../../../models/progress_models.dart';
import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/status_badge.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  Future<void> _exchange() async {
    try {
      final uri = await FilePicker.pickDirectory(dialogTitle: '选择不同设备共用的同步目录');
      if (uri == null || !mounted) return;
      final folder = ArchiveFolder(Directory.fromUri(uri));
      final versions = await folder.versions();
      if (!mounted) return;
      final selected = await showDialog<int>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('通过文件夹传递进度'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: Text(
                '${folder.root.path}\n\n请使用自己的同步目录。写入会新建一份包含所有项目和个人记录的明文档案。另一台设备可选择同一目录，预览并恢复指定版本。不会自动合并或删除旧版本。',
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, -1),
              child: const Text('写入本机版本'),
            ),
            const Divider(),
            if (versions.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('目录中还没有可恢复的版本。'),
              ),
            for (var i = 0; i < versions.length; i++)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, i),
                child: Text(
                  '预览 · ${versions[i].time.toString().split(".").first}',
                ),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
          ],
        ),
      );
      if (selected == null || !mounted) return;
      if (selected < 0) {
        await folder.publish(ref.read(waymarkControllerProvider).store);
        if (mounted) fileMessage(context, '已写入新版本。文件传输由所选目录的同步服务负责。');
      } else {
        final raw = await versions[selected].file.readAsString();
        if (mounted) await _openArchiveImportPreview(context, raw);
      }
    } catch (e) {
      if (mounted) fileMessage(context, '目录访问失败 · $e');
    }
  }

  Future<void> _history() async {
    try {
      final repo = ref.read(repositoryProvider);
      final times = await repo.history();
      if (!mounted) return;
      final selected = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('自动备份'),
          children: [
            const Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                '首次修改、间隔 15 分钟后的下一次修改和替换档案前保存旧版本。本机保留最近 5 份，浏览器保留 1 份。选择后可预览。',
              ),
            ),
            if (times.isEmpty)
              const Padding(
                padding: EdgeInsets.all(18),
                child: Text('还没有自动备份。'),
              ),
            for (final time in times)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, time),
                child: Text(
                  DateTime.fromMicrosecondsSinceEpoch(time)
                      .toString()
                      .split('.')
                      .first,
                ),
              ),
          ],
        ),
      );
      if (selected == null || !mounted) return;
      final raw = await repo.readBackup(selected);
      if (mounted) await _openArchiveImportPreview(context, raw);
    } catch (e) {
      if (mounted) fileMessage(context, '读取备份失败 · $e');
    }
  }

  Future<void> _pickBackup() async {
    final raw = await pickArchive(context);
    if (raw != null && mounted) await _openArchiveImportPreview(context, raw);
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final state = ref.watch(waymarkControllerProvider);
    final controller = ref.read(waymarkControllerProvider.notifier);
    final settings = state.store.settings;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Appearance
              WaymarkCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '外观主题',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: wm.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '选择适合阅读的外观，或跟随系统自动切换。',
                      style: TextStyle(fontSize: 12.5, color: wm.textMuted),
                    ),
                    const SizedBox(height: 14),
                    SegmentedButton<AppThemePreference>(
                      segments: [
                        for (final pref in AppThemePreference.values)
                          ButtonSegment(value: pref, label: Text(pref.label)),
                      ],
                      selected: {settings.themePreference},
                      onSelectionChanged: (sel) =>
                          controller.setThemePreference(sel.first),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Plan Concurrency Soft Limit
              WaymarkCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '队列偏好 · 并行数量软上限',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: wm.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '用并行上限替代时间估算与日程排期，避免待办队列膨胀（超出时仅温和提示，不强制拦截）。',
                      style: TextStyle(fontSize: 12.5, color: wm.textMuted),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [3, 5, 8, 10, 0].map((limit) {
                        return ChoiceChip(
                          label: Text(limit == 0 ? '不限制' : '建议上限 $limit 项'),
                          selected: settings.concurrencySoftLimit == limit,
                          onSelected: (_) =>
                              controller.setConcurrencySoftLimit(limit),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Data Management
              WaymarkCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '数据管理与本地备份',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: wm.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: wm.surfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: wm.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.storage_rounded,
                            size: 18,
                            color: wm.textMuted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '本地存储路径',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: wm.textQuiet,
                                  ),
                                ),
                                Text(
                                  state.storagePath,
                                  style: TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 12,
                                    color: wm.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: '复制路径',
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: state.storagePath),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('已复制存储路径')),
                              );
                            },
                            icon: const Icon(Icons.copy_rounded, size: 17),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () => saveDocument(
                            context,
                            'waymark-backup.json',
                            JsonArchiveCodec.encodeStore(state.store),
                          ),
                          icon: const Icon(Icons.download_rounded, size: 17),
                          label: const Text('导出完整档案 JSON'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _pickBackup,
                          icon: const Icon(Icons.folder_open, size: 17),
                          label: const Text('选择备份文件'),
                        ),
                        if (supportsExchange)
                          OutlinedButton.icon(
                            onPressed: _exchange,
                            icon: const Icon(Icons.sync_alt, size: 17),
                            label: const Text('跨设备传递进度'),
                          ),
                        OutlinedButton.icon(
                          onPressed: _history,
                          icon: const Icon(Icons.history, size: 17),
                          label: const Text('自动备份与恢复'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _openArchiveImportPreview(context),
                          icon: const Icon(Icons.upload_file_rounded, size: 17),
                          label: const Text('粘贴 JSON'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('清空全部学习进度？'),
                                content: const Text(
                                  '这会保留大项目大纲结构，但清空全部小节打卡、笔记与待办队列。确定继续吗？',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(false),
                                    child: const Text('取消'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(true),
                                    child: const Text('确认清空'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm == true) {
                              controller.resetAllProgress();
                            }
                          },
                          icon: Icon(
                            Icons.restart_alt_rounded,
                            size: 17,
                            color: wm.danger,
                          ),
                          label: Text(
                            '重置学习进度',
                            style: TextStyle(color: wm.danger),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openArchiveImportPreview(
    BuildContext context, [
    String raw = '',
  ]) async {
    final jsonCtrl = TextEditingController(text: raw);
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
            title: const Text('档案导入预览与确认恢复'),
            content: SizedBox(
              width: 560,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        '检查档案内容后确认恢复',
                        style: TextStyle(fontSize: 12.5, color: wm.textMuted),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final clip = await Clipboard.getData('text/plain');
                          if (context.mounted && clip?.text != null) {
                            setDialogState(() => jsonCtrl.text = clip!.text!);
                          }
                        },
                        icon: const Icon(Icons.paste_rounded, size: 15),
                        label: const Text('从剪贴板粘贴'),
                      ),
                    ],
                  ),
                  TextField(
                    controller: jsonCtrl,
                    maxLines: 6,
                    onChanged: (_) => setDialogState(() {}),
                    style: const TextStyle(
                      fontFamily: 'Consolas',
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (preview != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: preview is ArchiveJsonPreview
                            ? wm.successBg
                            : wm.dangerBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: switch (preview) {
                        ArchiveJsonPreview(
                          :final programCount,
                          :final stageCount,
                          :final courseCount,
                          :final projectCount,
                          :final taskCount,
                        ) =>
                          Text(
                            '校验通过 · 下一步可按项目比较和恢复\n'
                            '$programCount 个大项目 · $stageCount 阶段 · $courseCount 课程 · '
                            '$projectCount 项目作业 · $taskCount 条待办',
                            style: TextStyle(
                              color: wm.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ProgramJsonPreview() => Text(
                          '检测到单个大项目 JSON，请在「大项目管理」中导入以新增项目。',
                          style: TextStyle(color: wm.danger),
                        ),
                        JsonImportError(:final message) => Text(
                          message,
                          style: TextStyle(color: wm.danger),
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
                onPressed: preview is! ArchiveJsonPreview
                    ? null
                    : () async {
                        final controller = ref.read(
                          waymarkControllerProvider.notifier,
                        );
                        final selected = await chooseRestore(
                          context,
                          ref.read(waymarkControllerProvider).store,
                          preview.store,
                        );
                        if (selected == null || !context.mounted) return;
                        controller.importFullArchive(selected);
                        Navigator.of(context).pop();
                        await controller.persist();
                        if (mounted) {
                          fileMessage(
                            this.context,
                            ref.read(waymarkControllerProvider).saveFailed
                                ? '已载入，但无法保存到本地'
                                : '已恢复所选内容',
                          );
                        }
                      },
                child: const Text('比较与恢复'),
              ),
            ],
          );
        },
      ),
    );
    jsonCtrl.dispose();
  }
}
