import 'button_settings.dart';

enum _Phase { idle, press, release, cancel }

class ButtonMotion {
  static const releaseMs = 90;
  _Phase _phase = _Phase.idle;
  ButtonSettings _settings = bounce;
  double _start = 1;
  Duration _since = Duration.zero;

  void press(Duration now, ButtonSettings settings) {
    _begin(now, _Phase.press);
    _settings = settings;
  }

  void release(Duration now, {bool inside = true}) {
    if (_phase == _Phase.press) {
      _begin(now, inside ? _Phase.release : _Phase.cancel);
    }
  }

  void _begin(Duration now, _Phase phase) {
    _start = sample(now).scale;
    _since = now;
    _phase = phase;
  }

  void reset() => _phase = _Phase.idle;

  ({double scale, bool active}) sample(Duration now) {
    final elapsed = (now - _since).inMicroseconds / 1000;
    final peak = _settings.peakScale / 100;
    ({double scale, bool active}) segment(
        double from, double to, double ms, int length,
        {bool cubic = false}) {
      if (ms >= length || from == to) return (scale: to, active: false);
      final remaining = 1 - (ms / length).clamp(0, 1);
      return (
        scale:
            to + (from - to) * remaining * remaining * (cubic ? remaining : 1),
        active: true
      );
    }

    return switch (_phase) {
      _Phase.idle => (scale: 1.0, active: false),
      _Phase.press =>
        segment(_start, _settings.pressScale / 100, elapsed, _settings.pressMs),
      _Phase.cancel => segment(_start, 1, elapsed, releaseMs),
      _Phase.release when elapsed < releaseMs => (
          scale: segment(_start, peak, elapsed, releaseMs, cubic: true).scale,
          active: _start != peak || peak != 1
        ),
      _Phase.release =>
        segment(peak, 1, elapsed - releaseMs, _settings.settleMs),
    };
  }
}
