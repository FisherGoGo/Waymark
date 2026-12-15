import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'providers/waymark_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    final font = FontLoader('Waymark Han')
      ..addFont(rootBundle.load('assets/waymark-han.otf'));
    try {
      await font.load();
    } catch (e) {
      debugPrint('Chinese font unavailable: $e');
    }
  }
  final container = ProviderContainer();
  await container.read(waymarkControllerProvider.notifier).ensureLoaded();
  runApp(
    UncontrolledProviderScope(container: container, child: const WaymarkApp()),
  );
}
