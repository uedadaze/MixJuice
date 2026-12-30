import 'dart:math' as math;
import '../presets/design.dart';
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
      required this.appearance,
      required this.zoom,
      required this.onHold,
      required this.effects,
      required this.confirm});
  final ButtonSettings settings;
  final bool effects;
  final Json appearance;
  final double zoom;
  final ValueChanged<bool> onHold;
  final VoidCallback confirm;
  @override
  State<PreviewButton> createState() => PreviewButtonState();
}

class PreviewButtonState extends State<PreviewButton>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  double depth = 0;
  Size get size => Size(
      math.max(48.0, widget.appearance['width'] * widget.zoom),
      math.max(48.0, widget.appearance['height'] * widget.zoom));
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
    depth = 0;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      setState(cancelInput);
      widget.onHold(false);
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
    depth = frame.depth;
    if (!frame.active) {
      ticker.stop();
    } else if (!ticker.isActive) {
      ticker.start();
    }
  }

  void down(int id) {
    if (pointer != null) return;
    pointer = id;
    widget.onHold(true);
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
    widget.onHold(false);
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
              child: Center(
                  child: Transform.scale(
                      scale: scale,
                      transformHitTests: false,
                      child: face())))));
  Widget face() {
    final a = widget.appearance;
    final z = widget.zoom;
    double n(String key) => a[key] * z;
    final radius =
        BorderRadius.circular(math.min(n('radius'), n('height') / 2));
    final factor = shadowFactor(depth, a['shadowRestPercent']);
    return Container(
        width: n('width'),
        height: n('height'),
        decoration: BoxDecoration(
            color: colorOf(a['fill']),
            borderRadius: radius,
            boxShadow: [
              if (a['shadow'])
                BoxShadow(
                    color: colorOf(a['shadowColor'])
                        .withAlpha((a['shadowOpacity'] * 2.55).round()),
                    offset: Offset(n('shadowX'), n('shadowY')) * factor,
                    blurRadius: n('shadowBlur') * factor)
            ]),
        child: ClipRRect(
            borderRadius: radius,
            child: Stack(fit: StackFit.expand, children: [
              if (a['gloss'])
                DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                      Colors.white
                          .withAlpha((a['glossOpacity'] * 2.55).round()),
                      Colors.white.withAlpha(0)
                    ],
                            stops: [
                      0,
                      a['glossHeight'] / 100
                    ]))),
              if (a['borderWidth'] > 0)
                DecoratedBox(
                    decoration: BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                            color: colorOf(a['borderColor']),
                            width: n('borderWidth')))),
              Center(
                  child: Text('決定',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20 * z,
                          color: colorOf(a['text']))))
            ])));
  }
}

Color colorOf(String hex) =>
    Color(0xff000000 | int.parse(hex.substring(1), radix: 16));

double fitZoom(Size box, Json a) {
  final blur = a['shadow'] ? a['shadowBlur'] * 1.8 : 0.0;
  double extent(String dim, String offset) =>
      1.3 * (a[dim] + 2 * (blur + (a['shadow'] ? a[offset].abs() : 0)));
  return math.min(
      1.0,
      math.min(box.width / extent('width', 'shadowX'),
          box.height / extent('height', 'shadowY')));
}
