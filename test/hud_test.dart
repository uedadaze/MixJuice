import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/hud/simulation.dart';
import 'package:mix_juice/hud/settings.dart';
import 'package:mix_juice/motion/timeline.dart';

void main() {
  const defaults = HudSettings();
  test('snap and continue at all sample times including reverse seeks', () {
    final seq = scenarios.values.first;
    for (final recovery in ['snap', 'continue']) {
      final config = defaults.change('hp', 'recovery', recovery);
      for (final (t, h, b) in [
        (800, 70, 70),
        (600, 70, 77.5),
        (400, 70, 85),
        (300, 40, 100),
        (100, 40, 100),
        (50, 60, 100),
        (0, 80, 100)
      ]) {
        final s = HudSimulation.replay(config, seq, t);
        expect(s.hp, h);
        expect(
            s.back(t), closeTo(t >= 400 && recovery == 'snap' ? 70 : b, .0001));
      }
      expect(HudSimulation.replay(config, seq, 399).back(400), 85);
    }
  });
  test('reschedule at current back and do not restart unchanged values', () {
    final s = HudSimulation(defaults)
      ..apply(const HudInput(0, 'hp', -20))
      ..apply(const HudInput(400, 'hp', -200));
    expect(s.back(600), 90);
    s.apply(const HudInput(700, 'hp', -10));
    expect(s.back(800), 45);
    expect(s.counts['hp.decrease'], 2);
    s.converge();
    expect(s.back(900), 0);
    final zero = HudSimulation(defaults.change('hp', 'followMs', 0))
      ..apply(const HudInput(0, 'hp', -20));
    expect(zero.back(199), 100);
    expect(zero.back(200), 80);
    zero.apply(const HudInput(210, 'hp', 300));
    expect(zero.hp, 100);
  });
  test('score retarget from fractional value, round only for display', () {
    final s = HudSimulation(defaults)
      ..apply(const HudInput(0, 'score', 100))
      ..apply(const HudInput(150, 'score', 100));
    expect(s.score, 200);
    expect(s.displayed(150), 50);
    expect(s.displayed(300), 125);
    expect(s.displayed(450), 200);
    for (final e
        in {'floor': '999', 'nearest': '1,000', 'ceil': '1,000'}.entries) {
      expect(scoreText(999.5, {...scoreDefaults, 'rounding': e.key}), e.value);
    }
    final ten =
        HudSimulation.replay(defaults, scenarios.values.elementAt(1), 750);
    expect(ten.text(750), '1,000');
    expect(ten.counts['score.crossUp'], 1);
    ten.apply(const HudInput(750, 'score', -1));
    expect(ten.counts['score.crossDown'], 1);
    ten.apply(const HudInput(800, 'score', -2000));
    expect(ten.score, 0);
    ten.apply(const HudInput(900, 'score', 1000000000));
    expect(ten.score, 999999999);
    expect(ten.peak(960), 120);
    ten.converge();
    expect(ten.peak(960), 100);
  });
  test('crossings, no-op, interruption and effects off', () {
    final s = HudSimulation.replay(defaults, scenarios.values.last, 500);
    expect(s.counts['hp.crossDown'], 1);
    expect(s.counts['hp.crossUp'], 1);
    s.apply(const HudInput(510, 'hp', -10));
    expect(s.low, true);
    expect(s.frame('gauge', 510)['flash'], 60);
    s.apply(const HudInput(510, 'score', 1000));
    expect(s.frame('scoreValue', 570)['flash'], 30);
    expect(s.frame('gauge', 570)['flash'], 30);
    s.apply(const HudInput(580, 'hp', 1), effects: false);
    expect(s.low, false);
    expect(s.back(580), 31);
    expect(s.frame('gauge', 580)['flash'], 0);
    expect(s.counts['hp.crossUp'], 2);
  });
  test('event priority and independent channels', () {
    final config = defaults.copy(clips: const [
      HudClip('hp', 'panel', 'crossDown',
          ClipSpec('a', 'click', 'x', 0, 100, 100, from: 50)),
      HudClip('hp', 'panel', 'decrease',
          ClipSpec('b', 'release', 'x', 0, 100, 10, from: 0)),
      HudClip('hp', 'panel', 'decrease',
          ClipSpec('c', 'release', 'y', 0, 100, 20, from: 10)),
      HudClip('score', 'panel', 'increase',
          ClipSpec('d', 'release', 'x', 0, 100, 20, from: 15))
    ]);
    final s = HudSimulation(config)..apply(const HudInput(0, 'hp', -70));
    expect(s.frame('panel', 0)['x'], 50);
    s.apply(const HudInput(0, 'score', 10));
    expect(s.frame('panel', 0)['x'], 15);
    expect(s.frame('panel', 0)['y'], 10);
    expect(s.frame('panel', 190)['x'], 0);
  });
  test('instant intervals, preemption and unrounded score transitions', () {
    final instant = defaults
        .change('score', 'countMs', 0)
        .change('score', 'riseMs', 0)
        .change('score', 'settleMs', 0)
        .change('hp', 'delayMs', 0)
        .change('hp', 'followMs', 0);
    final s = HudSimulation(instant)
      ..apply(const HudInput(0, 'hp', -70))
      ..apply(const HudInput(0, 'score', 1000));
    expect(s.low, true);
    expect(s.back(0), 30);
    expect(s.displayed(0), 1000);
    expect(s.peak(0), 100);
    s.apply(const HudInput(1, 'hp', 1));
    expect(s.low, false);
    expect(s.counts['hp.crossUp'], 1);
    final v = HudSimulation(defaults)
      ..apply(const HudInput(0, 'score', 100))
      ..apply(const HudInput(1, 'score', 10));
    expect(v.displayed(1), closeTo(1 / 3, .0001));
    final scale = v.peak(30);
    v.apply(const HudInput(30, 'score', -10));
    expect(v.peak(30), scale);
    expect(v.peak(100), lessThan(scale));
    expect(v.peak(170), 100);
  });
  test('fractional low HP boundary and recovery above trailing value', () {
    final h = defaults
        .change('hp', 'maxHp', 101)
        .change('hp', 'recovery', 'continue');
    final s = HudSimulation(h)
      ..apply(const HudInput(0, 'hp', 31, absolute: true));
    expect(s.low, false);
    s.apply(const HudInput(220, 'hp', -1));
    expect(s.low, true);
    s.apply(const HudInput(620, 'hp', 100));
    expect(s.back(620), 101);
    expect(s.back(700), 101);
    expect(s.low, false);
  });
}
