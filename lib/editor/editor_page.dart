// Keep compatibility with Flutter versions before the Material package split.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../motion/button_settings.dart';
import 'preview_button.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  ButtonSettings settings = bounce;
  bool effects = true;
  int count = 0;
  final previewKey = GlobalKey<PreviewButtonState>();
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void reset() {
    scroll.jumpTo(0);
    setState(() {
      previewKey.currentState?.cancelInput();
      effects = true;
      settings = bounce;
      count = 0;
    });
  }

  Widget preset(String name, ButtonSettings values) {
    final selected = settings == values;
    return Semantics(
        selected: selected,
        child: OutlinedButton(
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                backgroundColor:
                    selected ? const Color(0xffe9e4ff) : Colors.white),
            onPressed: () => setState(() => settings = values),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (selected) const Icon(Icons.check, size: 18),
              Text(name)
            ])));
  }

  Widget parameter(Parameter p) {
    final value = p.read(settings);
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(p.label),
        Text('$value${p.unit}',
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: Color(0xff5235af)))
      ]),
      Semantics(
          label: p.label,
          child: Slider(
              key: ValueKey(p),
              value: value.toDouble(),
              min: p.min.toDouble(),
              max: p.max.toDouble(),
              divisions: (p.max - p.min) ~/ p.step,
              semanticFormatterCallback: (v) => '${v.round()}${p.unit}',
              onChanged: (v) =>
                  setState(() => settings = p.update(settings, v.round()))))
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final preview = Stack(alignment: Alignment.center, children: [
      PreviewButton(
          key: previewKey,
          settings: settings,
          effects: effects,
          confirm: () => setState(() => count++)),
      Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('決定 $count回',
                  style: const TextStyle(color: Colors.white70))))
    ]);
    final editor = Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('演出',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Semantics(
                    label: '演出',
                    child: Switch(
                        value: effects,
                        onChanged: (v) => setState(() => effects = v))),
                const Spacer(),
                if (settings != bounce && settings != subtle) const Text('カスタム')
              ]),
              Wrap(
                  spacing: 8,
                  children: [preset('控えめ', subtle), preset('弾む', bounce)]),
              const Divider(height: 28),
              for (final p in Parameter.values) parameter(p),
              const Text('離してから90 msで反発の頂点',
                  style: TextStyle(color: Color(0xff565b70)))
            ])));
    return Scaffold(
        backgroundColor: const Color(0xff172036),
        body: SafeArea(
            child: Column(children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                const Expanded(
                    child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Text('MixJuice',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w800)))),
                TextButton(
                    onPressed: reset,
                    style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size(64, 48)),
                    child: const Text('初期化'))
              ])),
          Expanded(child: LayoutBuilder(builder: (context, box) {
            if (box.maxHeight < 420 && box.maxWidth >= 540) {
              return Row(children: [
                Expanded(child: preview),
                Expanded(child: editor)
              ]);
            }
            return Column(children: [
              SizedBox(
                  height: (box.maxHeight * .29).clamp(160.0, 260.0),
                  child: preview),
              Expanded(child: editor)
            ]);
          }))
        ])));
  }
}
