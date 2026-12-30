import 'web/generate.dart';
import 'web/setup.dart';
import 'unity/definition.dart';
import 'unity/generate.dart';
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

enum _Output { recipe, json, unity, web }

enum _WebFile {
  html('試遊HTML', 'html'),
  js('組み込みJS', 'js'),
  guide('導入手順', 'setup.md');

  final String label, ext;
  const _WebFile(this.label, this.ext);
}

class _ExportPageState extends State<ExportPage> {
  late final document = widget.document;
  late final markdown = recipe(document), json = document.encode();
  _Output tab = _Output.recipe;
  Definition? definition;
  final cache = <String, UnityOutput>{};
  String className = '', error = '';
  bool setup = false, wrap = false;

  String webName = '';
  WebSource? source;
  _WebFile file = _WebFile.html;
  bool webWrap = true;
  bool get web => tab == _Output.web;
  bool get generated => web || tab == _Output.unity;
  WebOutput? get webOutput =>
      web && validClass(webName) ? source?.generate(webName) : null;
  bool get invalid => generated && (web ? webOutput == null : output == null);

  void select(_Output target) {
    FocusScope.of(context).unfocus();
    setState(() {
      tab = target;
      message = '';
      if (generated && definition == null) {
        try {
          definition = Definition(document);
          webName = className = definition!.suggestion;
        } on FormatException catch (e) {
          error = '変換できません。${e.message}';
        }
      }
      if (web && definition != null) source ??= WebSource(definition!);
    });
  }

  UnityOutput? get output {
    if (tab != _Output.unity || definition == null || !validClass(className)) {
      return null;
    }
    return cache.putIfAbsent(className, () => generate(definition!, className));
  }

  String get content => switch (tab) {
        _Output.web => switch (file) {
            _WebFile.html => webOutput!.html,
            _WebFile.js => webOutput!.js,
            _WebFile.guide => webOutput!.setup,
          },
        _Output.recipe => markdown,
        _Output.json => json,
        _Output.unity => setup ? output!.setup : output!.code,
      };
  String get filename => switch (tab) {
        _Output.web => '$webName.${file.ext}',
        _Output.recipe => document.filename('md'),
        _Output.json => document.filename('json'),
        _Output.unity => setup ? '$className.setup.md' : '$className.cs',
      };
  Widget preview() {
    const style = TextStyle(fontFamily: 'monospace', fontSize: 13);
    if (!generated) return SelectableText(content, style: style);
    if (error.isNotEmpty) return Text(error);
    final folded = web ? webWrap : setup || wrap;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextFormField(
          initialValue: (web ? webName : className).substring(2),
          enabled: !busy,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
              labelText: web ? '生成名' : 'クラス名',
              prefixText: 'MJ',
              floatingLabelBehavior: FloatingLabelBehavior.always,
              errorMaxLines: 3,
              errorText:
                  invalid ? 'MJの後は英字から始め、半角英数字と _ で61文字以内にしてください' : null),
          onChanged: (v) => setState(() {
                if (web) {
                  webName = 'MJ$v';
                } else {
                  className = 'MJ$v';
                }
                message = '';
              })),
      if (web) ...[
        const Text(warning),
        const Text('同名の別案は別名で再生成してください。'),
        Wrap(children: [
          for (final item in _WebFile.values)
            TextButton(
                style: TextButton.styleFrom(
                    backgroundColor:
                        file == item ? const Color(0xffeee8ff) : null),
                onPressed: busy
                    ? null
                    : () => setState(() {
                          file = item;
                          message = '';
                        }),
                child: Text(item.label))
        ]),
      ] else ...[
        const Text('既存クラスと同名なら別名で再生成してください。'),
        Row(children: [
          for (final b in [false, true])
            Expanded(
                child: TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                              setup = b;
                              message = '';
                            }),
                    child: Text(b ? '導入手順' : 'コード')))
        ]),
      ],
      if (!invalid) ...[
        Text(filename, style: const TextStyle(fontWeight: FontWeight.bold)),
        if (web || !setup) ...[
          Text(web ? source!.summary : output!.summary),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('長い行を折り返す'),
              value: folded,
              onChanged: (v) => setState(() {
                    if (web) {
                      webWrap = v;
                    } else {
                      wrap = v;
                    }
                  })),
        ],
        if (folded)
          Text(content, style: style)
        else
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(content, style: style, softWrap: false)),
      ]
    ]);
  }

  Widget scrollablePreview(BuildContext context) {
    final view = SingleChildScrollView(
        key: ValueKey(tab),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: preview());
    // MaterialScrollBehavior already binds a scrollbar to desktop scroll views.
    return switch (ScrollConfiguration.of(context).getPlatform(context)) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux =>
        view,
      _ => Scrollbar(child: view),
    };
  }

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
        final name = filename;
        if (await widget.io.save(name, content)) result = 'ファイルに保存しました';
      } else {
        await widget.io.copy(content);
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
    final d = document;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
        appBar: AppBar(title: const Text('出力')),
        body: SafeArea(
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!typing || !generated) ...[
                        Text(d.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 18)),
                        Text(widget.source),
                        Text('${d.mode} ・ ${d.policy}'),
                        SizedBox(
                            height: 48,
                            child: ListView(
                                primary: false,
                                scrollDirection: Axis.horizontal,
                                children: [
                                  for (final i in _Output.values)
                                    Semantics(
                                        selected: i == tab,
                                        child: TextButton(
                                            style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6),
                                                backgroundColor: i == tab
                                                    ? const Color(0xffeee8ff)
                                                    : null),
                                            onPressed:
                                                busy ? null : () => select(i),
                                            child: Text(switch (i) {
                                              _Output.recipe => 'レシピ',
                                              _Output.json => 'JSON',
                                              _Output.unity => 'Unity C#',
                                              _Output.web => 'Web'
                                            })))
                                ])),
                      ],
                      Expanded(
                          key: const ValueKey('export-body'),
                          child: scrollablePreview(context)),
                      if (message.isNotEmpty)
                        Text(message, textAlign: TextAlign.center),
                      Row(children: [
                        for (final save in [false, true])
                          Expanded(
                              child: FilledButton.tonal(
                                  style: FilledButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(0, 48)),
                                  onPressed:
                                      busy || invalid ? null : () => send(save),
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
