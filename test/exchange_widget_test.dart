import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/editor/editor_page.dart';
import 'package:mix_juice/export/button_codec.dart';
import 'package:mix_juice/export/document_io.dart';
import 'package:mix_juice/export/exchange_pages.dart';
import 'package:mix_juice/presets/design.dart';
import 'package:mix_juice/presets/storage.dart';

class FakeIO extends DocumentIO {
  String clipboard = '', filename = '', text = '';
  bool fail = false, cancel = false;
  int reads = 0;
  @override
  Future<void> copy(String value) async {
    clipboard = value;
  }

  @override
  Future<String> paste() async {
    reads++;
    return clipboard;
  }

  @override
  Future<bool> save(String name, String value) async {
    if (fail) throw const FileSystemException();
    if (cancel) return false;
    filename = name;
    text = value;
    return true;
  }

  @override
  Future<Uint8List?> read() async {
    if (fail) throw const FileSystemException();
    return cancel ? null : utf8.encode(text);
  }
}

void main() {
  final sample = Library.parse(
      jsonDecode(File('test/fixtures/phase3.json').readAsStringSync()));
  final original =
      sample.open(sample.items.last).edit(sample.items.first.design);
  late FakeIO io;
  late Storage store;
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync();
    store = Storage(dir)..write(original);
    io = FakeIO();
  });
  tearDown(() => dir.deleteSync(recursive: true));
  Future<void> start(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(
        home: EditorPage(io: io, storage: store, initial: original)));
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> output(WidgetTester t) async {
    await tap(t, find.byType(PopupMenuButton<String>).first);
    await tap(t, find.text('出力'));
  }

  Future<void> input(WidgetTester t) async {
    await tap(t, find.text('保存一覧'));
    await tap(t, find.text('JSONを読み込む'));
  }

  testWidgets('macOS export scrollbar follows the active preview', (t) async {
    for (final design in [const Design(), const Design.hud()]) {
      await t.pumpWidget(MaterialApp(
          key: UniqueKey(),
          theme: ThemeData(platform: TargetPlatform.macOS),
          home: ExportPage(
              document: ButtonDocument('テスト', design),
              source: '標準見本',
              io: io)));
      for (final tab in ['レシピ', 'JSON', 'Unity C#']) {
        await tap(t, find.text(tab));
        final body = find.byKey(const ValueKey('export-body'));
        final scroll = find
            .descendant(of: body, matching: find.byType(SingleChildScrollView))
            .first;
        await t.drag(scroll, const Offset(0, -180));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        final state = t.state<ScrollableState>(find
            .descendant(of: scroll, matching: find.byType(Scrollable))
            .first);
        expect(state.position.pixels, greaterThan(0));
      }
    }
  });

  testWidgets('invalid color anchors the field and prevents output', (t) async {
    await start(t);
    await tap(t, find.text('外観'));
    final field = find.byType(TextFormField).first;
    await t.ensureVisible(field);
    await t.enterText(field, '#abc');
    await t.pump();
    await output(t);
    expect(find.text('塗りをRGB 6桁で入力してください'), findsOneWidget);
    expect(find.text('全文コピー'), findsNothing);
  });
  testWidgets('import cancellation leaves debounce active', (t) async {
    await start(t);
    await tap(t, find.text('かんたん'));
    await t.tap(find.byType(PopupMenuButton<String>).first);
    await t.pumpAndSettle();
    await tap(t, find.text('初期化'));
    await tap(t, find.text('破棄'));
    final slider = t.widget<Slider>(find.byType(Slider).first);
    slider.onChanged!(72);
    await t.pump();
    await t.tap(find.text('保存一覧'));
    await t.pump();
    await t.tap(find.text('JSONを読み込む'));
    await t.pumpAndSettle();
    await tap(t, find.text('キャンセル'));
    await t.pump(const Duration(milliseconds: 500));
    expect(store.load().draft.motion.pressScale, 72);
  });
  testWidgets('snapshot, saved output, cancellation and retry', (t) async {
    await start(t);
    await output(t);
    expect(find.text('編集中・保存版と差あり'), findsOneWidget);
    await tap(t, find.text('全文コピー'));
    expect(io.clipboard, contains('フラッシュ | 80 |'));
    io.cancel = true;
    await tap(t, find.text('ファイルに保存'));
    expect(find.text('ファイルに保存しました'), findsNothing);
    io.cancel = false;
    io.fail = true;
    await tap(t, find.text('ファイルに保存'));
    expect(find.textContaining('保存に失敗'), findsOneWidget);
    io.fail = false;
    await tap(t, find.text('ファイルに保存'));
    expect(io.text, io.clipboard);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('即時 *'), findsOneWidget);
    await tap(t, find.text('保存一覧'));
    await tap(t, find.byTooltip('即時の操作'));
    await tap(t, find.text('この案を出力'));
    await tap(t, find.text('JSON'));
    await tap(t, find.text('全文コピー'));
    expect(
        ButtonDocument.decode(io.clipboard).design.timeline.custom!.last.start,
        0);
    expect(store.backup.existsSync(), false);
  });
  testWidgets('invalid input, cancelled pick and import, no library writes',
      (t) async {
    await start(t);
    await input(t);
    expect(io.reads, 0);
    io.cancel = true;
    await tap(t, find.text('ファイルを選択'));
    io.cancel = false;
    io.text = store.file.readAsStringSync();
    await tap(t, find.text('ファイルを選択'));
    expect(find.textContaining('単一案の出力ファイル'), findsOneWidget);
    io.clipboard = File('test/fixtures/phase4_delay.json').readAsStringSync();
    await tap(t, find.text('JSONを貼り付け'));
    expect(io.reads, 1);
    await tap(t, find.text('キャンセル'));
    expect(dir.listSync().length, 1);
    expect(store.load().toJson(), original.toJson());
  });
  testWidgets('duplicate, storage failure and double add', (t) async {
    await start(t);
    await input(t);
    io.clipboard = File('test/fixtures/phase4_delay.json').readAsStringSync();
    await tap(t, find.text('JSONを貼り付け'));
    expect(find.text('遅延のコピー'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), '即時');
    await tap(t, find.text('追加'));
    expect(find.text('同じ名前が存在します'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), '再試行');
    final obstacle = Directory('${store.file.path}.tmp')..createSync();
    await tap(t, find.text('追加'));
    expect(store.load().toJson(), original.toJson());
    obstacle.deleteSync();
    final f = find.text('追加');
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.tap(f, warnIfMissed: false);
    await t.pumpAndSettle();
    final next = Storage(dir).load();
    expect(next.items.length, 3);
    expect(next.items.first.name, '再試行');
    expect(next.sourceId, original.sourceId);
    expect(next.draft.same(original.draft), true);
    expect(next.items.first.design.same(original.draft), true);
  });
  testWidgets('read only recovery still permits export', (t) async {
    store.blocked = true;
    await start(t);
    await output(t);
    await tap(t, find.text('全文コピー'));
    expect(io.clipboard, isNotEmpty);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('保存一覧'));
    expect(
        t
            .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, 'JSONを読み込む'))
            .onPressed,
        isNull);
  });
  testWidgets(
      'Unity draft and saved copy, invalid name, cancellation and retry',
      (t) async {
    await start(t);
    await output(t);
    await tap(t, find.text('Unity C#'));
    await t.enterText(find.byType(TextFormField), '0');
    await t.pumpAndSettle();
    expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, '全文コピー'))
            .onPressed,
        isNull);
    await t.enterText(find.byType(TextFormField), 'Trial');
    await t.pumpAndSettle();
    await tap(t, find.text('全文コピー'));
    expect(io.clipboard, contains('class MJTrial'));
    expect(io.clipboard, contains('"flash",80,'));
    io.cancel = true;
    await tap(t, find.text('ファイルに保存'));
    expect(find.text('ファイルに保存しました'), findsNothing);
    io.cancel = false;
    io.fail = true;
    await tap(t, find.text('ファイルに保存'));
    expect(find.textContaining('保存に失敗'), findsOneWidget);
    io.fail = false;
    await tap(t, find.text('ファイルに保存'));
    expect(io.filename, 'MJTrial.cs');
    expect(io.text, io.clipboard);
    await tap(t, find.text('導入手順'));
    await tap(t, find.text('全文コピー'));
    await tap(t, find.text('ファイルに保存'));
    expect(io.filename, 'MJTrial.setup.md');
    expect(io.text, io.clipboard);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('即時 *'), findsOneWidget);
    await tap(t, find.text('保存一覧'));
    await tap(t, find.byTooltip('即時の操作'));
    await tap(t, find.text('この案を出力'));
    await tap(t, find.text('Unity C#'));
    await tap(t, find.text('全文コピー'));
    expect(io.clipboard, contains('"flash",0,'));
    expect(store.backup.existsSync(), false);
  });
  testWidgets('Web export snapshot, retry and independent Unity name',
      (t) async {
    await start(t);
    await output(t);
    await tap(t, find.text('Web'));
    await t.enterText(find.byType(TextFormField), '3');
    await t.pumpAndSettle();
    expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'ファイルに保存'))
            .onPressed,
        isNull);
    await t.enterText(find.byType(TextFormField), 'Local');
    await t.pumpAndSettle();
    await tap(t, find.text('全文コピー'));
    expect(io.clipboard, startsWith('<!doctype html>'));
    expect(io.clipboard, contains('"startMs":80'));
    io.cancel = true;
    await tap(t, find.text('ファイルに保存'));
    expect(find.text('ファイルに保存しました'), findsNothing);
    io.cancel = false;
    io.fail = true;
    await tap(t, find.text('ファイルに保存'));
    expect(find.textContaining('保存に失敗'), findsOneWidget);
    io.fail = false;
    for (final (label, ext) in [
      ('試遊HTML', 'html'),
      ('組み込みJS', 'js'),
      ('導入手順', 'setup.md')
    ]) {
      await tap(t, find.text(label));
      await tap(t, find.text('全文コピー'));
      await tap(t, find.text('ファイルに保存'));
      expect(io.filename, 'MJLocal.$ext');
      expect(io.text, io.clipboard);
      expect(io.text, contains('MJLocal'));
    }
    await tap(t, find.text('Unity C#'));
    await tap(t, find.text('ファイルに保存'));
    expect(io.filename, startsWith('MJButton'));
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('即時 *'), findsOneWidget);
    await tap(t, find.text('保存一覧'));
    await tap(t, find.byTooltip('即時の操作'));
    await tap(t, find.text('この案を出力'));
    await tap(t, find.text('Web'));
    await tap(t, find.text('組み込みJS'));
    await tap(t, find.text('全文コピー'));
    expect(io.clipboard, isNot(contains('"startMs":80')));
    expect(store.backup.existsSync(), false);
  });
  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('export and add $size text $scale', (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        addTearDown(t.view.reset);
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await start(t);
        await output(t);
        for (final tab in ['レシピ', 'JSON']) {
          await tap(t, find.text(tab));
          final scroll = t.state<ScrollableState>(find
              .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable))
              .first);
          scroll.position.jumpTo(scroll.position.maxScrollExtent);
          await t.pumpAndSettle();
          expect(scroll.position.extentAfter, 0);
          expect(scroll.position.pixels, greaterThan(0));
          expect(find.text('ファイルに保存').hitTestable(), findsOneWidget);
          await tap(t, find.text('ファイルに保存'));
          expect(io.filename, 'MixJuice_即時.${tab == "JSON" ? "json" : "md"}');
        }
        await tap(t, find.text('Unity C#'));
        await t.tap(find.byType(TextFormField));
        t.view.viewInsets = const FakeViewPadding(bottom: 280);
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextFormField), 'TestButton');
        await t.pumpAndSettle();
        expect(find.text('MJTestButton.cs'), findsOneWidget);
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        for (final label in ['長い行を折り返す', '導入手順']) {
          await tap(t, find.text(label));
          final scroll = t.state<ScrollableState>(find
              .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable))
              .first);
          scroll.position.jumpTo(scroll.position.maxScrollExtent);
          await t.pumpAndSettle();
          expect(scroll.position.extentAfter, 0);
          expect(find.text('ファイルに保存').hitTestable(), findsOneWidget);
          await tap(t, find.text('ファイルに保存'));
          expect(io.filename, endsWith(label == '導入手順' ? '.setup.md' : '.cs'));
          scroll.position.jumpTo(0);
          await t.pumpAndSettle();
        }
        if (find.text('Web').hitTestable().evaluate().isEmpty) {
          await t.drag(
              find.descendant(
                  of: find.byType(ExportPage), matching: find.byType(ListView)),
              const Offset(-180, 0));
          await t.pumpAndSettle();
        }
        await tap(t, find.text('Web'));
        for (final label in ['試遊HTML', '組み込みJS', '導入手順']) {
          await tap(t, find.text(label));
          final scroll = t.state<ScrollableState>(find
              .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable))
              .first);
          scroll.position.jumpTo(scroll.position.maxScrollExtent);
          await t.pumpAndSettle();
          expect(scroll.position.extentAfter, 0);
          expect(find.text('ファイルに保存').hitTestable(), findsOneWidget);
          expect(find.text('全文コピー').hitTestable(), findsOneWidget);
          scroll.position.jumpTo(0);
          await t.pumpAndSettle();
        }
        await tap(t, find.text('JSON'));
        await tap(t, find.text('ファイルに保存'));
        await t.pageBack();
        await t.pumpAndSettle();
        await input(t);
        await tap(t, find.text('ファイルを選択'));
        await t.ensureVisible(find.byType(TextFormField));
        t.view.viewInsets = const FakeViewPadding(bottom: 200);
        await t.enterText(find.byType(TextFormField), '新案');
        await t.pumpAndSettle();
        await tap(t, find.text('追加'));
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        expect(store.load().items.first.name, '新案');
        expect(t.takeException(), isNull);
      });
    }
  }
}
