import '../models/learning_models.dart';
import '../models/progress_models.dart';

/// A surviving ID keeps its notes. Detached tasks keep their user-edited title and details.
WaymarkStore reviseOutline(
  WaymarkStore store,
  Program program, {
  required bool activate,
}) {
  final old = store.progressFor(program.id);
  final previous = store.programs.where((p) => p.id == program.id).firstOrNull;
  final previousItems = {
    if (previous != null)
      for (final item in previous.allItems) item.id: item,
  };
  final ids = program.allItems.map((i) => i.id).toSet();
  final stages = program.stages
      .map(
        (stage) => stage.copyWith(
          items: stage.items.map((item) {
            final parents = item.prerequisites
                .where(ids.contains)
                .toSet()
                .toList();
            return switch (item) {
              CourseItem() => item.copyWith(prerequisites: parents),
              ProjectItem() => item.copyWith(prerequisites: parents),
            };
          }).toList(),
        ),
      )
      .toList();
  program = program.copyWith(stages: stages);
  // Resolve each item and step once, including for large queues of linked tasks.
  final entries = {
    for (final stage in stages)
      for (final item in stage.items)
        item.id: (
          stage: stage,
          item: item,
          steps: item.subTasks.map((s) => s.id).toSet(),
        ),
  };
  final keep = entries[old.resumeItem]?.steps.contains(old.resumeStep) ?? false;
  final items = {...old.items};
  final paused = old.pausedItems.intersection(ids);
  for (final entry in entries.values) {
    final item = entry.item;
    final record = items[item.id];
    if (record == null) continue;
    final valid = entry.steps;
    final done = record.completedSubTaskIds.intersection(valid);
    var status = record.status;
    if (status == ItemStatus.completed) {
      final prior = previousItems[item.id]?.subTasks.map((s) => s.id).toSet();
      if (prior == null || !prior.containsAll(valid)) {
        status = ItemStatus.inProgress;
      }
    }
    if (status == ItemStatus.inProgress &&
        valid.isNotEmpty &&
        valid.length == done.length) {
      status = ItemStatus.completed;
    }
    if (status == ItemStatus.completed || status == ItemStatus.skipped) {
      paused.remove(item.id);
    }
    items[item.id] = record.copyWith(completedSubTaskIds: done, status: status);
  }
  final progress = old.copyWith(
    clearManualStage: program.stageById(old.manualStageId ?? '') == null,
    pausedItems: paused,
    goalId: ids.contains(old.goalId) ? old.goalId : '',
    resumeItem: keep ? old.resumeItem : '',
    resumeStep: keep ? old.resumeStep : '',
    items: items,
  );
  final tasks = store.tasks.map((t) {
    final src = t.source;
    if (src == null || src.programId != program.id) return t;
    final entry = entries[src.itemId];
    if (entry == null ||
        (src.subTaskId != null && !entry.steps.contains(src.subTaskId))) {
      return t.copyWith(clearSource: true);
    }
    return t.copyWith(
      done: src.subTaskId == null
          ? progress.item(src.itemId).status == ItemStatus.completed
          : t.done,
      source: TaskSource(
        programId: program.id,
        stageId: entry.stage.id,
        itemId: entry.item.id,
        subTaskId: src.subTaskId,
        displayLabel: '${entry.stage.codeLabel} · ${entry.item.title}',
      ),
    );
  }).toList();
  return store.copyWith(
    programs: [
      for (final p in store.programs) p.id == program.id ? program : p,
      if (previous == null) program,
    ],
    tasks: tasks,
    progressByProgram: {...store.progressByProgram, program.id: progress},
    activeProgramId: activate ? program.id : store.activeProgramId,
  );
}

/// Iterative postorder keeps deep imported paths off the Dart call stack.
/// A shared prerequisite appears once, before the items that need it.
({Set<String> ids, bool incomplete, List<String> cycle}) tracePrerequisites(
  Iterable<String> roots,
  List<String>? Function(String id) parentsOf, {
  bool Function(String id)? skip,
}) {
  final ids = <String>{};
  final active = <String>{};
  final stack = <(String, Iterator<String>)>[];
  List<String>? cycle;
  var missing = false;

  void enter(String id) {
    if (ids.contains(id) || (skip?.call(id) ?? false)) return;
    final parents = parentsOf(id);
    if (parents == null) {
      missing = true;
    } else if (!active.add(id)) {
      cycle ??= [...active.skipWhile((key) => key != id), id];
    } else {
      stack.add((id, parents.iterator));
    }
  }

  for (final root in roots) {
    enter(root);
    while (stack.isNotEmpty) {
      final (id, parents) = stack.last;
      if (parents.moveNext()) {
        enter(parents.current);
      } else {
        stack.removeLast();
        active.remove(id);
        ids.add(id);
      }
    }
  }
  return (
    ids: ids,
    incomplete: missing || cycle != null,
    cycle: cycle ?? const [],
  );
}

/// Return the closed chain so the editor can identify the offending edges.
List<String> prerequisiteCycle(Program program) {
  final nodes = {for (final item in program.allItems) item.id: item};
  final trace = tracePrerequisites(
    nodes.keys,
    (id) => nodes[id]?.prerequisites,
  );
  return trace.cycle.map((id) => nodes[id]!.title).toList();
}
