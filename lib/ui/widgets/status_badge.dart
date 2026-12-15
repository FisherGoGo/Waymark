import 'package:material_ui/material_ui.dart';

import '../../models/learning_models.dart';
import '../../models/progress_models.dart';
import '../theme/waymark_theme.dart';

class WaymarkPill extends StatelessWidget {
  const WaymarkPill({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
    this.icon,
    this.borderColor,
    this.onTap,
  });

  final String label;
  final Color foreground;
  final Color background;
  final IconData? icon;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(WaymarkTheme.pillRadius),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: foreground,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(WaymarkTheme.pillRadius),
      onTap: onTap,
      child: content,
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status, this.onTap});

  final ItemStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final (fg, bg, icon) = switch (status) {
      ItemStatus.notStarted => (
        wm.textMuted,
        wm.surfaceAlt,
        Icons.radio_button_unchecked_rounded,
      ),
      ItemStatus.inProgress => (
        wm.warning,
        wm.warningBg,
        Icons.timelapse_rounded,
      ),
      ItemStatus.completed => (
        wm.success,
        wm.successBg,
        Icons.check_circle_rounded,
      ),
      ItemStatus.skipped => (
        wm.textQuiet,
        wm.surfaceAlt,
        Icons.skip_next_rounded,
      ),
    };
    return WaymarkPill(
      label: status.label,
      foreground: fg,
      background: bg,
      borderColor:
          status == ItemStatus.notStarted || status == ItemStatus.skipped
          ? wm.border
          : null,
      icon: icon,
      onTap: onTap,
    );
  }
}

class ItemKindBadge extends StatelessWidget {
  const ItemKindBadge({super.key, required this.kind});

  final StageItemKind kind;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return switch (kind) {
      StageItemKind.course => WaymarkPill(
        label: '课程',
        foreground: wm.accent,
        background: wm.accentBg,
        icon: Icons.menu_book_rounded,
      ),
      StageItemKind.project => WaymarkPill(
        label: '项目作业',
        foreground: wm.violet,
        background: wm.violetBg,
        icon: Icons.science_rounded,
      ),
    };
  }
}

class PriorityBadge extends StatelessWidget {
  const PriorityBadge({super.key, required this.priority, this.onTap});

  final TaskPriority priority;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final (fg, bg) = switch (priority) {
      TaskPriority.high => (wm.warning, wm.warningBg),
      TaskPriority.normal => (wm.accent, wm.accentBg),
      TaskPriority.low => (wm.textMuted, wm.surfaceAlt),
    };
    return WaymarkPill(
      label: '${priority.label}优先级',
      foreground: fg,
      background: bg,
      borderColor: priority == TaskPriority.low ? wm.border : null,
      onTap: onTap,
    );
  }
}

class WaymarkProgressBar extends StatelessWidget {
  const WaymarkProgressBar({
    super.key,
    required this.value,
    this.height = 7,
    this.color,
  });

  final double value;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final clamped = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: height,
        color: wm.surfaceAlt,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: constraints.maxWidth * clamped,
                height: height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: color ?? (clamped >= 1.0 ? wm.success : wm.accent),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class WaymarkCard extends StatefulWidget {
  const WaymarkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.onTap,
    this.hoverable = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final bool hoverable;

  @override
  State<WaymarkCard> createState() => _WaymarkCardState();
}

class _WaymarkCardState extends State<WaymarkCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final interactive = widget.onTap != null || widget.hoverable;
    final effectiveBorder = _hovered && interactive
        ? (widget.borderColor ?? wm.borderStrong)
        : (widget.borderColor ?? wm.border);

    final box = AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: widget.color ?? wm.surface,
        borderRadius: BorderRadius.circular(WaymarkTheme.cardRadius),
        border: Border.all(color: effectiveBorder),
      ),
      child: widget.onTap == null
          ? Material(
              type: MaterialType.transparency,
              child: Padding(padding: widget.padding, child: widget.child),
            )
          : Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(WaymarkTheme.cardRadius),
              child: InkWell(
                borderRadius: BorderRadius.circular(WaymarkTheme.cardRadius),
                onTap: widget.onTap,
                child: Padding(padding: widget.padding, child: widget.child),
              ),
            ),
    );

    if (!interactive) return box;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: box,
    );
  }
}

Widget waymarkTransitionBuilder(Widget child, Animation<double> animation) =>
    FadeTransition(opacity: animation, child: child);
