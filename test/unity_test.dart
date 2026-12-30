import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/export/button_codec.dart';
import 'package:mix_juice/export/unity/definition.dart';
import 'package:mix_juice/export/unity/generate.dart';

void main() {
  String read(String key) => File('test/fixtures/$key.json').readAsStringSync();
  for (final (key, name) in [
    ('phase4_delay', 'MJDelayButton'),
    ('phase5_hud', 'MJAfterglowHud')
  ]) {
    test('$name deterministic standalone export', () {
      final def = Definition(ButtonDocument.decode(read(key)));
      final result = generate(def, name);
      expect(def.suggestion,
          Definition(ButtonDocument.decode(read(key))).suggestion);
      expect(validClass(def.suggestion), isTrue);
      expect(result.code, generate(def, name).code);
      expect(result.code, contains('class $name : MonoBehaviour'));
      expect(result.code, isNot(contains('UnityEditor')));
      expect(def.disabled, key == 'phase4_delay' ? 0 : 1);
      for (final (suffix, body) in [
        ('cs', result.code),
        ('setup.md', result.setup)
      ]) {
        final file = File('test/fixtures/phase6/$name.$suffix');
        if (const bool.fromEnvironment('REGENERATE')) {
          file.writeAsStringSync(body);
        }
        expect(file.readAsStringSync(), body);
        expect('${body.trimRight()}\n', body);
        expect(body, isNot(contains('\r')));
      }
    });
  }
  test('identifier and escaped TMP literals', () {
    for (final s in [
      'MJ',
      'MJ3',
      'MJ_',
      'a',
      'MJ日本',
      'MJ\n',
      'MJX.cs',
      'MJ${"a" * 62}'
    ]) {
      expect(validClass(s), false);
    }
    expect(validClass('MJA${"_" * 60}'), true);
    final data = jsonDecode(read('phase5_hud'));
    final a = data['design']['appearance'];
    a['hpLabel']['text'] = r'光🍹"\<b>';
    final def = Definition(ButtonDocument.decode(jsonEncode(data)));
    expect(() => generate(def, 'MJ;'), throwsFormatException);
    final code = generate(def, 'MJTest').code;
    expect(code, contains(r'\u5149\ud83c\udf79\u0022\u005c<b>'));
    expect(code, contains('richText=false'));
    expect(code, contains('CultureInfo.InvariantCulture'));
    expect(literal('\n\t'), r'"\u000a\u0009"');
    for (final item in a.values) {
      if (item is Map) {
        item['visible'] = false;
      }
    }
    final hidden = generate(
        Definition(ButtonDocument.decode(jsonEncode(data))), 'MJHidden');
    expect(hidden.code, isNot(contains('Need(lowHp')));
    expect(hidden.setup, isNot(contains('gauge.body | 必須')));
  });
  test('Unity driver follows every Phase 5 timestamp in order', () {
    final expected = File('test/fixtures/phase5_expected.md')
        .readAsLinesSync()
        .where((line) => RegExp(r'^\| [0-9]').hasMatch(line))
        .map((line) {
      final cells = line.split('|').map((v) => v.trim()).toList();
      for (final i in [2, 7, 9]) {
        final value = cells[i]
            .replaceAll('観測', '')
            .replaceAll('—', '')
            .replaceAll('、', ',');
        cells[i] = '"$value"';
      }
      return 'Row(${cells.sublist(1, 10).join(",")});';
    }).toList();
    final actual = File('samples/unity/Phase6Checks.cs')
        .readAsLinesSync()
        .map((s) => s.trim())
        .where((s) => s.startsWith('Row('));
    expect(actual, expected);
  });
  test('Inspector requirements match visible elements and flash tracks', () {
    final def = Definition(ButtonDocument.decode(read('phase5_hud')));
    final result = generate(def, 'MJExample');
    expect(result.code, contains('Need(group,id+".group")'));
    expect(result.code, contains('if(glow) Need(flash,id+".flash")'));
    expect(result.code,
        contains('Debug.LogError(e.Message,this); enabled=false;'));
    expect(result.code, contains('gauge.Bind("gauge",true,true)'));
    expect(result.setup, contains('gauge.flash | 必須'));
    expect(result.setup, contains('panel.flash | 任意'));
  });
  test('empty custom stays empty and simple expands', () {
    final data = jsonDecode(read('phase4_delay'));
    final timeline = data['design']['timeline'];
    timeline['clips'] = [];
    expect(Definition(ButtonDocument.decode(jsonEncode(data))).rows, isEmpty);
    timeline['mode'] = 'simple';
    expect(Definition(ButtonDocument.decode(jsonEncode(data))).rows.length, 7);
  });
}
