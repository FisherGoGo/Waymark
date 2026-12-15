import 'dart:convert';

import '../models/learning_models.dart';
import '../models/progress_models.dart';

const String aiOutlinePrompt =
    '''请为我生成一份适用于「途标 Waymark」课程学习计划软件的 Markdown 大纲，严格遵守以下格式规范（不要估算时间或排日期）：

# 阶段 01 阶段名称
> 阶段重点：一句话概括本阶段重点
> 阶段产出：完成本阶段后应交付什么成果

## [课程] 课程名称（机构/来源）
> 链接：https://example.com
> 必学：核心必学章节
> 选学：按需选读内容
> 暂缓：当前阶段先跳过的进阶内容
> 练手：学完本门课后的输出练习
- 第 1 节：课节标题 | 这一节的学习重点
- 第 2 节：课节标题 | 这一节的学习重点

## [作业] 项目作业名称
> 目标：实战项目要解决的问题与目标
> 技术栈：使用的工具或材料，用逗号分隔
> 前置：课程名称
- 步骤 1：步骤标题 | 具体动作说明 | 验收标准
- 步骤 2：步骤标题 | 具体动作说明 | 验收标准

（若某门课程或作业为选修，可在标题中加上 [选学] 或 [选做]，例如：## [课程][选学] 进阶课程名）

我的学习主题是：【在这里填写你想学习的方向，例如城市摄影、英语口语、绘画入门】''';

class MarkdownParseResult {
  const MarkdownParseResult({
    required this.program,
    required this.stageCount,
    required this.courseCount,
    required this.lectureCount,
    required this.projectCount,
    required this.stepCount,
    this.warnings = const [],
  });

  final Program program;
  final int stageCount;
  final int courseCount;
  final int lectureCount;
  final int projectCount;
  final int stepCount;
  final List<String> warnings;
}

class MarkdownOutlineParser {
  static MarkdownParseResult parse({
    required String markdown,
    String programName = '自定义学习计划',
    String programSubtitle = '由 Markdown 大纲导入',
    int colorValue = 0xFF2563EB,
    String? programId,
  }) {
    final lines = const LineSplitter().convert(markdown);
    final stages = <_MutableStage>[];
    final warnings = <String>[];

    _MutableStage? currentStage;
    _MutableItem? currentItem;
    int stageCounter = 0;
    int itemCounter = 0;

    _MutableStage ensureStage() {
      if (currentStage != null) return currentStage!;
      stageCounter++;
      final created = _MutableStage(
        id: 'stage-$stageCounter',
        order: stageCounter,
        name: '阶段 $stageCounter',
      );
      currentStage = created;
      stages.add(created);
      warnings.add('在首个 `# 阶段` 标题前发现内容，已自动归入「阶段 1」。');
      return created;
    }

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('# ') && !line.startsWith('## ')) {
        final titleText = line.substring(2).trim();
        if (titleText.isEmpty) continue;
        stageCounter++;
        final isDeep = titleText.contains('深挖') || titleText.contains('选修方向');
        final cleanedTitle = titleText
            .replaceFirst(RegExp(r'^(阶段\s*\d+\s*[:：·\-]?\s*)'), '')
            .trim();
        currentStage = _MutableStage(
          id: 'stage-$stageCounter',
          order: stageCounter,
          name: cleanedTitle.isEmpty ? titleText : cleanedTitle,
          isDeepDive: isDeep,
        );
        stages.add(currentStage!);
        currentItem = null;
        continue;
      }

      if (line.startsWith('## ')) {
        final activeStage = ensureStage();
        final heading = line.substring(3).trim();
        if (heading.isEmpty) continue;
        itemCounter++;
        final isProject =
            heading.contains('[作业]') ||
            heading.contains('[项目]') ||
            heading.contains('[项目作业]') ||
            heading.startsWith('作业：') ||
            heading.startsWith('项目：');
        final isOptional =
            heading.contains('[选学]') ||
            heading.contains('[选做]') ||
            heading.contains('（选学）');
        final cleanTitle = heading
            .replaceAll(RegExp(r'\[(课程|作业|项目|项目作业|选学|选做)\]'), '')
            .replaceAll(RegExp(r'（选学）|（选做）'), '')
            .replaceFirst(RegExp(r'^(课程|作业|项目)[:：]\s*'), '')
            .trim();
        currentItem = _MutableItem(
          id: 'item-$itemCounter-${_slugify(cleanTitle)}',
          title: cleanTitle.isEmpty ? '未命名条目 $itemCounter' : cleanTitle,
          isProject: isProject,
          isOptional: isOptional,
          isDeepDive: activeStage.isDeepDive,
        );
        activeStage.items.add(currentItem);
        continue;
      }

      if (line.startsWith('>') || line.startsWith('**')) {
        final meta = line
            .replaceFirst(RegExp(r'^>\s*'), '')
            .replaceAll('**', '')
            .trim();
        final colonIdx = _firstColon(meta);
        if (colonIdx > 0) {
          final key = meta.substring(0, colonIdx).trim();
          final val = meta.substring(colonIdx + 1).trim();
          final activeStage = currentStage;
          final activeItem = currentItem;
          if (activeItem == null && activeStage != null) {
            if (key.contains('产出') || key.contains('成果')) {
              activeStage.result = val;
            } else if (key.contains('重点') || key.contains('简介')) {
              activeStage.focus = val;
            }
          } else if (activeItem != null) {
            if (key.contains('链接') || key.toLowerCase() == 'url') {
              activeItem.url = val;
            } else if (key.contains('机构') || key.contains('来源')) {
              activeItem.institution = val;
            } else if (key.contains('必学') || key.contains('核心')) {
              activeItem.core = val;
            } else if (key.contains('选学') || key.contains('选读')) {
              activeItem.optional = val;
            } else if (key.contains('暂缓')) {
              activeItem.defer = val;
            } else if (key.contains('练手') || key.contains('实践')) {
              activeItem.practice = val;
            } else if (key.contains('目标')) {
              activeItem.goal = val;
            } else if (key.contains('技术栈')) {
              activeItem.stack = val
                  .split(RegExp(r'[,，、/]'))
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();
            } else if (key.contains('验收')) {
              activeItem.acceptance = val;
            } else if (key.contains('目录') || key.contains('结构')) {
              activeItem.layout = val;
            } else if (key.contains('前置')) {
              activeItem.prereqNames.addAll(
                val
                    .split(RegExp(r'[,，、]'))
                    .map((e) => e.trim())
                    .where((e) => e.isNotEmpty),
              );
            }
          }
        }
        continue;
      }

      if (line.startsWith('- ') ||
          line.startsWith('* ') ||
          RegExp(r'^\d+\.\s+').hasMatch(line)) {
        final activeStage = ensureStage();
        var activeItem = currentItem;
        if (activeItem == null) {
          itemCounter++;
          activeItem = _MutableItem(
            id: 'item-$itemCounter',
            title: '${activeStage.name} · 学习条目',
            isProject: false,
            isOptional: false,
            isDeepDive: activeStage.isDeepDive,
          );
          currentItem = activeItem;
          activeStage.items.add(activeItem);
        }
        final bullet = line
            .replaceFirst(RegExp(r'^[-*]\s+'), '')
            .replaceFirst(RegExp(r'^\d+\.\s+'), '')
            .trim();
        if (bullet.isEmpty) continue;

        final segments = bullet.split('|').map((s) => s.trim()).toList();
        final stepTitle = segments[0]
            .replaceFirst(
              RegExp(r'^(第\s*\d+\s*[节步]|[Ss]tep\s*\d+)\s*[:：·\-]?\s*'),
              '',
            )
            .trim();
        final cleanStepTitle = stepTitle.isEmpty ? segments[0] : stepTitle;
        final subId = '${activeItem.id}-sub-${activeItem.subTasks.length + 1}';

        if (activeItem.isProject) {
          final action = segments.length > 1
              ? segments[1]
              : '完成「$cleanStepTitle」相关开发与验证。';
          final acceptance = segments.length > 2
              ? segments[2]
              : '运行结果符合预期并留存验证记录。';
          activeItem.subTasks.add(
            ProjectStep(
              id: subId,
              title: cleanStepTitle,
              action: action,
              acceptance: acceptance,
            ),
          );
        } else {
          final focus = segments.length > 1
              ? segments[1]
              : '掌握「$cleanStepTitle」核心概念与实操要点。';
          activeItem.subTasks.add(
            LectureTask(id: subId, title: cleanStepTitle, focus: focus),
          );
        }
      }
    }

    // Resolve prerequisite names to item IDs where possible
    final titleToId = <String, String>{};
    for (final stage in stages) {
      for (final item in stage.items) {
        titleToId[item.title.toLowerCase()] = item.id;
      }
    }

    int courseCount = 0;
    int lectureCount = 0;
    int projectCount = 0;
    int stepCount = 0;

    final builtStages = stages.map((s) {
      final builtItems = s.items.map((item) {
        final prereqIds = <String>[];
        for (final name in item.prereqNames) {
          final key = name.toLowerCase();
          final exact = titleToId[key];
          if (exact != null && exact != item.id) {
            prereqIds.add(exact);
          } else {
            for (final entry in titleToId.entries) {
              if ((entry.key.contains(key) || key.contains(entry.key)) &&
                  entry.value != item.id) {
                prereqIds.add(entry.value);
                break;
              }
            }
          }
        }
        if (item.isProject) {
          projectCount++;
          final steps = item.subTasks.whereType<ProjectStep>().toList();
          stepCount += steps.length;
          return ProjectItem(
            id: item.id,
            title: item.title,
            isOptional: item.isOptional,
            isDeepDive: item.isDeepDive,
            prerequisites: prereqIds,
            goal: item.goal.isEmpty ? '完成「${item.title}」实战交付。' : item.goal,
            stack: item.stack,
            layout: item.layout,
            acceptance: item.acceptance,
            steps: steps,
          );
        } else {
          courseCount++;
          final lectures = item.subTasks.whereType<LectureTask>().toList();
          lectureCount += lectures.length;
          return CourseItem(
            id: item.id,
            title: item.title,
            isOptional: item.isOptional,
            isDeepDive: item.isDeepDive,
            prerequisites: prereqIds,
            institution: item.institution,
            url: item.url,
            core: item.core,
            optional: item.optional,
            defer: item.defer,
            practice: item.practice,
            lectures: lectures,
          );
        }
      }).toList();

      return Stage(
        id: s.id,
        order: s.order,
        name: s.name,
        focus: s.focus,
        result: s.result,
        isDeepDive: s.isDeepDive,
        items: builtItems,
      );
    }).toList();

    final resolvedId =
        programId ?? 'prog-${DateTime.now().millisecondsSinceEpoch}';
    return MarkdownParseResult(
      program: Program(
        id: resolvedId,
        name: programName.trim().isEmpty ? '自定义学习计划' : programName.trim(),
        subtitle: programSubtitle.trim(),
        colorValue: colorValue,
        stages: builtStages,
      ),
      stageCount: builtStages.length,
      courseCount: courseCount,
      lectureCount: lectureCount,
      projectCount: projectCount,
      stepCount: stepCount,
      warnings: warnings,
    );
  }

  static int _firstColon(String text) {
    final idx1 = text.indexOf('：');
    final idx2 = text.indexOf(':');
    if (idx1 == -1) return idx2;
    if (idx2 == -1) return idx1;
    return idx1 < idx2 ? idx1 : idx2;
  }

  static String _slugify(String text) {
    final ascii = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (ascii.isEmpty) return 'node';
    return ascii.length > 20 ? ascii.substring(0, 20) : ascii;
  }
}

class _MutableStage {
  _MutableStage({
    required this.id,
    required this.order,
    required this.name,
    this.isDeepDive = false,
  });

  final String id;
  final int order;
  final String name;
  final bool isDeepDive;
  String focus = '';
  String result = '';
  final List<_MutableItem> items = [];
}

class _MutableItem {
  _MutableItem({
    required this.id,
    required this.title,
    required this.isProject,
    required this.isOptional,
    required this.isDeepDive,
  });

  final String id;
  final String title;
  final bool isProject;
  final bool isOptional;
  final bool isDeepDive;
  String institution = '';
  String url = '';
  String core = '';
  String optional = '';
  String defer = '';
  String practice = '';
  String goal = '';
  List<String> stack = [];
  String layout = '';
  String acceptance = '';
  final List<String> prereqNames = [];
  final List<SubTask> subTasks = [];
}

sealed class JsonImportPreview {
  const JsonImportPreview();
}

class ProgramJsonPreview extends JsonImportPreview {
  const ProgramJsonPreview({
    required this.program,
    required this.stageCount,
    required this.courseCount,
    required this.lectureCount,
    required this.projectCount,
    required this.stepCount,
  });

  final Program program;
  final int stageCount;
  final int courseCount;
  final int lectureCount;
  final int projectCount;
  final int stepCount;
}

class ArchiveJsonPreview extends JsonImportPreview {
  const ArchiveJsonPreview({
    required this.store,
    required this.programCount,
    required this.stageCount,
    required this.courseCount,
    required this.projectCount,
    required this.taskCount,
  });

  final WaymarkStore store;
  final int programCount;
  final int stageCount;
  final int courseCount;
  final int projectCount;
  final int taskCount;
}

class JsonImportError extends JsonImportPreview {
  const JsonImportError(this.message);

  final String message;
}

class JsonArchiveCodec {
  static String encodeProgram(Program program) =>
      const JsonEncoder.withIndent('  ').convert(program.toJson());

  static String encodeStore(WaymarkStore store) =>
      const JsonEncoder.withIndent('  ').convert(store.toJson());

  // The model decoders tolerate missing legacy fields. Reject malformed rows
  // before they can be silently dropped or share another item's progress.
  static List<Map<String, dynamic>> _records(
    Object? raw,
    String label, {
    Set<String>? ids,
  }) {
    if (raw == null) return const [];
    if (raw is! List) throw FormatException('$label应为列表。');
    final seen = ids ?? <String>{};
    for (final row in raw) {
      if (row is! Map<String, dynamic>) {
        throw FormatException('$label中存在无效记录。');
      }
      final id = row['id'];
      if (id is! String || id.trim().isEmpty || !seen.add(id)) {
        throw FormatException('$label的 ID 为空或重复。');
      }
    }
    return raw.cast<Map<String, dynamic>>();
  }

  static void _validateOutline(Map<String, dynamic> program) {
    final itemIds = <String>{};
    for (final stage in _records(program['stages'], '阶段')) {
      for (final item in _records(stage['items'], '课程或作业', ids: itemIds)) {
        if (item['type'] == 'project') {
          _records(item['steps'], '作业步骤');
        } else {
          _records(item['lectures'], '课程小节');
        }
      }
    }
  }

  static WaymarkStore decodeStore(Map<String, dynamic> decoded) {
    final store = WaymarkStore.fromJson(decoded);
    for (final program in _records(decoded['programs'], '项目')) {
      _validateOutline(program);
    }
    if (store.programs.isEmpty) {
      throw const FormatException('完整档案中未包含任何大项目。');
    }
    _records(decoded['tasks'], '待办');
    _records(decoded['activities'], '活动记录');
    final progress = decoded['progressByProgram'] as Map?;
    for (final entry in progress?.values ?? const []) {
      if (entry is! Map<String, dynamic> ||
          (entry['items'] as Map?)?.values.any((v) => v is! Map) == true) {
        throw const FormatException('档案中存在无效的项目进度记录。');
      }
    }
    final activeId = store.activeProgram.id;
    return activeId == store.activeProgramId
        ? store
        : store.copyWith(activeProgramId: activeId);
  }

  static JsonImportPreview inspectJson(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return const JsonImportError('JSON 根节点必须是一个对象。');
      }
      if (decoded.containsKey('programs') && decoded['programs'] is List) {
        final store = decodeStore(decoded);
        int stageCount = 0;
        int courseCount = 0;
        int projectCount = 0;
        for (final p in store.programs) {
          stageCount += p.stages.length;
          for (final item in p.allItems) {
            if (item is CourseItem) courseCount++;
            if (item is ProjectItem) projectCount++;
          }
        }
        return ArchiveJsonPreview(
          store: store,
          programCount: store.programs.length,
          stageCount: stageCount,
          courseCount: courseCount,
          projectCount: projectCount,
          taskCount: store.tasks.length,
        );
      }

      if (decoded.containsKey('stages') && decoded['stages'] is List) {
        _validateOutline(decoded);
        final program = Program.fromJson(decoded);
        if (program.name.trim().isEmpty) {
          return const JsonImportError('大项目 JSON 缺少有效的 name 字段。');
        }
        int courseCount = 0;
        int lectureCount = 0;
        int projectCount = 0;
        int stepCount = 0;
        for (final item in program.allItems) {
          if (item is CourseItem) {
            courseCount++;
            lectureCount += item.lectures.length;
          } else if (item is ProjectItem) {
            projectCount++;
            stepCount += item.steps.length;
          }
        }
        return ProgramJsonPreview(
          program: program,
          stageCount: program.stages.length,
          courseCount: courseCount,
          lectureCount: lectureCount,
          projectCount: projectCount,
          stepCount: stepCount,
        );
      }

      return const JsonImportError(
        '无法识别的 JSON 结构：需要包含 stages（单个大项目）或 programs（完整档案）。',
      );
    } on FormatException catch (e) {
      return JsonImportError('JSON 解析失败：${e.message}');
    } catch (e) {
      return JsonImportError('导入校验失败：$e');
    }
  }
}
