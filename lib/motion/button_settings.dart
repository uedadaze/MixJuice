typedef ButtonSettings = ({
  int pressScale,
  int pressMs,
  int peakScale,
  int settleMs
});
const subtle = (pressScale: 96, pressMs: 40, peakScale: 102, settleMs: 80);
const bounce = (pressScale: 88, pressMs: 60, peakScale: 110, settleMs: 150);

enum Parameter {
  pressScale('押し込み倍率', 70, 100, 1, '%'),
  pressMs('押し込み時間', 0, 250, 5, ' ms'),
  peakScale('反発倍率', 100, 130, 1, '%'),
  settleMs('復元時間', 0, 500, 5, ' ms');

  const Parameter(this.label, this.min, this.max, this.step, this.unit);
  final String label, unit;
  final int min, max, step;
  int read(ButtonSettings s) => switch (this) {
        pressScale => s.pressScale,
        pressMs => s.pressMs,
        peakScale => s.peakScale,
        settleMs => s.settleMs
      };
  ButtonSettings update(ButtonSettings s, int value) => (
        pressScale: this == pressScale ? value : s.pressScale,
        pressMs: this == pressMs ? value : s.pressMs,
        peakScale: this == peakScale ? value : s.peakScale,
        settleMs: this == settleMs ? value : s.settleMs
      );
}
