import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:waymark/app.dart';
import 'package:waymark/data/example_program.dart';
import 'package:waymark/data/local_repository.dart';
import 'package:waymark/models/progress_models.dart';
import 'package:waymark/providers/waymark_providers.dart';
import 'package:waymark/ui/pages/program_hub/markdown_import_dialog.dart';

class _Archive extends LocalRepository {
  final ready = Completer<void>();
  final pending = Completer<void>();
  bool writable = true;

  @override
  Future<WaymarkStore> loadOrCreateDefault() async {
    await ready.future;
    return WaymarkStore(
      activeProgramId: exampleProgramId,
      programs: [buildExampleProgram()],
    );
  }

  @override
  Future<bool> saveStore(WaymarkStore store) async => writable;

  @override
  Future<void> flush() => pending.future;
}

Future<ProviderContainer> _launch(WidgetTester tester, _Archive repo) async {
  final container = ProviderContainer(
    overrides: [repositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const WaymarkApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets(
    'A recovery warning appears after delayed loading and can be closed',
    (tester) async {
      final repo = _Archive();
      await _launch(tester, repo);
      repo.recoveryNotice = '请检查备份';
      repo.ready.complete();
      await tester.pumpAndSettle();
      expect(find.text('请检查备份'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭提示'));
      await tester.pumpAndSettle();
      expect(find.text('请检查备份'), findsNothing);
    },
  );

  testWidgets('A close request waits for the pending archive write', (
    tester,
  ) async {
    final repo = _Archive()..ready.complete();
    await _launch(tester, repo);
    AppExitResponse? response;
    final exit = tester.binding.handleRequestAppExit().then(
      (r) => response = r,
    );
    await tester.pump();
    expect(response, isNull);
    repo.pending.complete();
    await tester.pump();
    expect(await exit, AppExitResponse.exit);
  });

  testWidgets('Failed writes allow the user to return and export before exit', (
    tester,
  ) async {
    final repo = _Archive()
      ..ready.complete()
      ..pending.complete()
      ..writable = false;
    final container = await _launch(tester, repo);
    await container.read(waymarkControllerProvider.notifier).persist();
    await tester.pumpAndSettle();
    final exit = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();
    await tester.tap(find.text('返回应用'));
    await tester.pumpAndSettle();
    expect(await exit, AppExitResponse.cancel);
    final retry = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();
    await tester.tap(find.text('放弃更改并退出'));
    await tester.pumpAndSettle();
    expect(await retry, AppExitResponse.exit);
  });

  testWidgets(
    'A small phone can correct a cycle and import with the keyboard open',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      final container = await _launch(tester, _Archive()..ready.complete());
      unawaited(showMarkdownImportDialog(tester.element(find.text('开始学习'))));
      await tester.pumpAndSettle();
      final editor = find.byType(TextField).last;
      await tester.ensureVisible(editor);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      await tester.enterText(
        editor,
        '# 练习\n## A\n> 前置：B\n- 第一节\n## B\n> 前置：A\n- 第二节',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('前置关系成环'), findsOneWidget);
      final submit = find.widgetWithText(FilledButton, '导入并激活');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(editor, '# 练习\n## A\n- 第一节\n## B\n> 前置：A\n- 第二节');
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      final current = container
          .read(waymarkControllerProvider)
          .store
          .activeProgram;
      expect(current.stages.single.name, '练习');
      expect(current.allItems.last.prerequisites, [current.allItems.first.id]);
    },
  );
}
