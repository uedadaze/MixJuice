part of 'editor_page.dart';

class Studio {
  bool detailed = false,
      inspect = false,
      outline = false,
      loop = false,
      slow = false;
  bool includeHold = false, showDetails = false;
  int position = 0;
  String event = 'press';
  String? selection;
  int hold = 300, head = 0, origin = 0, zoom = 1;
  final axis = ScrollController();
  final undo = <Timeline>[], redo = <Timeline>[];

  void clear() {
    showDetails = false;
    undo.clear();
    redo.clear();
    selection = null;

    head = 0;
    event = 'press';
    detailed = false;
  }
}

extension _TimelinePanel on _EditorPageState {
  Timeline get plan => library.draft.timeline;
  bool get custom => plan.custom != null;
  List<ClipSpec> get clips =>
      isHud ? config.clips.map((v) => v.spec).toList() : plan.resolve(settings);
  EventRun get reviewRun => EventRun.review(
      clips, studio.event, library.draft.appearance['fill'], studio.hold);
  int get prelude =>
      studio.includeHold && studio.event != 'press' ? studio.hold : 0;
  Data get reviewFrame => studio.position < 0
      ? EventRun.review(clips, 'press', library.draft.appearance['fill'], 0)
          .sample(studio.hold + studio.position)
      : reviewRun.sample(studio.head);
  void halt() {
    playback.stop();
    studio.inspect = false;
    studio.includeHold = false;
  }

  void seek(int ms) {
    cancel();
    refresh(() {
      studio.inspect = true;
      studio.head = ms;
      studio.position = ms;
    });
  }

  void tick(Duration elapsed) {
    final length = reviewRun.length;
    var ms =
        studio.origin + elapsed.inMicroseconds ~/ (studio.slow ? 4000 : 1000);
    if (ms >= length) {
      if (studio.loop && length > 0) {
        ms = (ms + prelude) % (length + prelude) - prelude;
      } else {
        ms = length;
        playback.stop();
      }
    }
    refresh(() {
      studio.position = ms;
      studio.head = math.max(ms, 0);
    });
  }

  void startPlayback(int position, bool includeHold) {
    cancel();
    refresh(() {
      studio.inspect = true;
      studio.includeHold = includeHold;
      studio.origin = studio.position = position;
      studio.head = math.max(position, 0);
    });
    if (reviewRun.length > 0 || position < 0) playback.start();
  }

  void play() {
    if (playback.isActive) {
      playback.stop();
      refresh();
      return;
    }
    final length = reviewRun.length;
    final position = studio.inspect ? studio.position : studio.head;
    startPlayback(position >= length ? 0 : position, studio.includeHold);
  }

  Future<void> simpleCopy(ButtonSettings motion) async {
    if ((library.dirty || library.source == null) && !await save()) return;
    if (!mounted) return;
    final name =
        await nameDialog('簡易版を複製して編集', library.copyName(library.source!.name));
    if (!mounted || name == null) return;
    commit(library.save(name, Design(motion, library.draft.appearance)),
        success: () {
      cancel();
      studio.clear();
      switchPanel(0);
    });
  }

  void applyTimeline(Timeline value, {bool history = true}) {
    if (history) {
      studio.undo.add(plan);
      if (studio.undo.length > 30) studio.undo.removeAt(0);
      studio.redo.clear();
    }
    if (playback.isActive) halt();
    edit(Design(settings, library.draft.appearance, value), true);
  }

  void history(bool undo) {
    final from = undo ? studio.undo : studio.redo;
    (undo ? studio.redo : studio.undo).add(plan);
    applyTimeline(from.removeLast(), history: false);
  }

  void replaceClips(List<ClipSpec> list) {
    if (isHud) {
      final old = {for (final v in config.clips) v.spec.id: v};
      final result = <HudClip>[];
      for (final c in list) {
        final meta = old[c.id] ?? result.last;
        result.add(HudClip(meta.source, meta.element, meta.event, c));
      }
      updateHudClips(result);
    } else {
      applyTimeline(Timeline(List.unmodifiable(list), plan.ignore));
    }
  }

  void changeClip(ClipSpec clip, Data fields) {
    final list = clips.toList();
    final i = list.indexWhere((c) => c.id == clip.id);
    if (i < 0) return;
    list[i] = clip.withFields(fields);
    replaceClips(list);
  }

  String nextId() {
    var i = 1;
    while (clips.any((v) => v.id == 't$i')) {
      i++;
    }
    return 't$i';
  }

  void addClip(String target) {
    final id = nextId();
    final start = studio.head.clamp(0, 5000);
    final flash = target == 'flash';
    final c = ClipSpec(id, studio.event, target, start,
        math.min(120, 5000 - start), flash ? 0 : 'base',
        from: flash ? 60 : 'current', curve: 'linear');
    studio.showDetails = true;
    studio.selection = id;
    replaceClips([...clips, c]);
    if (start > 4880) {
      notice('5000 msの上限に合わせて区間を調整しました');
    }
  }

  void notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  void duplicate(ClipSpec c) {
    final list = clips.toList();
    final overflow = c.end + c.duration > 5000;
    final copy =
        c.withFields({'id': nextId(), 'startMs': overflow ? c.start : c.end});
    list.insert(list.indexWhere((v) => v.id == c.id) + 1, copy);
    studio.selection = copy.id;
    replaceClips(list);
    if (overflow) notice('上限を超えるため同時刻に複製しました');
  }

  void split(ClipSpec c) {
    final list = clips.toList();
    final i = list.indexWhere((v) => v.id == c.id);
    list[i] = c.withFields({'target': 'scaleX'});
    list.insert(i + 1, c.withFields({'id': nextId(), 'target': 'scaleY'}));
    replaceClips(list);
  }

  void moveRow(ClipSpec c, int delta) {
    final list = clips.toList();
    final i = list.indexWhere((v) => v.id == c.id);
    var j = i + delta;
    while (j >= 0 &&
        j < list.length &&
        (isHud
            ? config.clips[j].source != config.clips[i].source
            : list[j].event != c.event)) {
      j += delta;
    }
    if (j >= 0 && j < list.length) {
      list.insert(j, list.removeAt(i));
      replaceClips(list);
    }
  }

  Future<void> input(String label, Object initial, int min, int max,
      ValueChanged<Object> accept,
      {bool color = false, bool integer = true}) async {
    final form = GlobalKey<FormState>();
    final controller = TextEditingController(text: initial.toString());
    controller.selection =
        TextSelection(baseOffset: 0, extentOffset: controller.text.length);
    Object? parse(String s) => color
        ? s.toUpperCase()
        : integer
            ? int.tryParse(s)
            : num.tryParse(s);
    final result = await showDialog<Object>(
        context: context,
        builder: (ctx) {
          void submit() {
            if (form.currentState!.validate()) {
              Navigator.pop(ctx, parse(controller.text));
            }
          }

          return AlertDialog(
              scrollable: true,
              content: Form(
                  key: form,
                  child: TextFormField(
                      controller: controller,
                      autofocus: true,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      decoration: InputDecoration(labelText: label),
                      keyboardType: color
                          ? TextInputType.text
                          : TextInputType.numberWithOptions(
                              signed: min < 0, decimal: !integer),
                      onFieldSubmitted: (_) => submit(),
                      validator: (s) {
                        final v = parse(s ?? '');
                        if (color) return validColor(v) ? null : '#RRGGBB';
                        return v is num && v >= min && v <= max
                            ? null
                            : '$min〜$max';
                      })),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('キャンセル')),
                FilledButton(onPressed: submit, child: const Text('確定'))
              ]);
        });
    if (result != null && mounted) accept(result);
  }

  Widget action(String label, VoidCallback? callback) =>
      TextButton(onPressed: callback, child: Text(label));
  Widget timelinePanel() {
    final s = studio;
    final run = reviewRun;
    final compact = MediaQuery.sizeOf(context).width < 500;
    final rows = clips.where((c) => c.event == s.event).toList();
    final chosen =
        rows.where((c) => c.id == s.selection).firstOrNull ?? rows.firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(children: [
        for (final e in events.entries)
          ChoiceChip(
              label: Text(e.value),
              selected: s.event == e.key,
              onSelected: (_) {
                halt();
                refresh(() {
                  s.event = e.key;
                  s.head = 0;
                  s.showDetails = false;
                  s.selection = null;
                });
              })
      ]),
      Text('${events[s.event]} 0 ms 起点 ・ 終端 ${run.length} ms'),
      Wrap(children: [
        action(playback.isActive ? '一時停止' : '再生', play),
        if (s.event != 'press')
          action('押下から再生', () => startPlayback(-s.hold, true)),
        action('先頭へ', () => seek(0)),
        action('停止', () {
          halt();
          refresh();
        }),
        action('時刻 ${s.head} ms',
            () => input('時刻 ms', s.head, 0, 5090, (v) => seek(v as int))),
        if (s.event != 'press')
          action(
              '模擬保持 ${s.hold} ms',
              () => input('模擬保持 ms', s.hold, 0, 5000, (v) {
                    s.hold = v as int;
                    seek(s.head);
                  })),
      ]),
      Slider(
          value: s.head.toDouble(),
          max: math
              .max(5000, run.length)
              .toDouble()
              .clamp(s.head.toDouble(), 5090.0),
          onChanged: (v) => seek(v.round())),
      Wrap(spacing: 4, children: [
        FilterChip(
            label: const Text('0.25倍速'),
            selected: s.slow,
            onSelected: (v) {
              final playing = playback.isActive;
              playback.stop();
              refresh(() => s.slow = v);
              if (playing) play();
            }),
        FilterChip(
            label: const Text('ループ'),
            selected: s.loop && run.length > 0,
            onSelected:
                run.length == 0 ? null : (v) => refresh(() => s.loop = v)),
        FilterChip(
            label: const Text('判定枠'),
            selected: s.outline,
            onSelected: (v) => refresh(() => s.outline = v)),
      ]),
      if (s.inspect)
        Text(
            '${s.position < 0 ? "押下中 " : ""}発光 ${(reviewFrame["flash"] as num).toStringAsFixed(1)}%'),
      Wrap(children: [
        action(plan.ignore ? '連打：完了まで無視' : '連打：現在値から再開',
            () => applyTimeline(Timeline(clips, !plan.ignore))),
        action('取り消し', s.undo.isEmpty ? null : () => history(true)),
        action('やり直し', s.redo.isEmpty ? null : () => history(false)),
        PopupMenuButton<String>(
            onSelected: addClip,
            itemBuilder: (_) => [
                  for (final e in targets.entries)
                    PopupMenuItem(value: e.key, child: Text(e.value.$1))
                ],
            child:
                const Padding(padding: EdgeInsets.all(12), child: Text('＋追加'))),
      ]),
      axis(rows, chosen, run),
      for (final message in run.conflicts)
        Text(message, style: const TextStyle(color: Colors.deepOrange)),
      if (compact && chosen != null)
        Wrap(spacing: 8, children: [
          ChoiceChip(
              label: const Text('区間一覧'),
              selected: !s.showDetails,
              onSelected: (_) => refresh(() => s.showDetails = false)),
          ChoiceChip(
              label: const Text('区間詳細'),
              selected: s.showDetails,
              onSelected: (_) => refresh(() => s.showDetails = true))
        ]),
      if (!compact || !s.showDetails)
        for (final c in rows)
          ListTile(
              contentPadding: EdgeInsets.zero,
              selected: c.id == chosen?.id,
              title: Text(
                  '${targets[c.target]!.$1} · ${c.id}${c.enabled ? "" : "（無効）"}'),
              subtitle: Text('${c.start} ms 〜 ${c.end} ms'),
              onTap: () => refresh(() {
                    s.selection = c.id;
                    s.showDetails = true;
                  })),
      if (chosen != null && (!compact || s.showDetails)) details(chosen),
    ]);
  }

  Widget details(ClipSpec c) {
    final info = targets[c.target]!;
    Widget endpoint(bool start) {
      final key = start ? 'from' : 'to',
          label = start ? '開始値' : '終了値',
          special = start ? 'current' : 'base';
      final value = start ? c.from : c.to;
      final fallback = c.target == 'fill'
          ? (isHud
              ? session.current.color(
                  config.clips.firstWhere((v) => v.spec.id == c.id).element)
              : library.draft.appearance['fill'])
          : idle('#FFFFFF')[c.target] ?? 100;
      return Wrap(children: [
        action(
            '$label ${value == special ? (start ? "現在値" : "基準値") : value} ${info.$4}',
            () => input(
                '$label ${info.$4}',
                value == special ? fallback : value,
                info.$2,
                info.$3,
                (v) => changeClip(c, {key: v}),
                color: c.target == 'fill',
                integer: false)),
        action(start ? '現在値にする' : '基準値にする', () => changeClip(c, {key: special}))
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Divider(),
      Text('${info.$1} ・ ${c.id}',
          style: const TextStyle(fontWeight: FontWeight.bold)),
      Wrap(children: [
        action(
            '開始 ${c.start} ms',
            () => input('開始 ms', c.start, 0, 5000 - c.duration,
                (v) => changeClip(c, {'startMs': v}))),
        action(
            '長さ ${c.duration} ms',
            () => input('長さ ms', c.duration, 0, 5000 - c.start,
                (v) => changeClip(c, {'durationMs': v}))),
        if (c.target == 'scale') action('縦横の連動を解除', () => split(c)),
        if (c.target == 'flash')
          action(
              '発光色 ${c.color}',
              () => input(
                  '発光色 RGB', c.color, 0, 0, (v) => changeClip(c, {'color': v}),
                  color: true)),
      ]),
      endpoint(true),
      endpoint(false),
      DropdownButton<String>(
          value: c.curve,
          isExpanded: true,
          items: [
            for (final e in curves.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value))
          ],
          onChanged: (v) => changeClip(c, {'curve': v})),
      Wrap(children: [
        action(c.enabled ? '無効化' : '有効化',
            () => changeClip(c, {'enabled': !c.enabled})),
        action('上へ', () => moveRow(c, -1)),
        action('下へ', () => moveRow(c, 1)),
        action('複製', () => duplicate(c)),
        action(
            '削除', () => replaceClips(clips.where((v) => v.id != c.id).toList()))
      ])
    ]);
  }

  Widget axis(List<ClipSpec> rows, ClipSpec? selected, EventRun run) {
    final s = studio;
    const spans = [250, 500, 1000, 2000, 5000];
    void zoom(int delta) {
      refresh(() => s.zoom += delta);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && s.axis.hasClients) {
          final p = s.axis.position;
          s.axis.jumpTo(((s.head / spans[s.zoom] - .5) * p.viewportDimension)
              .clamp(0.0, p.maxScrollExtent));
        }
      });
    }

    return Column(children: [
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        action('拡大', s.zoom == 0 ? null : () => zoom(-1)),
        Text('${spans[s.zoom]} ms'),
        action('縮小', s.zoom == 4 ? null : () => zoom(1))
      ]),
      LayoutBuilder(builder: (ctx, box) {
        final px = box.maxWidth / spans[s.zoom];
        return SingleChildScrollView(
            controller: s.axis,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
                width: 5100 * px + 36,
                child: Stack(children: [
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                            height: 28,
                            child: Stack(children: [
                              for (int t = 0;
                                  t <= 5000;
                                  t += spans[s.zoom] ~/ 2)
                                Positioned(
                                    left: t * px,
                                    child: Text('$t',
                                        style: const TextStyle(fontSize: 11)))
                            ])),
                        for (final c in rows)
                          ClipBar(
                              key: ValueKey(c.id),
                              clip: c,
                              px: px,
                              selected: c.id == selected?.id,
                              select: () => refresh(() {
                                    s.selection = c.id;
                                    s.showDetails = true;
                                  }),
                              update: (v) => changeClip(c, v)),
                        for (final r in run.returns.entries)
                          SizedBox(
                              height: 26,
                              child: Stack(children: [
                                Positioned(
                                    left: r.value * px,
                                    top: 2,
                                    child: Row(children: [
                                      for (int i = 0; i < 10; i++)
                                        Container(
                                            width: 9 * px,
                                            height: 2,
                                            color: i.isEven
                                                ? Colors.deepPurple
                                                : Colors.transparent)
                                    ])),
                                Positioned(
                                    left:
                                        math.min(r.value * px, 5100 * px - 145),
                                    top: 4,
                                    child: Text(
                                        '${targets[r.key]!.$1} 自動復帰 90 ms',
                                        style: const TextStyle(fontSize: 11)))
                              ]))
                      ]),
                  Positioned(
                      left: s.head * px,
                      top: 0,
                      bottom: 0,
                      child: const IgnorePointer(
                          child: ColoredBox(
                              color: Colors.red, child: SizedBox(width: 2))))
                ])));
      })
    ]);
  }
}

class ClipBar extends StatefulWidget {
  final ClipSpec clip;
  final double px;
  final bool selected;
  final VoidCallback select;
  final ValueChanged<Data> update;
  const ClipBar(
      {super.key,
      required this.clip,
      required this.px,
      required this.selected,
      required this.select,
      required this.update});
  @override
  State<ClipBar> createState() => _ClipBarState();
}

class _ClipBarState extends State<ClipBar> {
  double delta = 0;
  bool resize = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.clip;
    int shifted(int value, int limit) => delta == 0
        ? value
        : (((value + delta / widget.px) / 5).round() * 5).clamp(0, limit);
    final start = resize ? c.start : shifted(c.start, 5000 - c.duration);
    final duration = resize ? shifted(c.duration, 5000 - c.start) : c.duration;
    final width = math.max(4.0, widget.px * duration);
    return SizedBox(
        height: 48,
        child: Stack(children: [
          Positioned(
              left: start * widget.px,
              top: 4,
              child: GestureDetector(
                  onTap: widget.select,
                  onHorizontalDragStart: (d) {
                    widget.select();
                    resize = d.localPosition.dx >= width - 10 &&
                        d.localPosition.dx >= width / 2;
                  },
                  onHorizontalDragUpdate: (d) =>
                      setState(() => delta += d.delta.dx),
                  onHorizontalDragCancel: () => setState(() => delta = 0),
                  onHorizontalDragEnd: (_) {
                    final a =
                        resize ? c.start : shifted(c.start, 5000 - c.duration);
                    final b = resize
                        ? shifted(c.duration, 5000 - c.start)
                        : c.duration;
                    if (a != c.start || b != c.duration) {
                      widget.update({'startMs': a, 'durationMs': b});
                    }
                    setState(() => delta = 0);
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Opacity(
                      opacity: c.enabled ? 1 : .35,
                      child: Row(children: [
                        Container(
                            width: width,
                            height: 40,
                            color: widget.selected
                                ? Colors.deepPurple
                                : Colors.blueGrey,
                            alignment: Alignment.center,
                            child: Text(c.id,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: const TextStyle(color: Colors.white))),
                        const Icon(Icons.drag_indicator, size: 22)
                      ]))))
        ]));
  }
}
