import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/export/button_codec.dart';
import 'package:mix_juice/export/recipe_writer.dart';
import 'package:mix_juice/motion/button_settings.dart';
import 'package:mix_juice/motion/timeline.dart';
import 'package:mix_juice/presets/design.dart';
import 'package:mix_juice/presets/storage.dart';

void main() {
  final library = Library.parse(
      jsonDecode(File('test/fixtures/phase3.json').readAsStringSync()));
  final original = library.items.firstWhere((p) => p.id == '2');
  final delay = ButtonDocument(original.name, original.design);
  test('golden documents and full example from spec', () {
    final spec = File('docs/MixJuice_Phase4.md')
        .readAsStringSync()
        .split('```json')
        .last
        .split('```')
        .first;
    expect(
        ButtonDocument.decode(spec).design.toJson(), original.design.toJson());
    final md = recipe(delay);
    expect(md, File('test/fixtures/phase4_delay.md').readAsStringSync());
    expect(delay.encode(),
        File('test/fixtures/phase4_delay.json').readAsStringSync());
    expect(md, contains('2.70158'));
    expect(md, contains('外側解除'));
    expect(md, contains('フラッシュ | 80 | 120 | 200'));
    for (final text in [md, delay.encode()]) {
      expect(text.endsWith('\n'), true);
      expect(text.endsWith('\n\n'), false);
      expect(text.contains('\r'), false);
    }
  });
  test('independent fixture times, delayed flash and outside cancellation', () {
    final initial = library.toJson();
    for (final p in library.items) {
      final doc = ButtonDocument(p.name, p.design);
      final text = doc.encode();
      expect((jsonDecode(text) as Json).keys,
          unorderedEquals(['format', 'formatVersion', 'name', 'design']));
      final copy = ButtonDocument.bytes(utf8.encode('\ufeff$text'));
      expect(copy.design.toJson(), p.design.toJson());
      for (final d in [p.design, copy.design]) {
        for (final event in ['release', 'click', 'cancel']) {
          final r = EventRun.review(
              d.timeline.custom!, event, d.appearance['fill'], 300);
          final outside = event == 'cancel';
          for (final e in <int, (num, num)>{
            0: (60, 0),
            60: (30, 0),
            79: (20.5, 0),
            80: (20, 60),
            120: (0, 40),
            140: (0, 30),
            200: (0, 0)
          }.entries) {
            expect(
                r.sample(e.key)['flash'],
                closeTo(
                    outside
                        ? 0
                        : p.id == '1'
                            ? e.value.$1
                            : e.value.$2,
                    .0001));
          }
          expect(r.sample(0)['scaleX'], 108);
          expect(r.sample(0)['scaleY'], 82);
          for (final k in ['scaleX', 'scaleY']) {
            expect(r.sample(90)[k], outside ? 100 : 110);
            expect(r.sample(240)[k], 100);
          }
          for (final e in {0: 100, 45: 25, 90: 0}.entries) {
            expect(r.sample(e.key)['depth'], e.value);
          }
        }
      }
    }
    expect(library.toJson(), initial);
  });
  test(
      'simple, empty, overlap, back, exact transforms, 5090 and independent edit',
      () {
    for (final t in [
      const Timeline(),
      const Timeline([]),
      const Timeline([
        ClipSpec('a', 'press', 'x', 100, 600, 120, curve: 'easeOutBack'),
        ClipSpec('b', 'press', 'y', 0, 50, -21.333333333),
        ClipSpec('c', 'release', 'rotation', 0, 120, 300),
        ClipSpec('d', 'click', 'rotation', 0, 100, -33),
        ClipSpec('e', 'press', 'fill', 0, 100, '#ABCDEF'),
        ClipSpec('f', 'cancel', 'opacity', 5000, 0, 0),
        ClipSpec('g', 'click', 'flash', 0, 0, 100, enabled: false),
        ClipSpec('h', 'release', 'y', 0, 500, 'base'),
      ], true)
    ]) {
      final original = Design(bounce, defaults, t);
      final doc = ButtonDocument('日本語🍋|<b>', original);
      final copy = ButtonDocument.decode(doc.encode());
      expect(copy.design.toJson(), original.toJson());
      expect(recipe(doc), contains('日本語🍋&#124;&#60;b&#62;'));
      expect(doc.filename('md'), 'MixJuice_日本語🍋b.md');
      if (t.ignore) {
        expect(recipe(doc), contains('無効・再生対象外'));
        expect(recipe(doc), contains('未到達'));
        expect(checkpoints(doc).last.ms, 5090);
      }
      for (final e in events.keys) {
        EventRun run(Design d) => EventRun.review(
            d.timeline.resolve(d.motion), e, d.appearance['fill'], 300);
        for (final n in [0, 30, 45, 100, 120, 300, 4999, 5000, 5045, 5090]) {
          expect(run(copy.design).sample(n), run(original).sample(n));
        }
      }
    }
    expect(const ButtonDocument('/*:?', Design()).filename('json'),
        'MixJuice_button.json');
  });
  test('reject malformed and unknown values at every level', () {
    for (final s in [
      '',
      '{',
      '[]',
      '{}',
      '\uFFFD',
      jsonEncode(library.toJson())
    ]) {
      expect(() => ButtonDocument.decode(s), throwsFormatException);
    }
    expect(() => ButtonDocument.bytes([255]), throwsFormatException);
    for (final mutate in <void Function(Json)>[
      (j) => j['formatVersion'] = 1.0,
      (j) => j['formatVersion'] = 2,
      (j) => j.remove('name'),
      (j) => j['name'] = 'a' * 33,
      (j) => j['other'] = true,
      (j) => j['design']['motion']['unknown'] = 0,
      (j) => j['design']['appearance']['text'] = '#gggggg',
      (j) => j['design']['timeline']['other'] = true,
      (j) => j['design']['timeline']['clips'][1]['id'] = 'px',
      (j) => j['design']['timeline']['clips'][2]['startMs'] = 5000,
      (j) => j['design']['timeline']['clips'][0]['event'] = 'drag',
      (j) => j['design']['timeline']['clips'][0]['curve'] = 'none',
      (j) => j['design']['timeline']['clips'][0]['other'] = true,
      (j) => j['design']['timeline']['clips'][0]['to'] = 201,
      (j) => j['design']['timeline']['clips'][0]['enabled'] = 1
    ]) {
      final Json j = jsonDecode(delay.encode());
      mutate(j);
      expect(() => ButtonDocument.decode(jsonEncode(j)), throwsFormatException);
    }
  });
  test('exchange performance', () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = Storage(dir);
    final design = Design(
        bounce,
        defaults,
        Timeline([
          for (var i = 0; i < 20; i++)
            ClipSpec('c$i', 'click', 'flash', i * 120, 120, 0, from: 60)
        ]));
    final doc = ButtonDocument('取込', design);
    var l = const Library();
    for (var i = 0; i < 50; i++) {
      l = l.save('案$i', design);
    }
    store.write(l);
    final watch = Stopwatch()..start();
    final samples = <int>[];
    for (var i = 0; i < 5; i++) {
      watch.reset();
      final text = doc.encode();
      final md = recipe(doc);
      samples.add(watch.elapsedMicroseconds);
      expect(md, isNotEmpty);
      final input = ButtonDocument.decode(text);
      watch.reset();
      store.write(l.save(input.name, input.design, select: false));
      samples.add(watch.elapsedMicroseconds);
    }
    debugPrint('output, commit (us) $samples');
  });
}
