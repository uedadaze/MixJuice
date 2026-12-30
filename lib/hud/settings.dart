import 'package:characters/characters.dart';
import '../motion/timeline.dart';

const hpDefaults = <String, dynamic>{
  'maxHp': 100,
  'initialHp': 100,
  'delayMs': 200,
  'followMs': 400,
  'followCurve': 'linear',
  'recovery': 'snap',
  'lowPercent': 30
};
const scoreDefaults = <String, dynamic>{
  'initialScore': 0,
  'countMs': 300,
  'countCurve': 'linear',
  'rounding': 'nearest',
  'grouping': true,
  'peakPercent': 120,
  'riseMs': 60,
  'settleMs': 140,
  'threshold': 1000
};
const hudAppearance = <String, dynamic>{
  'background': '#172036',
  'panel': {
    'visible': true,
    'color': '#25334A',
    'width': 288,
    'padding': 16,
    'radius': 16,
    'borderWidth': 0,
    'borderColor': '#FFFFFF'
  },
  'hpLabel': {'visible': true, 'text': 'HP', 'color': '#FFFFFF', 'size': 14},
  'scoreLabel': {
    'visible': true,
    'text': 'SCORE',
    'color': '#FFFFFF',
    'size': 14
  },
  'gauge': {
    'visible': true,
    'height': 18,
    'radius': 9,
    'empty': '#101827',
    'back': '#FFB347',
    'front': '#46D6A2',
    'danger': '#FF5C70'
  },
  'hpValue': {'visible': true, 'color': '#FFFFFF', 'size': 16, 'bold': true},
  'scoreValue': {'visible': true, 'color': '#FFFFFF', 'size': 28, 'bold': true},
};
const elements = {
  'panel': 'パネル',
  'hpLabel': 'HPラベル',
  'scoreLabel': '得点ラベル',
  'gauge': 'ゲージ',
  'hpValue': 'HP数値',
  'scoreValue': '得点数値'
};
const valueEvents = {
  'increase': '増加',
  'decrease': '減少',
  'crossDown': '下向き通過',
  'crossUp': '上向き通過'
};
const hudLimits = {
  'maxHp': (1, 999999),
  'initialHp': (0, 999999),
  'delayMs': (0, 2000),
  'followMs': (0, 3000),
  'lowPercent': (1, 99),
  'initialScore': (0, 999999999),
  'countMs': (0, 3000),
  'peakPercent': (100, 160),
  'riseMs': (0, 1000),
  'settleMs': (0, 1000),
  'threshold': (1, 999999999),
  'width': (160, 360),
  'padding': (4, 24),
  'radius': (0, 32),
  'borderWidth': (0, 6),
  'height': (6, 48)
};
(int, int) limits(String group, String key) {
  if (key == 'size') return group.endsWith('Label') ? (10, 32) : (12, 48);
  if (key == 'radius' && group == 'gauge') return (0, 24);
  return hudLimits[key]!;
}

const hudChoices = {
  'followCurve': ['linear', 'easeOutQuad', 'easeOutCubic'],
  'countCurve': ['linear', 'easeOutQuad', 'easeOutCubic'],
  'recovery': ['snap', 'continue'],
  'rounding': ['floor', 'nearest', 'ceil']
};
const hudLabels = {
  'maxHp': '最大HP',
  'initialHp': '初期HP',
  'delayMs': '追従遅延',
  'followMs': '追従時間',
  'followCurve': '追従カーブ',
  'recovery': '回復方式',
  'lowPercent': '危険域',
  'initialScore': '初期得点',
  'countMs': 'カウント時間',
  'countCurve': 'カウントカーブ',
  'rounding': '丸め',
  'grouping': '3桁区切り',
  'peakPercent': '加点時の最大倍率',
  'riseMs': '拡大時間',
  'settleMs': '復元時間',
  'threshold': 'しきい値',
  'visible': '表示',
  'text': 'ラベル',
  'color': '色',
  'size': '文字サイズ',
  'bold': '太字',
  'width': '幅',
  'height': '高さ',
  'padding': '内余白',
  'radius': '角丸',
  'borderWidth': '枠幅',
  'borderColor': '枠色',
  'empty': '空き',
  'back': '背面',
  'front': '前面',
  'danger': '危険色',
  'background': '背景'
};
String hudUnit(String key) => key.endsWith('Ms')
    ? ' ms'
    : key.endsWith('Percent')
        ? '%'
        : ['size', 'width', 'height', 'padding', 'radius', 'borderWidth']
                .contains(key)
            ? ' px'
            : '';
const choiceLabels = {
  'snap': '即座に揃える',
  'continue': '残りの差を追う',
  'nearest': '四捨五入',
  'floor': '切り捨て',
  'ceil': '切り上げ'
};
bool allowedElement(String source, String key) =>
    elements.containsKey(key) &&
    (key == 'panel' ||
        (source == 'hp' ? !key.startsWith('score') : key.startsWith('score')));
Data exact(Object? raw, Iterable<String> keys, String at) {
  if (raw is! Data ||
      raw.length != keys.length ||
      !keys.every(raw.containsKey)) {
    throw FormatException('$at の項目に不足または未知のキーがあります');
  }
  return raw;
}

class HudClip {
  final String source, element, event;
  // EventRun gives click priority over release. Map only after validating HUD events.
  final ClipSpec spec;
  const HudClip(this.source, this.element, this.event, this.spec);
  Data toJson() =>
      {...spec.toJson(), 'source': source, 'element': element, 'event': event};
  HudClip update(Data patch) => HudClip.parse({...toJson(), ...patch});
  factory HudClip.parse(Data j) {
    final s = j['source'], e = j['element'], v = j['event'];
    exact(
        j,
        [
          'id',
          'source',
          'element',
          'event',
          'target',
          'startMs',
          'durationMs',
          'from',
          'to',
          'curve',
          'enabled',
          if (j['target'] == 'flash') 'color'
        ],
        '区間');
    if (!['score', 'hp'].contains(s) ||
        e is! String ||
        !allowedElement(s, e) ||
        !valueEvents.containsKey(v) ||
        j['target'] == 'depth' ||
        j['startMs'] is! int ||
        j['durationMs'] is! int ||
        j['startMs'] > 5000 ||
        j['durationMs'] > 5000 ||
        j['id'] is! String ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(j['id'])) {
      throw const FormatException('イベント、対象、IDまたは時間が不正です');
    }
    return HudClip(
        s,
        e,
        v,
        ClipSpec.parse(
            {...j, 'event': v.startsWith('cross') ? 'click' : 'release'}));
  }
}

const initialClips = [
  HudClip(
      'hp',
      'gauge',
      'crossDown',
      ClipSpec('danger', 'click', 'flash', 0, 120, 0,
          from: 60, curve: 'linear')),
  HudClip(
      'score',
      'scoreValue',
      'crossUp',
      ClipSpec('bonus', 'click', 'flash', 0, 120, 0,
          from: 60, color: '#FFD700', curve: 'linear')),
];

class HudSettings {
  final Data hp, score, appearance;
  final List<HudClip> clips;
  const HudSettings(
      {this.hp = hpDefaults,
      this.score = scoreDefaults,
      this.appearance = hudAppearance,
      this.clips = initialClips});
  HudSettings copy(
          {Data? hp, Data? score, Data? appearance, List<HudClip>? clips}) =>
      HudSettings(
          hp: hp ?? this.hp,
          score: score ?? this.score,
          appearance: appearance ?? this.appearance,
          clips: clips ?? this.clips);
  HudSettings change(String group, String key, Object value) {
    if (group == 'hp') return copy(hp: {...hp, key: value});
    if (group == 'score') return copy(score: {...score, key: value});
    if (group == 'background') {
      return copy(appearance: {...appearance, 'background': value});
    }
    return copy(appearance: {
      ...appearance,
      group: <String, dynamic>{...appearance[group] as Data, key: value}
    });
  }

  Data toJson() => {
        'hp': hp,
        'score': score,
        'appearance': appearance,
        'clips': clips.map((c) => c.toJson()).toList()
      };
  factory HudSettings.parse(Data j) {
    exact(j, ['hp', 'score', 'appearance', 'clips'], 'HP・スコア');
    Data fields(String group, Object? raw, Data template) {
      final data = exact(raw, template.keys, group);
      for (final key in template.keys) {
        final v = data[key];
        final choices = hudChoices[key];
        bool ok;
        if (template[key] is int) {
          final (min, max) = limits(group, key);
          ok = v is int && v >= min && v <= max;
        } else if (template[key] is bool) {
          ok = v is bool;
        } else if (key == 'text') {
          ok = v is String &&
              v.trim().isNotEmpty &&
              v.characters.length <= 16 &&
              !RegExp(r'[\r\n]').hasMatch(v);
        } else {
          ok = choices != null ? choices.contains(v) : validColor(v);
        }
        if (!ok) throw FormatException('$group.$key が不正です');
      }
      return Map.unmodifiable(
          {for (final key in template.keys) key: data[key]});
    }

    final hp = fields('hp', j['hp'], hpDefaults),
        score = fields('score', j['score'], scoreDefaults);
    if (hp['initialHp'] > hp['maxHp']) {
      throw const FormatException('初期HPが最大HPを超えています');
    }
    final a = exact(j['appearance'], hudAppearance.keys, '外観');
    if (!validColor(a['background'])) throw const FormatException('背景色が不正です');
    final appearance = <String, dynamic>{
      'background': a['background'],
      for (final k in elements.keys) k: fields(k, a[k], hudAppearance[k])
    };
    final clips = <HudClip>[], ids = <String>{};
    if (j['clips'] is! List) throw const FormatException('区間は配列で指定してください');
    for (final raw in j['clips']) {
      try {
        final c = HudClip.parse(raw);
        if (!ids.add(c.spec.id)) throw const FormatException('区間ID重複');
        clips.add(c);
      } catch (_) {
        throw FormatException('区間${clips.length + 1}のID、対象または値が不正です');
      }
    }
    return HudSettings(
        hp: hp,
        score: score,
        appearance: Map.unmodifiable(appearance),
        clips: List.unmodifiable(clips));
  }
}
