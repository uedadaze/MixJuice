import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/hud/settings.dart';
import 'package:mix_juice/hud/simulation.dart';
import 'package:mix_juice/hud/session.dart';
import 'package:mix_juice/presets/design.dart';
import 'package:mix_juice/presets/storage.dart';
import 'package:mix_juice/export/recipe_writer.dart';
import 'package:mix_juice/export/button_codec.dart';

void main() {
  late Directory dir;
  late Storage store;
  setUp(() {
    dir = Directory.systemTemp.createTempSync();
    store = Storage(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));
  const defaults = HudSettings();
  final example = defaults.copy(clips: [
    ...initialClips,
    initialClips.first.update(
        {'id': 'off', 'event': 'decrease', 'enabled': false, 'durationMs': 250})
  ]);
  final doc = ButtonDocument('余韻', Design.hud(example));
  test('HUD fixture and independent button format', () {
    expect(File('test/fixtures/phase5_expected.md').readAsStringSync(),
        endsWith(hudChecks(example)));
    expect(File('test/fixtures/phase5_hud.md').readAsStringSync(), recipe(doc));
    final decoded = ButtonDocument.decode(
        File('test/fixtures/phase5_hud.json').readAsStringSync());
    expect(decoded.design.toJson(), doc.design.toJson());
    expect(decoded.design.hud!.clips.last.spec.enabled, false);
    expect(recipe(decoded), recipe(doc));
    expect(hudChecks(example.change('hp', 'recovery', 'continue')),
        contains('| 600 | 観測 | 70 | 77.5 |'));
    final button = ButtonDocument.decode(
        File('test/fixtures/phase4_delay.json').readAsStringSync());
    expect(button.encode(),
        File('test/fixtures/phase4_delay.json').readAsStringSync());
    expect(recipe(button),
        File('test/fixtures/phase4_delay.md').readAsStringSync());
  });
  test('strict format, field, event and clip constraints', () {
    for (final mutate in <void Function(Json)>[
      (j) => j['formatVersion'] = 1.0,
      (j) => j['format'] = 'mixjuice.button',
      (j) => j['design']['unknown'] = 0,
      (j) => j['design']['hp']['initialHp'] = 101,
      (j) => j['design']['score']['threshold'] = 0,
      (j) => j['design']['appearance']['hpLabel']['text'] = 'a' * 17,
      (j) => j['design']['appearance']['gauge']['front'] = '#abcdef',
      (j) => j['design']['appearance']['scoreValue'].remove('visible'),
      (j) => j['design']['clips'][0]['element'] = 'scoreLabel',
      (j) => j['design']['clips'][1]['event'] = 'press',
      (j) => j['design']['clips'][1]['target'] = 'depth',
      (j) => j['design']['clips'][1]['id'] = 'danger',
      (j) => j['design']['clips'][0]['startMs'] = 5000,
    ]) {
      final Json j = jsonDecode(doc.encode());
      mutate(j);
      expect(() => ButtonDocument.decode(jsonEncode(j)), throwsFormatException);
    }
  });
  for (final v in [1, 2]) {
    test('v$v read-only, failed archive, mixed v3 restore and clone', () {
      final raw = File('test/fixtures/phase${v + 1}.json').readAsStringSync();
      store.file.writeAsStringSync(raw);
      final old = store.load();
      expect(old.draft.kind, 'button');
      expect(store.file.readAsStringSync(), raw);
      final archive = v == 1 ? store.legacy : store.legacyV2;
      final obstacle = Directory('${archive.path}.tmp')..createSync();
      expect(() => store.write(old), throwsA(isA<FileSystemException>()));
      expect(store.file.readAsStringSync(), raw);
      obstacle.deleteSync();
      final mixed = old
          .save('余韻', doc.design)
          .edit(Design.hud(example.change('hp', 'delayMs', 510)));
      store.write(mixed);
      expect(archive.readAsStringSync(), raw);
      final restored = Storage(dir).load();
      expect(restored.toJson(), mixed.toJson());
      expect(restored.dirty, true);
      final copy =
          restored.save('即応', Design.hud(example.change('hp', 'delayMs', 0)));
      store.write(copy);
      expect(copy.items[1].design.hud!.hp['delayMs'], 200);
      expect(archive.readAsStringSync(), raw);
      store.file.writeAsStringSync('bad');
      store.backup.writeAsStringSync('bad');
      expect(Storage(dir).load().toJson(), old.toJson());
    });
  }
  test('malformed v3 and unknown v4', () {
    final j = const Library().save('試験', doc.design).toJson();
    j['draft']['kind'] = 'bad';
    expect(() => Library.parse(j), throwsFormatException);
    j['draft']['kind'] = 'button';
    expect(() => Library.parse(j), throwsFormatException);
    store.file.writeAsStringSync('{"schemaVersion":4}');
    store.load();
    expect(store.blocked, true);
    expect(() => store.write(const Library()), throwsStateError);
  });
  test('manual state, exact boundaries and scenario timeline beyond 5000', () {
    final h = example.copy(clips: [
      initialClips.last.update({'startMs': 4900, 'durationMs': 100, 'to': 50})
    ]);
    final s = HudSession(h);
    s.add(const HudInput(0, 'hp', -20), true);
    s.add(const HudInput(50, 'score', 100), true);
    s.scenario = '10連続加点';
    s.seek(450, true);
    s.seek(100, true);
    s.seek(450, true);
    expect(s.current.counts['score.crossUp'], 1);
    expect(HudSimulation.length(h, s.sequence), 5540);
    s.add(const HudInput(200, 'score', 100), true);
    expect(s.manual.score, 200);
    expect(s.manual.hp, 80);
    s.configure(h.change('score', 'initialScore', 50));
    expect(s.manual.hp, 80);
    expect(s.manual.score, 50);
    expect(s.manual.back(200), 80);
    s.reset(h);
    expect(s.inputs, isEmpty);
    expect(s.manual.counts, isEmpty);
  });
  test('mixed 25 + 25 benchmark', () {
    final b = ButtonDocument.decode(
            File('test/fixtures/phase4_delay.json').readAsStringSync())
        .design;
    var l = const Library();
    for (var i = 0; i < 25; i++) {
      l = l.save('button$i', b).save('hud$i', doc.design);
    }
    store.write(l);
    final watch = Stopwatch()..start();
    final values = <int>[];
    for (var i = 0; i < 5; i++) {
      watch.reset();
      final saved = store.load();
      values.add(watch.elapsedMicroseconds);
      watch.reset();
      store.write(
          saved.save(saved.source!.name, saved.draft, replace: saved.source));
      values.add(watch.elapsedMicroseconds);
      watch.reset();
      final md = recipe(doc);
      values.add(watch.elapsedMicroseconds);
      expect(md, isNotEmpty);
    }
    debugPrint('read/save/recipe us $values');
  });
}
