import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/learning_models.dart';
import '../../../models/progress_models.dart';
import '../../../providers/waymark_providers.dart';
import '../study/study_page.dart';

String availabilityOf(StageItem item, ProgramProgress progress) {
  if (satisfied(progress, item.id)) return '已满足';
  return item.prerequisites.every((id) => satisfied(progress, id))
      ? '现在可学'
      : '仍缺前置';
}

void setPathGoal(WidgetRef ref, Program program, StageItem item) {
  ref.read(waymarkControllerProvider.notifier).setGoal(program.id, item.id);
  ref
      .read(uiNavigationProvider.notifier)
      .jumpToRoadmap(showAllStages: true, viewMode: RoadmapViewMode.dag);
}

Future<void> previewPath(
  BuildContext context,
  WidgetRef ref,
  Program program,
  StageItem item,
) async {
  final progress = ref
      .read(waymarkControllerProvider)
      .store
      .progressFor(program.id);
  final path = GoalPath(program, item.id);
  final current = GoalPath(program, progress.goalId).ids;
  final compare = current.isNotEmpty && progress.goalId != item.id;
  final byId = {for (final node in program.allItems) node.id: node};
  final ids = path.ids.toList();
  final missing = remainingGoalPath(
    byId,
    progress,
    item.id,
  ).where((id) => id != item.id);
  final chosen = await showDialog<StageItem>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        '路径 · ${item.title}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: SizedBox(
        width: 520,
        height: 420,
        child: ListView.builder(
          itemCount: ids.length + 1,
          itemBuilder: (_, index) {
            if (index == 0) {
              return Text(
                [
                  if (path.incomplete) '部分前置缺失或存在循环',
                  if (compare) '与当前目标比较',
                  missing.isEmpty
                      ? '前置已满足'
                      : '待学前置 · ${missing.map((id) => byId[id]!.title).join('、')}',
                ].join('\n'),
              );
            }
            final node = byId[ids[index - 1]]!;
            final label = node.id == item.id
                ? '目标'
                : compare
                ? current.contains(node.id)
                      ? '共用'
                      : '新增前置'
                : '前置';
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(node.title),
              subtitle: Text('$label · ${availabilityOf(node, progress)}'),
              trailing: const Icon(Icons.play_arrow),
              onTap: () => Navigator.pop(ctx, node),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('关闭'),
        ),
        if (item.id != progress.goalId)
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              setPathGoal(ref, program, item);
            },
            child: const Text('设为目标'),
          ),
      ],
    ),
  );
  if (context.mounted && chosen != null) {
    openStudy(context, ref, program, chosen.id);
  }
}
