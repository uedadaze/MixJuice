import 'dart:math' as math;
import '../motion/timeline.dart';
import 'settings.dart';

class HudInput {
  final num ms;
  final String source;
  final int value;
  final bool absolute;
  const HudInput(this.ms, this.source, this.value, {this.absolute = false});
}

final scenarios = <String, List<HudInput>>{
  '連続被弾と回復': [
    for (final t in [0, 50, 100]) HudInput(t, 'hp', -20),
    for (int i = 0; i < 3; i++) const HudInput(400, 'hp', 10)
  ],
  '10連続加点': [for (int i = 0; i < 10; i++) HudInput(i * 50, 'score', 100)],
  '危険域の往復': [
    for (int i = 0; i < 6; i++) HudInput(i * 100, 'hp', i < 4 ? -20 : 10)
  ]
};

class _Tween {
  final num start, from, to;
  final int duration;
  final String curve;
  const _Tween(this.start, this.duration, this.from, this.to, this.curve);
  _Tween.fixed(num v) : this(0, 0, v, v, 'linear');
  num get end => start + duration;
  double at(num t) {
    if (t >= end) return to.toDouble();
    if (t <= start) return from.toDouble();
    return from + (to - from) * ease(curve, (t - start) / duration);
  }
}

String scoreText(double value, Data settings) {
  final n = switch (settings['rounding']) {
    'floor' => value.floor(),
    'ceil' => value.ceil(),
    _ => value.round()
  };
  final s = n.toString();
  return settings['grouping']
      ? s.replaceAllMapped(RegExp(r'\d(?=(\d{3})+$)'), (m) => '${m[0]},')
      : s;
}

typedef _Track = ({num start, EventRun run});

class HudSimulation {
  final HudSettings config;
  late int hp = config.hp['initialHp'], score = config.score['initialScore'];
  late _Tween _back = _Tween.fixed(hp), _count = _Tween.fixed(score);
  _Tween _rise = _Tween.fixed(100), _settle = _Tween.fixed(100);
  final counts = <String, int>{};
  List<String> last = [];
  final _tracks = <(String, String), _Track>{};
  HudSimulation(this.config);
  int get maximum => config.hp['maxHp'];
  bool get low => hp * 100 <= maximum * config.hp['lowPercent'];
  bool get above => score >= config.score['threshold'];
  double back(num t) => _back.at(t).clamp(hp.toDouble(), maximum.toDouble());
  double displayed(num t) => _count.at(t);
  double peak(num t) => t < _settle.start ? _rise.at(t) : _settle.at(t);
  String text(num t) => scoreText(displayed(t), config.score);
  num get end => [
        _back.end,
        _count.end,
        _settle.end,
        for (final track in _tracks.values) track.start + track.run.length
      ].reduce(math.max);
  void converge() {
    _back = _Tween.fixed(hp);
    _count = _Tween.fixed(score);
    _rise = _settle = _Tween.fixed(100);
    _tracks.clear();
  }

  String color(String element) {
    final a = config.appearance[element];
    return element == 'gauge' ? a[low ? 'danger' : 'front'] : a['color'];
  }

  Data frame(String element, num t) {
    final f = idle(color(element));
    for (final entry in _tracks.entries) {
      final (key, channel) = entry.key;
      if (key != element) continue;
      final track = entry.value;
      if (t >= track.start + track.run.length) continue;
      final values = track.run.sample(t - track.start);
      f[channel] = values[channel];
      if (channel == 'flash') f['color'] = values['color'];
    }
    return f;
  }

  void apply(HudInput input, {bool effects = true}) {
    final t = input.ms;
    final health = input.source == 'hp';
    final old = health ? hp : score;
    final next = (input.absolute ? input.value : old + input.value)
        .clamp(0, health ? maximum : 999999999);
    if (next == old) return;
    final up = next > old;
    final wasHigh = health ? !low : above;
    final before = {
      for (final e in config.clips
          .where((c) => c.source == input.source)
          .map((c) => c.element)
          .toSet())
        e: frame(e, t)
    };
    if (health) {
      final prior = back(t);
      hp = next;
      final a = config.hp;
      final from = up ? math.max(prior, hp.toDouble()) : prior;
      _back = up && (a['recovery'] == 'snap' || from == hp)
          ? _Tween.fixed(hp)
          : _Tween(t + (up ? 0 : a['delayMs'] as int), a['followMs'], from, hp,
              a['followCurve']);
    } else {
      final a = config.score;
      final current = peak(t), prior = displayed(t);
      score = next;
      _count = _Tween(t, a['countMs'], prior, score, a['countCurve']);
      _rise = _Tween(t, up ? a['riseMs'] : 0, current,
          up ? a['peakPercent'] : current, 'easeOutCubic');
      _settle = _Tween(_rise.end, a['settleMs'], _rise.to, 100, 'easeOutQuad');
    }
    final high = health ? !low : above;
    final fired = [
      up ? 'increase' : 'decrease',
      if (high != wasHigh) high ? 'crossUp' : 'crossDown'
    ];
    last = [for (final e in fired) '${input.source}.$e'];
    for (final key in last) {
      counts[key] = (counts[key] ?? 0) + 1;
    }
    if (!effects) {
      converge();
      return;
    }
    // Preserve unrelated channels, even when a second input has the same timestamp.
    for (final e in before.keys) {
      final rows = [
        for (final c in config.clips)
          if (c.source == input.source &&
              c.element == e &&
              c.spec.enabled &&
              fired.contains(c.event))
            c.spec
      ];
      final base = idle(color(e));
      for (final k in rows.expand((c) => c.channels).toSet()) {
        final initial = {
          ...base,
          k: before[e]![k],
          if (k == 'flash') 'color': before[e]!['color']
        };
        final channel = [
          for (final c in rows)
            if (c.channels.contains(k))
              c.target == 'scale' ? c.withFields({'target': k}) : c
        ];
        _tracks[(e, k)] =
            (start: t, run: EventRun(channel, 'release', base, initial));
      }
    }
  }

  static HudSimulation replay(
      HudSettings settings, List<HudInput> inputs, num t,
      {bool effects = true}) {
    final sim = HudSimulation(settings);
    for (final i in inputs) {
      if (i.ms > t) break;
      sim.apply(i, effects: effects);
    }
    return sim;
  }

  static num length(HudSettings settings, List<HudInput> inputs) => math.max(
      inputs.lastOrNull?.ms ?? 0,
      replay(settings, inputs, double.infinity).end);
}
