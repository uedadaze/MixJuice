import 'dart:ui' show SemanticsAction;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/editor/editor_page.dart';
import 'package:mix_juice/editor/preview_button.dart';
import 'package:mix_juice/main.dart';
import 'package:mix_juice/motion/button_settings.dart';

void main() {
  final button = find.byType(PreviewButton);
  double scale(WidgetTester t) => t
      .widget<Transform>(
          find.descendant(of: button, matching: find.byType(Transform)))
      .transform
      .storage[0];
  void count(int n) => expect(find.text('決定 $n回'), findsOneWidget);
  testWidgets('ten rapid taps, outside release and accessible tap', (t) async {
    await t.pumpWidget(const MixJuiceApp());
    for (var i = 0; i < 10; i++) {
      await t.tap(button);
      await t.pump(const Duration(milliseconds: 35));
    }
    final g = await t.startGesture(t.getCenter(button));
    await g.moveTo(t.getBottomRight(button));
    await g.up();
    await t.pumpAndSettle();
    count(10);
    expect(scale(t), 1);
    final node = t.getSemantics(find.bySemanticsLabel('決定'));
    t.binding.renderViews.first.owner!.semanticsOwner!
        .performAction(node.id, SemanticsAction.tap);
    await t.pumpAndSettle();
    count(11);
  });
  testWidgets('fixed bounds, entry and re-entry, cancel', (t) async {
    await t.pumpWidget(const MixJuiceApp());
    final r = t.getRect(button);
    expect(r.size, const Size(176, 64));
    final g = await t.startGesture(r.topLeft);
    await t.pump(const Duration(seconds: 1));
    expect(scale(t), closeTo(.88, .0001));
    await g.moveTo(r.bottomRight);
    await g.moveTo(r.topLeft);
    await g.up();
    await t.pump();
    count(1);
    await t.pump(const Duration(milliseconds: 90));
    expect(scale(t), closeTo(1.1, .0001));
    for (final pos in [r.centerRight, r.bottomCenter]) {
      final outside = await t.startGesture(pos);
      await outside.moveTo(r.center);
      await outside.up();
      final inside = await t.startGesture(r.center);
      await inside.moveTo(pos);
      await inside.up();
    }
    await (await t.startGesture(r.center)).cancel();
    await t.pumpAndSettle();
    count(1);
    expect(scale(t), 1);
  });
  testWidgets('secondary pointer, settings snapshot and effects toggle',
      (t) async {
    await t.pumpWidget(const MixJuiceApp());
    final c = t.getCenter(button);
    final first = await t.startGesture(c);
    final other = await t.startGesture(c);
    await t.tap(find.text('控えめ'));
    await t.pumpAndSettle();
    expect(scale(t), closeTo(.88, .0001));
    await first.up();
    await other.up();
    await t.pumpAndSettle();
    count(1);
    final held = await t.startGesture(c);
    await t.pumpAndSettle();
    expect(scale(t), closeTo(.96, .0001));
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(scale(t), 1);
    }
    await held.up();
    await t.pump(const Duration(milliseconds: 45));
    count(2);
    expect(scale(t), 1);
  });
  testWidgets('reset and lifecycle discard earlier touches', (t) async {
    await t.pumpWidget(const MixJuiceApp());
    await t.tap(button);
    await t.pumpAndSettle();
    final c = t.getCenter(button);
    final g = await t.startGesture(c);
    await t.pumpAndSettle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await g.up();
    await t.pumpAndSettle();
    count(1);
    expect(scale(t), 1);
    await t.tap(find.text('控えめ'));
    await t.pumpAndSettle();
    final old = await t.startGesture(c);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('初期化'));
    await t.pumpAndSettle();
    await t.tap(find.text('破棄'));
    await t.pumpAndSettle();
    await old.up();
    await t.pump();
    count(0);
    expect(t.widget<PreviewButton>(button).settings, bounce);
  });
  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    for (final factor in [1.0, 1.3]) {
      testWidgets('$size text $factor: scroll, edit while disabled, reset',
          (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        addTearDown(t.view.reset);
        await t.pumpWidget(MaterialApp(
            home: MediaQuery(
                data: MediaQueryData(
                    size: size, textScaler: TextScaler.linear(factor)),
                child: const EditorPage())));
        final center = t.getCenter(button);
        await t.tap(find.byType(Switch));
        await t.pumpAndSettle();
        for (final p in Parameter.values) {
          final slider = find.byKey(ValueKey(p));
          await t.ensureVisible(slider);
          await t.pumpAndSettle();
          expect(slider.hitTestable(), findsOneWidget);
          await t.tap(slider);
          await t.pumpAndSettle();
          expect(p.read(t.widget<PreviewButton>(button).settings),
              (p.max + p.min) ~/ 2);
          expect(t.getCenter(button), center);
        }
        expect(find.text('カスタム'), findsOneWidget);
        await t.tap(button);
        await t.pumpAndSettle();
        count(1);
        await t.tap(find.byType(PopupMenuButton<String>));
        await t.pumpAndSettle();
        await t.tap(find.text('初期化'));
        await t.pumpAndSettle();
        await t.tap(find.text('破棄'));
        await t.pumpAndSettle();
        count(0);
        expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
        expect(t.takeException(), isNull);
      });
    }
  }
}
