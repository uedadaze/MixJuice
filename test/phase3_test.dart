import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/motion/button_motion.dart';
import 'package:mix_juice/motion/button_settings.dart';
import 'package:mix_juice/motion/timeline.dart';
import 'package:mix_juice/presets/design.dart';
import 'package:mix_juice/presets/storage.dart';

const fill = '#000000';
Duration ms(int n) => Duration(milliseconds: n);
Library fixture(int v) => Library.parse(
    jsonDecode(File('test/fixtures/phase$v.json').readAsStringSync()));
void main() {
  test(
      'legacy scale and depth across holds, short taps, interruption and cancel',
      () {
    for (final settings in [
      bounce,
      subtle,
      Parameter.settleMs.update(Parameter.pressMs.update(bounce, 0), 0)
    ]) {
      final old = ButtonMotion();
      final live = LiveMotion();
      for (final t in [
        0,
        15,
        30,
        42,
        75,
        120,
        150,
        210,
        500,
        545,
        590,
        665,
        740,
        900,
        930,
        940,
        985,
        1030
      ]) {
        final time = ms(t);
        if ([0, 120, 900].contains(t)) {
          old.press(time, settings);
          live.down(time, const Timeline(), settings, fill);
        }
        if ([30, 500, 940].contains(t)) {
          old.release(time, inside: t != 940);
          live.up(time, t != 940);
        }
        final f = live.sample(time)!;
        for (final key in ['scaleX', 'scaleY']) {
          expect(f[key] / 100, closeTo(old.sample(time).scale, .0001));
        }
        expect(f['depth'] / 100, closeTo(old.sample(time).depth, .0001));
      }
    }
  });
  test('stone and candy after migration', () {
    for (final p in fixture(2).items) {
      final d = p.design;
      final r =
          EventRun.review(d.timeline.resolve(d.motion), 'release', fill, 300);
      expect(r.sample(90)['scaleX'], p.id == '1' ? 110 : 120);
      if (p.id == '1') {
        for (final e
            in {0: 88, 45: 107.25, 90: 110, 165: 102.5, 240: 100}.entries) {
          expect(r.sample(e.key)['scaleY'], closeTo(e.value, .0001));
        }
      }
      for (final e in {0: 100, 45: 25, 90: 0}.entries) {
        expect(r.sample(e.key)['depth'], e.value);
      }
    }
  });
  test('seek in either direction, success and outside', () {
    for (final p in fixture(3).items) {
      final clips = p.design.timeline.custom!;
      final r = EventRun.review(clips, 'click', fill, 300);
      expect(r.sample(0)['scaleX'], 108);
      expect(r.sample(0)['scaleY'], 82);
      final cancel = EventRun.review(clips, 'cancel', fill, 300);
      final offset = p.id == '1' ? 0 : 80;
      for (final t in [200, 140, 80, 79, 0, 60, 120]) {
        expect(
            r.sample(t)['flash'],
            t < offset
                ? 0
                : closeTo((60 - (t - offset) / 2).clamp(0, 60), .0001));
        expect(cancel.sample(t)['flash'], 0);
      }
      expect(cancel.sample(90)['scaleX'], 100);
    }
  });
  test('priority, no resurrection, back overshoot, disabled, color and instant',
      () {
    final run = EventRun.review(const [
      ClipSpec('a', 'release', 'scale', 0, 100, 200, curve: 'linear'),
      ClipSpec('b', 'click', 'scaleX', 50, 0, 120),
      ClipSpec('c', 'click', 'scaleX', 50, 0, 130),
      ClipSpec('d', 'release', 'scaleX', 50, 10, 25),
      ClipSpec('e', 'release', 'fill', 0, 100, '#FFFFFF', curve: 'linear'),
      ClipSpec('f', 'click', 'x', 0, 100, 120, curve: 'easeOutBack'),
      ClipSpec('g', 'click', 'y', 1000, 100, 100, enabled: false),
    ], 'release', fill, 0);
    expect(run.sample(50)['fill'], '#808080');
    expect(run.sample(50)['scaleX'], 130);
    expect(run.sample(50)['scaleY'], 150);
    expect(run.sample(60)['x'], greaterThan(120));
    expect(run.sample(95)['scaleX'], 107.5);
    expect(run.length, 190);
    expect(run.sample(190)['x'], 0);
    expect(run.conflicts, isNotEmpty);
  });
  test('ignore includes future clip and return, restart removes residual flash',
      () {
    const t = Timeline([ClipSpec('a', 'click', 'flash', 100, 0, 60)], true);
    final live = LiveMotion();
    live.down(ms(0), t, bounce, fill);
    live.up(ms(5), true);
    expect(live.down(ms(194), t, bounce, fill), false);
    expect(live.down(ms(195), const Timeline(tClips), bounce, fill), true);
    live.up(ms(195), true);
    live.down(ms(295), t, bounce, fill);
    expect(live.sample(ms(295))!['flash'], 60);
    expect(live.sample(ms(385))!['flash'], 0);
  });
  test('reject invalid v2 clips', () {
    for (final change in [
      {'durationMs': 5001},
      {'from': -1},
      {'curve': 'wrong'},
      {'enabled': 1},
      {'id': 'py'},
      {'target': 'unknown'},
      {'event': 'bad'},
      {'startMs': 0.5}
    ]) {
      final data = fixture(3).toJson();
      data['draft']['timeline']['clips'][0].addAll(change);
      expect(() => Library.parse(data), throwsA(anything));
    }
  });
  late Directory dir;
  late Storage store;
  setUp(() {
    dir = Directory.systemTemp.createTempSync();
    store = Storage(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));
  test('migrate once, fail closed, preserve archive, restore both versions',
      () {
    final original = File('test/fixtures/phase2.json').readAsStringSync();
    store.file.writeAsStringSync(original);
    final l = store.load();
    expect(store.file.readAsStringSync(), original);
    expect(l.dirty, true);
    final obstacle = Directory('${store.legacy.path}.tmp')..createSync();
    expect(() => store.write(l), throwsA(isA<FileSystemException>()));
    expect(store.file.readAsStringSync(), original);
    obstacle.deleteSync();
    store.write(l);
    expect(store.load().toJson(), l.toJson());
    store.file.writeAsStringSync('{');
    expect(store.load().draft.appearance['gloss'], true);
    store.write(fixture(3));
    store.write(l);
    expect(store.legacy.readAsStringSync(), original);
    store.file.writeAsStringSync('{');
    expect(store.load().toJson(), fixture(3).toJson());
  });
  test('50 x 20 synchronous storage timing', () {
    final d = Design(
        bounce,
        defaults,
        Timeline([
          for (var i = 0; i < 20; i++)
            ClipSpec('c$i', 'click', 'flash', i * 120, 120, 0, from: 60)
        ]));
    var library = const Library();
    for (var i = 0; i < 50; i++) {
      library = library.save('案$i', d);
    }
    store.write(library);
    final watch = Stopwatch()..start();
    final times = <int>[];
    for (var i = 0; i < 5; i++) {
      watch.reset();
      expect(store.load().items.length, 50);
      times.add(watch.elapsedMicroseconds);
      watch.reset();
      store.write(library);
      times.add(watch.elapsedMicroseconds);
    }
    debugPrint('50x20 alternating read/write us: $times');
  });
}

const tClips = [ClipSpec('a', 'click', 'flash', 100, 0, 60)];
