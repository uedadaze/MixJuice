import 'package:clock/clock.dart';
import '../hud/settings.dart';
import '../hud/session.dart';
import '../hud/simulation.dart';
import '../hud/preview.dart';
import 'dart:async';
import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../motion/button_settings.dart';
import '../presets/design.dart';
import '../presets/storage.dart';
import 'package:flutter/scheduler.dart';
import '../motion/timeline.dart';
import '../export/button_codec.dart';
import '../export/document_io.dart';
import '../export/exchange_pages.dart';
import 'appearance.dart';
import 'preview_button.dart';
part 'library_panel.dart';
part 'hud_panel.dart';
part 'timeline_panel.dart';

class EditorPage extends StatefulWidget {
  final DocumentIO io;
  final Storage? storage;
  final Library initial;
  const EditorPage(
      {super.key,
      this.io = const DocumentIO(),
      this.storage,
      this.initial = const Library()});
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final studio = Studio();
  final hudClock = clock.stopwatch()..start();
  late final Ticker hudTicker = createTicker((_) => advanceHud());
  HudSession? trial;
  HudSession? savedTrial;
  String hudGroup = 'hp', hudElement = 'panel', eventSource = 'hp';
  final hudUndo = <List<HudClip>>[], hudRedo = <List<HudClip>>[];

  late final Ticker playback = createTicker(tick);
  void refresh([VoidCallback? action]) => setState(action ?? () {});

  late Library library = widget.initial;
  ButtonSettings get settings => library.draft.motion;
  bool effects = true, locked = false, useB = false;
  int count = 0, tab = 0, comparisonCount = 0;
  List<Preset>? pair;
  Json? held;
  Timeline? heldPlan;
  final previewKey = GlobalKey<PreviewButtonState>();
  final scroll = ScrollController();
  Timer? timer;
  bool pending = false, failed = false;
  VoidCallback? retry;
  late String status = widget.storage?.warning ??
      (widget.storage == null
          ? '一時編集・保存不可'
          : library.dirty
              ? '下書き保存済み'
              : '');
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    hudTicker.dispose();
    playback.dispose();
    studio.axis.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      halt();
      hudTicker.stop();
      trial?.stop();
      savedTrial?.stop();
      refresh();
      flush();
    }
  }

  void flush() {
    if (pending && widget.storage?.blocked == false && !failed) commit(library);
  }

  bool commit(Library next, {VoidCallback? success}) {
    timer?.cancel();
    final storage = widget.storage;
    try {
      if (storage == null || storage.blocked) throw StateError('blocked');
      storage.write(next);
    } catch (_) {
      setState(() {
        failed = true;
        retry = () => commit(next, success: success);
        status = storage?.warning ?? '保存できません';
      });
      return false;
    }
    setState(() {
      library = next;
      pending = false;
      failed = false;
      retry = null;
      status = '下書き保存済み';
      success?.call();
    });
    return true;
  }

  void edit(Design value, bool end) {
    if (playback.isActive) halt();
    if (value.hud != null) {
      hudTicker.stop();
      session.configure(value.hud!);
    }
    timer?.cancel();
    setState(() {
      library = library.edit(value);
      pending = true;
      retry = null;
      failed = false;
      status = widget.storage?.blocked == false
          ? '編集中'
          : widget.storage?.warning ?? '一時編集・保存不可';
    });
    if (widget.storage?.blocked != false) return;
    if (end) {
      flush();
    } else {
      timer = Timer(const Duration(milliseconds: 400), flush);
    }
  }

  void changeMotion(ButtonSettings m, bool end) {
    if (custom) {
      simpleCopy(m);
      return;
    }
    studio.redo.clear();
    edit(Design(m, library.draft.appearance), end);
  }

  void cancel() {
    halt();
    previewKey.currentState?.cancelInput();
    held = null;
    heldPlan = null;
  }

  void switchPanel(int value) {
    halt();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => tab = value);
  }

  void compareChange(VoidCallback action) {
    cancel();
    setState(action);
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
            onPressed: () => changeMotion(values, true),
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
              onChanged: custom
                  ? null
                  : (v) => changeMotion(p.update(settings, v.round()), false),
              onChangeEnd: (_) => flush()))
    ]);
  }

  Widget motionPanel() => Column(children: [
        Wrap(children: [
          for (final mode in [false, true])
            TextButton(
                onPressed: () {
                  halt();
                  refresh(() => studio.detailed = mode);
                },
                child: Text(mode ? 'タイムライン' : 'かんたん',
                    style: TextStyle(
                        fontWeight: studio.detailed == mode
                            ? FontWeight.bold
                            : FontWeight.normal)))
        ]),
        if (custom) const Text('詳細編集済み'),
        if (studio.detailed)
          timelinePanel()
        else ...[
          if (custom)
            TextButton(
                onPressed: () => simpleCopy(settings),
                child: const Text('簡易版を複製して編集')),
          Row(children: [
            const Text('演出',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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
          Text(custom ? '元の4値（参照専用）' : '離してから90 msで反発の頂点',
              style: const TextStyle(color: Color(0xff565b70))),
          TextButton(
              onPressed: () => changeMotion(bounce, true),
              child: const Text("動きを戻す"))
        ]
      ]);
  String? previewBackground;

  Future<void> chooseBackground() async {
    final initial = (library.draft.hud?.appearance ??
        library.draft.appearance)['background'] as String;
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.transparent,
      builder: (_) => BackgroundPicker(
        initial: initial,
        preview: (value) {
          if (mounted) setState(() => previewBackground = value);
        },
      ),
    );
    if (!mounted) return;
    setState(() => previewBackground = null);
    if (selected != null && selected != initial) {
      edit(library.draft.change('background', selected), true);
    }
  }

  Widget preview(Size box) {
    final ab = pair;
    final selected = ab == null ? library.draft : ab[useB ? 1 : 0].design;
    final a = held ??
        (locked && ab != null
            ? ab.first.design.appearance
            : selected.appearance);
    final area = Size(box.width - 8, box.height - 56);
    final zoom = ab == null
        ? fitZoom(area, a, heldPlan ?? selected.timeline)
        : ab
            .map((v) => fitZoom(
                area, locked ? a : v.design.appearance, v.design.timeline))
            .reduce(math.min);
    final warning = a['fill'] == a['text'];
    return ColoredBox(
        key: const ValueKey('previewBackground'),
        color: colorOf(previewBackground ?? a['background']),
        child: Stack(alignment: Alignment.center, children: [
          PreviewButton(
              key: previewKey,
              settings: selected.motion,
              timeline: selected.timeline,
              review: studio.inspect ? reviewFrame : null,
              outline: ab == null && studio.outline,
              appearance: a,
              zoom: zoom,
              effects: ab != null || effects,
              onHold: (down) {
                if (down) {
                  if (studio.inspect) {
                    halt();
                    refresh();
                  }
                  held = a;
                  heldPlan = selected.timeline;
                } else if (mounted) {
                  setState(() {
                    held = null;
                    heldPlan = null;
                  });
                }
              },
              confirm: () => setState(() {
                    if (ab == null) {
                      count++;
                    } else {
                      comparisonCount++;
                    }
                  })),
          Align(
              alignment: Alignment.bottomCenter,
              child: ColoredBox(
                  color: Colors.black54,
                  child: DefaultTextStyle(
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('決定 ${ab == null ? count : comparisonCount}回'),
                        if (zoom < 1) Text('  表示 ${(zoom * 100).floor()}%'),
                      ])))),
          if (ab == null)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                tooltip: 'プレビューの背景色',
                onPressed: chooseBackground,
                icon: const CircleAvatar(
                  radius: 17,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.palette_outlined,
                      color: Colors.white, size: 21),
                ),
              ),
            ),
          if (warning)
            const Align(
                alignment: Alignment.topCenter,
                child: ColoredBox(
                    color: Colors.black87,
                    child: Text('文字と塗りが同色です',
                        style: TextStyle(color: Colors.amber, fontSize: 12))))
        ]));
  }

  Widget editor() {
    final comparing = pair != null;
    return Material(
        color: Colors.white,
        child: Column(children: [
          if (!comparing)
            Row(children: [
              for (final (i, label) in ['動き', '外観', '保存一覧'].indexed)
                Expanded(
                    child: Semantics(
                        selected: i == tab,
                        child: TextButton(
                            style: TextButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: EdgeInsets.zero,
                                backgroundColor:
                                    i == tab ? const Color(0xffece7ff) : null),
                            onPressed: () => switchPanel(i),
                            child: FittedBox(child: Text(label)))))
            ]),
          Expanded(
              child: SingleChildScrollView(
                  controller: scroll,
                  padding: EdgeInsets.fromLTRB(
                      16, 8, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
                  child: isHud
                      ? hudEditor()
                      : comparing
                          ? comparison()
                          : switch (tab) {
                              0 => motionPanel(),
                              1 => Form(
                                  key: colorForm,
                                  child: AppearancePanel(
                                      key: ValueKey(appearanceReset),
                                      data: library.draft.appearance,
                                      change: (k, v, end) =>
                                          edit(library.draft.change(k, v), end),
                                      reset: () {
                                        appearanceReset++;
                                        edit(
                                            Design(settings, defaults,
                                                library.draft.timeline),
                                            true);
                                      })),
                              _ => libraryPanel()
                            }))
        ]));
  }

  final colorForm = GlobalKey<FormState>();
  int appearanceReset = 0;
  @override
  Widget build(BuildContext context) {
    final ab = pair;
    final name = library.source?.name ?? (isHud ? 'HP・スコア' : '新規');
    return Scaffold(
        backgroundColor: const Color(0xff172036),
        resizeToAvoidBottomInset: false,
        body: SafeArea(
            child: Column(children: [
          Row(children: [
            const SizedBox(width: 10),
            Expanded(
                child: Text(
                    ab == null ? '$name${library.dirty ? " *" : ""}' : 'A/B 比較',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold))),
            if (ab == null) ...[
              if (studio.inspect)
                IconButton(
                    tooltip: "停止",
                    onPressed: () {
                      halt();
                      refresh();
                    },
                    icon: const Icon(Icons.stop_circle, color: Colors.white)),
              if (failed)
                IconButton(
                    tooltip: "再試行",
                    onPressed: retry,
                    color: Colors.amber,
                    icon: const Icon(Icons.refresh)),
              IconButton(
                  tooltip: '保存',
                  onPressed: save,
                  color: Colors.amber,
                  icon: const Icon(Icons.save_outlined)),
              TextButton(
                  onPressed: startComparison,
                  child:
                      const Text('比較', style: TextStyle(color: Colors.white))),
              PopupMenuButton<String>(
                  iconColor: Colors.white,
                  onSelected: (s) {
                    if (s == '新規') {
                      newProject();
                    } else if (s == '出力') {
                      exportButton();
                    } else if (s == '初期化') {
                      open(null);
                    } else {
                      save(asNew: true);
                    }
                  },
                  itemBuilder: (_) => [
                        for (final s in ['新規', '出力', '名前を付けて保存', '初期化'])
                          PopupMenuItem(value: s, child: Text(s))
                      ])
            ] else
              TextButton(
                  onPressed: () => compareChange(() {
                        if (isHud) {
                          hudTicker.stop();
                          trial = savedTrial;
                          savedTrial = null;
                        }
                        pair = null;
                        locked = false;
                        switchPanel(tab);
                      }),
                  child: const Text('比較を終了',
                      style: TextStyle(color: Colors.white)))
          ]),
          SizedBox(
              height: 24,
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                      ab != null
                          ? '比較専用・編集と保存は停止中'
                          : status.isEmpty
                              ? 'MixJuice'
                              : status,
                      style: TextStyle(
                          color: failed ? Colors.amber : Colors.white70)))),
          Expanded(child: LayoutBuilder(builder: (context, box) {
            if (isHud) return hudLayout(box);
            if (box.maxHeight < 390 && box.maxWidth >= 540) {
              return Row(children: [
                Expanded(child: preview(Size(box.maxWidth / 2, box.maxHeight))),
                Expanded(child: editor())
              ]);
            }
            final h = math.min(
                box.maxHeight * .55, (box.maxHeight * .39).clamp(184.0, 310.0));
            return Column(children: [
              SizedBox(
                  height: h,
                  width: box.maxWidth,
                  child: preview(Size(box.maxWidth, h))),
              Expanded(child: editor())
            ]);
          })),
        ])));
  }
}
