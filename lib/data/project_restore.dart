import '../models/learning_models.dart';
import '../models/progress_models.dart';

enum RestoreChoice { keep, replace, copy }

String projectSummary(WaymarkStore store, Program program) {
  final progress = store.progressFor(program.id);
  final completed = program.allItems
      .where((i) => progress.item(i.id).status == ItemStatus.completed)
      .length;
  final tasks = store.tasks
      .where((t) => t.programId == program.id && !t.done)
      .length;
  final item = program.findItem(progress.resumeItem)?.item;
  final step = item?.subTasks
      .where((s) => s.id == progress.resumeStep)
      .firstOrNull;
  final position = item == null
      ? '无断点'
      : [item.title, ?step?.title].join(' / ');
  return '完成 $completed 项 · 待办 $tasks 条 · $position';
}

WaymarkStore restoreProjects(
  WaymarkStore local,
  WaymarkStore incoming,
  Map<String, RestoreChoice> choices,
) {
  final programs = [...local.programs];
  final progress = {...local.progressByProgram};
  final reserved = {
    for (final p in [...local.programs, ...incoming.programs]) p.id,
    ...progress.keys,
  };
  String unique(String base, Set<String> used) {
    var id = base;
    for (int i = 2; !used.add(id); i++) {
      id = '$base-$i';
    }
    return id;
  }

  final destinations = <String, String>{};
  for (final program in incoming.programs) {
    final choice = choices[program.id] ?? RestoreChoice.keep;
    if (choice == RestoreChoice.keep) continue;
    final copy = choice == RestoreChoice.copy;
    final id = copy ? unique('${program.id}-copy', reserved) : program.id;
    destinations[program.id] = id;
    final index = programs.indexWhere((p) => p.id == id);
    if (index < 0) {
      programs.add(
        copy
            ? program.copyWith(
                id: id,
                name: '${program.name}（副本）',
                isBuiltIn: false,
                isArchived: false,
              )
            : program,
      );
    } else {
      programs[index] = program;
    }
    progress[id] = incoming.progressFor(program.id);
  }
  if (destinations.isEmpty) return local;
  final replaced = destinations.values.toSet();
  final tasks = local.tasks
      .where((t) => !replaced.contains(t.programId))
      .toList();
  final activities = local.activities
      .where((a) => !replaced.contains(a.programId))
      .toList();
  final taskIds = tasks.map((t) => t.id).toSet();
  final activityIds = activities.map((a) => a.id).toSet();
  for (final t in incoming.tasks) {
    final id = destinations[t.programId];
    if (id == null) continue;
    final src = t.source;
    tasks.add(
      t.copyWith(
        id: unique(t.id, taskIds),
        programId: id,
        source: src == null
            ? null
            : TaskSource(
                programId: id,
                stageId: src.stageId,
                itemId: src.itemId,
                subTaskId: src.subTaskId,
                displayLabel: src.displayLabel,
              ),
      ),
    );
  }
  for (final a in incoming.activities) {
    final id = destinations[a.programId];
    if (id == null) continue;
    activities.add(
      ActivityEntry(
        id: unique(a.id, activityIds),
        programId: id,
        title: a.title,
        description: a.description,
        stageId: a.stageId,
        itemId: a.itemId,
        sequence: a.sequence,
      ),
    );
  }
  return local.copyWith(
    programs: programs,
    progressByProgram: progress,
    tasks: tasks,
    activities: activities,
  );
}
