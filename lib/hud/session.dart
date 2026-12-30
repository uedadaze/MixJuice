import 'simulation.dart';
import 'settings.dart';

// Manual input and scenario playback have separate clocks and independent histories.
class HudSession {
  final List<HudInput> inputs = [];
  int settledInputs = 0;
  late HudSimulation manual;
  HudSimulation? review;
  String scenario = scenarios.keys.first;
  bool slow = false, playing = false, matching = false;
  num time = 0, origin = 0, started = 0;
  HudSession(HudSettings config) : manual = HudSimulation(config);
  HudSimulation get current => review ?? manual;
  List<HudInput> get sequence => scenarios[scenario]!;
  void reset(HudSettings config) {
    manual = HudSimulation(config);
    inputs.clear();
    settledInputs = 0;
    review = null;
    playing = false;
    time = 0;
  }

  void configure(HudSettings next) {
    final old = manual;
    reset(next);
    if (old.maximum == manual.maximum &&
        old.config.hp['initialHp'] == next.hp['initialHp']) {
      manual.hp = old.hp;
    }
    if (old.config.score['initialScore'] == next.score['initialScore']) {
      manual.score = old.score;
    }
    manual.counts.addAll(old.counts);
    manual.last = old.last;
    manual.converge();
  }

  void sync(HudSettings next, bool effects) {
    manual = HudSimulation(next);
    for (final (i, input) in inputs.indexed) {
      manual.apply(input, effects: effects && i >= settledInputs);
    }
    if (review != null) seek(time, effects);
  }

  void add(HudInput value, bool effects) {
    if (review != null) {
      review = null;
      playing = false;
      settledInputs = inputs.length;
      manual.converge();
    }
    inputs.add(value);
    manual.apply(value, effects: effects);
    time = value.ms;
  }

  void seek(num t, bool effects) {
    time = t;
    review = HudSimulation.replay(manual.config, sequence, t, effects: effects);
  }

  void stop() {
    playing = false;
    settledInputs = inputs.length;
    review = null;
    manual.converge();
  }
}
