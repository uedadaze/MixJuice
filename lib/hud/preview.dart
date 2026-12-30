import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../editor/preview_button.dart';
import 'simulation.dart';
import 'settings.dart';

class HudPreview extends StatelessWidget {
  final HudSimulation state;
  final num time;
  final String? background;
  const HudPreview(
      {super.key, required this.state, required this.time, this.background});
  @override
  Widget build(BuildContext context) {
    final a = state.config.appearance;
    final p = a['panel'];
    bool show(String key) => a[key]['visible'];
    final width = (p['width'] as int).toDouble();
    final padding = (p['padding'] as int).toDouble();
    final inner = width - 2 * padding;
    final gauge = a['gauge'];
    final rounded = BorderRadius.circular(
        math.min(gauge['height'] / 2, gauge['radius'].toDouble()));
    Widget animated(String key, Widget child, {BorderRadius? radius}) {
      final f = state.frame(key, time);
      final zoom = key == 'scoreValue' ? state.peak(time) / 100 : 1.0;
      return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setTranslationRaw(f['x'].toDouble(), f['y'].toDouble(), 0)
            ..rotateZ(f['rotation'] * math.pi / 180)
            ..multiply(Matrix4.diagonal3Values(
                f['scaleX'] * zoom / 100, f['scaleY'] * zoom / 100, 1)),
          child: Opacity(
              opacity: f['opacity'] / 100,
              child: Stack(children: [
                child,
                if (f['flash'] > 0 && (key != 'panel' || show('panel')))
                  Positioned.fill(
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              borderRadius: radius,
                              color: colorOf(f['color'])
                                  .withAlpha((f['flash'] * 2.55).round()))))
              ])));
    }

    Color fill(String key) => colorOf(state.frame(key, time)['fill']);
    final hpText = '${state.hp} / ${state.maximum}';
    final scoreText = state.text(time);
    Widget text(String k, String value) {
      final data = a[k];
      return animated(
          k,
          Text(value,
              softWrap: false,
              style: TextStyle(
                  fontSize: data['size'].toDouble(),
                  height: 1.2,
                  color: fill(k),
                  fontWeight: data['bold'] == true
                      ? FontWeight.bold
                      : FontWeight.w500)));
    }

    Widget line(String label, String key, String number) {
      final labelWidth =
          (a[label]['size'] as int) * a[label]['text'].toString().runes.length;
      final peak =
          key == 'scoreValue' ? state.config.score['peakPercent'] / 100 : 1.0;
      final size = a[key]['size'] as int;
      final numberWidth =
          size * (key == 'scoreValue' ? 11 : hpText.length) * .72 * peak;
      final stacked = show(label) &&
          show(key) &&
          (labelWidth + numberWidth + 12) *
                  MediaQuery.textScalerOf(context).scale(1) >
              inner;
      Widget fitted(Widget child) =>
          FittedBox(fit: BoxFit.scaleDown, child: child);
      final children = <Widget>[
        if (show(label)) fitted(text(label, a[label]['text'])),
        if (show(key))
          Padding(
              padding: EdgeInsets.symmetric(vertical: size * (peak - 1) * .6),
              child: FractionallySizedBox(
                  widthFactor: 1 / peak,
                  alignment: Alignment.centerRight,
                  child: Align(
                      alignment: Alignment.center,
                      child: fitted(text(key, number)))))
      ];
      if (stacked || children.length < 2) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children);
      }
      return Row(children: [
        Flexible(child: children.first),
        Expanded(flex: 2, child: children.last)
      ]);
    }

    final radius = BorderRadius.circular(p['radius'].toDouble());
    Widget layer(num value, Color color) => Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
            widthFactor: value / state.maximum,
            child: ColoredBox(color: color, child: const SizedBox.expand())));
    final visible = elements.keys.any(show);
    final panel = animated(
        'panel',
        Container(
            width: width,
            padding: EdgeInsets.all(padding),
            decoration: show('panel')
                ? BoxDecoration(color: fill('panel'), borderRadius: radius)
                : null,
            foregroundDecoration: show('panel') && p['borderWidth'] > 0
                ? BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(
                        color: colorOf(p['borderColor']),
                        width: p['borderWidth'].toDouble()))
                : null,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  line('hpLabel', 'hpValue', hpText),
                  if (state.low &&
                      (show('gauge') || show('hpLabel') || show('hpValue')))
                    const Align(
                        alignment: Alignment.centerLeft,
                        child: ColoredBox(
                            color: Colors.black87,
                            child: Text('低HP',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)))),
                  if (show('gauge'))
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: animated(
                            'gauge',
                            ClipRRect(
                                borderRadius: rounded,
                                child: SizedBox(
                                    height: gauge['height'].toDouble(),
                                    child:
                                        Stack(fit: StackFit.expand, children: [
                                      ColoredBox(
                                          color: colorOf(gauge['empty'])),
                                      if (state.back(time) > 0)
                                        layer(state.back(time),
                                            colorOf(gauge['back'])),
                                      if (state.hp > 0)
                                        layer(state.hp, fill('gauge'))
                                    ]))),
                            radius: rounded)),
                  line('scoreLabel', 'scoreValue', scoreText)
                ])),
        radius: radius);
    return ColoredBox(
        color: colorOf(background ?? a['background']),
        child: Center(
            child: Semantics(
                label: visible
                    ? [
                        if (show('hpValue') || show('gauge')) 'HP $hpText',
                        if (state.low) '低HP',
                        if (show('scoreValue')) 'スコア ${state.score}'
                      ].join('、')
                    : null,
                excludeSemantics: visible,
                child: visible
                    ? FittedBox(fit: BoxFit.scaleDown, child: panel)
                    : const ColoredBox(
                        color: Colors.black87,
                        child: Text('外観で表示する要素を選んでください',
                            style: TextStyle(color: Colors.white))))));
  }
}
