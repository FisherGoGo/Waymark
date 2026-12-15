import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/progress_models.dart';
import '../../providers/waymark_providers.dart';
import '../pages/overview/overview_page.dart';
import '../pages/plan/plan_page.dart';
import '../pages/program_hub/program_hub_page.dart';
import '../pages/roadmap/roadmap_page.dart';
import '../pages/settings/settings_page.dart';
import '../theme/waymark_theme.dart';
import '../widgets/status_badge.dart';
import '../widgets/waymark_logo.dart';
import 'command_search_dialog.dart';
import 'program_switcher.dart';
import 'window_frame.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(uiNavigationProvider.select((s) => s.tab));
    ref.listen(waymarkControllerProvider.select((s) => s.saveFailed), (
      _,
      failed,
    ) {
      final messenger = ScaffoldMessenger.of(context);
      if (failed) {
        messenger.showSnackBar(
          SnackBar(
            content: const Text('未能保存更改，请检查存储空间和写入权限'),
            action: SnackBarAction(
              label: '重试',
              onPressed: () =>
                  ref.read(waymarkControllerProvider.notifier).persist(),
            ),
          ),
        );
      }
    });

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            showCommandSearch(context),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            showCommandSearch(context),
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            // The navigation labels scale with system text. Reserve space for
            // the icons, project selector and caption buttons at their fixed sizes.
            final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
            const fixed = 510.0;
            final headerWidth = scale > 1
                ? fixed + (width - fixed) / scale
                : width;
            if (headerWidth >= 1024) {
              return _DesktopShell(
                currentTab: tab,
                tight: headerWidth < (usesWindowFrame ? 1280 : 1140),
              );
            }
            if (width >= 600) {
              return _TabletShell(currentTab: tab);
            }
            return _MobileShell(currentTab: tab);
          },
        ),
      ),
    );
  }
}

Widget _buildPageBody(AppRouteTab tab) {
  final page = switch (tab) {
    AppRouteTab.overview => const OverviewPage(
      key: ValueKey(AppRouteTab.overview),
    ),
    AppRouteTab.roadmap => const RoadmapPage(
      key: ValueKey(AppRouteTab.roadmap),
    ),
    AppRouteTab.plan => const PlanPage(key: ValueKey(AppRouteTab.plan)),
    AppRouteTab.programHub => const ProgramHubPage(
      key: ValueKey(AppRouteTab.programHub),
    ),
    AppRouteTab.settings => const SettingsPage(
      key: ValueKey(AppRouteTab.settings),
    ),
  };
  return AnimatedSwitcher(
    duration: const Duration(milliseconds: 140),
    transitionBuilder: waymarkTransitionBuilder,
    child: page,
  );
}

class _DesktopShell extends ConsumerWidget {
  const _DesktopShell({required this.currentTab, required this.tight});
  final AppRouteTab currentTab;
  final bool tight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final nav = ref.read(uiNavigationProvider.notifier);
    final pending = ref.watch(
      waymarkControllerProvider.select(
        (s) => s.store.tasks
            .where((t) => !t.done && t.programId == s.store.activeProgramId)
            .length,
      ),
    );
    Widget tab(AppRouteTab value) {
      final selected = currentTab == value;
      return InkWell(
        onTap: () => nav.setTab(value),
        child: Container(
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: tight ? 11 : 18),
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
              Text(
                value == AppRouteTab.programHub ? '项目管理' : value.label,
                style: TextStyle(
                  fontSize: 15,
                  color: selected ? wm.textPrimary : wm.textMuted,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
              if (value == AppRouteTab.plan && pending > 0)
                Text(
                  '  $pending',
                  style: TextStyle(color: wm.accent, fontSize: 12),
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: Column(
        children: [
          Material(
            color: wm.surface,
            child: SizedBox(
              height: usesWindowFrame ? 60 : 64,
              child: Padding(
                padding: EdgeInsets.only(
                  right: usesWindowFrame ? captionWidth : 30,
                ),
                child: Row(
                  children: [
                    WindowDragArea(
                      child: SizedBox(
                        height: double.infinity,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(width: tight ? 16 : 26),
                            const WaymarkLogo(),
                            const SizedBox(width: 10),
                            Text(
                              '途标 Waymark',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                                letterSpacing: -.5,
                                color: wm.textPrimary,
                              ),
                            ),
                            SizedBox(width: tight ? 12 : 22),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 22,
                      child: VerticalDivider(width: 1, color: wm.borderStrong),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: tight ? 145 : 210),
                      child: const ProgramSwitcherButton(compact: true),
                    ),
                    SizedBox(width: tight ? 12 : 32),
                    for (final t in [
                      AppRouteTab.overview,
                      AppRouteTab.roadmap,
                      AppRouteTab.plan,
                      AppRouteTab.programHub,
                    ])
                      tab(t),
                    const Expanded(
                      child: WindowDragArea(child: SizedBox.expand()),
                    ),
                    if (tight)
                      IconButton(
                        tooltip: '搜索 (Ctrl+K)',
                        onPressed: () => showCommandSearch(context),
                        icon: Icon(Icons.search, size: 20, color: wm.textMuted),
                      )
                    else
                      TextButton.icon(
                        onPressed: () => showCommandSearch(context),
                        style: TextButton.styleFrom(
                          foregroundColor: wm.textMuted,
                        ),
                        icon: const Icon(Icons.search, size: 20),
                        label: const Text(
                          '搜索   Ctrl K',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    const SizedBox(width: 8),
                    const _ThemeCycleIconButton(),
                    IconButton(
                      tooltip: '设置',
                      icon: Icon(
                        Icons.settings_outlined,
                        size: 21,
                        color: currentTab == AppRouteTab.settings
                            ? wm.accent
                            : wm.textMuted,
                      ),
                      onPressed: () => nav.setTab(AppRouteTab.settings),
                    ),
                    if (usesWindowFrame)
                      SizedBox(
                        height: 20,
                        child: VerticalDivider(width: 20, color: wm.border),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Divider(height: 1, color: wm.border),
          Expanded(child: _buildPageBody(currentTab)),
        ],
      ),
    );
  }
}

class _TabletShell extends ConsumerWidget {
  const _TabletShell({required this.currentTab});

  final AppRouteTab currentTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final railIndex = switch (currentTab) {
      AppRouteTab.overview => 0,
      AppRouteTab.roadmap => 1,
      AppRouteTab.plan => 2,
      AppRouteTab.programHub => 3,
      AppRouteTab.settings => 4,
    };

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            backgroundColor: wm.surface,
            selectedIndex: railIndex,
            labelType: NavigationRailLabelType.all,
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: WaymarkLogo(size: 34),
            ),
            scrollable: true,
            leadingAtTop: false,
            trailingAtBottom: true,
            trailing: const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: _ThemeCycleIconButton(),
            ),
            onDestinationSelected: (idx) {
              final target = switch (idx) {
                0 => AppRouteTab.overview,
                1 => AppRouteTab.roadmap,
                2 => AppRouteTab.plan,
                3 => AppRouteTab.programHub,
                _ => AppRouteTab.settings,
              };
              ref.read(uiNavigationProvider.notifier).setTab(target);
            },
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.space_dashboard_outlined),
                selectedIcon: Icon(Icons.space_dashboard_rounded),
                label: Text('总览'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.alt_route_outlined),
                selectedIcon: Icon(Icons.alt_route_rounded),
                label: Text('路线'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.checklist_rtl_outlined),
                selectedIcon: Icon(Icons.checklist_rtl_rounded),
                label: Text('计划'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.folder_special_outlined),
                selectedIcon: Icon(Icons.folder_special_rounded),
                label: Text('项目'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: Text('设置'),
              ),
            ],
          ),
          VerticalDivider(width: 1, color: wm.border),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 58,
                  padding: EdgeInsets.only(
                    left: 14,
                    right: usesWindowFrame ? captionWidth + 4 : 18,
                  ),
                  decoration: BoxDecoration(
                    color: wm.surface,
                    border: Border(bottom: BorderSide(color: wm.border)),
                  ),
                  child: Row(
                    children: [
                      const Flexible(
                        child: ProgramSwitcherButton(compact: true),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: WindowDragArea(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              currentTab.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: wm.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '全局搜索 (Ctrl+K)',
                        onPressed: () => showCommandSearch(context),
                        icon: const Icon(Icons.search_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(child: _buildPageBody(currentTab)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileShell extends ConsumerWidget {
  const _MobileShell({required this.currentTab});

  final AppRouteTab currentTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final bottomIdx = switch (currentTab) {
      AppRouteTab.overview => 0,
      AppRouteTab.roadmap => 1,
      AppRouteTab.plan => 2,
      _ => 0,
    };
    final secondary =
        currentTab == AppRouteTab.programHub ||
        currentTab == AppRouteTab.settings;
    void returnToOverview() =>
        ref.read(uiNavigationProvider.notifier).setTab(AppRouteTab.overview);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: wm.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 12,
        shape: Border(bottom: BorderSide(color: wm.border)),
        title: Row(
          children: [
            if (secondary) ...[
              IconButton(
                tooltip: '返回总览',
                onPressed: returnToOverview,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Flexible(
                child: Text(
                  currentTab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: wm.textPrimary,
                  ),
                ),
              ),
            ] else ...[
              const WaymarkLogo(size: 28),
              const SizedBox(width: 8),
              const Flexible(child: ProgramSwitcherButton(compact: true)),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: '全局搜索',
            onPressed: () => showCommandSearch(context),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: '设置',
            onPressed: () => ref
                .read(uiNavigationProvider.notifier)
                .setTab(AppRouteTab.settings),
            icon: Icon(
              Icons.settings_outlined,
              color: currentTab == AppRouteTab.settings ? wm.accent : null,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: PopScope(
        canPop: !secondary,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && secondary) returnToOverview();
        },
        child: _buildPageBody(currentTab),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: bottomIdx,
        onDestinationSelected: (idx) {
          final tab = switch (idx) {
            0 => AppRouteTab.overview,
            1 => AppRouteTab.roadmap,
            _ => AppRouteTab.plan,
          };
          ref.read(uiNavigationProvider.notifier).setTab(tab);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard_rounded),
            label: '总览',
          ),
          NavigationDestination(
            icon: Icon(Icons.alt_route_outlined),
            selectedIcon: Icon(Icons.alt_route_rounded),
            label: '路线',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_rtl_outlined),
            selectedIcon: Icon(Icons.checklist_rtl_rounded),
            label: '计划',
          ),
        ],
      ),
    );
  }
}

class _ThemeCycleIconButton extends ConsumerWidget {
  const _ThemeCycleIconButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final pref = ref.watch(
      waymarkControllerProvider.select((s) => s.store.settings.themePreference),
    );
    final icon = switch (pref) {
      AppThemePreference.system => Icons.contrast_rounded,
      AppThemePreference.light => Icons.light_mode_rounded,
      AppThemePreference.dark => Icons.dark_mode_rounded,
    };
    return IconButton(
      tooltip: '主题：${pref.label}（点击切换）',
      onPressed: () {
        final next = switch (pref) {
          AppThemePreference.system => AppThemePreference.light,
          AppThemePreference.light => AppThemePreference.dark,
          AppThemePreference.dark => AppThemePreference.system,
        };
        ref.read(waymarkControllerProvider.notifier).setThemePreference(next);
      },
      icon: Icon(icon, size: 19, color: wm.textMuted),
    );
  }
}
