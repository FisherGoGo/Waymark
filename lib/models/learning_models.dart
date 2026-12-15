import 'package:flutter/foundation.dart';

/// Four-state learning status for a StageItem.
enum ItemStatus {
  notStarted,
  inProgress,
  completed,
  skipped;

  String get label => switch (this) {
        ItemStatus.notStarted => '未开始',
        ItemStatus.inProgress => '进行中',
        ItemStatus.completed => '已完成',
        ItemStatus.skipped => '已跳过',
      };

  static ItemStatus fromName(String? value) {
    return ItemStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ItemStatus.notStarted,
    );
  }
}

/// Discriminator for peer items inside a Stage.
enum StageItemKind {
  course,
  project;

  String get label => switch (this) {
        StageItemKind.course => '课程',
        StageItemKind.project => '项目作业',
      };
}

@immutable
class ReferenceLink {
  const ReferenceLink({required this.title, required this.url});

  final String title;
  final String url;

  Map<String, dynamic> toJson() => {'title': title, 'url': url};

  factory ReferenceLink.fromJson(Map<String, dynamic> json) => ReferenceLink(
        title: (json['title'] as String?) ?? '',
        url: (json['url'] as String?) ?? '',
      );
}

/// Level 4: Actionable subtask inside a Course or Project.
@immutable
sealed class SubTask {
  const SubTask({required this.id, required this.title});

  final String id;
  final String title;

  Map<String, dynamic> toJson();

  factory SubTask.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String?;
    if (type == 'projectStep') {
      return ProjectStep.fromJson(json);
    }
    return LectureTask.fromJson(json);
  }
}

@immutable
class LectureTask extends SubTask {
  const LectureTask({
    required super.id,
    required super.title,
    required this.focus,
  });

  final String focus;

  LectureTask copyWith({String? id, String? title, String? focus}) {
    return LectureTask(
      id: id ?? this.id,
      title: title ?? this.title,
      focus: focus ?? this.focus,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'type': 'lecture',
        'id': id,
        'title': title,
        'focus': focus,
      };

  factory LectureTask.fromJson(Map<String, dynamic> json) => LectureTask(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        focus: (json['focus'] as String?) ?? '',
      );
}

@immutable
class ProjectStep extends SubTask {
  const ProjectStep({
    required super.id,
    required super.title,
    required this.action,
    required this.acceptance,
  });

  final String action;
  final String acceptance;

  ProjectStep copyWith({
    String? id,
    String? title,
    String? action,
    String? acceptance,
  }) {
    return ProjectStep(
      id: id ?? this.id,
      title: title ?? this.title,
      action: action ?? this.action,
      acceptance: acceptance ?? this.acceptance,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'type': 'projectStep',
        'id': id,
        'title': title,
        'action': action,
        'acceptance': acceptance,
      };

  factory ProjectStep.fromJson(Map<String, dynamic> json) => ProjectStep(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        action: (json['action'] as String?) ?? '',
        acceptance: (json['acceptance'] as String?) ?? '',
      );
}

/// Level 3: Peer items inside a Stage (CourseItem or ProjectItem).
@immutable
sealed class StageItem {
  const StageItem({
    required this.id,
    required this.title,
    this.isOptional = false,
    this.isDeepDive = false,
    this.track,
    this.prerequisites = const [],
  });

  final String id;
  final String title;
  final bool isOptional;
  final bool isDeepDive;
  final String? track;
  final List<String> prerequisites;

  StageItemKind get itemKind;
  List<SubTask> get subTasks;
  String get subtitle;

  Map<String, dynamic> toJson();

  factory StageItem.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String?;
    if (type == 'project') {
      return ProjectItem.fromJson(json);
    }
    return CourseItem.fromJson(json);
  }
}

@immutable
class CourseItem extends StageItem {
  const CourseItem({
    required super.id,
    required super.title,
    super.isOptional = false,
    super.isDeepDive = false,
    super.track,
    super.prerequisites = const [],
    this.institution = '',
    this.part,
    this.kind = '公开课',
    this.level = '中级',
    this.url = '',
    this.summary = '',
    this.sections = const [],
    this.core = '',
    this.optional = '',
    this.defer = '',
    this.practice = '',
    this.lectures = const [],
  });

  final String institution;
  final String? part;
  final String kind;
  final String level;
  final String url;
  final String summary;
  final List<String> sections;
  final String core;
  final String optional;
  final String defer;
  final String practice;
  final List<LectureTask> lectures;

  @override
  StageItemKind get itemKind => StageItemKind.course;

  @override
  List<SubTask> get subTasks => lectures;

  @override
  String get subtitle {
    final parts = <String>[
      if (part != null && part!.isNotEmpty) part!,
      if (institution.isNotEmpty) institution,
      if (kind.isNotEmpty && part == null) kind,
    ];
    return parts.join(' · ');
  }

  CourseItem copyWith({
    String? id,
    String? title,
    bool? isOptional,
    bool? isDeepDive,
    String? track,
    List<String>? prerequisites,
    String? institution,
    String? part,
    String? kind,
    String? level,
    String? url,
    String? summary,
    List<String>? sections,
    String? core,
    String? optional,
    String? defer,
    String? practice,
    List<LectureTask>? lectures,
  }) {
    return CourseItem(
      id: id ?? this.id,
      title: title ?? this.title,
      isOptional: isOptional ?? this.isOptional,
      isDeepDive: isDeepDive ?? this.isDeepDive,
      track: track ?? this.track,
      prerequisites: prerequisites ?? this.prerequisites,
      institution: institution ?? this.institution,
      part: part ?? this.part,
      kind: kind ?? this.kind,
      level: level ?? this.level,
      url: url ?? this.url,
      summary: summary ?? this.summary,
      sections: sections ?? this.sections,
      core: core ?? this.core,
      optional: optional ?? this.optional,
      defer: defer ?? this.defer,
      practice: practice ?? this.practice,
      lectures: lectures ?? this.lectures,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'type': 'course',
        'id': id,
        'title': title,
        'isOptional': isOptional,
        'isDeepDive': isDeepDive,
        if (track != null) 'track': track,
        'prerequisites': prerequisites,
        'institution': institution,
        if (part != null) 'part': part,
        'kind': kind,
        'level': level,
        'url': url,
        'summary': summary,
        'sections': sections,
        'core': core,
        'optional': optional,
        'defer': defer,
        'practice': practice,
        'lectures': lectures.map((e) => e.toJson()).toList(),
      };

  factory CourseItem.fromJson(Map<String, dynamic> json) => CourseItem(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        isOptional: (json['isOptional'] as bool?) ?? false,
        isDeepDive: (json['isDeepDive'] as bool?) ?? false,
        track: json['track'] as String?,
        prerequisites: _stringList(json['prerequisites']),
        institution: (json['institution'] as String?) ?? '',
        part: json['part'] as String?,
        kind: (json['kind'] as String?) ?? '公开课',
        level: (json['level'] as String?) ?? '中级',
        url: (json['url'] as String?) ?? '',
        summary: (json['summary'] as String?) ?? '',
        sections: _stringList(json['sections']),
        core: (json['core'] as String?) ?? '',
        optional: (json['optional'] as String?) ?? '',
        defer: (json['defer'] as String?) ?? '',
        practice: (json['practice'] as String?) ?? '',
        lectures: ((json['lectures'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(LectureTask.fromJson)
            .toList(),
      );
}

@immutable
class ProjectItem extends StageItem {
  const ProjectItem({
    required super.id,
    required super.title,
    super.isOptional = false,
    super.isDeepDive = false,
    super.track,
    super.prerequisites = const [],
    this.english = '',
    this.level = '中级',
    this.goal = '',
    this.stack = const [],
    this.layout = '',
    this.acceptance = '',
    this.environment,
    this.references = const [],
    this.resume = '',
    this.extensions = '',
    this.steps = const [],
  });

  final String english;
  final String level;
  final String goal;
  final List<String> stack;
  final String layout;
  final String acceptance;
  final String? environment;
  final List<ReferenceLink> references;
  final String resume;
  final String extensions;
  final List<ProjectStep> steps;

  @override
  StageItemKind get itemKind => StageItemKind.project;

  @override
  List<SubTask> get subTasks => steps;

  @override
  String get subtitle {
    if (stack.isNotEmpty) return stack.take(4).join(' · ');
    return english;
  }

  ProjectItem copyWith({
    String? id,
    String? title,
    bool? isOptional,
    bool? isDeepDive,
    String? track,
    List<String>? prerequisites,
    String? english,
    String? level,
    String? goal,
    List<String>? stack,
    String? layout,
    String? acceptance,
    String? environment,
    List<ReferenceLink>? references,
    String? resume,
    String? extensions,
    List<ProjectStep>? steps,
  }) {
    return ProjectItem(
      id: id ?? this.id,
      title: title ?? this.title,
      isOptional: isOptional ?? this.isOptional,
      isDeepDive: isDeepDive ?? this.isDeepDive,
      track: track ?? this.track,
      prerequisites: prerequisites ?? this.prerequisites,
      english: english ?? this.english,
      level: level ?? this.level,
      goal: goal ?? this.goal,
      stack: stack ?? this.stack,
      layout: layout ?? this.layout,
      acceptance: acceptance ?? this.acceptance,
      environment: environment ?? this.environment,
      references: references ?? this.references,
      resume: resume ?? this.resume,
      extensions: extensions ?? this.extensions,
      steps: steps ?? this.steps,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'type': 'project',
        'id': id,
        'title': title,
        'isOptional': isOptional,
        'isDeepDive': isDeepDive,
        if (track != null) 'track': track,
        'prerequisites': prerequisites,
        'english': english,
        'level': level,
        'goal': goal,
        'stack': stack,
        'layout': layout,
        'acceptance': acceptance,
        if (environment != null) 'environment': environment,
        'references': references.map((e) => e.toJson()).toList(),
        'resume': resume,
        'extensions': extensions,
        'steps': steps.map((e) => e.toJson()).toList(),
      };

  factory ProjectItem.fromJson(Map<String, dynamic> json) => ProjectItem(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        isOptional: (json['isOptional'] as bool?) ?? false,
        isDeepDive: (json['isDeepDive'] as bool?) ?? false,
        track: json['track'] as String?,
        prerequisites: _stringList(json['prerequisites']),
        english: (json['english'] as String?) ?? '',
        level: (json['level'] as String?) ?? '中级',
        goal: (json['goal'] as String?) ?? '',
        stack: _stringList(json['stack']),
        layout: (json['layout'] as String?) ?? '',
        acceptance: (json['acceptance'] as String?) ?? '',
        environment: json['environment'] as String?,
        references: ((json['references'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ReferenceLink.fromJson)
            .toList(),
        resume: (json['resume'] as String?) ?? '',
        extensions: (json['extensions'] as String?) ?? '',
        steps: ((json['steps'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ProjectStep.fromJson)
            .toList(),
      );
}

/// Level 2: Stage inside a Program.
@immutable
class Stage {
  const Stage({
    required this.id,
    required this.order,
    required this.name,
    this.focus = '',
    this.result = '',
    this.isDeepDive = false,
    this.items = const [],
  });

  final String id;
  final int order;
  final String name;
  final String focus;
  final String result;
  final bool isDeepDive;
  final List<StageItem> items;

  String get codeLabel =>
      isDeepDive ? '深挖' : order.toString().padLeft(2, '0');

  Stage copyWith({
    String? id,
    int? order,
    String? name,
    String? focus,
    String? result,
    bool? isDeepDive,
    List<StageItem>? items,
  }) {
    return Stage(
      id: id ?? this.id,
      order: order ?? this.order,
      name: name ?? this.name,
      focus: focus ?? this.focus,
      result: result ?? this.result,
      isDeepDive: isDeepDive ?? this.isDeepDive,
      items: items ?? this.items,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'order': order,
        'name': name,
        'focus': focus,
        'result': result,
        'isDeepDive': isDeepDive,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory Stage.fromJson(Map<String, dynamic> json) => Stage(
        id: (json['id'] as String?) ?? '',
        order: (json['order'] as num?)?.toInt() ?? 1,
        name: (json['name'] as String?) ?? '',
        focus: (json['focus'] as String?) ?? '',
        result: (json['result'] as String?) ?? '',
        isDeepDive: (json['isDeepDive'] as bool?) ?? false,
        items: ((json['items'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(StageItem.fromJson)
            .toList(),
      );
}

/// Level 1: Top-level learning Program (大项目).
@immutable
class Program {
  const Program({
    required this.id,
    required this.name,
    this.subtitle = '',
    this.description = '',
    this.colorValue = 0xFF2563EB,
    this.isArchived = false,
    this.isBuiltIn = false,
    this.stages = const [],
  });

  final String id;
  final String name;
  final String subtitle;
  final String description;
  final int colorValue;
  final bool isArchived;
  final bool isBuiltIn;
  final List<Stage> stages;

  Iterable<StageItem> get allItems => stages.expand((s) => s.items);

  Stage? stageById(String stageId) {
    for (final stage in stages) {
      if (stage.id == stageId) return stage;
    }
    return null;
  }

  ({Stage stage, StageItem item})? findItem(String itemId) {
    for (final stage in stages) {
      for (final item in stage.items) {
        if (item.id == itemId) {
          return (stage: stage, item: item);
        }
      }
    }
    return null;
  }

  Program copyWith({
    String? id,
    String? name,
    String? subtitle,
    String? description,
    int? colorValue,
    bool? isArchived,
    bool? isBuiltIn,
    List<Stage>? stages,
  }) {
    return Program(
      id: id ?? this.id,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      description: description ?? this.description,
      colorValue: colorValue ?? this.colorValue,
      isArchived: isArchived ?? this.isArchived,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      stages: stages ?? this.stages,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subtitle': subtitle,
        'description': description,
        'colorValue': colorValue,
        'isArchived': isArchived,
        'isBuiltIn': isBuiltIn,
        'stages': stages.map((e) => e.toJson()).toList(),
      };

  factory Program.fromJson(Map<String, dynamic> json) => Program(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        subtitle: (json['subtitle'] as String?) ?? '',
        description: (json['description'] as String?) ?? '',
        colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF2563EB,
        isArchived: (json['isArchived'] as bool?) ?? false,
        isBuiltIn: (json['isBuiltIn'] as bool?) ?? false,
        stages: ((json['stages'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Stage.fromJson)
            .toList(),
      );
}

List<String> _stringList(dynamic value) {
  if (value is List) {
    return value.whereType<String>().toList();
  }
  return const [];
}
