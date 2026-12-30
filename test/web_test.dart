import 'dart:convert';
import 'dart:io';
import 'package:mix_juice/presets/design.dart';
import 'package:mix_juice/hud/settings.dart';
import 'package:mix_juice/motion/timeline.dart';
import 'package:mix_juice/motion/button_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/export/button_codec.dart';
import 'package:mix_juice/export/unity/definition.dart';
import 'package:mix_juice/export/web/generate.dart';

void main() {
  String read(String key) => File('test/fixtures/$key.json').readAsStringSync();
  for (final (key, name) in [
    ('phase4_delay', 'MJDelayButton'),
    ('phase5_hud', 'MJAfterglowHud')
  ]) {
    test('Web $name standalone fixtures', () {
      final source = WebSource(Definition(ButtonDocument.decode(read(key))));
      final result = source.generate(name);
      expect(result, same(source.generate(name)));
      expect(result.html, contains(result.js));
      expect(result.js, isNot(contains('innerHTML')));
      expect(result.js, isNot(contains('"enabled":false')));
      expect(result.html, isNot(contains('<script src')));
      for (final (ext, body) in [
        ('html', result.html),
        ('js', result.js),
        ('setup.md', result.setup)
      ]) {
        final file = File('test/fixtures/phase7/$name.$ext');
        if (const bool.fromEnvironment('REGENERATE')) {
          file.writeAsStringSync(body);
        }
        expect(file.readAsStringSync(), body);
        expect(body, '${body.trimRight()}\n');
        expect(body, isNot(contains('\r')));
      }
    });
  }
  test('labels are data and cannot terminate scripts', () {
    final data = jsonDecode(read('phase5_hud'));
    data['name'] = '</script>日🍹';
    data['design']['appearance']['hpLabel']['text'] = '</script>"\\\u2028🍹';
    final source =
        WebSource(Definition(ButtonDocument.decode(jsonEncode(data))));
    expect(() => source.generate('MJ../'), throwsFormatException);
    final output = source.generate('MJExample');
    expect('</script>'.allMatches(output.html).length, 2);
    expect(output.js, contains(r'\u003c/script\u003e'));
    expect(output.js, isNot(contains('\u2028')));
  });

  test('Dart reference scenarios for edge cases', () {
    const dir = 'build/phase7_cases';
    void verify(String name, Design design) {
      final source = WebSource(Definition(ButtonDocument('テスト', design)));
      final result = source.generate(name);
      expect(result.html, contains(result.js));
      if (const bool.fromEnvironment('WEB_CASES')) {
        Directory(dir).createSync(recursive: true);
        File('$dir/$name.html').writeAsStringSync(result.html);
        File('$dir/$name.js').writeAsStringSync(result.js);
      }
    }

    verify('MJSimple', const Design());
    verify('MJEmpty', const Design(bounce, defaults, Timeline([])));
    verify(
        'MJEdge',
        const Design(
            bounce,
            defaults,
            Timeline([
              ClipSpec('p', 'press', 'fill', 0, 100, '#3300FF'),
              ClipSpec('a', 'click', 'x', 0, 0, 4),
              ClipSpec('b', 'release', 'x', 0, 0, 8),
              ClipSpec('c', 'click', 'x', 1, 0, 6),
              ClipSpec('d', 'click', 'x', 1, 0, 7),
              ClipSpec('e', 'click', 'x', 2, 4998, 20, curve: 'easeOutBack'),
              ClipSpec('f', 'click', 'scale', 0, 100, 125),
              ClipSpec('g', 'click', 'scaleY', 0, 100, 80),
              ClipSpec('h', 'click', 'flash', 0, 50, 100, enabled: false),
            ], true)));
    const h = HudSettings();
    verify('MJContinue', Design.hud(h.change('hp', 'recovery', 'continue')));
    verify(
        'MJLong',
        Design.hud(h
            .change('hp', 'delayMs', 2000)
            .change('hp', 'followMs', 3000)
            .change('score', 'countMs', 3000)
            .change('score', 'rounding', 'ceil')));
    verify(
        'MJInstant',
        Design.hud(h
            .change('hp', 'followMs', 0)
            .change('score', 'countMs', 0)
            .change('score', 'riseMs', 0)
            .change('score', 'settleMs', 0)
            .change('score', 'rounding', 'floor')));
    var wide = h
        .change('hpLabel', 'text', '</script>🍹"日本語')
        .change('scoreLabel', 'text', '一二三四五六七八九十一二三四五六')
        .change('panel', 'width', 360)
        .change('score', 'initialScore', 999999999);
    verify('MJWide', Design.hud(wide));
    for (final id in elements.keys) {
      wide = wide.change(id, 'visible', false);
    }
    verify('MJHidden', Design.hud(wide));
  });
}
