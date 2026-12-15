import '../models/learning_models.dart';
import '../models/progress_models.dart';

String itemMarkdown(StageItem item, ItemProgress p) {
  final out = StringBuffer();
  void text(String value) {
    if (value.trim().isNotEmpty) out.writeln('$value\n');
  }

  text('### ${item.title}');
  text('状态 · ${p.status.label}');
  switch (item) {
    case CourseItem():
      text(item.summary);
      text(item.url);
      if (item.practice.isNotEmpty) text('练习 · ${item.practice}');
    case ProjectItem():
      text(item.goal);
      if (item.stack.isNotEmpty) text('技术栈 · ${item.stack.join(" / ")}');
      if (item.acceptance.isNotEmpty) text('验收标准 · ${item.acceptance}');
      for (final m in item.references) {
        text('${m.title} · ${m.url}');
      }
      if (item.resume.isNotEmpty) text('简历撰写提示 · ${item.resume}');
  }
  if (p.mastered) text('自评 · 可独立完成');
  text(p.noteUrl);
  text(p.noteText);
  text(p.reflection);
  for (final step in item.subTasks) {
    final checked = p.completedSubTaskIds.contains(step.id);
    out.writeln('- [${checked ? "x" : " "}] ${step.title}');
    text(p.stepLinks[step.id] ?? '');
  }
  return out.toString();
}

String portfolio(Program program, ProgramProgress progress) {
  final out = StringBuffer('# ${program.name} · 学习档案\n\n');
  final done = program.allItems.where(
    (i) => progress.item(i.id).status == ItemStatus.completed,
  );
  out.writeln(
    '已完成 ${done.whereType<CourseItem>().length} 门课程，${done.whereType<ProjectItem>().length} 个项目作业。\n',
  );
  for (final stage in program.stages) {
    out.writeln('## ${stage.codeLabel} · ${stage.name}\n');
    if (stage.result.isNotEmpty) out.writeln('阶段目标 · ${stage.result}\n');
    for (final item in stage.items) {
      final p = progress.item(item.id);
      if (p.status == ItemStatus.notStarted &&
          !p.hasAnyNote &&
          !p.mastered &&
          p.stepLinks.isEmpty &&
          p.completedSubTaskIds.isEmpty) {
        continue;
      }
      out.writeln(itemMarkdown(item, p));
    }
  }
  return out.toString();
}
