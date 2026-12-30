import 'dart:math' as math;
import 'button_settings.dart';

const events = {
  'press': '押下開始',
  'release': '解除',
  'click': 'クリック成立',
  'cancel': 'キャンセル'
};
const targets = {
  'scale': ('拡縮', 25, 200, '%'),
  'scaleX': ('横伸縮', 25, 200, '%'),
  'scaleY': ('縦伸縮', 25, 200, '%'),
  'x': ('移動 X', -120, 120, 'px'),
  'y': ('移動 Y', -120, 120, 'px'),
  'rotation': ('回転', -360, 360, '°'),
  'opacity': ('不透明度', 0, 100, '%'),
  'fill': ('塗り色', 0, 0, 'RGB'),
  'flash': ('フラッシュ', 0, 100, '%'),
  'depth': ('影の押し込み', 0, 100, '%')
};
const curves = {
  'linear': 'Linear',
  'easeOutQuad': 'EaseOutQuad',
  'easeOutCubic': 'EaseOutCubic',
  'easeOutBack': 'Back'
};
typedef Data = Map<String, dynamic>;
bool validColor(Object? v) =>
    v is String && RegExp(r'^#[0-9A-F]{6}$').hasMatch(v);
bool validValue(String target, Object? v) {
  final info = targets[target]!;
  return target == 'fill'
      ? validColor(v)
      : v is num && v >= info.$2 && v <= info.$3;
}

class ClipSpec {
  final String id, event, target, curve, color;
  final int start, duration;
  final Object from, to;
  final bool enabled;
  const ClipSpec(
      this.id, this.event, this.target, this.start, this.duration, this.to,
      {this.from = 'current',
      this.curve = 'easeOutQuad',
      this.color = '#FFFFFF',
      this.enabled = true});
  int get end => start + duration;
  List<String> get channels =>
      target == 'scale' ? ['scaleX', 'scaleY'] : [target];
  Data toJson() => {
        'id': id,
        'event': event,
        'target': target,
        'startMs': start,
        'durationMs': duration,
        'from': from,
        'to': to,
        'curve': curve,
        'enabled': enabled,
        if (target == 'flash') 'color': color
      };
  ClipSpec withFields(Data changes) =>
      ClipSpec.parse({...toJson(), ...changes});
  factory ClipSpec.parse(Data v) {
    final c = ClipSpec(v['id'], v['event'], v['target'], v['startMs'],
        v['durationMs'], v['to'],
        from: v['from'],
        curve: v['curve'],
        enabled: v['enabled'],
        color: v['target'] == 'flash' ? v['color'] : '#FFFFFF');
    if (c.id.trim().isEmpty ||
        !events.containsKey(c.event) ||
        !targets.containsKey(c.target) ||
        !curves.containsKey(c.curve) ||
        c.start < 0 ||
        c.duration < 0 ||
        c.end > 5000 ||
        (c.from != 'current' && !validValue(c.target, c.from)) ||
        (c.to != 'base' && !validValue(c.target, c.to)) ||
        !validColor(c.color) ||
        (c.target != 'flash' && v.containsKey('color'))) {
      throw const FormatException('Invalid clip');
    }
    return c;
  }
}

class Timeline {
  final List<ClipSpec>? custom;
  final bool ignore;
  const Timeline([this.custom, this.ignore = false]);
  Data toJson() => {
        'mode': custom == null ? 'simple' : 'custom',
        'retrigger': ignore ? 'ignore' : 'restart',
        'clips': [for (final c in custom ?? <ClipSpec>[]) c.toJson()]
      };
  factory Timeline.parse(Data v) {
    final ids = <String>{};
    final clips = [for (final j in v['clips'] as List) ClipSpec.parse(j)];
    if (!['simple', 'custom'].contains(v['mode']) ||
        !['restart', 'ignore'].contains(v['retrigger']) ||
        clips.any((c) => !ids.add(c.id)) ||
        (v['mode'] == 'simple' && clips.isNotEmpty)) {
      throw const FormatException('Invalid timeline');
    }
    return Timeline(v['mode'] == 'simple' ? null : List.unmodifiable(clips),
        v['retrigger'] == 'ignore');
  }
  List<ClipSpec> resolve(ButtonSettings m) =>
      custom ??
      [
        ClipSpec('p', 'press', 'scale', 0, m.pressMs, m.pressScale),
        ClipSpec('pd', 'press', 'depth', 0, m.pressMs, 100),
        ClipSpec('r', 'release', 'scale', 0, 90, m.peakScale,
            curve: 'easeOutCubic'),
        ClipSpec('s', 'release', 'scale', 90, m.settleMs, 100),
        const ClipSpec('rd', 'release', 'depth', 0, 90, 0),
        const ClipSpec('c', 'cancel', 'scale', 0, 90, 100),
        const ClipSpec('cd', 'cancel', 'depth', 0, 90, 0),
      ];
}

Data idle(String fill) => {
      'scaleX': 100,
      'scaleY': 100,
      'x': 0,
      'y': 0,
      'rotation': 0,
      'opacity': 100,
      'fill': fill,
      'flash': 0,
      'depth': 0,
      'color': '#FFFFFF'
    };

double ease(String curve, double u) {
  final t = u - 1;
  return switch (curve) {
    'linear' => u,
    'easeOutQuad' => 1 - t * t,
    'easeOutCubic' => 1 + t * t * t,
    'easeOutBack' => 1 + 2.70158 * t * t * t + 1.70158 * t * t,
    _ => throw ArgumentError(curve)
  };
}

class _Segment {
  final ClipSpec clip;
  final Object from, to;
  _Segment(this.clip, this.from, this.to);
  Object value(num ms) {
    if (ms >= clip.end) return to;
    final f = ease(clip.curve, (ms - clip.start) / clip.duration);
    num lerp(num a, num b) => a + (b - a) * f;
    if (from is String) {
      int channel(Object v, int i) =>
          int.parse((v as String).substring(i, i + 2), radix: 16);
      return '#${[
        1,
        3,
        5
      ].map((i) => lerp(channel(from, i), channel(to, i)).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';
    }
    final n = lerp(from as num, to as num);
    if (clip.target.startsWith('scale')) return math.max(0, n);
    return ['opacity', 'depth', 'flash'].contains(clip.target)
        ? n.clamp(0, 100)
        : n;
  }
}

// Resolve each channel once, including the value at each interruption.
class EventRun {
  final Data initial;
  final tracks = <String, List<_Segment>>{};
  final returns = <String, int>{};
  final conflicts = <String>{};
  int length = 0;
  EventRun(List<ClipSpec> clips, String event, Data base, this.initial) {
    final success = event == 'release' || event == 'click';
    final order = success ? ['release', 'click'] : [event];
    for (final key in base.keys.where((k) => k != 'color')) {
      final winners = <int, ClipSpec>{};
      for (final e in order) {
        for (final c in clips) {
          if (c.enabled && c.event == e && c.channels.contains(key)) {
            winners[c.start] = c;
          }
        }
      }
      final segments = tracks[key] = [];
      final times = winners.keys.toList()..sort();
      for (final t in times) {
        final c = winners[t]!;
        final previous = segments.lastOrNull;
        if ((previous != null && previous.clip.end > t) ||
            clips
                    .where((v) =>
                        v.enabled &&
                        order.contains(v.event) &&
                        v.channels.contains(key) &&
                        v.start == t)
                    .length >
                1) {
          conflicts.add(
              '${targets[key]!.$1} · $t ms → ${events[c.event]} ${c.id} 優先');
        }
        final current = previous?.value(t) ?? initial[key];
        segments.add(_Segment(c, c.from == 'current' ? current : c.from,
            c.to == 'base' ? base[key] : c.to));
      }
      final last = segments.lastOrNull;
      length = math.max(length, last?.clip.end ?? 0);
      final end = last?.to ?? initial[key];
      if ((event != 'press' || last == null) && end != base[key]) {
        final start = last?.clip.end ?? 0;
        returns[key] = start;
        segments.add(_Segment(
            ClipSpec('', event, key, start, 90, 'base',
                color: last?.clip.color ?? initial['color']),
            end,
            base[key]));
        length = math.max(length, start + 90);
      }
    }
  }
  Data sample(num ms) {
    final result = {...initial};
    for (final entry in tracks.entries) {
      for (final s in entry.value.reversed) {
        if (ms >= s.clip.start) {
          result[entry.key] = s.value(ms);
          if (entry.key == 'flash') {
            result['color'] = s.clip.color;
          }
          break;
        }
      }
    }
    return result;
  }

  factory EventRun.review(
      List<ClipSpec> clips, String event, String fill, int hold) {
    final base = idle(fill);
    final press = EventRun(clips, 'press', base, base);
    return event == 'press'
        ? press
        : EventRun(clips, event, base, press.sample(hold));
  }
}

class LiveMotion {
  EventRun? run;
  late List<ClipSpec> clips;
  late Data base;
  bool policy = false, ignoring = false, pressed = false;
  Duration since = Duration.zero;
  double elapsed(Duration now) => (now - since).inMicroseconds / 1000;
  bool active(Duration now) => run != null && elapsed(now) < run!.length;
  Data? sample(Duration now) => run?.sample(elapsed(now));
  void reset() {
    run = null;
    pressed = false;
    ignoring = false;
  }

  bool down(
      Duration now, Timeline timeline, ButtonSettings settings, String fill) {
    if (ignoring && active(now)) return false;
    policy = timeline.ignore;
    clips = timeline.resolve(settings);
    base = idle(fill);
    final current = active(now) ? sample(now)! : base;
    run = EventRun(clips, 'press', base, current);
    since = now;
    pressed = true;
    ignoring = false;
    return true;
  }

  void up(Duration now, bool inside) {
    if (!pressed) return;
    run = EventRun(clips, inside ? 'release' : 'cancel', base, sample(now)!);
    since = now;
    pressed = false;
    ignoring = policy;
  }
}
