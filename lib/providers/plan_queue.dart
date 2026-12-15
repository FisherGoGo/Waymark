part of 'waymark_providers.dart';

mixin _PlanQueue on Notifier<WaymarkControllerState> {
  String _nextId(String prefix);
  void _commit(WaymarkStore nextStore);

  bool isSubTaskQueued(String programId, String itemId, String subTaskId) {
    return state.store.tasks.any(
      (t) =>
          !t.done &&
          t.source != null &&
          t.source!.programId == programId &&
          t.source!.itemId == itemId &&
          t.source!.subTaskId == subTaskId,
    );
  }

  bool isItemQueued(String programId, String itemId) {
    return state.store.tasks.any(
      (t) =>
          !t.done &&
          t.source != null &&
          t.source!.programId == programId &&
          t.source!.itemId == itemId &&
          t.source!.subTaskId == null,
    );
  }

  int get _nextOrder => state.store.tasks.fold<int>(
    0,
    (next, task) => task.order >= next ? task.order + 1 : next,
  );

  bool enqueueSubTask({
    required Program program,
    required Stage stage,
    required StageItem item,
    required SubTask subTask,
    TaskPriority priority = TaskPriority.normal,
  }) {
    if (isSubTaskQueued(program.id, item.id, subTask.id)) {
      return false;
    }
    final detail = switch (subTask) {
      LectureTask(:final focus) => focus,
      ProjectStep(:final action) => action,
    };
    final stepIndex = item.subTasks.indexWhere((s) => s.id == subTask.id) + 1;
    final stepPrefix = item is ProjectItem
        ? '第 $stepIndex 步'
        : '第 $stepIndex 节';
    final task = PlanTask(
      id: _nextId('task'),
      title: '${item.title} · ${subTask.title}',
      detail: detail,
      priority: priority,
      done: false,
      order: _nextOrder,
      programId: program.id,
      source: TaskSource(
        programId: program.id,
        stageId: stage.id,
        itemId: item.id,
        subTaskId: subTask.id,
        displayLabel:
            '${program.name} · ${stage.codeLabel} · ${item.title} · $stepPrefix',
      ),
    );
    _commit(state.store.copyWith(tasks: [...state.store.tasks, task]));
    return true;
  }

  bool enqueueWholeItem({
    required Program program,
    required Stage stage,
    required StageItem item,
    TaskPriority priority = TaskPriority.normal,
  }) {
    if (isItemQueued(program.id, item.id)) {
      return false;
    }
    final detail = switch (item) {
      CourseItem(:final core) => core,
      ProjectItem(:final goal) => goal,
    };
    final task = PlanTask(
      id: _nextId('task'),
      title: '推进${item.itemKind.label} · ${item.title}',
      detail: detail,
      priority: priority,
      done: false,
      order: _nextOrder,
      programId: program.id,
      source: TaskSource(
        programId: program.id,
        stageId: stage.id,
        itemId: item.id,
        displayLabel: '${program.name} · ${stage.codeLabel} · ${item.title}',
      ),
    );
    _commit(state.store.copyWith(tasks: [...state.store.tasks, task]));
    return true;
  }

  void addCustomTask({
    required String programId,
    required String title,
    String detail = '',
    TaskPriority priority = TaskPriority.normal,
  }) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final task = PlanTask(
      id: _nextId('task'),
      title: trimmed,
      detail: detail.trim(),
      priority: priority,
      done: false,
      order: _nextOrder,
      programId: programId,
    );
    _commit(state.store.copyWith(tasks: [...state.store.tasks, task]));
  }

  void updateTask({
    required String taskId,
    String? title,
    String? detail,
    TaskPriority? priority,
  }) {
    final nextTasks = state.store.tasks.map((t) {
      if (t.id != taskId) return t;
      return t.copyWith(
        title: title ?? t.title,
        detail: detail ?? t.detail,
        priority: priority ?? t.priority,
      );
    }).toList();
    _commit(state.store.copyWith(tasks: nextTasks));
  }

  void restorePlanTask(PlanTask task) {
    final store = state.store;
    final tasks = store.tasks;
    if (!store.programs.any((p) => p.id == task.programId) ||
        tasks.any((t) => t.id == task.id)) {
      return;
    }
    final source = task.source;
    if (!task.done &&
        source != null &&
        tasks.any(
          (t) =>
              !t.done &&
              t.source?.programId == source.programId &&
              t.source?.itemId == source.itemId &&
              t.source?.subTaskId == source.subTaskId,
        )) {
      return;
    }
    _commit(state.store.copyWith(tasks: [...tasks, task]));
  }

  void removePlanTask(String taskId) {
    final nextTasks = state.store.tasks.where((t) => t.id != taskId).toList();
    _commit(state.store.copyWith(tasks: nextTasks));
  }

  void reorderFilteredTasks(
    List<PlanTask> currentOrderedList,
    int oldIndex,
    int newIndex,
  ) {
    if (oldIndex == newIndex) return;
    final visible = currentOrderedList.map((t) => t.id).toSet();
    final sorted = [...state.store.tasks]
      ..sort((a, b) => a.order.compareTo(b.order));
    final moved = [...currentOrderedList];
    moved.insert(newIndex, moved.removeAt(oldIndex));
    // Replace only visible slots, retaining other projects and priorities.
    var index = 0;
    final updated = <PlanTask>[];
    for (final task in sorted) {
      final entry = visible.contains(task.id) ? moved[index++] : task;
      updated.add(entry.copyWith(order: updated.length));
    }
    _commit(state.store.copyWith(tasks: updated));
  }

  void pinTaskToTop(String taskId) {
    final minOrder = state.store.tasks.isEmpty
        ? 0
        : state.store.tasks.map((t) => t.order).reduce((a, b) => a < b ? a : b);
    final updated = state.store.tasks.map((t) {
      if (t.id == taskId) {
        return t.copyWith(order: minOrder - 1, priority: TaskPriority.high);
      }
      return t;
    }).toList();
    _commit(state.store.copyWith(tasks: updated));
  }
}

int comparePlanTasks(PlanTask a, PlanTask b) {
  if (a.done != b.done) return a.done ? 1 : -1;
  final orderCmp = a.order.compareTo(b.order);
  if (orderCmp != 0) return orderCmp;
  return a.priority.sortWeight.compareTo(b.priority.sortWeight);
}
