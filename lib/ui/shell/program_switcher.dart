import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/waymark_providers.dart';
import '../theme/waymark_theme.dart';

class ProgramSwitcherButton extends ConsumerWidget {
  const ProgramSwitcherButton({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final active = store.activeProgram;
    final activePrograms = store.programs.where((p) => !p.isArchived).toList();

    return PopupMenuButton<String>(
      tooltip: '切换大项目 / 管理全部计划',
      offset: const Offset(0, 46),
      onSelected: (value) {
        if (value == '__manage__') {
          ref
              .read(uiNavigationProvider.notifier)
              .setTab(AppRouteTab.programHub);
        } else {
          ref.read(waymarkControllerProvider.notifier).switchProgram(value);
        }
      },
      itemBuilder: (context) => [
        for (final p in activePrograms)
          PopupMenuItem<String>(
            value: p.id,
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Color(p.colorValue),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    p.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: p.id == active.id
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
                if (p.id == active.id)
                  Icon(Icons.check_rounded, size: 18, color: wm.accent),
              ],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: '__manage__',
          child: Row(
            children: [
              Icon(
                Icons.dashboard_customize_rounded,
                size: 18,
                color: wm.accent,
              ),
              const SizedBox(width: 10),
              Text(
                '管理全部计划',
                style: TextStyle(color: wm.accent, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 7 : 9,
        ),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: Color(active.colorValue),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            if (compact)
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    active.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                      color: wm.textPrimary,
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      active.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: wm.textPrimary,
                      ),
                    ),
                    if (activePrograms.length > 1)
                      Text(
                        '${activePrograms.length} 个活跃大项目',
                        style: TextStyle(fontSize: 11, color: wm.textQuiet),
                      ),
                  ],
                ),
              ),
            const SizedBox(width: 6),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 17,
              color: wm.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
