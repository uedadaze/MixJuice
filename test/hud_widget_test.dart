import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/editor/editor_page.dart';
import 'package:mix_juice/hud/preview.dart';
import 'package:mix_juice/hud/settings.dart';
import 'package:mix_juice/presets/design.dart';
import 'package:mix_juice/presets/storage.dart';
import 'package:mix_juice/export/document_io.dart';
import 'package:mix_juice/export/button_codec.dart';

class CountingStorage extends Storage {
  CountingStorage(super.dir);
  int writes = 0;
  @override
  void write(Library value) {
    writes++;
    super.write(value);
  }
}

class Exchange extends DocumentIO {
  String value = '';
  @override
  Future<String> paste() async => value;
  @override
  Future<void> copy(String text) async {
    value = text;
  }
}

void main() {
  late Directory dir;
  late CountingStorage store;
  const d = Design.hud();
  const initial = Library([], null, d);
  final hud = find.byType(HudPreview);
  HudPreview view(WidgetTester t) => t.widget<HudPreview>(hud.first);
  setUp(() {
    dir = Directory.systemTemp.createTempSync();
    store = CountingStorage(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));
  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text).last;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> start(WidgetTester t, [Library l = initial]) async {
    await t
        .pumpWidget(MaterialApp(home: EditorPage(initial: l, storage: store)));
  }

  testWidgets('new HUD, hit, recover and reset during score rise', (t) async {
    await start(t, const Library());
    await t.tap(find.byType(PopupMenuButton<String>).first);
    await t.pumpAndSettle();
    await tap(t, '新規');
    await tap(t, 'HP・スコア');
    expect(find.text('100 / 100'), findsOneWidget);
    expect(find.text('SCORE'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('被弾 −20'));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(view(t).state.hp, 40);
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('回復 ＋10'));
      await t.pump();
    }
    expect(view(t).state.hp, 70);
    expect(view(t).state.back(view(t).time), 70);
    await t.tap(find.text('加点 ＋100'));
    await t.pump(const Duration(milliseconds: 60));
    expect(view(t).state.peak(view(t).time), 120);
    await tap(t, 'リセット');
    expect(view(t).state.score, 0);
    expect(view(t).state.counts, isEmpty);
    expect(store.load().draft.kind, 'hud');
  });
  testWidgets('100 manual inputs, lifecycle, off, no config writes', (t) async {
    await start(t);
    for (var i = 0; i < 100; i++) {
      await t.tap(find.text('加点 ＋100'));
      await t.pump(const Duration(milliseconds: 5));
    }
    expect(view(t).state.score, 10000);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('10,000'), findsOneWidget);
    await t.tap(find.byType(Switch).first);
    await t.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await t.tap(find.text('被弾 −20'));
      await t.pump();
    }
    expect(find.text('低HP'), findsOneWidget);
    expect(view(t).state.back(view(t).time), 20);
    expect(store.writes, 0);
  });
  testWidgets('A/B synchronized manual inputs and review preserve draft',
      (t) async {
    final l = initial.save('余韻', d).save(
        '即応',
        Design.hud(d.hud!
            .change('hp', 'delayMs', 0)
            .change('hp', 'maxHp', 200)
            .change('hp', 'initialHp', 200)
            .change('gauge', 'front', '#ABCDEF')));
    await start(t, l);
    await tap(t, '被弾 −20');
    await tap(t, '比較');
    await tap(t, '余韻');
    await tap(t, '即応');
    await tap(t, '被弾 −20');
    expect(view(t).state.hp, 80);
    await tap(t, 'B 即応');
    expect(view(t).state.hp, 180);
    await tap(t, '外観をAに固定');
    expect(view(t).state.color('gauge'), '#46D6A2');
    await tap(t, '最大・初期値をAに固定');
    expect(view(t).state.hp, 80);
    await tap(t, '詳細試用');
    await tap(t, '時刻 0 ms');
    await t.enterText(find.byType(TextFormField), '100');
    await tap(t, '確定');
    expect(view(t).time, 100);
    expect(view(t).state.hp, 40);
    await tap(t, 'A 余韻');
    expect(view(t).time, 100);
    expect(view(t).state.back(100), 100);
    await tap(t, '比較を終了');
    expect(view(t).state.hp, 180);
    expect(store.writes, 0);
  });
  testWidgets('HUD import cancellation, failure and independent copy',
      (t) async {
    final io = Exchange()..value = const ButtonDocument('試験', d).encode();
    await t.pumpWidget(MaterialApp(
        home: EditorPage(initial: const Library(), storage: store, io: io)));
    await tap(t, '保存一覧');
    await tap(t, 'JSONを読み込む');
    await tap(t, 'JSONを貼り付け');
    await tap(t, 'キャンセル');
    expect(store.writes, 0);
    await tap(t, 'JSONを読み込む');
    await tap(t, 'JSONを貼り付け');
    final obstacle = Directory('${store.file.path}.tmp')..createSync();
    await tap(t, '追加');
    expect(store.file.existsSync(), false);
    obstacle.deleteSync();
    await tap(t, '追加');
    expect(store.load().draft.kind, 'button');
    expect(store.load().items.single.design.kind, 'hud');
  });
  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('max digits, labels, hidden recovery, fields $size x$scale',
          (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        addTearDown(t.view.reset);
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        var h = const HudSettings()
            .change('hp', 'maxHp', 999999)
            .change('hp', 'initialHp', 999999)
            .change('score', 'initialScore', 999999999)
            .change('hpLabel', 'text', '長' * 16)
            .change('scoreLabel', 'text', '得' * 16)
            .change('scoreValue', 'size', 48)
            .change('hpValue', 'size', 48)
            .change('panel', 'width', 160);
        await start(t, Library([], null, Design.hud(h)));
        expect(find.text('999,999,999'), findsOneWidget);
        expect(find.text('999999 / 999999'), findsOneWidget);
        await tap(t, '動きを戻す');
        await tap(t, 'スコア');
        await tap(t, 'しきい値　1000');
        t.view.viewInsets = const FakeViewPadding(bottom: 200);
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextFormField), '1200');
        await t.testTextInput.receiveAction(TextInputAction.done);
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        expect(store.load().draft.hud!.score['threshold'], 1200);
        await tap(t, 'イベント');
        await tap(t, '複製');
        await tap(t, '取り消し');
        await tap(t, '外観');
        await t.ensureVisible(find.byKey(const ValueKey('panel.borderWidth')));
        await t.pumpAndSettle();
        expect(find.text('被弾 −20').hitTestable(), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        for (final key in elements.keys) {
          h = h.change(key, 'visible', false);
        }
        await start(t, Library([], null, Design.hud(h)));
        expect(find.textContaining('表示する要素'), findsOneWidget);
        await tap(t, '外観');
        await tap(t, '外観を戻す');
        expect(find.text('999,999,999'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }
}
