import 'package:clock/clock.dart';
// Keep compatibility with Flutter versions before the Material package split.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../motion/button_motion.dart';
import '../motion/button_settings.dart';

class PreviewButton extends StatefulWidget {
  const PreviewButton(
      {super.key,
      required this.settings,
      required this.effects,
      required this.confirm});
  final ButtonSettings settings;
  final bool effects;
  final VoidCallback confirm;
  @override
  State<PreviewButton> createState() => PreviewButtonState();
}

class PreviewButtonState extends State<PreviewButton>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const size = Size(176, 64);
  final time = clock.stopwatch()..start();
  final motion = ButtonMotion();
  late final Ticker ticker = createTicker((_) {
    setState(() => evaluate(time.elapsed));
  });
  int? pointer;
  double scale = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    pointer = null;
    WidgetsBinding.instance.removeObserver(this);
    ticker.dispose();
    time.stop();
    super.dispose();
  }

  void cancelInput() {
    pointer = null;
    stop();
  }

  void stop() {
    motion.reset();
    ticker.stop();
    scale = 1;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      setState(cancelInput);
    }
  }

  @override
  void didUpdateWidget(PreviewButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.effects) stop();
  }

  void evaluate(Duration now) {
    final frame = motion.sample(now);
    scale = frame.scale;
    if (!frame.active) {
      ticker.stop();
    } else if (!ticker.isActive) {
      ticker.start();
    }
  }

  void down(int id) {
    if (pointer != null) return;
    pointer = id;
    if (widget.effects) {
      final now = time.elapsed;
      motion.press(now, widget.settings);
      setState(() => evaluate(now));
    }
  }

  void up(int id, bool inside) {
    if (pointer != id) return;
    pointer = null;
    final now = time.elapsed;
    motion.release(now, inside: inside);
    setState(() => evaluate(now));
    if (inside) widget.confirm();
  }

  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      label: '決定',
      excludeSemantics: true,
      onTap: () {
        if (pointer != null) return;
        down(-1);
        up(-1, true);
      },
      child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => down(e.pointer),
          onPointerUp: (e) => up(e.pointer, size.contains(e.localPosition)),
          onPointerCancel: (e) => up(e.pointer, false),
          child: SizedBox.fromSize(
              size: size,
              child: Transform.scale(
                  scale: scale,
                  transformHitTests: false,
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          color: const Color(0xffffd166),
                          borderRadius: BorderRadius.circular(16)),
                      child: const Center(
                          child: Text('決定',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 20,
                                  color: Color(0xff182035)))))))));
}
