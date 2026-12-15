import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/waymark_theme.dart';

bool get usesWindowFrame =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

const _window = MethodChannel('waymark/window');
const captionWidth = 138.0;

class WindowDragArea extends StatelessWidget {
  const WindowDragArea({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!usesWindowFrame) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) => _window.invokeMethod<void>('drag'),
      onDoubleTap: () => _window.invokeMethod<void>('toggle'),
      onSecondaryTap: () => _window.invokeMethod<void>('menu'),
      child: child,
    );
  }
}

/// Keep the system actions accessible above the navigator, including dialogs.
class WindowFrame extends StatefulWidget {
  const WindowFrame({super.key, required this.child});
  final Widget child;
  @override
  State<WindowFrame> createState() => _WindowFrameState();
}

class _WindowFrameState extends State<WindowFrame> {
  bool maximized = false;
  @override
  void initState() {
    super.initState();
    _window.setMethodCallHandler((call) async {
      if (call.method == 'maximized' && mounted) {
        setState(() => maximized = call.arguments as bool);
      }
    });
    _window.invokeMethod<bool>('isMaximized').then((value) {
      if (mounted && value != null) setState(() => maximized = value);
    });
  }

  @override
  void dispose() {
    _window.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 600;
    final height = narrow
        ? 36.0
        : width < 1024
        ? 58.0
        : 60.0;
    Widget button(String label, String command, IconData icon) {
      final close = command == 'close';
      return Tooltip(
        message: label,
        child: TextButton(
          style: ButtonStyle(
            visualDensity: VisualDensity.standard,
            minimumSize: const WidgetStatePropertyAll(Size.zero),
            fixedSize: WidgetStatePropertyAll(Size(captionWidth / 3, height)),
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            shape: const WidgetStatePropertyAll(LinearBorder()),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  close &&
                      (states.contains(WidgetState.hovered) ||
                          states.contains(WidgetState.pressed))
                  ? Colors.white
                  : wm.textPrimary,
            ),
            overlayColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.hovered) ||
                      states.contains(WidgetState.pressed)
                  ? (close ? const Color(0xffc42b1c) : wm.hover)
                  : null,
            ),
          ),
          onPressed: () => _window.invokeMethod<void>(command),
          child: Icon(icon, size: 14),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: EdgeInsets.only(top: narrow ? height : 0),
          child: widget.child,
        ),
        Positioned(
          top: 0,
          right: 0,
          left: narrow ? 0 : null,
          height: height,
          child: Material(
            color: wm.surface,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (narrow)
                  Expanded(
                    child: WindowDragArea(
                      child: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 14),
                        child: Text(
                          'Waymark',
                          style: TextStyle(fontSize: 13, color: wm.textMuted),
                        ),
                      ),
                    ),
                  ),
                button('最小化', 'minimize', Icons.remove),
                button(
                  maximized ? '还原' : '最大化',
                  'toggle',
                  maximized ? Icons.filter_none_outlined : Icons.crop_square,
                ),
                button('关闭窗口', 'close', Icons.close),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
