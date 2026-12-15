import 'path_preview.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/learning_models.dart';
import '../../../providers/outline.dart';
import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/status_badge.dart';
import 'stage_item_card.dart';

class DependencyGraphView extends ConsumerStatefulWidget {
  const DependencyGraphView({
    super.key,
    required this.program,
    required this.items,
    this.currentId,
    this.fitPath = false,
  });

  final String? currentId;
  final bool fitPath;
  final Program program;
  final List<({Stage stage, StageItem item})> items;

  @override
  ConsumerState<DependencyGraphView> createState() =>
      _DependencyGraphViewState();
}

class _DependencyGraphViewState extends ConsumerState<DependencyGraphView> {
  String? _selectedItemId;
  String? _hover;
  final _view = TransformationController();
  bool _placed = false;
  late _DagLayoutResult _layout;
  @override
  void initState() {
    super.initState();
    _layout = _computeDagLayout(widget.items);
  }

  @override
  void didUpdateWidget(DependencyGraphView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.length != oldWidget.items.length ||
        widget.items.asMap().entries.any(
          (e) => e.value != oldWidget.items[e.key],
        )) {
      _layout = _computeDagLayout(widget.items);
      _placed = false;
    }
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  void _frame(Size viewport, Size drawing, {bool fit = false}) {
    final scale = math
        .min(viewport.width / drawing.width, viewport.height / drawing.height)
        .clamp(fit ? .05 : .92, 1.0);
    _view.value = Matrix4.identity()
      ..translateByDouble(
        math.max(0.0, (viewport.width - drawing.width * scale) / 2),
        math.max(0.0, (viewport.height - drawing.height * scale) / 2),
        0,
        1,
      )
      ..scaleByDouble(scale, scale, scale, 1);
  }

  void _zoom(Size viewport, double factor) {
    final center = viewport.center(Offset.zero);
    final scene = _view.toScene(center);
    final scale = (_view.value.getMaxScaleOnAxis() * factor).clamp(.05, 2.4);
    _view.value = Matrix4.identity()
      ..translateByDouble(
        center.dx - scene.dx * scale,
        center.dy - scene.dy * scale,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, scale, 1);
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final progProgress = store.progressFor(widget.program.id);

    if (widget.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            '当前筛选条件下没有可展示的依赖节点。',
            style: TextStyle(color: wm.textMuted),
          ),
        ),
      );
    }

    final layout = _layout;
    final selectedEntry = _selectedItemId != null
        ? widget.program.findItem(_selectedItemId!)
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final showSideInspector =
            constraints.maxWidth >= 900 && selectedEntry != null;
        return Row(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final viewport = box.biggest;
                  if (!_placed && !viewport.isEmpty) {
                    _frame(viewport, layout.canvasSize, fit: widget.fitPath);
                    _placed = true;
                  }
                  void centerOn(Offset point) {
                    _view.value = Matrix4.identity()
                      ..translateByDouble(
                        viewport.width / 2 - point.dx,
                        viewport.height / 2 - point.dy,
                        0,
                        1,
                      );
                  }

                  final current = layout.nodes[widget.currentId];
                  final focus = _hover ?? _selectedItemId;
                  final parents = layout.nodes[focus]?.item.prerequisites;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      color: wm.surfaceAlt,
                      border: Border.all(color: wm.border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _Paper(wm.borderStrong),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: InteractiveViewer.builder(
                              transformationController: _view,

                              boundaryMargin: const EdgeInsets.all(
                                double.infinity,
                              ),
                              minScale: .05,
                              maxScale: 2.4,
                              builder: (_, quad) {
                                final visible = Rect.fromLTRB(
                                  quad.point0.x,
                                  quad.point0.y,
                                  quad.point2.x,
                                  quad.point2.y,
                                ).inflate(128);
                                return SizedBox.fromSize(
                                  size: layout.canvasSize,
                                  child: Stack(
                                    children: [
                                      CustomPaint(
                                        size: layout.canvasSize,
                                        painter: _DagEdgePainter(
                                          nodes: layout.nodes,
                                          edgeColor: wm.isDark
                                              ? wm.textQuiet
                                              : const Color(0xffA6A59F),
                                          highlightColor: wm.accent,
                                          selectedId:
                                              focus ??
                                              (widget.fitPath
                                                  ? progProgress.goalId
                                                  : null),
                                        ),
                                      ),
                                      for (final node in layout.nodes.values)
                                        if (layout.nodes.length <= 80 ||
                                            visible.overlaps(node.rect))
                                          Positioned.fromRect(
                                            key: ValueKey(node.item.id),
                                            rect: node.rect,
                                            child: MouseRegion(
                                              onEnter: (_) => setState(
                                                () => _hover = node.item.id,
                                              ),
                                              onExit: (_) {
                                                if (_hover == node.item.id) {
                                                  setState(() => _hover = null);
                                                }
                                              },
                                              child: _DagNodeCard(
                                                stage: node.stage,
                                                item: node.item,
                                                availability: widget.fitPath
                                                    ? availabilityOf(
                                                        node.item,
                                                        progProgress,
                                                      )
                                                    : null,
                                                status: progProgress
                                                    .item(node.item.id)
                                                    .status,
                                                selected:
                                                    (focus ??
                                                        (widget.fitPath
                                                            ? progProgress
                                                                  .goalId
                                                            : null)) ==
                                                    node.item.id,
                                                related:
                                                    parents?.contains(
                                                          node.item.id,
                                                        ) ==
                                                        true ||
                                                    node.item.prerequisites
                                                        .contains(focus),
                                                onTap: () {
                                                  if (node.item.id ==
                                                      progProgress.goalId) {
                                                    previewPath(
                                                      context,
                                                      ref,
                                                      widget.program,
                                                      node.item,
                                                    );
                                                    return;
                                                  }
                                                  setState(
                                                    () => _selectedItemId =
                                                        node.item.id,
                                                  );
                                                  if (constraints.maxWidth <
                                                      900) {
                                                    _openMobileNodeSheet(
                                                      context,
                                                      node.stage,
                                                      node.item,
                                                    );
                                                  }
                                                },
                                              ),
                                            ),
                                          ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          if (viewport.width > 540 &&
                              viewport.height > 285 &&
                              layout.nodes.length > 6)
                            Positioned(
                              right: 14,
                              top: 14,
                              child: Material(
                                color: wm.surface,
                                borderRadius: BorderRadius.circular(6),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: SizedBox(
                                    width: 144,
                                    height: 80,
                                    child: FittedBox(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTapDown: (d) =>
                                            centerOn(d.localPosition),
                                        child: CustomPaint(
                                          size: layout.canvasSize,
                                          painter: _MapPainter(
                                            layout,
                                            _view,
                                            viewport,
                                            wm.textQuiet,
                                            wm.accent,
                                            widget.currentId,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            bottom: 14,
                            left: 14,
                            child: Material(
                              color: wm.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                                side: BorderSide(color: wm.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: '缩小',
                                    onPressed: () => _zoom(viewport, 1 / 1.2),
                                    icon: const Icon(Icons.remove, size: 18),
                                  ),
                                  ValueListenableBuilder(
                                    valueListenable: _view,
                                    builder: (_, matrix, _) => TextButton(
                                      onPressed: () =>
                                          _frame(viewport, layout.canvasSize),
                                      style: TextButton.styleFrom(
                                        foregroundColor: wm.textPrimary,
                                        minimumSize: const Size(54, 38),
                                      ),
                                      child: Text(
                                        '${(matrix.getMaxScaleOnAxis() * 100).round()}%',
                                        style: const TextStyle(
                                          fontFamily: 'Consolas',
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: '放大',
                                    onPressed: () => _zoom(viewport, 1.2),
                                    icon: const Icon(Icons.add, size: 18),
                                  ),
                                  SizedBox(
                                    height: 18,
                                    child: VerticalDivider(
                                      color: wm.border,
                                      width: 1,
                                    ),
                                  ),
                                  if (current != null && viewport.width > 270)
                                    IconButton(
                                      tooltip: '定位当前学习项',
                                      onPressed: () {
                                        centerOn(current.rect.center);
                                        setState(
                                          () =>
                                              _selectedItemId = current.item.id,
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.my_location,
                                        size: 18,
                                      ),
                                    ),
                                  IconButton(
                                    tooltip: '适应画布',
                                    onPressed: () => _frame(
                                      viewport,
                                      layout.canvasSize,
                                      fit: true,
                                    ),
                                    icon: const Icon(
                                      Icons.fit_screen_outlined,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (viewport.width > 560)
                            Positioned(
                              right: 14,
                              bottom: 14,
                              child: Tooltip(
                                message: '滚轮缩放，拖动画布，点击课程查看详情',
                                child: Material(
                                  color: wm.surface,
                                  borderRadius: BorderRadius.circular(5),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      focus == null
                                          ? '交互式前置依赖图   ·   ${layout.nodes.length} 项'
                                          : '${progProgress.item(focus).status.label}   ·   ${parents?.length ?? 0} 项前置',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: wm.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            if (showSideInspector) ...[
              const SizedBox(width: 14),
              SizedBox(
                width: 420,
                child: WaymarkCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          child: StageItemCard(
                            program: widget.program,
                            stage: selectedEntry.stage,
                            item: selectedEntry.item,
                            key: ValueKey(selectedEntry.item.id),
                            onToggleExpand: () =>
                                setState(() => _selectedItemId = null),
                            onJumpToItem: (id) {
                              setState(() => _selectedItemId = id);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  void _openMobileNodeSheet(BuildContext context, Stage stage, StageItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        minChildSize: 0.45,
        expand: false,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(16),
          child: StageItemCard(
            program: widget.program,
            stage: stage,
            item: item,
            onToggleExpand: () => Navigator.of(context).pop(),
            onJumpToItem: (id) {
              final entry = widget.program.findItem(id);
              if (entry == null) return;
              Navigator.of(context).pop();
              ref
                  .read(uiNavigationProvider.notifier)
                  .jumpToRoadmap(stageId: entry.stage.id, expandItemId: id);
            },
          ),
        ),
      ),
    );
  }
}

class _DagNodeLayout {
  _DagNodeLayout({
    required this.stage,
    required this.item,
    required this.layer,
    required this.rect,
  });

  final Stage stage;
  final StageItem item;
  final int layer;
  final Rect rect;
}

class _DagLayoutResult {
  _DagLayoutResult({required this.nodes, required this.canvasSize});

  final Map<String, _DagNodeLayout> nodes;
  final Size canvasSize;
}

_DagLayoutResult _computeDagLayout(
  List<({Stage stage, StageItem item})> items,
) {
  const nodeW = 218.0;
  const nodeH = 90.0;
  const colGap = 72.0;
  const rowGap = 22.0;
  const pad = 36.0;

  final byId = {for (final e in items) e.item.id: e};
  final layerMemo = <String, int>{};
  final order = tracePrerequisites(
    byId.keys,
    (id) => byId[id]?.item.prerequisites,
  );
  for (final id in order.ids) {
    var layer = 0;
    for (final parent in byId[id]!.item.prerequisites) {
      // Ignore filtered-out prerequisites and edges that close a cycle.
      final parentLayer = layerMemo[parent];
      if (parentLayer != null) layer = math.max(layer, parentLayer + 1);
    }
    layerMemo[id] = layer;
  }

  final columns = <int, List<({Stage stage, StageItem item})>>{};
  int maxLayer = 0;
  for (final e in items) {
    final layer = layerMemo[e.item.id] ?? 0;
    maxLayer = math.max(maxLayer, layer);
    columns.putIfAbsent(layer, () => []).add(e);
  }

  int maxRows = 1;
  for (final col in columns.values) {
    maxRows = math.max(maxRows, col.length);
  }

  final nodes = <String, _DagNodeLayout>{};
  for (final entry in columns.entries) {
    final colIdx = entry.key;
    final colItems = entry.value;
    final x = pad + colIdx * (nodeW + colGap);
    for (int r = 0; r < colItems.length; r++) {
      final y =
          pad +
          math.min(3, maxRows - colItems.length) * 34 +
          r * (nodeH + rowGap);
      final e = colItems[r];
      nodes[e.item.id] = _DagNodeLayout(
        stage: e.stage,
        item: e.item,
        layer: colIdx,
        rect: Rect.fromLTWH(x, y, nodeW, nodeH),
      );
    }
  }

  final width = pad * 2 + (maxLayer + 1) * nodeW + maxLayer * colGap;
  final height = 48 + pad * 2 + maxRows * nodeH + (maxRows - 1) * rowGap;
  return _DagLayoutResult(
    nodes: nodes,
    canvasSize: Size(math.max(640, width), math.max(380, height)),
  );
}

class _DagEdgePainter extends CustomPainter {
  _DagEdgePainter({
    required this.nodes,
    required this.edgeColor,
    required this.highlightColor,
    this.selectedId,
  });

  final Map<String, _DagNodeLayout> nodes;
  final Color edgeColor;
  final Color highlightColor;
  final String? selectedId;

  @override
  void paint(Canvas canvas, Size size) {
    final columns = <int, List<Rect>>{};
    for (final n in nodes.values) {
      columns.putIfAbsent(n.layer, () => []).add(n.rect);
    }
    for (final node in nodes.values) {
      for (final pid in node.item.prerequisites) {
        final parent = nodes[pid];
        if (parent == null) continue;
        final highlighted =
            selectedId == node.item.id || selectedId == parent.item.id;

        final start = Offset(parent.rect.right, parent.rect.center.dy);
        final end = Offset(node.rect.left, node.rect.center.dy);
        final path = Path()..moveTo(start.dx, start.dy);
        var cursor = start;
        void connect(Offset point) {
          final mid = (cursor.dx + point.dx) / 2;
          path.cubicTo(mid, cursor.dy, mid, point.dy, point.dx, point.dy);
          cursor = point;
        }

        // Cross intervening columns through the closest open row gap.
        for (var layer = parent.layer + 1; layer < node.layer; layer++) {
          final rows = columns[layer]!;
          final t = (layer - parent.layer) / (node.layer - parent.layer);
          var y = start.dy + (end.dy - start.dy) * t;
          for (final rect in rows) {
            if (y > rect.top - 6 && y < rect.bottom + 6) {
              y = y < rect.center.dy ? rect.top - 11 : rect.bottom + 11;
              break;
            }
          }
          connect(Offset(rows.first.left - 6, y));
          cursor = Offset(rows.first.right + 6, y);
          path.lineTo(cursor.dx, cursor.dy);
        }
        connect(end);

        final paint = Paint()
          ..color = highlighted
              ? highlightColor
              : edgeColor.withValues(alpha: selectedId == null ? .78 : .24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = highlighted ? 2.3 : 1.25;

        canvas.drawPath(path, paint);

        // Arrow head
        const arrowSize = 6.0;
        final arrowPath = Path()
          ..moveTo(end.dx, end.dy)
          ..lineTo(end.dx - arrowSize, end.dy - arrowSize * 0.6)
          ..lineTo(end.dx - arrowSize, end.dy + arrowSize * 0.6)
          ..close();
        canvas.drawPath(arrowPath, Paint()..color = paint.color);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DagEdgePainter oldDelegate) {
    return oldDelegate.selectedId != selectedId ||
        oldDelegate.nodes != nodes ||
        oldDelegate.edgeColor != edgeColor;
  }
}

class _Paper extends CustomPainter {
  const _Paper(this.ink);
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = ink.withValues(alpha: .5);
    for (double x = 12; x < size.width; x += 22) {
      for (double y = 12; y < size.height; y += 22) {
        canvas.drawCircle(Offset(x, y), .85, p);
      }
    }
  }

  @override
  bool shouldRepaint(_Paper old) => ink != old.ink;
}

class _DagNodeCard extends StatelessWidget {
  const _DagNodeCard({
    required this.stage,
    required this.item,
    required this.status,
    required this.availability,
    required this.selected,
    required this.related,
    required this.onTap,
  });
  final Stage stage;
  final StageItem item;
  final ItemStatus status;
  final String? availability;
  final bool selected, related;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final project = item is ProjectItem;
    final color = switch (status) {
      ItemStatus.completed => wm.success,
      ItemStatus.inProgress => wm.accent,
      _ => wm.textQuiet,
    };
    return Semantics(
      label: status.label,
      selected: selected,
      child: Material(
        color: selected ? wm.textPrimary : wm.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
          side: BorderSide(
            color: selected
                ? wm.textPrimary
                : related
                ? wm.accent
                : wm.borderStrong,
            width: related ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                      height: 1.28,
                      color: selected ? wm.canvas : wm.textPrimary,
                      decoration: status == ItemStatus.skipped
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Icon(
                      project ? Icons.terminal : Icons.menu_book_outlined,
                      size: 15,
                      color: selected
                          ? wm.canvas
                          : project
                          ? wm.accent
                          : wm.textQuiet,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        '${stage.codeLabel}  /  ${project ? '作业' : '课程'}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: selected ? wm.canvas : wm.textMuted,
                        ),
                      ),
                    ),
                    Icon(
                      switch (status) {
                        ItemStatus.completed => Icons.check_circle,
                        ItemStatus.skipped => Icons.remove_circle_outline,
                        ItemStatus.inProgress => Icons.adjust,
                        ItemStatus.notStarted => Icons.radio_button_unchecked,
                      },
                      size: 13,
                      color: selected ? wm.canvas : color,
                    ),
                    if (availability != null || status != ItemStatus.notStarted)
                      Text(
                        ' ${availability ?? status.label}',
                        style: TextStyle(
                          fontSize: 11,
                          color: selected ? wm.canvas : color,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(
    this.layout,
    this.view,
    this.viewport,
    this.color,
    this.accent,
    this.current,
  ) : super(repaint: view);
  final _DagLayoutResult layout;
  final TransformationController view;
  final Size viewport;
  final Color color, accent;
  final String? current;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final brush = Paint();
    for (final n in layout.nodes.values) {
      canvas.drawRect(
        n.rect.deflate(5),
        brush
          ..color = n.item.id == current
              ? accent
              : color.withValues(alpha: .48),
      );
    }
    final rect = Rect.fromPoints(
      view.toScene(Offset.zero),
      view.toScene(viewport.bottomRight(Offset.zero)),
    );
    canvas.drawRect(rect, brush..color = accent.withValues(alpha: .12));
    canvas.drawRect(
      rect,
      brush
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width / 100,
    );
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      layout != old.layout ||
      viewport != old.viewport ||
      current != old.current ||
      color != old.color ||
      accent != old.accent;
}
