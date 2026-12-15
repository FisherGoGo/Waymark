import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:waymark/app.dart';
import 'package:waymark/data/example_program.dart';
import 'package:waymark/data/local_repository.dart';
import 'package:waymark/models/progress_models.dart';
import 'package:waymark/providers/waymark_providers.dart';

class _Memory extends LocalRepository {
  @override
  Future<WaymarkStore> loadOrCreateDefault() async => WaymarkStore(
    activeProgramId: exampleProgramId,
    programs: [buildExampleProgram()],
  );
  @override
  Future<bool> saveStore(WaymarkStore store) async => true;
}

Future<void> _launch(WidgetTester tester, Size size, {double scale = 1}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetViewInsets);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(_Memory())],
      child: const WaymarkApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Windows keeps navigation and caption controls apart with larger text',
    (tester) async {
      const channel = MethodChannel('waymark/window');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => false);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await _launch(tester, const Size(1024, 720), scale: 1.5);
        for (final width in [1024, 1200, 1440, 1920]) {
          tester.view.physicalSize = Size(width.toDouble(), 720);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'Width $width');
          expect(find.byTooltip('关闭窗口').hitTestable(), findsOneWidget);
          await _tap(tester, find.text('路线').first);
          expect(find.text('依赖图'), findsOneWidget);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
  testWidgets('Landscape navigation fits a short phone window', (tester) async {
    await _launch(tester, const Size(780, 360));
    await _tap(tester, find.text('设置').first);
    expect(find.text('外观主题'), findsOneWidget);
  });
  testWidgets('Study scales on narrow phones', (tester) async {
    await _launch(tester, const Size(320, 568), scale: 1.5);
    await _tap(tester, find.text('开始学习'));
    await _tap(tester, find.text('完成并继续'));
    await _tap(tester, find.text('已完成上一节 · 撤销'));
    await tester.scrollUntilVisible(
      find.byTooltip('添加本节资料'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, find.byTooltip('添加本节资料'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('保存'));
    expect(find.text('请输入有效的 http 或 https 地址'), findsOneWidget);
    await _tap(tester, find.text('取消'));
  });
  testWidgets('Settings with a large font on narrow phones', (tester) async {
    await _launch(tester, const Size(320, 568), scale: 1.5);
    await _tap(tester, find.byTooltip('设置'));
    await _tap(tester, find.text('粘贴 JSON'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('取消'));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('开始学习'), findsOneWidget);
  });
  testWidgets('Narrow phone project management returns to overview', (
    tester,
  ) async {
    await _launch(tester, const Size(320, 568), scale: 2);
    await _tap(tester, find.byTooltip('切换大项目 / 管理全部计划'));
    await _tap(tester, find.text('管理全部计划'));
    await _tap(tester, find.text('JSON 导入与校验'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('取消'));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('开始学习'), findsOneWidget);
  });
  testWidgets('Roadmap with a large font on narrow phones', (tester) async {
    await _launch(tester, const Size(320, 568), scale: 1.5);
    await _tap(tester, find.text('路线').last);
    await tester.scrollUntilVisible(
      find.text('观察光线'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await _tap(tester, find.text('观察光线'));
    expect(find.text('学习目录'), findsOneWidget);
    await _tap(tester, find.text('设为目标并查看路径'));
    await _tap(tester, find.byTooltip('适应画布'));
  });
  testWidgets('Custom tasks are accessible above the phone keyboard', (
    tester,
  ) async {
    await _launch(tester, const Size(320, 568), scale: 1.5);
    await _tap(tester, find.text('计划').last);
    await _tap(tester, find.text('添加任务').first);
    await _tap(tester, find.text('自定义待办'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '测试待办');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('添加到推进队列'));
    final ref = ProviderScope.containerOf(
      tester.element(find.byType(WaymarkApp)),
    );
    expect(
      ref.read(waymarkControllerProvider).store.tasks.single.title,
      '测试待办',
    );
  });
}
