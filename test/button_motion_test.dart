import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/motion/button_motion.dart';
import 'package:mix_juice/motion/button_settings.dart';

void main() {
  Duration ms(int n) => Duration(milliseconds: n);
  late ButtonMotion motion;
  setUp(() => motion = ButtonMotion()..press(ms(0), bounce));
  void check(int t, double expected) =>
      expect(motion.sample(ms(t)).scale, closeTo(expected, .00001));
  test('hold and release across boundaries', () {
    check(0, 1);
    check(30, .91);
    check(60, .88);
    check(1000, .88);
    expect(motion.sample(ms(1000)).active, isFalse);
    motion.release(ms(1000));
    check(1045, 1.0725);
    check(1090, 1.1);
    check(1165, 1.025);
    check(1240, 1);
    expect(motion.sample(ms(1240)).active, isFalse);
  });
  test('short tap and interrupt without intermediate frames', () {
    motion.release(ms(30));
    check(30, .91);
    check(75, 1.07625);
    motion.press(ms(120), bounce);
    check(120, 1.1);
    check(150, .935);
  });
  test('cancel', () {
    motion.release(ms(60), inside: false);
    check(105, .97);
    check(150, 1);
  });
  test('zero durations', () {
    motion.press(ms(0),
        Parameter.settleMs.update(Parameter.pressMs.update(bounce, 0), 0));
    check(0, .88);
    motion.release(ms(0));
    check(89, 1.1);
    check(90, 1);
  });
  test('no overshoot', () {
    motion.press(ms(0), Parameter.peakScale.update(bounce, 100));
    motion.release(ms(60));
    check(150, 1);
    expect(motion.sample(ms(150)).active, isFalse);
  });
}
