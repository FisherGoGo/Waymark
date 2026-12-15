import 'package:material_ui/material_ui.dart';

import '../../data/project_restore.dart';
import '../../models/progress_models.dart';

Future<WaymarkStore?> chooseRestore(
  BuildContext context,
  WaymarkStore local,
  WaymarkStore incoming,
) {
  final choices = <String, RestoreChoice>{};
  bool full = false;
  return showDialog<WaymarkStore>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        title: const Text('比较与恢复'),
        content: SizedBox(
          width: 580,
          height: 460,
          child: ListView(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('覆盖完整档案'),
                subtitle: Text(
                  full ? '将替换所有项目和设置，包括移除仅本机存在的项目。' : '只更新选中的项目，保留本机设置。',
                ),
                value: full,
                onChanged: (v) => update(() => full = v),
              ),
              for (final program in incoming.programs)
                Builder(
                  builder: (_) {
                    final old = local.programs
                        .where((p) => p.id == program.id)
                        .firstOrNull;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Divider(),
                        Text(
                          program.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          old == null
                              ? '本机 · 无此项目'
                              : '本机 · ${old.name} · ${projectSummary(local, old)}',
                        ),
                        Text('传入 · ${projectSummary(incoming, program)}'),
                        if (!full)
                          DropdownButton<RestoreChoice>(
                            isExpanded: true,
                            value: choices[program.id] ?? RestoreChoice.keep,
                            items: [
                              DropdownMenuItem(
                                value: RestoreChoice.keep,
                                child: Text(old == null ? '暂不导入' : '保留本机'),
                              ),
                              DropdownMenuItem(
                                value: RestoreChoice.replace,
                                child: Text(old == null ? '新增项目' : '采用传入版本'),
                              ),
                              if (old != null)
                                const DropdownMenuItem(
                                  value: RestoreChoice.copy,
                                  child: Text('另存副本'),
                                ),
                            ],
                            onChanged: (v) =>
                                update(() => choices[program.id] = v!),
                          ),
                      ],
                    );
                  },
                ),
              for (final old in local.programs.where(
                (p) => !incoming.programs.any((i) => i.id == p.id),
              ))
                Text('${old.name} · 仅本机 · ${full ? "将移除" : "保留"}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed:
                !full && !choices.values.any((v) => v != RestoreChoice.keep)
                ? null
                : () => Navigator.pop(
                    ctx,
                    full ? incoming : restoreProjects(local, incoming, choices),
                  ),
            child: Text(full ? '确认覆盖完整档案' : '恢复所选项目'),
          ),
        ],
      ),
    ),
  );
}
