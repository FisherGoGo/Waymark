import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/progress_models.dart';
import 'providers/waymark_providers.dart';
import 'ui/shell/app_shell.dart';
import 'ui/shell/window_frame.dart';
import 'ui/theme/waymark_theme.dart';

class WaymarkApp extends ConsumerStatefulWidget {
  const WaymarkApp({super.key});

  @override
  ConsumerState<WaymarkApp> createState() => _WaymarkAppState();
}

class _WaymarkAppState extends ConsumerState<WaymarkApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onExitRequested: _requestExit);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<AppExitResponse> _requestExit() async {
    if (_exiting) return AppExitResponse.cancel;
    _exiting = true;
    try {
      await ref.read(repositoryProvider).flush();
      if (!mounted || !ref.read(waymarkControllerProvider).saveFailed) {
        return AppExitResponse.exit;
      }
      final overlay = _navigatorKey.currentState?.overlay;
      if (overlay == null) return AppExitResponse.cancel;
      final discard = await showDialog<bool>(
        context: overlay.context,
        builder: (context) => AlertDialog(
          title: const Text('还有更改未保存'),
          content: const Text('现在退出会丢失未保存的进度。可以先返回应用，在设置中导出完整档案。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('放弃更改并退出'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('返回应用'),
            ),
          ],
        ),
      );
      return discard == true ? AppExitResponse.exit : AppExitResponse.cancel;
    } finally {
      _exiting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final (pref, loaded) = ref.watch(
      waymarkControllerProvider.select(
        (s) => (s.store.settings.themePreference, s.isLoaded),
      ),
    );
    final themeMode = switch (pref) {
      AppThemePreference.system => ThemeMode.system,
      AppThemePreference.light => ThemeMode.light,
      AppThemePreference.dark => ThemeMode.dark,
    };

    return MaterialApp(
      navigatorKey: _navigatorKey,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('zh', 'CN')],
      title: '途标 · Waymark',
      debugShowCheckedModeBanner: false,
      theme: WaymarkTheme.buildTheme(Brightness.light),
      darkTheme: WaymarkTheme.buildTheme(Brightness.dark),
      themeMode: themeMode,
      home: const AppShell(),
      builder: (context, child) {
        final repository = ref.read(repositoryProvider);
        final notice = loaded ? repository.recoveryNotice : null;
        final content = usesWindowFrame ? WindowFrame(child: child!) : child!;
        if (notice == null && !usesWindowFrame) return content;
        // The recovery banner and native caption are above the Navigator.
        // Both contain tooltips that need a parent Overlay.
        return Overlay.wrap(
          child: notice == null
              ? content
              : StatefulBuilder(
                  builder: (context, refresh) => Column(
                    children: [
                      if (repository.recoveryNotice != null)
                        Material(
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxHeight:
                                            MediaQuery.sizeOf(context).height *
                                            .3,
                                      ),
                                      child: SingleChildScrollView(
                                        child: SelectableText(notice),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: '关闭提示',
                                    onPressed: () => refresh(
                                      () => repository.recoveryNotice = null,
                                    ),
                                    icon: const Icon(Icons.close),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Expanded(child: content),
                    ],
                  ),
                ),
        );
      },
    );
  }
}
