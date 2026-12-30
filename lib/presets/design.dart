import '../hud/settings.dart';
import 'dart:convert';
import '../motion/timeline.dart';
import 'package:characters/characters.dart';
import 'package:flutter/foundation.dart';
import '../motion/button_settings.dart';

typedef Json = Map<String, dynamic>;
const defaults = <String, dynamic>{
  'width': 176,
  'height': 64,
  'radius': 16,
  'fill': '#FFD166',
  'text': '#182035',
  'background': '#172036',
  'borderWidth': 0,
  'borderColor': '#FFFFFF',
  'gloss': false,
  'glossOpacity': 25,
  'glossHeight': 35,
  'shadow': false,
  'shadowColor': '#000000',
  'shadowOpacity': 30,
  'shadowX': 0,
  'shadowY': 6,
  'shadowBlur': 8,
  'shadowRestPercent': 25
};
const ranges = {
  'width': (120, 240),
  'height': (48, 96),
  'radius': (0, 48),
  'borderWidth': (0, 6),
  'glossOpacity': (0, 100),
  'glossHeight': (10, 60),
  'shadowOpacity': (0, 100),
  'shadowX': (-16, 16),
  'shadowY': (-16, 16),
  'shadowBlur': (0, 20),
  'shadowRestPercent': (0, 100)
};
final rgb = RegExp(r'^#[0-9A-F]{6}$');
void requireValid(bool ok) {
  if (!ok) throw const FormatException('Invalid preset');
}

class Design {
  final ButtonSettings motion;
  final Json appearance;
  final Timeline timeline;
  final HudSettings? hud;
  String get kind => hud == null ? 'button' : 'hud';
  String get kindLabel => hud == null ? '決定ボタン' : 'HP・スコア';
  const Design.hud([HudSettings value = const HudSettings()])
      : hud = value,
        motion = bounce,
        appearance = defaults,
        timeline = const Timeline();
  const Design(
      [this.motion = bounce,
      this.appearance = defaults,
      this.timeline = const Timeline()])
      : hud = null;
  Design change(String key, Object value) => hud != null
      ? Design.hud(hud!.change(key, key, value))
      : Design(motion, Map.unmodifiable({...appearance, key: value}), timeline);
  bool same(Design other) => hud != null || other.hud != null
      ? kind == other.kind &&
          (identical(hud, other.hud) ||
              jsonEncode(hud) == jsonEncode(other.hud))
      : motion == other.motion &&
          mapEquals(appearance, other.appearance) &&
          (identical(timeline, other.timeline) ||
              jsonEncode(timeline) == jsonEncode(other.timeline));
  Json toJson() =>
      hud?.toJson() ??
      {
        'motion': {for (final p in Parameter.values) p.name: p.read(motion)},
        'timeline': timeline.toJson(),
        'appearance': appearance
      };
  factory Design.parse(Json j, int version) {
    if (version == 3) {
      final data = Map<String, dynamic>.of(j)
        ..removeWhere((k, _) => [
              'kind',
              'id',
              'name',
              'createdAt',
              'updatedAt',
              'sourceId'
            ].contains(k));
      if (j['kind'] == 'hud') return Design.hud(HudSettings.parse(data));
      requireValid(j['kind'] == 'button' &&
          data.length == 3 &&
          data.keys.every(['motion', 'timeline', 'appearance'].contains));
    }
    if (version == 3) {
      final Data motion = j['motion'],
          appearance = j['appearance'],
          timeline = j['timeline'];
      exact(motion, Parameter.values.map((p) => p.name), 'motion');
      exact(appearance, defaults.keys, 'appearance');
      exact(timeline, ['mode', 'retrigger', 'clips'], 'timeline');
      for (final clip in timeline['clips'] as List) {
        exact(
            clip,
            [
              'id',
              'event',
              'target',
              'startMs',
              'durationMs',
              'from',
              'to',
              'curve',
              'enabled',
              if (clip['target'] == 'flash') 'color'
            ],
            'clip');
      }
    }
    final Json a = j['appearance'], m = j['motion'];
    for (final key in defaults.keys) {
      final value = a[key];
      final range = ranges[key];
      requireValid(range != null
          ? value is int && value >= range.$1 && value <= range.$2
          : defaults[key] is bool
              ? value is bool
              : value is String && rgb.hasMatch(value));
    }
    var motion = bounce;
    for (final p in Parameter.values) {
      final v = m[p.name];
      requireValid(
          v is int && v >= p.min && v <= p.max && (v - p.min) % p.step == 0);
      motion = p.update(motion, v);
    }
    return Design(motion, Map.unmodifiable(a),
        version == 1 ? const Timeline() : Timeline.parse(j["timeline"]));
  }
}

class Preset {
  final String id, name;
  final Design design;
  final DateTime created, updated;
  Preset(this.id, this.name, this.design, this.created, this.updated);
  Json toJson() => {
        'id': id,
        'name': name,
        'createdAt': created.toIso8601String(),
        'updatedAt': updated.toIso8601String(),
        'kind': design.kind,
        ...design.toJson()
      };
  factory Preset.parse(Json j, int version) {
    final p = Preset(j['id'], j['name'], Design.parse(j, version),
        DateTime.parse(j['createdAt']), DateTime.parse(j['updatedAt']));
    requireValid(p.id.trim().isNotEmpty &&
        p.created.isUtc &&
        p.updated.isUtc &&
        p.name.trim() == p.name);
    return p;
  }
}

final standards = [
  for (final e in {'弾む': bounce, '控えめ': subtle}.entries)
    Preset('standard-${e.key}', e.key, Design(e.value), DateTime.utc(2000),
        DateTime.utc(2000))
];

final hudStandards = [
  Preset('hud-default', '標準HP', const Design.hud(), DateTime.utc(2000),
      DateTime.utc(2000)),
  Preset(
      'hud-fast',
      '高速HP',
      Design.hud(const HudSettings()
          .change('hp', 'delayMs', 0)
          .change('score', 'countMs', 0)),
      DateTime.utc(2000),
      DateTime.utc(2000))
];

class Library {
  final List<Preset> items;
  final String? sourceId;
  final Design draft;
  const Library(
      [this.items = const [], this.sourceId, this.draft = const Design()]);
  Preset? get source => items.where((p) => p.id == sourceId).firstOrNull;
  bool get dirty => !draft.same(source?.design ??
      (draft.hud == null ? const Design() : const Design.hud()));
  Library edit(Design d) => Library(items, sourceId, d);
  Library open(Preset? p) => Library(
      items, items.contains(p) ? p?.id : null, p?.design ?? const Design());
  Library remove(Preset p) => Library(items.where((v) => v.id != p.id).toList(),
      sourceId == p.id ? null : sourceId, draft);
  static String? nameError(String raw) {
    final name = raw.trim();
    if (raw.contains(RegExp(r'[\r\n]'))) return '改行は使えません';
    if (name.isEmpty || name.characters.length > 32) return '1〜32文字で入力してください';
    return null;
  }

  String? error(String raw, [String? except]) {
    final invalid = nameError(raw);
    if (invalid != null) return invalid;
    final name = raw.trim();
    if ([...standards, ...items].any((p) => p.id != except && p.name == name)) {
      return '同じ名前が存在します';
    }
    return null;
  }

  String copyName(String name) {
    for (int i = 1;; i++) {
      final suffix = 'のコピー${i == 1 ? "" : i}';
      final candidate =
          name.characters.take(32 - suffix.characters.length).toString() +
              suffix;
      if (error(candidate) == null) return candidate;
    }
  }

  Library save(String name, Design design,
      {Preset? replace, bool select = true}) {
    requireValid(error(name, replace?.id) == null &&
        (replace == null || items.contains(replace)));
    final now = DateTime.now().toUtc();
    var id = now.microsecondsSinceEpoch.toString();
    while (items.any((p) => p.id == id)) {
      id += 'x';
    }
    final p = Preset(
        replace?.id ?? id, name.trim(), design, replace?.created ?? now, now);
    return Library([p, ...items.where((v) => v.id != p.id)],
        select ? p.id : sourceId, select ? design : draft);
  }

  Json toJson() => {
        'schemaVersion': 3,
        'presets': items.map((p) => p.toJson()).toList(),
        'draft': {'sourceId': sourceId, 'kind': draft.kind, ...draft.toJson()}
      };
  factory Library.parse(Json j) {
    requireValid(
        j['schemaVersion'] is int && [1, 2, 3].contains(j['schemaVersion']));
    if (j['schemaVersion'] == 3) {
      exact(j, ['schemaVersion', 'presets', 'draft'], 'library');
    }
    final items = <Preset>[];
    final ids = standards.map((p) => p.id).toSet();
    for (final entry in j['presets'] as List) {
      final p = Preset.parse(entry, j['schemaVersion']);
      requireValid(ids.add(p.id) && Library(items).error(p.name) == null);
      items.add(p);
    }
    items.sort((a, b) => b.updated.compareTo(a.updated));
    final Json d = j['draft'];
    requireValid(d.containsKey('sourceId'));
    final result =
        Library(items, d['sourceId'], Design.parse(d, j['schemaVersion']));
    requireValid(result.sourceId == null ||
        result.source?.design.kind == result.draft.kind);
    return result;
  }
}
