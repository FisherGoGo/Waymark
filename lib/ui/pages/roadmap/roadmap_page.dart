import '../study/study_page.dart';
import '../../../models/progress_models.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/learning_models.dart';
import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/status_badge.dart';
import 'dependency_graph_view.dart';
import 'stage_item_card.dart';
import 'path_preview.dart';

class RoadmapPage extends ConsumerStatefulWidget {
  const RoadmapPage({super.key});

  @override
  ConsumerState<RoadmapPage> createState() => _RoadmapPageState();
}

class _RoadmapPageState extends ConsumerState<RoadmapPage> {
  final _inlineQueryController = TextEditingController();
  String _inlineQuery = '';
  String? _anchorId;
  double _width = 352;
  String? _lastSelected;
  String? _ignoredGoal;

  @override
  void initState() {
    super.initState();
    _anchorId = ref.read(uiNavigationProvider).expandedItemId;
  }

  @override
  void dispose() {
    _inlineQueryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    ref.listen(uiNavigationProvider.select((n) => n.jumpSequence), (_, _) {
      _ignoredGoal = null;
      _inlineQueryController.clear();
      _inlineQuery = '';
      _anchorId = ref.read(uiNavigationProvider).expandedItemId;
    });
    final nav = ref.watch(uiNavigationProvider);
    final navNotifier = ref.read(uiNavigationProvider.notifier);
    final controller = ref.read(waymarkControllerProvider.notifier);
    final store = ref.watch(waymarkControllerProvider).store;
    final program = store.activeProgram;
    final progProgress = store.progressFor(program.id);

    final effectiveCurrent = computeEffectiveCurrentStage(
      program,
      progProgress,
    );
    final selectedStage = nav.showAllStages
        ? null
        : (nav.roadmapStageId != null
                  ? program.stageById(nav.roadmapStageId!)
                  : null) ??
              effectiveCurrent;

    final nextTarget = computeNextTarget(program, progProgress, store.tasks);

    final goal = program.findItem(progProgress.goalId)?.item;
    final path = goal == null ? null : GoalPath(program, goal.id);
    final tracing =
        goal != null &&
        nav.roadmapViewMode == RoadmapViewMode.dag &&
        nav.showAllStages &&
        _ignoredGoal != goal.id;
    // Collect items for selected scope
    final scopedEntries = <({Stage stage, StageItem item})>[];
    if (nav.showAllStages || selectedStage == null) {
      for (final stage in program.stages) {
        for (final item in stage.items) {
          scopedEntries.add((stage: stage, item: item));
        }
      }
    } else {
      for (final item in selectedStage.items) {
        scopedEntries.add((stage: selectedStage, item: item));
      }
    }

    // Apply type, status, required, and inline query filters
    final q = _inlineQuery.trim().toLowerCase();
    final filteredEntries = scopedEntries.where((entry) {
      final item = entry.item;
      if (tracing && !path!.ids.contains(item.id)) return false;
      if (nav.roadmapTypeFilter != null &&
          item.itemKind != nav.roadmapTypeFilter) {
        return false;
      }
      if (nav.roadmapStatusFilter != null &&
          progProgress.item(item.id).status != nav.roadmapStatusFilter) {
        return false;
      }
      if (nav.roadmapRequiredFilter == RequiredFilter.requiredOnly &&
          item.isOptional) {
        return false;
      }
      if (nav.roadmapRequiredFilter == RequiredFilter.optionalOnly &&
          !item.isOptional) {
        return false;
      }
      if (q.isNotEmpty) {
        final match =
            item.title.toLowerCase().contains(q) ||
            item.subtitle.toLowerCase().contains(q) ||
            item.subTasks.any((s) => s.title.toLowerCase().contains(q));
        if (!match) return false;
      }
      return true;
    }).toList();

    final compact = MediaQuery.sizeOf(context).width < 600;
    final filtering =
        nav.roadmapTypeFilter != null ||
        nav.roadmapStatusFilter != null ||
        nav.roadmapRequiredFilter != RequiredFilter.all ||
        _inlineQuery.isNotEmpty;
    Widget mode(RoadmapViewMode value, IconData icon, String name) {
      final selected = nav.roadmapViewMode == value;
      return TextButton.icon(
        onPressed: () => navNotifier.setViewMode(value),
        style: TextButton.styleFrom(
          foregroundColor: selected ? wm.canvas : wm.textMuted,
          backgroundColor: selected ? wm.textPrimary : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
        icon: Icon(icon, size: 17),
        label: Text(name),
      );
    }

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 4,
          children: [
            if (!compact)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '学习路线',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: wm.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    '${filteredEntries.length} 项',
                    style: TextStyle(color: wm.textQuiet, fontSize: 14),
                  ),
                ],
              ),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                mode(RoadmapViewMode.list, Icons.format_list_bulleted, '列表'),
                mode(RoadmapViewMode.dag, Icons.account_tree_outlined, '依赖图'),
                TextButton.icon(
                  onPressed: navNotifier.toggleRoadmapFilters,
                  style: TextButton.styleFrom(
                    foregroundColor: nav.showRoadmapFilters || filtering
                        ? wm.accent
                        : wm.textMuted,
                  ),
                  icon: const Icon(Icons.tune, size: 17),
                  label: Text(filtering ? '已筛选' : '筛选'),
                ),
                if (nextTarget != null)
                  Tooltip(
                    message: nextTarget.label,
                    child: compact
                        ? IconButton(
                            icon: Icon(
                              Icons.play_arrow_rounded,
                              color: wm.accent,
                            ),
                            onPressed: () => openStudy(
                              context,
                              ref,
                              program,
                              nextTarget.item.id,
                              nextTarget.subTask?.id,
                            ),
                          )
                        : TextButton.icon(
                            onPressed: () => openStudy(
                              context,
                              ref,
                              program,
                              nextTarget.item.id,
                              nextTarget.subTask?.id,
                            ),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 19,
                            ),
                            label: const Text('继续学习'),
                          ),
                  ),
              ],
            ),
          ],
        ),
        SizedBox(height: compact ? 2 : 14),
        _StageSelectorBar(
          program: program,
          progress: progProgress,
          selectedId: selectedStage?.id,
          onSelect: (id) => navNotifier.selectStage(id, allStages: id == null),
        ),
        if (goal != null)
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${satisfied(progProgress, goal.id) ? "目标已结束" : "目标"} · ${goal.title}   ${path!.ids.where((id) => satisfied(progProgress, id)).length}/${path.ids.length}',
                style: TextStyle(color: wm.accent, fontWeight: FontWeight.w600),
              ),
              TextButton(
                onPressed: () => previewPath(context, ref, program, goal),
                child: const Text('查看缺口'),
              ),
              if (path.incomplete) const Text('部分前置缺失或存在循环'),
              TextButton(
                onPressed: () {
                  if (tracing) {
                    setState(() => _ignoredGoal = goal.id);
                  } else {
                    navNotifier.jumpToRoadmap(
                      showAllStages: true,
                      viewMode: RoadmapViewMode.dag,
                    );
                  }
                },
                child: Text(tracing ? '显示全图' : '聚焦路径'),
              ),
              TextButton(
                onPressed: () => controller.setGoal(program.id, ''),
                child: const Text('取消目标'),
              ),
            ],
          ),
        if (nav.showRoadmapFilters) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 20,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 300,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '当前阶段：',
                      style: TextStyle(fontSize: 12.5, color: wm.textMuted),
                    ),
                    Flexible(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: progProgress.manualStageId ?? '__auto__',
                        isDense: true,
                        underline: const SizedBox.shrink(),
                        borderRadius: BorderRadius.circular(10),
                        items: [
                          const DropdownMenuItem(
                            value: '__auto__',
                            child: Text(
                              '跟随进度自动推进',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                          for (final s in program.stages)
                            DropdownMenuItem(
                              value: s.id,
                              child: Text(
                                '${s.codeLabel} · ${s.name}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                        ],
                        onChanged: (val) {
                          final manualId = val == '__auto__' ? null : val;
                          controller.setManualStage(program.id, manualId);
                          navNotifier.selectStage(manualId);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              // Type & collapsible multi-dimensional filter bar
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('全部'),
                    selected: nav.roadmapTypeFilter == null,
                    onSelected: (_) => navNotifier.setRoadmapTypeFilter(null),
                  ),
                  ChoiceChip(
                    label: const Text('课程'),
                    selected: nav.roadmapTypeFilter == StageItemKind.course,
                    onSelected: (_) =>
                        navNotifier.setRoadmapTypeFilter(StageItemKind.course),
                  ),
                  ChoiceChip(
                    label: const Text('项目作业'),
                    selected: nav.roadmapTypeFilter == StageItemKind.project,
                    onSelected: (_) =>
                        navNotifier.setRoadmapTypeFilter(StageItemKind.project),
                  ),
                  if (nav.roadmapTypeFilter != null ||
                      nav.roadmapStatusFilter != null ||
                      nav.roadmapRequiredFilter != RequiredFilter.all ||
                      _inlineQuery.isNotEmpty)
                    TextButton.icon(
                      onPressed: () {
                        _inlineQueryController.clear();
                        setState(() => _inlineQuery = '');
                        navNotifier.clearRoadmapFilters();
                      },
                      icon: const Icon(Icons.clear_all_rounded, size: 16),
                      label: const Text('重置筛选'),
                    ),
                ],
              ),
            ],
          ),
        ],
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: (nav.showRoadmapFilters)
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 240,
                        child: TextField(
                          controller: _inlineQueryController,
                          onChanged: (v) => setState(() => _inlineQuery = v),
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search_rounded, size: 18),
                            hintText: '筛选课程、项目作业或小节…',
                          ),
                        ),
                      ),
                      for (final st in ItemStatus.values)
                        FilterChip(
                          label: Text(st.label),
                          selected: nav.roadmapStatusFilter == st,
                          onSelected: (sel) => navNotifier
                              .setRoadmapStatusFilter(sel ? st : null),
                        ),
                      FilterChip(
                        label: const Text('主线必学'),
                        selected:
                            nav.roadmapRequiredFilter ==
                            RequiredFilter.requiredOnly,
                        onSelected: (sel) =>
                            navNotifier.setRoadmapRequiredFilter(
                              sel
                                  ? RequiredFilter.requiredOnly
                                  : RequiredFilter.all,
                            ),
                      ),
                      FilterChip(
                        label: const Text('选学 / 选做'),
                        selected:
                            nav.roadmapRequiredFilter ==
                            RequiredFilter.optionalOnly,
                        onSelected: (sel) =>
                            navNotifier.setRoadmapRequiredFilter(
                              sel
                                  ? RequiredFilter.optionalOnly
                                  : RequiredFilter.all,
                            ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 14),
      ],
    );
    final anchor = filteredEntries.indexWhere((e) => e.item.id == _anchorId);
    final start = anchor < 0 ? 0 : anchor;
    const focusKey = ValueKey('focused-items');

    final selected = filteredEntries.indexWhere(
      (e) => e.item.id == nav.expandedItemId,
    );

    final shown = selected >= 0;

    Widget rowFor(StageItem item) {
      final active = item.id == (nav.expandedItemId ?? _lastSelected);
      final record = progProgress.item(item.id);
      final count = item.subTasks
          .where((s) => record.completedSubTaskIds.contains(s.id))
          .length;
      return Material(
        color: active ? wm.surfaceAlt : Colors.transparent,
        child: InkWell(
          onTap: () {
            _lastSelected = item.id;
            navNotifier.setExpandedItem(item.id);
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  width: 3,
                  color: active ? wm.accent : Colors.transparent,
                ),
                bottom: BorderSide(color: wm.border),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: active ? wm.accent : wm.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        itemSource(item),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: wm.textMuted, fontSize: 13),
                      ),
                    ),
                    Text(
                      '${record.status.label}  $count/${item.subTasks.length}',
                      style: TextStyle(color: wm.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final directory = CustomScrollView(
      key: PageStorageKey((program.id, selectedStage?.id, nav.jumpSequence)),
      primary: false,
      center: anchor < 0 ? null : focusKey,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (selectedStage != null)
          SliverToBoxAdapter(
            child: _StageSummaryCard(
              stage: selectedStage,
              isCurrent: effectiveCurrent?.id == selectedStage.id,
              metrics: computeStageProgress(selectedStage, progProgress),
            ),
          ),
        if (start > 0)
          SliverList.builder(
            itemCount: start,
            itemBuilder: (_, i) => rowFor(filteredEntries[start - 1 - i].item),
          ),
        SliverList.builder(
          key: focusKey,
          itemCount: filteredEntries.length - start,
          itemBuilder: (_, i) => rowFor(filteredEntries[start + i].item),
        ),
        if (filteredEntries.isEmpty)
          SliverToBoxAdapter(
            child: TextButton(
              onPressed: () {
                _inlineQueryController.clear();
                setState(() => _inlineQuery = '');
                navNotifier.clearRoadmapFilters();
              },
              child: const Text('没有符合条件的学习项 · 清除筛选'),
            ),
          ),
      ],
    );
    return Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(12, 10, 12, 0)
          : const EdgeInsets.fromLTRB(36, 24, 36, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 1800),
          child: nav.roadmapViewMode == RoadmapViewMode.dag
              ? LayoutBuilder(
                  builder: (context, box) => Column(
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: box.maxHeight * .48,
                        ),
                        child: SingleChildScrollView(child: controls),
                      ),
                      Expanded(
                        child: DependencyGraphView(
                          key: ValueKey((
                            program.id,
                            selectedStage?.id,
                            nav.roadmapStatusFilter,
                            nav.roadmapTypeFilter,
                            nav.roadmapRequiredFilter,
                            tracing ? goal.id : null,
                            _inlineQuery,
                          )),
                          program: program,
                          items: filteredEntries,
                          currentId: nextTarget?.item.id,
                          fitPath: tracing,
                        ),
                      ),
                    ],
                  ),
                )
              : LayoutBuilder(
                  builder: (context, box) {
                    final narrow = box.maxWidth < 820;
                    void close() {
                      _lastSelected = nav.expandedItemId;
                      navNotifier.setExpandedItem(null);
                    }

                    final detail = !shown
                        ? const SizedBox.shrink()
                        : SingleChildScrollView(
                            primary: false,
                            key: ValueKey((program.id, nav.expandedItemId)),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 820,
                                ),
                                child: TweenAnimationBuilder<double>(
                                  duration: const Duration(milliseconds: 150),
                                  tween: Tween(begin: 0, end: 1),
                                  builder: (_, v, child) =>
                                      Opacity(opacity: v, child: child),
                                  child: StageItemCard(
                                    program: program,
                                    stage: filteredEntries[selected].stage,
                                    item: filteredEntries[selected].item,
                                    onToggleExpand: close,
                                    onJumpToItem: (id) {
                                      final found = program.findItem(id);
                                      if (found != null) {
                                        navNotifier.jumpToRoadmap(
                                          stageId: found.stage.id,
                                          expandItemId: id,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                          );
                    return PopScope(
                      canPop: !shown || !narrow,
                      onPopInvokedWithResult: (popped, _) {
                        if (!popped && shown && narrow) close();
                      },
                      child: Column(
                        children: [
                          if (!shown || !narrow)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: box.maxHeight * (shown ? .28 : .47),
                              ),
                              child: SingleChildScrollView(
                                primary: false,
                                child: controls,
                              ),
                            ),
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Offstage(
                                  offstage: shown && narrow,
                                  child: SizedBox(
                                    width: shown && !narrow
                                        ? _width
                                        : box.maxWidth,
                                    child: directory,
                                  ),
                                ),
                                if (shown && !narrow)
                                  MouseRegion(
                                    cursor: SystemMouseCursors.resizeColumn,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onHorizontalDragUpdate: (d) => setState(
                                        () => _width = (_width + d.delta.dx)
                                            .clamp(320, 400),
                                      ),
                                      child: const VerticalDivider(width: 28),
                                    ),
                                  ),
                                if (shown) Expanded(child: detail),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _StageSelectorBar extends StatelessWidget {
  const _StageSelectorBar({
    required this.program,
    required this.progress,
    required this.selectedId,
    required this.onSelect,
  });
  final Program program;
  final ProgramProgress progress;
  final String? selectedId;
  final ValueChanged<String?> onSelect;
  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final compact = MediaQuery.sizeOf(context).width < 600;
    Widget entry(Stage? stage) {
      final selected = stage?.id == selectedId;
      final metrics = stage == null
          ? null
          : computeStageProgress(stage, progress);
      return Tooltip(
        message: metrics == null
            ? '查看完整路线'
            : '已完成 ${metrics.done} / ${metrics.total}，已跳过 ${metrics.skipped}',
        child: Semantics(
          selected: selected,
          button: true,
          child: InkWell(
            onTap: () => onSelect(stage?.id),
            child: Container(
              padding: EdgeInsets.symmetric(vertical: compact ? 7 : 11),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    width: 2,
                    color: selected ? wm.accent : Colors.transparent,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (stage != null) ...[
                    Text(
                      stage.codeLabel,
                      style: TextStyle(
                        fontFamily: 'Consolas',
                        fontSize: 12,
                        color: selected ? wm.accent : wm.textQuiet,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      stage?.name ?? '全部阶段',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 12 : 14,
                        color: selected ? wm.accent : wm.textMuted,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (metrics?.isFinished == true)
                    Icon(Icons.check, size: 14, color: wm.success),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (compact) {
      return Row(
        children: [
          entry(null),
          const SizedBox(width: 16),
          Expanded(
            child: DropdownButton<String>(
              isExpanded: true,
              underline: const SizedBox.shrink(),
              value: selectedId,
              hint: const Text('切换阶段'),
              items: [
                for (final stage in program.stages)
                  DropdownMenuItem(
                    value: stage.id,
                    child: Text(
                      '${stage.codeLabel}  ${stage.name}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
              ],
              onChanged: onSelect,
            ),
          ),
        ],
      );
    }
    final line = Wrap(
      spacing: compact ? 14 : 28,
      children: [entry(null), for (final stage in program.stages) entry(stage)],
    );
    return program.stages.length < 9
        ? line
        : ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 135),
            child: SingleChildScrollView(child: line),
          );
  }
}

class _StageSummaryCard extends StatelessWidget {
  const _StageSummaryCard({
    required this.stage,
    required this.isCurrent,
    required this.metrics,
  });

  final Stage stage;
  final bool isCurrent;
  final StageProgressMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 18),
      decoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: wm.border)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 10,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${stage.codeLabel}   ${stage.name}${isCurrent ? '    ·    当前阶段' : ''}',
                  style: TextStyle(
                    color: wm.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (stage.result.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      stage.result,
                      style: TextStyle(fontSize: 14, color: wm.textMuted),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 170,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '已完成 ${metrics.done} / ${metrics.total}${metrics.skipped > 0 ? ' · 跳过 ${metrics.skipped}' : ''}',
                  style: TextStyle(fontSize: 13, color: wm.textMuted),
                ),
                const SizedBox(height: 8),
                WaymarkProgressBar(value: metrics.ratio, height: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
