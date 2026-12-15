import 'package:flutter/foundation.dart';

import 'learning_models.dart';

enum TaskPriority {
  high,
  normal,
  low;

  String get label => switch (this) {
    TaskPriority.high => '高',
    TaskPriority.normal => '普通',
    TaskPriority.low => '低',
  };

  int get sortWeight => switch (this) {
    TaskPriority.high => 0,
    TaskPriority.normal => 1,
    TaskPriority.low => 2,
  };

  static TaskPriority fromName(String? value) {
    return TaskPriority.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TaskPriority.normal,
    );
  }
}

enum AppThemePreference {
  system,
  light,
  dark;

  String get label => switch (this) {
    AppThemePreference.system => '跟随系统',
    AppThemePreference.light => '浅色模式',
    AppThemePreference.dark => '深色模式',
  };

  static AppThemePreference fromName(String? value) {
    return AppThemePreference.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AppThemePreference.system,
    );
  }
}

@immutable
class TaskSource {
  const TaskSource({
    required this.programId,
    required this.stageId,
    required this.itemId,
    this.subTaskId,
    required this.displayLabel,
  });

  final String programId;
  final String stageId;
  final String itemId;
  final String? subTaskId;
  final String displayLabel;

  Map<String, dynamic> toJson() => {
    'programId': programId,
    'stageId': stageId,
    'itemId': itemId,
    if (subTaskId != null) 'subTaskId': subTaskId,
    'displayLabel': displayLabel,
  };

  factory TaskSource.fromJson(Map<String, dynamic> json) => TaskSource(
    programId: (json['programId'] as String?) ?? '',
    stageId: (json['stageId'] as String?) ?? '',
    itemId: (json['itemId'] as String?) ?? '',
    subTaskId: json['subTaskId'] as String?,
    displayLabel: (json['displayLabel'] as String?) ?? '',
  );
}

@immutable
class PlanTask {
  const PlanTask({
    required this.id,
    required this.title,
    this.detail = '',
    required this.priority,
    required this.done,
    required this.order,
    required this.programId,
    this.source,
  });

  final String id;
  final String title;
  final String detail;
  final TaskPriority priority;
  final bool done;
  final int order;
  final String programId;
  final TaskSource? source;

  PlanTask copyWith({
    String? id,
    String? title,
    String? detail,
    TaskPriority? priority,
    bool? done,
    int? order,
    String? programId,
    TaskSource? source,
    bool clearSource = false,
  }) {
    return PlanTask(
      id: id ?? this.id,
      title: title ?? this.title,
      detail: detail ?? this.detail,
      priority: priority ?? this.priority,
      done: done ?? this.done,
      order: order ?? this.order,
      programId: programId ?? this.programId,
      source: clearSource ? null : (source ?? this.source),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'detail': detail,
    'priority': priority.name,
    'done': done,
    'order': order,
    'programId': programId,
    if (source != null) 'source': source!.toJson(),
  };

  factory PlanTask.fromJson(Map<String, dynamic> json) => PlanTask(
    id: (json['id'] as String?) ?? '',
    title: (json['title'] as String?) ?? '',
    detail: (json['detail'] as String?) ?? '',
    priority: TaskPriority.fromName(json['priority'] as String?),
    done: (json['done'] as bool?) ?? false,
    order: (json['order'] as num?)?.toInt() ?? 0,
    programId: (json['programId'] as String?) ?? '',
    source: json['source'] is Map<String, dynamic>
        ? TaskSource.fromJson(json['source'] as Map<String, dynamic>)
        : null,
  );
}

@immutable
class ItemProgress {
  const ItemProgress({
    this.status = ItemStatus.notStarted,
    this.completedSubTaskIds = const {},
    this.noteUrl = '',
    this.noteText = '',
    this.stepLinks = const {},
    this.mastered = false,
    this.reflection = '',
  });

  final ItemStatus status;
  final Set<String> completedSubTaskIds;
  final String noteUrl;
  final String noteText;
  final Map<String, String> stepLinks;
  final bool mastered;
  final String reflection;

  bool get hasAnyNote =>
      noteUrl.trim().isNotEmpty ||
      noteText.trim().isNotEmpty ||
      reflection.trim().isNotEmpty;

  ItemProgress copyWith({
    ItemStatus? status,
    Set<String>? completedSubTaskIds,
    String? noteUrl,
    String? noteText,
    Map<String, String>? stepLinks,
    bool? mastered,
    String? reflection,
  }) {
    return ItemProgress(
      status: status ?? this.status,
      completedSubTaskIds: completedSubTaskIds ?? this.completedSubTaskIds,
      noteUrl: noteUrl ?? this.noteUrl,
      noteText: noteText ?? this.noteText,
      stepLinks: stepLinks ?? this.stepLinks,
      mastered: mastered ?? this.mastered,
      reflection: reflection ?? this.reflection,
    );
  }

  Map<String, dynamic> toJson() => {
    'status': status.name,
    'completedSubTaskIds': completedSubTaskIds.toList(),
    'noteUrl': noteUrl,
    'noteText': noteText,
    if (stepLinks.isNotEmpty) 'stepLinks': stepLinks,
    if (mastered) 'mastered': true,
    'reflection': reflection,
  };

  factory ItemProgress.fromJson(Map<String, dynamic> json) => ItemProgress(
    status: ItemStatus.fromName(json['status'] as String?),
    completedSubTaskIds: ((json['completedSubTaskIds'] as List?) ?? const [])
        .whereType<String>()
        .toSet(),
    noteUrl: (json['noteUrl'] as String?) ?? '',
    noteText: (json['noteText'] as String?) ?? '',
    stepLinks: Map<String, String>.from(json['stepLinks'] as Map? ?? const {}),
    mastered: json['mastered'] as bool? ?? false,
    reflection: (json['reflection'] as String?) ?? '',
  );
}

@immutable
class ActivityEntry {
  const ActivityEntry({
    required this.id,
    required this.programId,
    required this.title,
    required this.description,
    this.stageId,
    this.itemId,
    required this.sequence,
  });

  final String id;
  final String programId;
  final String title;
  final String description;
  final String? stageId;
  final String? itemId;
  final int sequence;

  Map<String, dynamic> toJson() => {
    'id': id,
    'programId': programId,
    'title': title,
    'description': description,
    if (stageId != null) 'stageId': stageId,
    if (itemId != null) 'itemId': itemId,
    'sequence': sequence,
  };

  factory ActivityEntry.fromJson(Map<String, dynamic> json) => ActivityEntry(
    id: (json['id'] as String?) ?? '',
    programId: (json['programId'] as String?) ?? '',
    title: (json['title'] as String?) ?? '',
    description: (json['description'] as String?) ?? '',
    stageId: json['stageId'] as String?,
    itemId: json['itemId'] as String?,
    sequence: (json['sequence'] as num?)?.toInt() ?? 0,
  );
}

@immutable
class ProgramProgress {
  const ProgramProgress({
    this.pausedItems = const {},
    this.resumeItem = '',
    this.resumeStep = '',
    this.goalId = '',
    this.manualStageId,
    this.items = const {},
  });

  /// Null means auto-follow progress.
  final Set<String> pausedItems;
  final String resumeItem;
  final String resumeStep;
  final String goalId;
  final String? manualStageId;
  final Map<String, ItemProgress> items;

  ItemProgress item(String itemId) => items[itemId] ?? const ItemProgress();

  ProgramProgress copyWith({
    Set<String>? pausedItems,
    String? resumeItem,
    String? resumeStep,
    String? goalId,
    String? manualStageId,
    bool clearManualStage = false,
    Map<String, ItemProgress>? items,
  }) {
    return ProgramProgress(
      pausedItems: pausedItems ?? this.pausedItems,
      resumeItem: resumeItem ?? this.resumeItem,
      resumeStep: resumeStep ?? this.resumeStep,
      goalId: goalId ?? this.goalId,
      manualStageId: clearManualStage
          ? null
          : (manualStageId ?? this.manualStageId),
      items: items ?? this.items,
    );
  }

  Map<String, dynamic> toJson() => {
    if (pausedItems.isNotEmpty) 'pausedItems': pausedItems.toList(),
    if (resumeItem.isNotEmpty) 'resumeItem': resumeItem,
    if (resumeStep.isNotEmpty) 'resumeStep': resumeStep,
    if (goalId.isNotEmpty) 'goalId': goalId,
    if (manualStageId != null) 'manualStageId': manualStageId,
    'items': items.map((k, v) => MapEntry(k, v.toJson())),
  };

  factory ProgramProgress.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as Map?) ?? const {};
    final parsed = <String, ItemProgress>{};
    for (final entry in rawItems.entries) {
      if (entry.key is String && entry.value is Map<String, dynamic>) {
        parsed[entry.key as String] = ItemProgress.fromJson(
          entry.value as Map<String, dynamic>,
        );
      }
    }
    return ProgramProgress(
      pausedItems: (json['pausedItems'] as List? ?? [])
          .whereType<String>()
          .toSet(),
      resumeItem: json['resumeItem'] as String? ?? '',
      resumeStep: json['resumeStep'] as String? ?? '',
      goalId: json['goalId'] as String? ?? '',
      manualStageId: json['manualStageId'] as String?,
      items: parsed,
    );
  }
}

@immutable
class AppSettings {
  const AppSettings({
    this.themePreference = AppThemePreference.system,
    this.concurrencySoftLimit = 5,
  });

  final AppThemePreference themePreference;

  /// 0 means unlimited.
  final int concurrencySoftLimit;

  AppSettings copyWith({
    AppThemePreference? themePreference,
    int? concurrencySoftLimit,
  }) {
    return AppSettings(
      themePreference: themePreference ?? this.themePreference,
      concurrencySoftLimit: concurrencySoftLimit ?? this.concurrencySoftLimit,
    );
  }

  Map<String, dynamic> toJson() => {
    'themePreference': themePreference.name,
    'concurrencySoftLimit': concurrencySoftLimit,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    themePreference: AppThemePreference.fromName(
      json['themePreference'] as String?,
    ),
    concurrencySoftLimit: (json['concurrencySoftLimit'] as num?)?.toInt() ?? 5,
  );
}

@immutable
class WaymarkStore {
  const WaymarkStore({
    this.schemaVersion = 2,
    required this.activeProgramId,
    required this.programs,
    this.progressByProgram = const {},
    this.tasks = const [],
    this.activities = const [],
    this.settings = const AppSettings(),
  });

  final int schemaVersion;
  final String activeProgramId;
  final List<Program> programs;
  final Map<String, ProgramProgress> progressByProgram;
  final List<PlanTask> tasks;
  final List<ActivityEntry> activities;
  final AppSettings settings;

  Program get activeProgram {
    for (final p in programs) {
      if (p.id == activeProgramId) return p;
    }
    final nonArchived = programs.where((p) => !p.isArchived);
    if (nonArchived.isNotEmpty) return nonArchived.first;
    return programs.first;
  }

  ProgramProgress progressFor(String programId) =>
      progressByProgram[programId] ?? const ProgramProgress();

  WaymarkStore copyWith({
    int? schemaVersion,
    String? activeProgramId,
    List<Program>? programs,
    Map<String, ProgramProgress>? progressByProgram,
    List<PlanTask>? tasks,
    List<ActivityEntry>? activities,
    AppSettings? settings,
  }) {
    return WaymarkStore(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      activeProgramId: activeProgramId ?? this.activeProgramId,
      programs: programs ?? this.programs,
      progressByProgram: progressByProgram ?? this.progressByProgram,
      tasks: tasks ?? this.tasks,
      activities: activities ?? this.activities,
      settings: settings ?? this.settings,
    );
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'activeProgramId': activeProgramId,
    'programs': programs.map((e) => e.toJson()).toList(),
    'progressByProgram': progressByProgram.map(
      (k, v) => MapEntry(k, v.toJson()),
    ),
    'tasks': tasks.map((e) => e.toJson()).toList(),
    'activities': activities.map((e) => e.toJson()).toList(),
    'settings': settings.toJson(),
  };

  factory WaymarkStore.fromJson(Map<String, dynamic> json) {
    if ((json['schemaVersion'] as num? ?? 1) > 2) {
      throw const FormatException('此档案来自更新版本的 Waymark，请先升级应用。');
    }
    final rawPrograms = ((json['programs'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(Program.fromJson)
        .toList();
    final rawProgress = (json['progressByProgram'] as Map?) ?? const {};
    final progressMap = <String, ProgramProgress>{};
    for (final entry in rawProgress.entries) {
      if (entry.key is String && entry.value is Map<String, dynamic>) {
        progressMap[entry.key as String] = ProgramProgress.fromJson(
          entry.value as Map<String, dynamic>,
        );
      }
    }
    return WaymarkStore(
      schemaVersion: 2,
      activeProgramId:
          (json['activeProgramId'] as String?) ??
          (rawPrograms.isNotEmpty ? rawPrograms.first.id : ''),
      programs: rawPrograms,
      progressByProgram: progressMap,
      tasks: ((json['tasks'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PlanTask.fromJson)
          .toList(),
      activities: ((json['activities'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ActivityEntry.fromJson)
          .toList(),
      settings: json['settings'] is Map<String, dynamic>
          ? AppSettings.fromJson(json['settings'] as Map<String, dynamic>)
          : const AppSettings(),
    );
  }
}
