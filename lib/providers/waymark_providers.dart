import 'outline.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/example_program.dart';
import '../data/local_repository.dart';
import '../models/learning_models.dart';
import '../models/progress_models.dart';

export 'learning_logic.dart';

part 'plan_queue.dart';

enum AppRouteTab {
  overview,
  roadmap,
  plan,
  programHub,
  settings;

  String get label => switch (this) {
    AppRouteTab.overview => '总览',
    AppRouteTab.roadmap => '路线',
    AppRouteTab.plan => '计划',
    AppRouteTab.programHub => '大项目管理',
    AppRouteTab.settings => '设置',
  };
}

enum RoadmapViewMode { list, dag }

enum RequiredFilter { all, requiredOnly, optionalOnly }

enum PlanScopeFilter { currentProgram, allPrograms }

enum PlanStatusFilter { active, completed, all }

@immutable
class UiNavigationState {
  const UiNavigationState({
    this.tab = AppRouteTab.overview,
    this.roadmapStageId, // null means '全部阶段' when showAllStages is true
    this.showAllStages = false,
    this.expandedItemId,
    this.roadmapViewMode = RoadmapViewMode.list,
    this.roadmapTypeFilter,
    this.roadmapStatusFilter,
    this.roadmapRequiredFilter = RequiredFilter.all,
    this.jumpSequence = 0,
    this.showRoadmapFilters = false,
    this.planScopeFilter = PlanScopeFilter.currentProgram,
    this.planStatusFilter = PlanStatusFilter.active,
    this.planPriorityFilter,
  });

  final AppRouteTab tab;
  final String? roadmapStageId;
  final bool showAllStages;
  final String? expandedItemId;
  final RoadmapViewMode roadmapViewMode;
  final StageItemKind? roadmapTypeFilter;
  final ItemStatus? roadmapStatusFilter;
  final RequiredFilter roadmapRequiredFilter;
  final int jumpSequence;
  final bool showRoadmapFilters;
  final PlanScopeFilter planScopeFilter;
  final PlanStatusFilter planStatusFilter;
  final TaskPriority? planPriorityFilter;

  UiNavigationState copyWith({
    AppRouteTab? tab,
    String? roadmapStageId,
    bool clearRoadmapStageId = false,
    bool? showAllStages,
    String? expandedItemId,
    bool clearExpandedItemId = false,
    RoadmapViewMode? roadmapViewMode,
    StageItemKind? roadmapTypeFilter,
    bool clearRoadmapTypeFilter = false,
    ItemStatus? roadmapStatusFilter,
    bool clearRoadmapStatusFilter = false,
    RequiredFilter? roadmapRequiredFilter,
    int? jumpSequence,
    bool? showRoadmapFilters,
    PlanScopeFilter? planScopeFilter,
    PlanStatusFilter? planStatusFilter,
    TaskPriority? planPriorityFilter,
    bool clearPlanPriorityFilter = false,
  }) {
    return UiNavigationState(
      tab: tab ?? this.tab,
      roadmapStageId: clearRoadmapStageId
          ? null
          : (roadmapStageId ?? this.roadmapStageId),
      showAllStages: showAllStages ?? this.showAllStages,
      expandedItemId: clearExpandedItemId
          ? null
          : (expandedItemId ?? this.expandedItemId),
      roadmapViewMode: roadmapViewMode ?? this.roadmapViewMode,
      roadmapTypeFilter: clearRoadmapTypeFilter
          ? null
          : (roadmapTypeFilter ?? this.roadmapTypeFilter),
      roadmapStatusFilter: clearRoadmapStatusFilter
          ? null
          : (roadmapStatusFilter ?? this.roadmapStatusFilter),
      roadmapRequiredFilter:
          roadmapRequiredFilter ?? this.roadmapRequiredFilter,
      jumpSequence: jumpSequence ?? this.jumpSequence,
      showRoadmapFilters: showRoadmapFilters ?? this.showRoadmapFilters,
      planScopeFilter: planScopeFilter ?? this.planScopeFilter,
      planStatusFilter: planStatusFilter ?? this.planStatusFilter,
      planPriorityFilter: clearPlanPriorityFilter
          ? null
          : (planPriorityFilter ?? this.planPriorityFilter),
    );
  }
}

class UiNavigationNotifier extends Notifier<UiNavigationState> {
  @override
  UiNavigationState build() => const UiNavigationState();

  void setTab(AppRouteTab tab) {
    state = state.copyWith(tab: tab);
  }

  void selectStage(String? stageId, {bool allStages = false}) {
    state = state.copyWith(
      roadmapStageId: stageId,
      clearRoadmapStageId: stageId == null,
      showAllStages: allStages,
      clearExpandedItemId: true,
    );
  }

  void toggleExpandedItem(String itemId) {
    state = state.copyWith(
      expandedItemId: state.expandedItemId == itemId ? null : itemId,
      clearExpandedItemId: state.expandedItemId == itemId,
    );
  }

  void setExpandedItem(String? itemId) {
    state = state.copyWith(
      expandedItemId: itemId,
      clearExpandedItemId: itemId == null,
    );
  }

  void setViewMode(RoadmapViewMode mode) {
    state = state.copyWith(roadmapViewMode: mode);
  }

  void toggleRoadmapFilters() {
    state = state.copyWith(showRoadmapFilters: !state.showRoadmapFilters);
  }

  void setRoadmapTypeFilter(StageItemKind? kind) {
    state = state.copyWith(
      roadmapTypeFilter: kind,
      clearRoadmapTypeFilter: kind == null,
    );
  }

  void setRoadmapStatusFilter(ItemStatus? status) {
    state = state.copyWith(
      roadmapStatusFilter: status,
      clearRoadmapStatusFilter: status == null,
    );
  }

  void setRoadmapRequiredFilter(RequiredFilter filter) {
    state = state.copyWith(roadmapRequiredFilter: filter);
  }

  void clearRoadmapFilters() {
    state = state.copyWith(
      clearRoadmapTypeFilter: true,
      clearRoadmapStatusFilter: true,
      roadmapRequiredFilter: RequiredFilter.all,
    );
  }

  void jumpToRoadmap({
    String? stageId,
    bool showAllStages = false,
    String? expandItemId,
    StageItemKind? typeFilter,
    ItemStatus? statusFilter,
    RoadmapViewMode viewMode = RoadmapViewMode.list,
  }) {
    state = state.copyWith(
      tab: AppRouteTab.roadmap,
      roadmapStageId: stageId,
      clearRoadmapStageId: stageId == null,
      showAllStages: showAllStages,
      expandedItemId: expandItemId,
      clearExpandedItemId: expandItemId == null,
      roadmapViewMode: viewMode,
      roadmapTypeFilter: typeFilter,
      clearRoadmapTypeFilter: typeFilter == null,
      roadmapStatusFilter: statusFilter,
      clearRoadmapStatusFilter: statusFilter == null,
      roadmapRequiredFilter: RequiredFilter.all,
      jumpSequence: state.jumpSequence + 1,
      showRoadmapFilters: statusFilter != null,
    );
  }

  void openPendingPlan() {
    state = state.copyWith(
      tab: AppRouteTab.plan,
      planScopeFilter: PlanScopeFilter.currentProgram,
      planStatusFilter: PlanStatusFilter.active,
      clearPlanPriorityFilter: true,
    );
  }

  void setPlanScopeFilter(PlanScopeFilter scope) {
    state = state.copyWith(planScopeFilter: scope);
  }

  void setPlanStatusFilter(PlanStatusFilter status) {
    state = state.copyWith(planStatusFilter: status);
  }

  void setPlanPriorityFilter(TaskPriority? priority) {
    state = state.copyWith(
      planPriorityFilter: priority,
      clearPlanPriorityFilter: priority == null,
    );
  }
}

final repositoryProvider = Provider<LocalRepository>((ref) {
  return LocalRepository();
});

final uiNavigationProvider =
    NotifierProvider<UiNavigationNotifier, UiNavigationState>(
      UiNavigationNotifier.new,
    );

@immutable
class WaymarkControllerState {
  const WaymarkControllerState({
    required this.store,
    required this.isLoaded,
    this.saveFailed = false,
    required this.storagePath,
  });

  final WaymarkStore store;
  final bool isLoaded;
  final bool saveFailed;
  final String storagePath;

  WaymarkControllerState copyWith({
    WaymarkStore? store,
    bool? isLoaded,
    bool? saveFailed,
    String? storagePath,
  }) {
    return WaymarkControllerState(
      store: store ?? this.store,
      isLoaded: isLoaded ?? this.isLoaded,
      saveFailed: saveFailed ?? this.saveFailed,
      storagePath: storagePath ?? this.storagePath,
    );
  }
}

class WaymarkController extends Notifier<WaymarkControllerState>
    with _PlanQueue {
  int _idSeed = 0;
  bool _hasLocalMutation = false;
  Future<void>? _initFuture;

  Future<void> ensureLoaded() => _initFuture ?? Future.value();

  @override
  WaymarkControllerState build() {
    final repo = ref.read(repositoryProvider);
    final initialStore = buildExampleStore();
    _initFuture = Future.microtask(_loadInitial);
    return WaymarkControllerState(
      store: initialStore,
      isLoaded: false,
      storagePath: repo.resolveStoragePath(),
    );
  }

  Future<void> _loadInitial() async {
    final repo = ref.read(repositoryProvider);
    final loaded = await repo.loadOrCreateDefault();
    if (!ref.mounted) return;
    if (_hasLocalMutation) {
      state = state.copyWith(isLoaded: true);
    } else {
      state = state.copyWith(
        store: loaded,
        isLoaded: true,
        storagePath: repo.resolveStoragePath(),
      );
    }
  }

  @override
  String _nextId(String prefix) {
    _idSeed++;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$_idSeed';
  }

  @override
  void _commit(WaymarkStore nextStore, {bool reset = false}) {
    _hasLocalMutation = true;
    if (!ref.mounted) return;
    if (!identical(state.store.programs, nextStore.programs) || reset) {
      ref.read(repositoryProvider).beforeReplacement(state.store);
    }
    state = state.copyWith(store: nextStore);
    unawaited(persist());
  }

  Future<void> persist() async {
    final snapshot = state.store;
    final ok = await ref.read(repositoryProvider).saveStore(snapshot);
    if (ref.mounted &&
        identical(snapshot, state.store) &&
        state.saveFailed == ok) {
      state = state.copyWith(saveFailed: !ok);
    }
  }

  WaymarkStore _appendActivity(
    WaymarkStore store, {
    required String programId,
    required String title,
    required String description,
    String? stageId,
    String? itemId,
  }) {
    final maxSeq = store.activities.isEmpty
        ? 0
        : store.activities
              .map((a) => a.sequence)
              .reduce((a, b) => a > b ? a : b);
    final entry = ActivityEntry(
      id: _nextId('act'),
      programId: programId,
      title: title,
      description: description,
      stageId: stageId,
      itemId: itemId,
      sequence: maxSeq + 1,
    );
    final nextActivities = [entry, ...store.activities].take(40).toList();
    return store.copyWith(activities: nextActivities);
  }

  void switchProgram(String programId) {
    if (!state.store.programs.any((p) => p.id == programId)) return;
    _commit(state.store.copyWith(activeProgramId: programId));
    ref.read(uiNavigationProvider.notifier).selectStage(null, allStages: false);
  }

  void _progress(String programId, ProgramProgress progress) {
    _commit(
      state.store.copyWith(
        progressByProgram: {
          ...state.store.progressByProgram,
          programId: progress,
        },
      ),
    );
  }

  void setGoal(String programId, String id) {
    _progress(
      programId,
      state.store.progressFor(programId).copyWith(goalId: id),
    );
  }

  void setPaused(String programId, String itemId, bool paused) {
    final p = state.store.progressFor(programId);
    final ids = {...p.pausedItems};
    if (paused) {
      ids.add(itemId);
    } else {
      ids.remove(itemId);
    }
    _progress(programId, p.copyWith(pausedItems: ids));
  }

  void rememberStep(String programId, String itemId, String stepId) {
    final p = state.store.progressFor(programId);
    final record = p.item(itemId);
    if (record.completedSubTaskIds.contains(stepId) ||
        record.status == ItemStatus.completed ||
        record.status == ItemStatus.skipped) {
      return;
    }
    if (p.resumeItem == itemId && p.resumeStep == stepId) return;
    _progress(programId, p.copyWith(resumeItem: itemId, resumeStep: stepId));
  }

  void updateStepLink(
    String programId,
    String itemId,
    String stepId,
    String link,
  ) {
    final p = state.store.progressFor(programId);
    final item = p.item(itemId);
    final links = {...item.stepLinks};
    if (link.isEmpty) {
      links.remove(stepId);
    } else {
      links[stepId] = link;
    }
    _progress(
      programId,
      p.copyWith(
        items: {
          ...p.items,
          itemId: item.copyWith(stepLinks: links),
        },
      ),
    );
  }

  void setMastered(String programId, String itemId, bool value) {
    final p = state.store.progressFor(programId);
    _progress(
      programId,
      p.copyWith(
        items: {
          ...p.items,
          itemId: p.item(itemId).copyWith(mastered: value),
        },
      ),
    );
  }

  void setManualStage(String programId, String? stageId) {
    final progProgress = state.store.progressFor(programId);
    final nextProgProgress = stageId == null
        ? progProgress.copyWith(clearManualStage: true)
        : progProgress.copyWith(manualStageId: stageId);
    _commit(
      state.store.copyWith(
        progressByProgram: {
          ...state.store.progressByProgram,
          programId: nextProgProgress,
        },
      ),
    );
  }

  void setItemStatus(
    String programId,
    Stage stage,
    StageItem item,
    ItemStatus nextStatus,
  ) {
    final store = state.store;
    final progProgress = store.progressFor(programId);
    final itemProgress = progProgress.item(item.id);
    if (itemProgress.status == nextStatus) return;

    final nextItemProgress = itemProgress.copyWith(status: nextStatus);
    final nextProgProgress = progProgress.copyWith(
      pausedItems:
          nextStatus == ItemStatus.completed || nextStatus == ItemStatus.skipped
          ? ({...progProgress.pausedItems}..remove(item.id))
          : null,
      items: {...progProgress.items, item.id: nextItemProgress},
    );

    // Sync whole-item PlanTasks if marked completed or reopened
    final nextTasks = store.tasks.map((t) {
      if (t.source != null &&
          t.source!.programId == programId &&
          t.source!.itemId == item.id &&
          t.source!.subTaskId == null) {
        return t.copyWith(done: nextStatus == ItemStatus.completed);
      }
      return t;
    }).toList();

    var nextStore = store.copyWith(
      progressByProgram: {
        ...store.progressByProgram,
        programId: nextProgProgress,
      },
      tasks: nextTasks,
    );

    if (nextStatus != ItemStatus.notStarted) {
      final desc = switch (nextStatus) {
        ItemStatus.inProgress => '开始学习「${stage.codeLabel} · ${stage.name}」',
        ItemStatus.completed => '完成「${item.itemKind.label}」',
        ItemStatus.skipped => '标记为已跳过',
        ItemStatus.notStarted => '',
      };
      nextStore = _appendActivity(
        nextStore,
        programId: programId,
        title: item.title,
        description: desc,
        stageId: stage.id,
        itemId: item.id,
      );
    }

    _commit(nextStore);
  }

  VoidCallback advanceStep({
    required String programId,
    required Stage stage,
    required StageItem item,
    required SubTask subTask,
    required String nextStepId,
  }) {
    final before = state.store;
    final previous = before.progressFor(programId);
    if (previous.item(item.id).completedSubTaskIds.contains(subTask.id)) {
      return () {};
    }
    toggleSubTask(
      programId: programId,
      stage: stage,
      item: item,
      subTask: subTask,
      done: true,
      nextStepId: nextStepId,
    );
    final advanced = state.store;
    final activity = advanced.activities.first;
    return () {
      if (!ref.mounted) return;
      final current = state.store;
      if (identical(current, advanced)) {
        _commit(before);
        return;
      }
      // The next step can be queued or edited while Undo is still visible.
      // A stale callback must not resurrect a reset or overwrite later progress.
      final progress = current.progressFor(programId);
      final record = progress.item(item.id);
      final after = advanced.progressFor(programId).item(item.id);
      if (!current.activities.contains(activity) ||
          !identical(record.completedSubTaskIds, after.completedSubTaskIds) ||
          record.status != after.status) {
        return;
      }
      final previousRecord = previous.item(item.id);
      final restorePosition =
          progress.resumeItem == item.id && progress.resumeStep == nextStepId;
      final restored = progress.copyWith(
        resumeItem: restorePosition ? previous.resumeItem : null,
        resumeStep: restorePosition ? previous.resumeStep : null,
        items: {
          ...progress.items,
          item.id: record.copyWith(
            status: previousRecord.status,
            completedSubTaskIds: previousRecord.completedSubTaskIds,
          ),
        },
      );
      final changed = {
        for (final (i, task) in advanced.tasks.indexed)
          if (task.done != before.tasks[i].done) task.id: before.tasks[i].done,
      };
      _commit(
        current.copyWith(
          progressByProgram: {
            ...current.progressByProgram,
            programId: restored,
          },
          activities: identical(current.activities, advanced.activities)
              ? before.activities
              : current.activities.where((a) => a != activity).toList(),
          tasks: [
            for (final task in current.tasks)
              if (changed.containsKey(task.id))
                task.copyWith(done: changed[task.id])
              else
                task,
          ],
        ),
      );
    };
  }

  /// Bottom-up linkage: checking all subtasks automatically marks the StageItem completed.
  void toggleSubTask({
    required String programId,
    required Stage stage,
    required StageItem item,
    required SubTask subTask,
    required bool done,
    String? nextStepId,
  }) {
    final store = state.store;
    final progProgress = store.progressFor(programId);
    final itemProgress = progProgress.item(item.id);

    final nextCompleted = {...itemProgress.completedSubTaskIds};
    if (done) {
      nextCompleted.add(subTask.id);
    } else {
      nextCompleted.remove(subTask.id);
    }

    final validIds = item.subTasks.map((s) => s.id).toSet();
    final doneCount = nextCompleted.where(validIds.contains).length;
    final totalCount = item.subTasks.length;

    ItemStatus nextStatus = itemProgress.status;
    bool autoCompleted = false;
    if (totalCount > 0 && doneCount == totalCount) {
      if (itemProgress.status != ItemStatus.completed) {
        nextStatus = ItemStatus.completed;
        autoCompleted = true;
      }
    } else if (doneCount > 0 && doneCount < totalCount) {
      if (itemProgress.status == ItemStatus.notStarted ||
          itemProgress.status == ItemStatus.completed) {
        nextStatus = ItemStatus.inProgress;
      }
    } else if (doneCount == 0 && itemProgress.status == ItemStatus.completed) {
      nextStatus = ItemStatus.inProgress;
    }

    final nextItemProgress = itemProgress.copyWith(
      status: nextStatus,
      completedSubTaskIds: nextCompleted,
    );
    final nextProgProgress = progProgress.copyWith(
      resumeItem: nextStepId == null ? null : item.id,
      resumeStep: nextStepId,
      pausedItems: autoCompleted
          ? ({...progProgress.pausedItems}..remove(item.id))
          : null,
      items: {...progProgress.items, item.id: nextItemProgress},
    );

    final nextTasks = store.tasks.map((t) {
      final source = t.source;
      if (source == null ||
          source.programId != programId ||
          source.itemId != item.id) {
        return t;
      }
      if (source.subTaskId == null &&
          nextItemProgress.status != itemProgress.status) {
        return t.copyWith(
          done: nextItemProgress.status == ItemStatus.completed,
        );
      }
      if (source.subTaskId == subTask.id) {
        return t.copyWith(done: done);
      }
      return t;
    }).toList();

    var nextStore = store.copyWith(
      progressByProgram: {
        ...store.progressByProgram,
        programId: nextProgProgress,
      },
      tasks: nextTasks,
    );

    if (autoCompleted) {
      nextStore = _appendActivity(
        nextStore,
        programId: programId,
        title: item.title,
        description: '完成全部分步并自动标为已完成',
        stageId: stage.id,
        itemId: item.id,
      );
    } else if (done) {
      nextStore = _appendActivity(
        nextStore,
        programId: programId,
        title: subTask.title,
        description: '${item.title} · 完成小步',
        stageId: stage.id,
        itemId: item.id,
      );
    }

    _commit(nextStore);
  }

  void updateItemNotes({
    required String programId,
    required String itemId,
    String? noteUrl,
    String? noteText,
    String? reflection,
  }) {
    final store = state.store;
    final progProgress = store.progressFor(programId);
    final itemProgress = progProgress.item(itemId);
    final nextItemProgress = itemProgress.copyWith(
      noteUrl: noteUrl ?? itemProgress.noteUrl,
      noteText: noteText ?? itemProgress.noteText,
      reflection: reflection ?? itemProgress.reflection,
    );
    _commit(
      store.copyWith(
        progressByProgram: {
          ...store.progressByProgram,
          programId: progProgress.copyWith(
            items: {...progProgress.items, itemId: nextItemProgress},
          ),
        },
      ),
    );
  }

  void togglePlanTaskDone(String taskId, bool done) {
    PlanTask? target;
    for (final t in state.store.tasks) {
      if (t.id == taskId) {
        target = t;
        break;
      }
    }
    if (target == null || target.done == done) return;
    final store = state.store;
    final source = target.source;
    if (source != null) {
      final program = store.programs
          .where((p) => p.id == source.programId)
          .firstOrNull;
      final found = program?.findItem(source.itemId);
      if (program != null && found != null) {
        final sub = found.item.subTasks
            .where((s) => s.id == source.subTaskId)
            .firstOrNull;
        if (sub != null) {
          toggleSubTask(
            programId: program.id,
            stage: found.stage,
            item: found.item,
            subTask: sub,
            done: done,
          );
          return;
        }
        if (source.subTaskId == null) {
          final status = store
              .progressFor(program.id)
              .item(source.itemId)
              .status;
          if (done != (status == ItemStatus.completed)) {
            setItemStatus(
              program.id,
              found.stage,
              found.item,
              done ? ItemStatus.completed : ItemStatus.inProgress,
            );
            return;
          }
        }
      }
    }
    var next = store.copyWith(
      tasks: [
        for (final task in store.tasks)
          task.id == taskId ? task.copyWith(done: done) : task,
      ],
    );
    if (done) {
      next = _appendActivity(
        next,
        programId: target.programId,
        title: target.title,
        description: '完成计划队列任务',
      );
    }
    _commit(next);
  }

  // --- Program Hub & Editor mutations ---

  void addOrUpdateProgram(Program program, {bool activate = true}) {
    _commit(reviseOutline(state.store, program, activate: activate));
    if (activate) ref.read(uiNavigationProvider.notifier).selectStage(null);
  }

  Program duplicateProgramAsTemplate(Program source) {
    final copyId = _nextId('prog');
    final copy = source.copyWith(
      id: copyId,
      name: '${source.name}（副本）',
      isBuiltIn: false,
      isArchived: false,
    );
    addOrUpdateProgram(copy, activate: true);
    return copy;
  }

  void toggleArchiveProgram(String programId) {
    final nextPrograms = state.store.programs
        .map(
          (p) => p.id == programId ? p.copyWith(isArchived: !p.isArchived) : p,
        )
        .toList();
    String nextActive = state.store.activeProgramId;
    if (nextActive == programId) {
      final fallback = nextPrograms.where((p) => !p.isArchived).firstOrNull;
      if (fallback != null) nextActive = fallback.id;
    }
    _commit(
      state.store.copyWith(programs: nextPrograms, activeProgramId: nextActive),
    );
  }

  bool deleteProgram(String programId) {
    if (state.store.programs.length <= 1) return false;
    final nextPrograms = state.store.programs
        .where((p) => p.id != programId)
        .toList();
    final nextProgress = {...state.store.progressByProgram}..remove(programId);
    final nextTasks = state.store.tasks
        .where((t) => t.programId != programId)
        .toList();
    final nextActivities = state.store.activities
        .where((a) => a.programId != programId)
        .toList();
    String nextActive = state.store.activeProgramId;
    if (nextActive == programId) {
      final fallback =
          nextPrograms.where((p) => !p.isArchived).firstOrNull ??
          nextPrograms.first;
      nextActive = fallback.id;
    }
    _commit(
      state.store.copyWith(
        programs: nextPrograms,
        progressByProgram: nextProgress,
        tasks: nextTasks,
        activities: nextActivities,
        activeProgramId: nextActive,
      ),
    );
    return true;
  }

  void restoreExampleTemplate() {
    final existing = state.store.programs.any((p) => p.id == exampleProgramId);
    final id = existing ? _nextId(exampleProgramId) : exampleProgramId;
    addOrUpdateProgram(buildExampleProgram(id: id), activate: true);
  }

  void importFullArchive(WaymarkStore imported) {
    _commit(imported);
    ref.read(uiNavigationProvider.notifier).selectStage(null, allStages: false);
  }

  // --- Settings ---

  void setThemePreference(AppThemePreference pref) {
    _commit(
      state.store.copyWith(
        settings: state.store.settings.copyWith(themePreference: pref),
      ),
    );
  }

  void setConcurrencySoftLimit(int limit) {
    _commit(
      state.store.copyWith(
        settings: state.store.settings.copyWith(concurrencySoftLimit: limit),
      ),
    );
  }

  void resetAllProgress() {
    final clearedProgress = <String, ProgramProgress>{
      for (final p in state.store.programs) p.id: const ProgramProgress(),
    };
    _commit(
      state.store.copyWith(
        progressByProgram: clearedProgress,
        tasks: const [],
        activities: const [],
      ),
      reset: true,
    );
  }
}

final waymarkControllerProvider =
    NotifierProvider<WaymarkController, WaymarkControllerState>(
      WaymarkController.new,
    );

// Share one lookup per task list across all visible step rows.
final queuedStepsProvider = Provider<Set<(String, String, String)>>((ref) {
  final tasks = ref.watch(
    waymarkControllerProvider.select((s) => s.store.tasks),
  );
  return {
    for (final task in tasks)
      if (!task.done && task.source?.subTaskId != null)
        (task.source!.programId, task.source!.itemId, task.source!.subTaskId!),
  };
});
