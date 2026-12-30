import '../motion/timeline.dart';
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
      required this.timeline,
      this.review,
      this.outline = false,
      required this.appearance,
      required this.zoom,
      required this.onHold,
      required this.effects,
      required this.confirm});
  final ButtonSettings settings;
  final Timeline timeline;
  final Data? review;
  final bool outline;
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
  Data? live;
  Data get frame => widget.effects
      ? (widget.review ?? live ?? idle(widget.appearance['fill']))
      : idle(widget.appearance['fill']);

  Size get size => Size(
      math.max(48.0, widget.appearance['width'] * widget.zoom),
      math.max(48.0, widget.appearance['height'] * widget.zoom));
  final time = clock.stopwatch()..start();
  final motion = LiveMotion();
  late final Ticker ticker = createTicker((_) {
    setState(() => evaluate(time.elapsed));
  });
  int? pointer;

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
    live = null;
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
    live = motion.sample(now);
    if (!motion.active(now)) {
      if (!motion.pressed) live = null;
      ticker.stop();
    } else if (!ticker.isActive) {
      ticker.start();
    }
  }

  void down(int id, [Duration? stamp]) {
    if (pointer != null) return;
    final now = stamp ?? time.elapsed;
    if (widget.effects &&
        !motion.down(
            now, widget.timeline, widget.settings, widget.appearance['fill'])) {
      return;
    }
    pointer = id;
    widget.onHold(true);
    if (widget.effects) {
      setState(() => evaluate(now));
    }
  }

  void up(int id, bool inside, [Duration? stamp]) {
    if (pointer != id) return;
    pointer = null;
    final now = stamp ?? time.elapsed;
    motion.up(now, inside);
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
        final now = time.elapsed;
        down(-1, now);
        up(-1, true, now);
      },
      child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => down(e.pointer),
          onPointerUp: (e) => up(e.pointer, size.contains(e.localPosition)),
          onPointerCancel: (e) => up(e.pointer, false),
          child: Container(
              width: size.width,
              height: size.height,
              foregroundDecoration: widget.outline
                  ? BoxDecoration(border: Border.all(color: Colors.cyanAccent))
                  : null,
              child: Center(
                  child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setTranslationRaw(frame['x'] * widget.zoom,
                            frame['y'] * widget.zoom, 0)
                        ..rotateZ(frame['rotation'] * math.pi / 180)
                        ..multiply(Matrix4.diagonal3Values(
                            frame['scaleX'] / 100, frame['scaleY'] / 100, 1)),
                      transformHitTests: false,
                      child: Opacity(
                          opacity: frame['opacity'] / 100, child: face()))))));
  Widget face() {
    final a = widget.appearance;
    final z = widget.zoom;
    double n(String key) => a[key] * z;
    final radius =
        BorderRadius.circular(math.min(n('radius'), n('height') / 2));
    final factor = shadowFactor(frame['depth'] / 100, a['shadowRestPercent']);
    return Container(
        width: n('width'),
        height: n('height'),
        decoration: BoxDecoration(
            color: colorOf(frame['fill']),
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
                          color: colorOf(a['text'])))),
              if (frame['flash'] > 0)
                ColoredBox(
                    color: colorOf(frame['color'])
                        .withAlpha((frame['flash'] * 2.55).round()))
            ])));
  }
}

Color colorOf(String hex) =>
    Color(0xff000000 | int.parse(hex.substring(1), radix: 16));

double fitZoom(Size box, Json a, [Timeline timeline = const Timeline()]) {
  final blur = a['shadow'] ? a['shadowBlur'] * 1.8 : 0.0;
  double extent(String dim, String offset) =>
      1.3 * (a[dim] + 2 * (blur + (a['shadow'] ? a[offset].abs() : 0)));
  double w = extent('width', 'shadowX'), h = extent('height', 'shadowY');
  final clips = timeline.custom?.where((c) => c.enabled);
  if (clips != null) {
    double bound(String key, double start) {
      var limit = start;
      for (final c in clips.where((c) => c.channels.contains(key))) {
        for (final v in [c.from, c.to]) {
          if (v is num) limit = math.max(limit, v.abs().toDouble());
        }
      }
      return limit *
          (clips.any(
                  (c) => c.channels.contains(key) && c.curve == 'easeOutBack')
              ? 1.25
              : 1);
    }

    w *= bound('scaleX', 100) / 130;
    h *= bound('scaleY', 100) / 130;
    if (bound('rotation', 0) > 0) {
      w = h = math.sqrt(w * w + h * h);
    }
    w += 2 * bound('x', 0);
    h += 2 * bound('y', 0);
  }
  return math.min(1.0, math.min(box.width / w, box.height / h));
}
