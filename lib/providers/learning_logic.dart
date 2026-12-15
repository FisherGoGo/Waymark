import 'package:flutter/foundation.dart';

import '../models/learning_models.dart';
import '../models/progress_models.dart';
import 'outline.dart';

@immutable
class StageProgressMetrics {
  const StageProgressMetrics({
    required this.done,
    required this.skipped,
    required this.total,
    required this.ratio,
    required this.isFinished,
  });

  final int done;
  final int skipped;
  final int total;
  final double ratio;
  final bool isFinished;

  int get satisfied => done + skipped;
  int get percent => (ratio * 100).round();
}

@immutable
class RecommendedTarget {
  const RecommendedTarget({
    required this.stage,
    required this.item,
    this.reason = '',
    this.subTask,
  });

  final Stage stage;
  final StageItem item;
  final String reason;
  final SubTask? subTask;

  String get label {
    if (subTask != null) {
      return '${item.title} · ${subTask!.title}';
    }
    return item.title;
  }
}

@immutable
class SearchHit {
  const SearchHit({
    required this.programId,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.stageId,
    this.itemId,
    this.subTaskId,
  });

  final String programId;
  final String kind; // 'stage' | 'course' | 'project' | 'subtask'
  final String title;
  final String subtitle;
  final String stageId;
  final String? itemId;
  final String? subTaskId;
}

StageProgressMetrics computeStageProgress(
  Stage stage,
  ProgramProgress progress,
) {
  final mainline = stage.items.where((i) => !i.isOptional).toList();
  final pool = mainline.isNotEmpty ? mainline : stage.items;
  if (pool.isEmpty) {
    return const StageProgressMetrics(
      done: 0,
      skipped: 0,
      total: 0,
      ratio: 0,
      isFinished: false,
    );
  }
  int done = 0;
  int skipped = 0;
  for (final item in pool) {
    final st = progress.item(item.id).status;
    if (st == ItemStatus.completed) done++;
    if (st == ItemStatus.skipped) skipped++;
  }
  final satisfied = done + skipped;
  return StageProgressMetrics(
    done: done,
    skipped: skipped,
    total: pool.length,
    ratio: satisfied / pool.length,
    isFinished: satisfied == pool.length,
  );
}

StageProgressMetrics computeProgramProgress(
  Program program,
  ProgramProgress progress,
) {
  final regularStages = program.stages.where((s) => !s.isDeepDive).toList();
  final stagesToCount = regularStages.isNotEmpty
      ? regularStages
      : program.stages;

  final pool = <StageItem>[];
  for (final stage in stagesToCount) {
    final mainline = stage.items.where((i) => !i.isOptional);
    if (mainline.isNotEmpty) {
      pool.addAll(mainline);
    } else {
      pool.addAll(stage.items);
    }
  }
  if (pool.isEmpty) {
    return const StageProgressMetrics(
      done: 0,
      skipped: 0,
      total: 0,
      ratio: 0,
      isFinished: false,
    );
  }
  int done = 0;
  int skipped = 0;
  for (final item in pool) {
    final st = progress.item(item.id).status;
    if (st == ItemStatus.completed) done++;
    if (st == ItemStatus.skipped) skipped++;
  }
  final satisfied = done + skipped;
  return StageProgressMetrics(
    done: done,
    skipped: skipped,
    total: pool.length,
    ratio: satisfied / pool.length,
    isFinished: satisfied == pool.length,
  );
}

Stage? computeEffectiveCurrentStage(Program program, ProgramProgress progress) {
  if (program.stages.isEmpty) return null;
  if (progress.manualStageId != null) {
    final manual = program.stageById(progress.manualStageId!);
    if (manual != null) return manual;
  }
  final regular = program.stages.where((s) => !s.isDeepDive).toList();
  final candidates = regular.isNotEmpty ? regular : program.stages;
  for (final stage in candidates) {
    final metrics = computeStageProgress(stage, progress);
    if (!metrics.isFinished) return stage;
  }
  return candidates.last;
}

bool satisfied(ProgramProgress p, String id) => switch (p.item(id).status) {
  ItemStatus.completed || ItemStatus.skipped => true,
  _ => false,
};

/// Prerequisite-first order. Missing references and cycles never block study.
class GoalPath {
  factory GoalPath(Program program, String goal) {
    final byId = {for (final i in program.allItems) i.id: i};
    final path = tracePrerequisites([goal], (id) => byId[id]?.prerequisites);
    return GoalPath._(path.ids, path.incomplete);
  }
  const GoalPath._(this.ids, this.incomplete);
  final Set<String> ids;
  final bool incomplete;
}

/// Stop at completed or skipped prerequisites. The full graph is unchanged.
Set<String> remainingGoalPath(
  Map<String, StageItem> byId,
  ProgramProgress progress,
  String goalId,
) => tracePrerequisites(
  [goalId],
  (id) => byId[id]?.prerequisites,
  skip: (id) => satisfied(progress, id),
).ids;

List<StageItem> unlocks(Program program, ProgramProgress progress, String id) =>
    program.allItems
        .where(
          (i) =>
              !satisfied(progress, i.id) &&
              i.prerequisites.contains(id) &&
              i.prerequisites.every((p) => p == id || satisfied(progress, p)),
        )
        .toList();

RecommendedTarget? computeNextTarget(
  Program program,
  ProgramProgress progress, [
  List<PlanTask> tasks = const [],
]) {
  final current = computeEffectiveCurrentStage(program, progress);
  if (current == null) return null;
  final byId = <String, StageItem>{};
  final stageOf = <String, Stage>{};
  for (final stage in program.stages) {
    for (final item in stage.items) {
      byId[item.id] = item;
      stageOf[item.id] = stage;
    }
  }
  final goal = byId[progress.goalId];
  final path =
      goal != null &&
          !progress.pausedItems.contains(goal.id) &&
          !satisfied(progress, goal.id)
      ? remainingGoalPath(byId, progress, goal.id)
      : null;
  RecommendedTarget? pick(String id, String reason, [String? step]) {
    final item = byId[id];
    if (item == null ||
        progress.pausedItems.contains(id) ||
        satisfied(progress, id) ||
        (path != null && !path.contains(id))) {
      return null;
    }
    final completed = progress.item(id).completedSubTaskIds;
    final remaining = item.subTasks.where((s) => !completed.contains(s.id));
    final sub = step == null
        ? remaining.firstOrNull
        : remaining.where((s) => s.id == step).firstOrNull;
    if (step != null && sub == null) return null;
    return RecommendedTarget(
      stage: stageOf[id]!,
      item: item,
      subTask: sub,
      reason: reason,
    );
  }

  final last = pick(progress.resumeItem, '接着上次的位置学习', progress.resumeStep);
  if (last != null) return last;
  RecommendedTarget? high;
  int? firstOrder;
  for (final task in tasks) {
    final source = task.source;
    if (task.done ||
        task.priority != TaskPriority.high ||
        task.programId != program.id ||
        source == null ||
        source.programId != program.id ||
        (firstOrder != null && task.order >= firstOrder)) {
      continue;
    }
    final target = pick(source.itemId, '计划中的高优先级任务', source.subTaskId);
    if (target != null) {
      firstOrder = task.order;
      high = target;
    }
  }
  if (high != null) return high;
  final stages = [
    current,
    ...program.stages.where((s) => s != current && !s.isDeepDive),
    ...program.stages.where((s) => s != current && s.isDeepDive),
  ];
  // Count each blocked item once when just one prerequisite remains.
  final counts = <String, int>{};
  for (final item in byId.values) {
    if (item.prerequisites.isEmpty || satisfied(progress, item.id)) continue;
    String? missing;
    for (final id in item.prerequisites) {
      if (satisfied(progress, id)) continue;
      if (missing != null && missing != id) {
        missing = null;
        break;
      }
      missing = id;
    }
    if (missing != null) {
      counts[missing] = (counts[missing] ?? 0) + 1;
    }
  }
  final stageRanks = {for (var i = 0; i < stages.length; i++) stages[i]: i};
  final candidates = path ?? byId.keys;
  RecommendedTarget? best;
  int? score;
  for (final id in candidates) {
    final item = byId[id];
    if (item == null ||
        progress.pausedItems.contains(id) ||
        satisfied(progress, id)) {
      continue;
    }
    final ready = item.prerequisites.every((p) => satisfied(progress, p));
    final active = progress.item(id).status == ItemStatus.inProgress;
    final n = counts[id] ?? 0;
    final rank =
        (ready ? 0 : stages.length * 100) +
        (path != null ? 0 : stageRanks[stageOf[id]]! * 100) +
        (active ? 0 : 30) +
        (item.isOptional ? 10 : 0) -
        n.clamp(0, 9);
    if (score != null && rank >= score) continue;
    score = rank;
    best = pick(
      id,
      path != null
          ? '目标 · ${goal!.title}'
          : !ready
          ? '还有前置内容，可按需提前学习'
          : active
          ? '继续进行中的学习项'
          : n > 0
          ? '学完后可解锁 $n 项内容'
          : item.prerequisites.isEmpty
          ? '从这里开始，无前置要求'
          : '已满足全部前置条件',
    );
  }
  return best;
}

List<({Stage stage, StageItem item, SubTask subTask})>
computeSuggestedPlanTasks(
  Program program,
  ProgramProgress progress,
  List<PlanTask> existingTasks,
) {
  final current = computeEffectiveCurrentStage(program, progress);
  if (current == null) return const [];

  final queuedKeys = existingTasks
      .where(
        (t) => !t.done && t.source != null && t.source!.programId == program.id,
      )
      .map((t) => (t.source!.itemId, t.source!.subTaskId))
      .toSet();

  final results = <({Stage stage, StageItem item, SubTask subTask})>[];
  for (final item in current.items) {
    if (progress.pausedItems.contains(item.id)) continue;
    final itemProg = progress.item(item.id);
    if (itemProg.status == ItemStatus.completed ||
        itemProg.status == ItemStatus.skipped) {
      continue;
    }
    for (final sub in item.subTasks) {
      if (itemProg.completedSubTaskIds.contains(sub.id)) continue;
      final key = (item.id, sub.id);
      if (queuedKeys.contains(key)) continue;
      results.add((stage: current, item: item, subTask: sub));
      break; // one next step per item keeps suggestions focused
    }
  }
  return results;
}

List<SearchHit> searchProgramEntries(
  Program program,
  String rawQuery, [
  ProgramProgress progress = const ProgramProgress(),
]) {
  final query = rawQuery.trim().toLowerCase();
  if (query.isEmpty) return const [];
  const limit = 30;
  bool matches(String value) => value.toLowerCase().contains(query);
  final hits = <SearchHit>[];
  for (final stage in program.stages) {
    if (matches(stage.name) || matches(stage.focus) || matches(stage.result)) {
      hits.add(
        SearchHit(
          programId: program.id,
          kind: 'stage',
          title: '${stage.codeLabel} · ${stage.name}',
          subtitle: stage.focus.isNotEmpty ? stage.focus : stage.result,
          stageId: stage.id,
        ),
      );
      if (hits.length == limit) return hits;
    }
    for (final item in stage.items) {
      final notes = progress.item(item.id);
      final itemMatch =
          matches(item.title) ||
          matches(item.subtitle) ||
          matches(notes.noteUrl) ||
          switch (item) {
            CourseItem() => matches(item.summary) || matches(item.url),
            ProjectItem() =>
              matches(item.goal) ||
                  matches(item.acceptance) ||
                  item.references.any(
                    (r) => matches(r.title) || matches(r.url),
                  ),
          };
      if (itemMatch) {
        hits.add(
          SearchHit(
            programId: program.id,
            kind: item is ProjectItem ? 'project' : 'course',
            title: item.title,
            subtitle:
                '${stage.codeLabel} ${stage.name} · ${item.itemKind.label}',
            stageId: stage.id,
            itemId: item.id,
          ),
        );
        if (hits.length == limit) return hits;
      }
      for (final sub in item.subTasks) {
        final subMatch =
            matches(notes.stepLinks[sub.id] ?? '') ||
            matches(sub.title) ||
            (sub is LectureTask && matches(sub.focus)) ||
            (sub is ProjectStep &&
                (matches(sub.action) || matches(sub.acceptance)));
        if (subMatch) {
          hits.add(
            SearchHit(
              programId: program.id,
              kind: 'subtask',
              title: sub.title,
              subtitle: '${item.title} · ${stage.codeLabel} ${stage.name}',
              stageId: stage.id,
              itemId: item.id,
              subTaskId: sub.id,
            ),
          );
          if (hits.length == limit) return hits;
        }
      }
    }
  }
  return hits;
}
