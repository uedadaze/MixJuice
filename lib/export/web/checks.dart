import '../../hud/settings.dart';
import '../../hud/simulation.dart';
import '../../motion/timeline.dart';
import '../recipe_writer.dart';
import '../unity/definition.dart';

List<Data> checks(Definition def) {
  final h = def.doc.design.hud;
  if (h != null) {
    return scenarios.entries
        .map((entry) => hudCheck(h, entry.key, entry.value))
        .toList();
  }
  final clips = def.rows.map((r) => r.clip).toList();
  final fill = def.doc.design.appearance['fill'];
  final press = EventRun.review(clips, 'press', fill, 300);
  return [
    for (final success in [true, false])
      (() {
        final event = success ? 'release' : 'cancel';
        final run = EventRun.review(clips, event, fill, 300);
        final times = <num>{-300, -150, -1, 0, run.length};
        for (final c in clips) {
          final offset = c.event == 'press' ? -300 : 0;
          for (final t in [
            c.start - 1,
            c.start,
            c.start + c.duration / 2,
            c.end
          ]) {
            if (t >= 0 && (offset == 0 || t < 300)) times.add(t + offset);
          }
        }
        for (final t in run.returns.values) {
          times.addAll([t, t + 45, t + 90]);
        }
        final sorted = times.toList()..sort();
        return {
          'title': success ? '内側解除' : '外側解除',
          'min': -300,
          'end': sorted.last,
          'inputs': [
            [-300, 'press'],
            [0, event]
          ],
          'rows': [
            for (final t in sorted)
              [
                t,
                t < 0 ? 1 : 2,
                t == -300
                    ? 'press'
                    : t == 0
                        ? event
                        : '観測',
                {
                  ...t < 0 ? press.sample(t + 300) : run.sample(t),
                  'confirmed': success && t >= 0 ? 1 : 0
                }
              ]
          ]
        };
      })()
  ];
}

Data hudCheck(HudSettings h, String title, List<HudInput> seq) {
  final sim = HudSimulation(h);
  final length = HudSimulation.length(h, seq);
  final times = hudTimes(h, title, seq, length);
  final rows = <List>[];
  int index = 0;
  void record(num t, String op) {
    rows.add([
      t,
      index,
      op,
      {
        'hp': sim.hp,
        'maxHp': sim.maximum,
        'back': sim.back(t),
        'low': sim.low,
        'score': sim.score,
        'displayed': sim.displayed(t),
        'text': sim.text(t),
        'peak': sim.peak(t),
        'last': sim.last,
        'frames': {for (final id in elements.keys) id: sim.frame(id, t)}
      }
    ]);
  }

  for (final t in times) {
    final at = seq.where((i) => i.ms == t);
    if (at.isEmpty || (title == '連続被弾と回復' && t == 400)) {
      record(t, at.isEmpty ? '観測' : '回復直前');
    }
    for (final input in at) {
      sim.apply(input);
      index++;
      record(t, '${input.source} ${input.value}');
    }
  }
  return {
    'title': title,
    'min': 0,
    'end': times.last,
    'inputs': [
      for (final input in seq) [input.ms, input.source, input.value]
    ],
    'rows': rows
  };
}
