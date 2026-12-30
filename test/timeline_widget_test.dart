import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/editor/editor_page.dart';
import 'package:mix_juice/editor/preview_button.dart';
import 'package:mix_juice/motion/button_settings.dart';
import 'package:mix_juice/motion/timeline.dart';
import 'package:mix_juice/presets/design.dart';
import 'dart:io';
import 'package:mix_juice/presets/storage.dart';

void main() {
  final button = find.byType(PreviewButton);
  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text).first;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('timeline $size x$scale edit exact ms and navigate',
          (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        addTearDown(t.view.reset);
        await t.pumpWidget(MaterialApp(
            home: MediaQuery(
                data: MediaQueryData(
                    size: size, textScaler: TextScaler.linear(scale)),
                child: const EditorPage())));
        final center = t.getCenter(button);
        await tap(t, 'タイムライン');
        expect(find.text('詳細編集済み'), findsNothing);
        for (final e in ['解除', 'キャンセル', '押下開始', 'クリック成立']) {
          await tap(t, e);
        }
        await tap(t, '＋追加');
        await tap(t, 'フラッシュ');
        await tap(t, '開始 0 ms');
        t.view.viewInsets = const FakeViewPadding(bottom: 210);
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextFormField), '5001');
        await t.pump();
        expect(find.text('0〜4880'), findsOneWidget);
        await t.enterText(find.byType(TextFormField), '81');
        await t.pump();
        await t.testTextInput.receiveAction(TextInputAction.done);
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        expect(find.text('開始 81 ms'), findsOneWidget);
        expect(t.getCenter(button), center);
        await tap(t, '削除');
        expect(find.text('開始 81 ms'), findsNothing);
        await tap(t, '取り消し');
        expect(find.text('開始 81 ms'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }
  testWidgets(
      'drag one operation and restore custom after undo redo, copy to simple',
      (t) async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = Storage(dir);
    final l = const Library().save('元', const Design());
    store.write(l);
    await t
        .pumpWidget(MaterialApp(home: EditorPage(initial: l, storage: store)));
    await tap(t, 'タイムライン');
    final bar = find.byType(ClipBar).first;
    await t.ensureVisible(bar);
    await t.pumpAndSettle();
    final g = await t.startGesture(t.getTopLeft(bar) + const Offset(12, 24));
    for (int i = 0; i < 4; i++) {
      await g.moveBy(const Offset(22, 0));
      await t.pump();
    }
    await g.up();
    await t.pumpAndSettle();
    expect(store.load().draft.timeline.custom!.first.start, greaterThan(0));
    await tap(t, '取り消し');
    expect(store.load().dirty, false);
    await tap(t, 'やり直し');
    expect(store.load().dirty, true);
    await tap(t, 'かんたん');
    await tap(t, '簡易版を複製して編集');
    await tap(t, '保存');
    expect(store.load().source!.design.timeline.custom, isNull);
    expect(store.load().items.last.design.timeline.custom, isNotNull);
  });
  testWidgets('ignore delayed release and reject ignored up even after finish',
      (t) async {
    const d = Design(
        bounce,
        defaults,
        Timeline(
            [ClipSpec('f', 'click', 'flash', 80, 120, 0, from: 60)], true));
    await t.pumpWidget(
        const MaterialApp(home: EditorPage(initial: Library([], null, d))));
    await t.tap(button);
    await t.pump();
    final g = await t.startGesture(t.getCenter(button));
    await t.pump(const Duration(milliseconds: 200));
    await g.up();
    await t.pump();
    expect(find.text('決定 1回'), findsOneWidget);
    await t.tap(button);
    await t.pump();
    expect(find.text('決定 2回'), findsOneWidget);
    await t.tap(find.byType(Switch));
    await t.pump();
    await t.tap(button);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.text('決定 4回'), findsOneWidget);
  });
  testWidgets(
      'press prelude, switch presets during repeat and compare locked timelines',
      (t) async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = Storage(dir);
    final l = Library.parse(
        jsonDecode(File('test/fixtures/phase3.json').readAsStringSync()));
    store.write(l);
    await t
        .pumpWidget(MaterialApp(home: EditorPage(initial: l, storage: store)));
    await tap(t, 'タイムライン');
    await tap(t, 'クリック成立');
    await tap(t, 'ループ');
    await t.ensureVisible(find.text('押下から再生'));
    await t.pumpAndSettle();
    await t.tap(find.text('押下から再生'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(t.widget<PreviewButton>(button).review!['scaleY'], 82);
    await t.pump(const Duration(milliseconds: 130));
    expect(t.widget<PreviewButton>(button).review!['flash'], 60);
    await t.tap(find.text('保存一覧'));
    await t.pumpAndSettle();
    await tap(t, '即時');
    expect(t.widget<PreviewButton>(button).review, isNull);
    expect(find.text('決定 0回'), findsOneWidget);
    await tap(t, '比較');
    await t.tap(find.descendant(
        of: find.byType(SimpleDialog), matching: find.text('即時')));
    await t.pumpAndSettle();
    await tap(t, '遅延');
    await tap(t, '外観をAに固定');
    await tap(t, 'B 遅延');
    expect(t.widget<PreviewButton>(button).timeline.custom!.last.start, 80);
    await tap(t, '比較を終了');
    expect(store.load().source!.name, '即時');
  });
  testWidgets('quarter speed, loop, direct touch and navigation stop review',
      (t) async {
    const d = Design(
        bounce,
        defaults,
        Timeline([
          ClipSpec('f', 'click', 'flash', 80, 120, 0, from: 60, curve: 'linear')
        ]));
    await t.pumpWidget(
        const MaterialApp(home: EditorPage(initial: Library([], null, d))));
    await tap(t, 'タイムライン');
    await tap(t, 'クリック成立');
    await tap(t, '0.25倍速');
    await tap(t, 'ループ');
    await t.ensureVisible(find.text('再生'));
    await t.pumpAndSettle();
    await t.tap(find.text('再生'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 320));
    expect(t.widget<PreviewButton>(button).review!['flash'], 60);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.text('決定 1回'), findsOneWidget);
    await t.ensureVisible(find.text('再生'));
    await t.pumpAndSettle();
    await t.tap(find.text('再生'));
    await t.pump();
    await t.tap(find.text('保存一覧'));
    await t.pumpAndSettle();
    expect(t.widget<PreviewButton>(button).review, isNull);
  });
}
