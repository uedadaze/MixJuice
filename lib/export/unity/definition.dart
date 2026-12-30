import 'dart:convert';
import '../../motion/timeline.dart';
import '../button_codec.dart';

typedef RowSpec = ({
  String source,
  String event,
  String element,
  ClipSpec clip
});

class Definition {
  final ButtonDocument doc;
  final List<RowSpec> rows = [];
  int disabled = 0;
  Definition(ButtonDocument input)
      : doc = ButtonDocument.decode(input.encode()) {
    final d = doc.design, h = d.hud;
    void add(String source, String event, String element, ClipSpec clip) {
      if (clip.enabled) {
        rows.add((source: source, event: event, element: element, clip: clip));
      } else {
        disabled++;
      }
    }

    if (h == null) {
      for (final c in d.timeline.resolve(d.motion)) {
        add('', c.event, '', c);
      }
    } else {
      for (final c in h.clips) {
        add(c.source, c.event, c.element, c.spec);
      }
    }
  }
  bool glow(String id) =>
      rows.any((r) => r.element == id && r.clip.target == 'flash');
  String get suggestion {
    int hash = 2166136261;
    for (final b in utf8.encode(jsonEncode(doc.design.toJson()))) {
      hash = ((hash ^ b) * 16777619) & 0xffffffff;
    }
    return 'MJ${doc.design.hud == null ? "Button" : "Hud"}${hash.toRadixString(16).padLeft(8, "0")}';
  }
}

bool validClass(String s) =>
    RegExp(r'^MJ[A-Za-z][A-Za-z0-9_]{0,60}$').hasMatch(s);

String literal(String s) =>
    '"${s.codeUnits.map((n) => n < 32 || n == 34 || n == 92 || n >= 127 ? '\\u${n.toRadixString(16).padLeft(4, "0")}' : String.fromCharCode(n)).join()}"';
String rgb(dynamic s) => '0x${(s as String).substring(1)}';
String number(Object v) {
  if (v is num && v.isFinite) return '${v}d';
  if (v == 'current' || v == 'base') return 'null';
  if (validColor(v)) return rgb(v);
  throw FormatException('変換できない区間値 $v');
}

String clipTable(Definition def) {
  final out = StringBuffer('    static readonly Clip[] Rows={\n');
  for (final r in def.rows) {
    final c = r.clip;
    for (final k in c.channels) {
      out.writeln(
          '        new Clip("${r.source}","${r.event}","${r.element}","$k",${c.start},${c.duration},${number(c.from)},${number(c.to)},"${c.curve}",${rgb(c.color)}),');
    }
  }
  return '$out    };';
}
