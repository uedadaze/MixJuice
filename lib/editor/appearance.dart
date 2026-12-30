// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../presets/design.dart';
import 'preview_button.dart';

const labels = {
  'width': '幅',
  'height': '高さ',
  'radius': '角丸',
  'fill': '塗り',
  'text': '文字',
  'background': '背景',
  'borderWidth': '枠幅',
  'borderColor': '枠色',
  'gloss': '光沢',
  'glossOpacity': '光沢の濃さ',
  'glossHeight': '光沢の高さ比',
  'shadow': '影',
  'shadowColor': '影の色',
  'shadowOpacity': '影の濃さ',
  'shadowX': '影のずれ X',
  'shadowY': '影のずれ Y',
  'shadowBlur': '影のぼかし',
  'shadowRestPercent': '押下時の影の残量'
};

class AppearancePanel extends StatelessWidget {
  final Json data;
  final void Function(String, Object, bool) change;
  final VoidCallback reset;
  const AppearancePanel(
      {super.key,
      required this.data,
      required this.change,
      required this.reset});
  @override
  Widget build(BuildContext context) => Column(children: [
        TextButton(onPressed: reset, child: const Text('外観を戻す')),
        for (final key in defaults.keys) field(key),
      ]);
  Widget field(String key) {
    final title = labels[key]!;
    final v = data[key];
    if (v is bool) {
      return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          value: v,
          onChanged: (b) => change(key, b, true));
    }
    if (v is String) {
      return ColorField(
          key: ValueKey(key),
          title: title,
          value: v,
          onColor: (c) => change(key, c, true));
    }
    final (min, max) = ranges[key]!;
    final unit = key.contains('Opacity') ||
            key == 'glossHeight' ||
            key == 'shadowRestPercent'
        ? '%'
        : ' px';
    return Column(children: [
      Wrap(spacing: 12, children: [Text(title), Text('$v$unit')]),
      Semantics(
          label: title,
          child: Slider(
              key: ValueKey(key),
              value: v.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max - min,
              semanticFormatterCallback: (n) => '${n.round()}$unit',
              onChanged: (n) => change(key, n.round(), false),
              onChangeEnd: (n) => change(key, n.round(), true)))
    ]);
  }
}

class ColorField extends StatefulWidget {
  final String title, value;
  final ValueChanged<String> onColor;
  const ColorField(
      {super.key,
      required this.title,
      required this.value,
      required this.onColor});
  @override
  State<ColorField> createState() => _ColorFieldState();
}

class _ColorFieldState extends State<ColorField> {
  late final input = TextEditingController(text: widget.value);
  bool invalid = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ColorField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      input.text = widget.value;
      invalid = false;
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        PopupMenuButton<String>(
            tooltip: '${widget.title}のパレット',
            icon: Icon(Icons.palette,
                color: colorOf(widget.value),
                shadows: const [Shadow(blurRadius: 3)]),
            onSelected: (v) {
              setState(() {
                input.text = v;
                invalid = false;
              });
              widget.onColor(v);
            },
            itemBuilder: (_) => [
                  for (final c in [
                    '#FFD166',
                    '#EF476F',
                    '#06D6A0',
                    '#118AB2',
                    '#182035',
                    '#172036',
                    '#000000',
                    '#FFFFFF'
                  ])
                    PopupMenuItem(
                        value: c,
                        child: Row(children: [
                          Icon(Icons.circle, color: colorOf(c)),
                          Text(c)
                        ]))
                ]),
        Expanded(
            child: TextFormField(
                controller: input,
                validator: (_) =>
                    invalid ? '${widget.title}をRGB 6桁で入力してください' : null,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: InputDecoration(
                  labelText: widget.title,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (raw) {
                  final c =
                      '#${raw.toUpperCase().replaceFirst(RegExp(r"^#"), "")}';
                  setState(() => invalid = !rgb.hasMatch(c));
                  if (!invalid) widget.onColor(c);
                }))
      ]));
}
