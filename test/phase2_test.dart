import 'dart:convert';
import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/editor/editor_page.dart';
import 'package:mix_juice/editor/preview_button.dart';
import 'package:mix_juice/motion/button_motion.dart';
import 'package:mix_juice/motion/button_settings.dart';
import 'package:mix_juice/presets/design.dart';
import 'package:mix_juice/presets/storage.dart';

void main() {
  final json = File('test/fixtures/phase2.json').readAsStringSync();
  final example = Library.parse(jsonDecode(json));
  late Directory dir;
  late Storage store;
  setUp(() {
    dir = Directory.systemTemp.createTempSync();
    store = Storage(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));
  testWidgets(
      'preview background is temporary until applied and persists independently',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.reset);
    await t.pumpWidget(
        MaterialApp(home: EditorPage(storage: store, initial: example)));
    Color background() => t
        .widget<ColoredBox>(find.byKey(const ValueKey('previewBackground')))
        .color;
    Future<void> press(Finder f) async {
      await t.tap(f);
      await t.pumpAndSettle();
    }

    final picker = find.byTooltip('プレビューの背景色');
    await press(picker);
    await press(find.byTooltip('#FFFFFF'));
    expect(background(), Colors.white);
    expect(store.file.existsSync(), false);
    await press(find.text('キャンセル'));
    expect(background(), const Color(0xff172036));
    await press(picker);
    await t.enterText(find.byType(TextField), 'bad');
    await t.pump();
    expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, '適用'))
            .onPressed,
        isNull);
    await t.enterText(find.byType(TextField), 'abcdef');
    await t.pump();
    expect(background(), const Color(0xffabcdef));
    await press(find.text('適用'));
    final restored = store.load();
    expect(restored.draft.same(example.draft.change('background', '#ABCDEF')),
        true);
    expect(restored.source!.design.appearance['background'], '#172036');
    expect(find.text('決定 0回'), findsOneWidget);
  });
  test(
      'shadow independent of scale, hold, release, cancellation and interruption',
      () {
    Duration ms(int n) => Duration(milliseconds: n);
    final m = ButtonMotion();
    double depth(int t) => m.sample(ms(t)).depth;
    final fixed = Parameter.pressScale.update(bounce, 100);
    expect(depth(0), 0);
    m.press(ms(0), fixed);
    expect(m.sample(ms(30)).active, isTrue);
    expect(depth(30), .75);
    expect(depth(60), 1);
    expect(depth(500), 1);
    expect(shadowFactor(depth(500), 25), .25);
    expect(shadowFactor(1, 0), 0);
    expect(shadowFactor(1, 100), 1);
    m.release(ms(500));
    expect(depth(545), .25);
    m.press(ms(545), fixed);
    expect(depth(545), .25);
    expect(depth(575), .8125);
    m.release(ms(575), inside: false);
    expect(depth(620), .203125);
    expect(depth(665), 0);
    m.press(ms(700), Parameter.pressMs.update(fixed, 0));
    expect(depth(700), 1);
    m.release(ms(700));
    expect(depth(790), 0);
    m.reset();
    expect(depth(800), 0);
  });
  test('round trip, protected samples, independent copies, rename and delete',
      () {
    expect(store.load().items, isEmpty);
    expect(store.file.existsSync(), isFalse);
    store.write(example);
    final l = store.load();
    final migrated = l.toJson();
    expect(migrated.remove('schemaVersion'), 3);
    for (final entry in [...migrated['presets'], migrated['draft']]) {
      expect(entry.remove('kind'), 'button');
      expect(entry.remove('timeline'),
          {'mode': 'simple', 'retrigger': 'restart', 'clips': []});
    }
    expect({...migrated, 'schemaVersion': 1}, jsonDecode(json));
    expect(l.dirty, isTrue);
    expect(l.open(standards.first).sourceId, isNull);
    expect(() => l.save('x', l.draft, replace: standards.first),
        throwsFormatException);
    for (final n in [' ', 'a\nb', ' 石板 ', '弾む', 'a' * 33]) {
      expect(l.error(n), isNotNull);
    }
    final copied = l.save(l.copyName('石板'), l.items.last.design, select: false);
    expect(copied.sourceId, l.sourceId);
    final copy = copied.items.first;
    final renamed =
        copied.save('別案', copy.design, replace: copy, select: false);
    expect(renamed.items.first.id, copy.id);
    final changed = renamed.save('別案', copy.design.change('width', 240),
        replace: renamed.items.first);
    expect(changed.items.last.design.appearance['width'], 176);
    final removed = changed.remove(changed.source!);
    expect(removed.sourceId, isNull);
    expect(removed.draft.appearance['width'], 240);
  });
  test('invalid shape, version and id are rejected', () {
    for (final key in ['width', 'text', 'shadow']) {
      final Json j = jsonDecode(json);
      j['draft']['appearance'][key] = -1;
      expect(() => Library.parse(j), throwsFormatException);
    }
    final Json j = jsonDecode(json);
    j['presets'][0]['id'] = '1';
    expect(() => Library.parse(j), throwsFormatException);
    store.file.writeAsStringSync('{"schemaVersion":4}');
    store.load();
    expect(store.blocked, isTrue);
    expect(() => store.write(example), throwsStateError);
    expect(store.file.readAsStringSync(), '{"schemaVersion":4}');
  });
  test('failed write preserves previous file, corruption restores backup', () {
    store.write(example);
    final obstacle = Directory('${store.file.path}.tmp')..createSync();
    expect(() => store.write(const Library()),
        throwsA(isA<FileSystemException>()));
    obstacle.deleteSync();
    expect(store.load().dirty, isTrue);
    store.write(const Library());
    store.file.writeAsStringSync('{');
    expect(store.load().toJson(), example.toJson());
    expect(store.warning, isNotNull);
    expect(dir.listSync().any((f) => f.path.contains('.broken-')), isTrue);
  });
  test('no recovery without a valid backup, even on restart', () {
    store.file.writeAsStringSync('broken');
    store.load();
    expect(store.blocked, isTrue);
    final next = Storage(dir)..load();
    expect(next.blocked, isTrue);
  });
  final button = find.byType(PreviewButton);
  PreviewButton preview(WidgetTester t) => t.widget<PreviewButton>(button);
  Future<void> tap(WidgetTester t, String s) async {
    await t.tap(find.text(s));
    await t.pumpAndSettle();
  }

  testWidgets('save, duplicate, open, overwrite, recover separate draft',
      (t) async {
    await t.pumpWidget(MaterialApp(home: EditorPage(storage: store)));
    await t.tap(find.byTooltip('保存'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), ' 石板 ');
    await tap(t, '保存');
    await tap(t, '保存一覧');
    await t.tap(find.byTooltip('石板の操作'));
    await t.pumpAndSettle();
    await tap(t, '複製');
    await t.enterText(find.byType(TextFormField), 'キャンディ');
    await tap(t, '保存');
    expect(store.load().source!.name, '石板');
    await tap(t, 'キャンディ');
    await tap(t, '控えめ');
    await t.tap(find.byTooltip('保存'));
    await t.pumpAndSettle();
    await tap(t, '外観');
    await t.ensureVisible(find.text('光沢'));
    await tap(t, '光沢');
    await t.pumpWidget(const SizedBox());
    final restored = Storage(dir).load();
    await t.pumpWidget(
        MaterialApp(home: EditorPage(storage: store, initial: restored)));
    expect(preview(t).appearance['gloss'], true);
    expect(restored.source!.design.appearance['gloss'], false);
    expect(restored.source!.design.motion, subtle);
    expect(restored.items.last.design.motion, bounce);
  });
  testWidgets('freeze dimensions until release, failed save and retry',
      (t) async {
    await t.pumpWidget(MaterialApp(home: EditorPage(storage: store)));
    await tap(t, '外観');
    final g = await t.startGesture(t.getCenter(button));
    final width = t.widget<Slider>(find.byKey(const ValueKey('width')));
    width.onChanged!(120);
    await t.pump();
    expect(preview(t).appearance['width'], 176);
    final obstacle = Directory('${store.file.path}.tmp')..createSync();
    await t.pump(const Duration(milliseconds: 400));
    await g.up();
    await t.pumpAndSettle();
    expect(preview(t).appearance['width'], 120);
    expect(find.text('決定 1回'), findsOneWidget);
    obstacle.deleteSync();
    await t.tap(find.byTooltip('再試行'));
    await t.pumpAndSettle();
    expect(store.load().draft.appearance['width'], 120);
  });
  testWidgets('debounce, explicit save, independent resets and deletion',
      (t) async {
    await t.pumpWidget(
        MaterialApp(home: EditorPage(storage: store, initial: example)));
    final slider =
        t.widget<Slider>(find.byKey(const ValueKey(Parameter.pressScale)));
    slider.onChanged!(75);
    slider.onChanged!(80);
    await t.pump(const Duration(milliseconds: 399));
    expect(store.file.existsSync(), isFalse);
    await t.pump(const Duration(milliseconds: 1));
    expect(store.load().draft.motion.pressScale, 80);
    slider.onChanged!(90);
    await t.pump();
    await t.tap(find.byTooltip('保存'));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
    expect(store.load().source!.design.motion.pressScale, 90);
    await tap(t, '外観');
    await tap(t, '外観を戻す');
    expect(preview(t).appearance, defaults);
    expect(preview(t).settings.pressScale, 90);
    await tap(t, '動き');
    await t.ensureVisible(find.text('動きを戻す'));
    await tap(t, '動きを戻す');
    expect(preview(t).settings, bounce);
    await tap(t, '保存一覧');
    for (final action in ['キャンセル', '削除']) {
      await t.tap(find.byTooltip('キャンディの操作'));
      await t.pumpAndSettle();
      await tap(t, '削除');
      await tap(t, action);
      expect(store.load().items.length, action == '削除' ? 1 : 2);
    }
    expect(store.load().sourceId, isNull);
  });
  testWidgets('compare snapshots, cancel held pointer, lock and return',
      (t) async {
    store.write(example);
    await t.pumpWidget(
        MaterialApp(home: EditorPage(storage: store, initial: example)));
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    await tap(t, '比較');
    await tap(t, '石板');
    await tap(t, 'キャンディ');
    final g = await t.startGesture(t.getCenter(button));
    await tap(t, 'B キャンディ');
    await g.up();
    await t.pumpAndSettle();
    expect(find.text('決定 0回'), findsOneWidget);
    expect(preview(t).appearance['shadowOpacity'], 15);
    await t.ensureVisible(find.text('外観をAに固定'));
    await tap(t, '外観をAに固定');
    expect(preview(t).appearance['shadowOpacity'], 40);
    expect(preview(t).settings.peakScale, 120);
    await tap(t, '比較を終了');
    expect(preview(t).effects, isFalse);
    expect(find.text('決定 1回'), findsOneWidget);
    expect(preview(t).appearance['gloss'], isTrue);
    expect(store.load().toJson(), example.toJson());
  });
  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('max dimensions $size x$scale', (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        addTearDown(t.view.reset);
        final d = Design(Parameter.peakScale.update(bounce, 130), {
          ...defaults,
          'width': 240,
          'height': 96,
          'shadow': true,
          'shadowBlur': 20,
          'shadowX': 16,
          'shadowY': -16,
          'gloss': true
        });
        await t.pumpWidget(MaterialApp(
            home: MediaQuery(
                data: MediaQueryData(
                    size: size, textScaler: TextScaler.linear(scale)),
                child: EditorPage(initial: Library([], null, d)))));
        final z = preview(t).zoom;
        expect(z * 344 * 1.3, lessThanOrEqualTo(size.width));
        expect(t.getSize(button).height, greaterThanOrEqualTo(48));
        await t.tap(button);
        await t.pump(const Duration(milliseconds: 90));
        expect(
            t
                .widget<Transform>(find.descendant(
                    of: button, matching: find.byType(Transform)))
                .transform
                .storage[0],
            closeTo(1.3, .0001));
        await tap(t, '外観');
        final last = find.byKey(const ValueKey('shadowRestPercent'));
        await t.ensureVisible(last);
        await t.pumpAndSettle();
        expect(last.hitTestable(), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }
}
