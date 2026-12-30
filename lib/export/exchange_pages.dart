import '../hud/preview.dart';
import '../hud/simulation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../editor/preview_button.dart';
import '../motion/timeline.dart';
import '../presets/design.dart';
import 'button_codec.dart';
import 'document_io.dart';
import 'recipe_writer.dart';

class ExportPage extends StatefulWidget {
  final ButtonDocument document;
  final String source;
  final DocumentIO io;
  const ExportPage(
      {super.key,
      required this.document,
      required this.source,
      required this.io});
  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  late final texts = [recipe(widget.document), widget.document.encode()];
  int tab = 0;
  bool busy = false;
  String message = '';
  Future<void> send(bool save) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    var result = '';
    try {
      if (save) {
        final name = widget.document.filename(tab == 0 ? 'md' : 'json');
        if (await widget.io.save(name, texts[tab])) result = 'ファイルに保存しました';
      } else {
        await widget.io.copy(texts[tab]);
        result = '全文をコピーしました';
      }
    } catch (_) {
      result = save ? '保存に失敗しました。再試行できます' : 'コピーに失敗しました。再試行できます';
    }
    if (mounted) {
      setState(() {
        busy = false;
        message = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.document;
    return Scaffold(
        appBar: AppBar(title: const Text('出力')),
        body: SafeArea(
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(d.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 18)),
                      Text(widget.source),
                      Text('${d.mode} ・ ${d.policy}'),
                      Row(children: [
                        for (final (i, label) in ['レシピ', 'JSON'].indexed)
                          Expanded(
                              child: Semantics(
                                  selected: i == tab,
                                  child: TextButton(
                                      style: TextButton.styleFrom(
                                          backgroundColor: i == tab
                                              ? const Color(0xffeee8ff)
                                              : null),
                                      onPressed: busy
                                          ? null
                                          : () => setState(() {
                                                tab = i;
                                                message = '';
                                              }),
                                      child: Text(label))))
                      ]),
                      Expanded(
                          child: Scrollbar(
                              child: SingleChildScrollView(
                                  key: ValueKey(tab),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  child: SelectableText(texts[tab],
                                      style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 13))))),
                      if (message.isNotEmpty)
                        Text(message, textAlign: TextAlign.center),
                      Row(children: [
                        for (final save in [false, true])
                          Expanded(
                              child: FilledButton.tonal(
                                  style: FilledButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(0, 48)),
                                  onPressed: busy ? null : () => send(save),
                                  child: FittedBox(
                                      child: Text(save ? 'ファイルに保存' : '全文コピー'))))
                      ]),
                    ]))));
  }
}

class ImportPage extends StatefulWidget {
  final DocumentIO io;
  final Library library;
  final String? Function(String, Design) add;
  const ImportPage(
      {super.key, required this.io, required this.library, required this.add});
  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  ButtonDocument? document;
  String error = '', name = '';
  bool busy = false;
  Future<void> read(bool file) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final ButtonDocument d;
      if (file) {
        final bytes = await widget.io.read();
        if (bytes == null) return;
        d = ButtonDocument.bytes(bytes);
      } else {
        d = ButtonDocument.decode(await widget.io.paste());
      }
      document = d;
      name = widget.library.error(d.name) == null
          ? d.name
          : widget.library.copyName(d.name);
    } on FormatException catch (e) {
      error = e.message;
    } catch (_) {
      error = '読み込めませんでした。もう一度お試しください';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void add() {
    if (busy) return;
    busy = true;
    final reason = widget.add(name, document!.design);
    if (reason == null) {
      Navigator.pop(context, name.trim());
      return;
    }
    setState(() {
      busy = false;
      error = reason;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = document;
    final design = d?.design;
    final hud = design?.hud;
    final clips = design?.timeline.resolve(design.motion) ?? [];
    return Scaffold(
        appBar: AppBar(title: const FittedBox(child: Text('JSONを読み込む'))),
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(16), children: [
          if (d == null || design == null) ...[
            const Text('MixJuiceで出力した単一案のJSONを選んでください。確認後に新しい案として追加します。'),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: busy ? null : () => read(true),
                child: const Text('ファイルを選択')),
            OutlinedButton(
                onPressed: busy ? null : () => read(false),
                child: const Text('JSONを貼り付け')),
          ] else ...[
            Text('案名　${d.name}',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            Text('${d.mode} ・ ${d.policy}'),
            if (hud != null) ...[
              SizedBox(
                  height: 180,
                  child: HudPreview(state: HudSimulation(hud), time: 0)),
              Text(
                  'HP ${hud.hp["initialHp"]} / ${hud.hp["maxHp"]} ・ 遅延 ${hud.hp["delayMs"]} ms ・ 追従 ${hud.hp["followMs"]} ms'),
              Text(
                  '初期得点 ${hud.score["initialScore"]} ・ カウント ${hud.score["countMs"]} ms ・ しきい値 ${hud.score["threshold"]}'),
              Text(
                  'イベント区間　有効 ${hud.clips.where((v) => v.spec.enabled).length} / 無効 ${hud.clips.where((v) => !v.spec.enabled).length}')
            ] else ...[
              LayoutBuilder(
                  builder: (_, box) => Container(
                      height: 170,
                      color: colorOf(design.appearance['background']),
                      alignment: Alignment.center,
                      child: IgnorePointer(
                          child: PreviewButton(
                              settings: design.motion,
                              timeline: design.timeline,
                              appearance: design.appearance,
                              zoom: fitZoom(
                                  Size(box.maxWidth, 160), design.appearance),
                              effects: false,
                              onHold: (_) {},
                              confirm: () {})))),
              for (final e in events.entries)
                Builder(builder: (_) {
                  final rows = clips.where((c) => c.event == e.key);
                  return Text(
                      '${e.value}　有効 ${rows.where((c) => c.enabled).length} / 無効 ${rows.where((c) => !c.enabled).length}');
                }),
            ],
            const SizedBox(height: 14),
            TextFormField(
                initialValue: name,
                decoration: const InputDecoration(
                    labelText: '取り込み後の名前', border: OutlineInputBorder()),
                onChanged: (v) => name = v),
          ],
          if (error.isNotEmpty)
            Text(error,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (d != null) FilledButton(onPressed: add, child: const Text('追加')),
          TextButton(
              onPressed: busy ? null : () => Navigator.pop(context),
              child: const Text('キャンセル'))
        ])));
  }
}
