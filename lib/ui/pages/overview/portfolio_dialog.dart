import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/portfolio.dart';
import '../../../models/learning_models.dart';
import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/files.dart';

class PortfolioDialog extends ConsumerWidget {
  const PortfolioDialog({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final program = store.activeProgram;
    final p = store.progressFor(program.id);
    final done = program.allItems.where(
      (i) => p.item(i.id).status == ItemStatus.completed,
    );
    final mastered = program.allItems.where((i) => p.item(i.id).mastered);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      title: const Text('学习档案'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${program.name}   /   已完成 ${done.whereType<CourseItem>().length} 门课程 · ${done.whereType<ProjectItem>().length} 个作业',
                style: TextStyle(color: wm.textMuted),
              ),
              const SizedBox(height: 12),
              Text(
                '自评可独立完成  ${mastered.length} 项',
                style: TextStyle(color: wm.accent, fontWeight: FontWeight.w600),
              ),
              if (done.isEmpty && mastered.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 20),
                  child: Text('完成课程或作业后，可以在这里勾选已能独立完成的内容。自评不改变学习进度。'),
                ),
              for (final stage in program.stages)
                if (stage.items.any(
                  (i) => done.contains(i) || mastered.contains(i),
                )) ...[
                  const Divider(height: 32),
                  Text(
                    '${stage.codeLabel}   ${stage.name}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (stage.result.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        stage.result,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.6,
                          color: wm.textMuted,
                        ),
                      ),
                    ),
                  for (final item in stage.items.where(
                    (i) => done.contains(i) || mastered.contains(i),
                  ))
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: p.item(item.id).mastered,
                      title: Text(
                        item.title,
                        style: const TextStyle(fontSize: 15),
                      ),
                      subtitle:
                          item is ProjectItem && item.acceptance.isNotEmpty
                          ? Text(item.acceptance)
                          : null,
                      onChanged: (v) => ref
                          .read(waymarkControllerProvider.notifier)
                          .setMastered(program.id, item.id, v ?? false),
                    ),
                ],
              const Divider(height: 32),
              Text(
                'Markdown 导出包含学习进度、项目验收标准、自评、个人记录和资料链接。',
                style: TextStyle(fontSize: 13, color: wm.textMuted),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
        FilledButton(
          onPressed: () => saveDocument(
            context,
            'waymark-portfolio.md',
            portfolio(program, p),
          ),
          child: const Text('导出 Markdown'),
        ),
      ],
    );
  }
}
