import 'dart:convert';
import '../unity/definition.dart';
import 'api.dart';
import 'checks.dart';
import 'model.dart';
import 'play.dart';
import 'view.dart';
import 'setup.dart';

String inlineJson(Object value) => jsonEncode(value)
    .replaceAll('<', r'\u003c')
    .replaceAll('>', r'\u003e')
    .replaceAll('&', r'\u0026')
    .replaceAll('\u2028', r'\u2028')
    .replaceAll('\u2029', r'\u2029');

class WebOutput {
  final String js, html, setup;
  WebOutput(this.js, this.html, this.setup);
}

class WebSource {
  final Definition def;
  WebSource(this.def);
  late final data = inlineJson({
    'appearance': def.doc.design.hud?.appearance ?? def.doc.design.appearance,
    if (def.doc.design.hud case final h?) ...{'hp': h.hp, 'score': h.score} else
      'ignore': def.doc.design.timeline.ignore,
    'rows': [
      for (final r in def.rows)
        {
          'source': r.source,
          'element': r.element.isEmpty ? 'button' : r.element,
          'event': r.event,
          'keys': r.clip.channels,
          'startMs': r.clip.start,
          'durationMs': r.clip.duration,
          'from': r.clip.from,
          'to': r.clip.to,
          'curve': r.clip.curve,
          'color': r.clip.color
        }
    ]
  });
  late final tests = checks(def);
  late final table = tests
      .map((c) =>
          '{"title":${inlineJson(c["title"])},"min":${c["min"]},"end":${c["end"]},"inputs":${inlineJson(c["inputs"])},"rows":[\n${(c["rows"] as List).cast<Object>().map(inlineJson).join(",\n")}\n]}')
      .join(',\n');
  late final summary =
      '${def.doc.design.kindLabel} ・ 有効 ${def.rows.length}件 / 無効 ${def.disabled}件を除外\n標準JS・DOM。入力、時刻、変形、色と発光、${def.doc.design.hud == null ? "影" : "HPと得点"}を再現。字形・太さ・ぼかし・色空間は環境により異なります。';
  final _cache = <String, WebOutput>{};
  WebOutput generate(String name) {
    if (!validClass(name)) throw const FormatException('生成名が不正です');
    if (_cache.length >= 6 && !_cache.containsKey(name)) {
      _cache.remove(_cache.keys.first);
    }
    return _cache.putIfAbsent(name, () {
      final js = """(function(){
'use strict';
const name="$name";
const design=$data;
$modelSource
$viewSource
$apiSource
})();
""";
      final html = """$playPage<script>
$js</script>
<script>
(function(){
'use strict';
const name="$name", title=${inlineJson(def.doc.name)};
const design={hp:${def.doc.design.hud != null},appearance:{background:"${(def.doc.design.hud?.appearance ?? def.doc.design.appearance)['background']}"}};
const checks=[
$table
];
$trial
})();
</script>
</html>
""";
      return WebOutput(
          js, html, guide(name, summary, tests, def.doc.design.hud != null));
    });
  }
}
