part of 'editor_page.dart';

extension _HudPanel on _EditorPageState {
  bool get isHud => library.draft.hud != null;
  HudSettings get config => library.draft.hud!;
  HudSession get session => trial ??= HudSession(config);
  bool get hudEffects => pair != null || effects;
  num get now => hudClock.elapsedMicroseconds / 1000;
  HudSettings compared(bool b) {
    final a = pair!.first.design.hud!, d = pair![b ? 1 : 0].design.hud!;
    return d.copy(
        appearance: locked ? a.appearance : d.appearance,
        hp: session.matching
            ? {...d.hp, 'initialHp': a.hp['initialHp'], 'maxHp': a.hp['maxHp']}
            : d.hp,
        score: session.matching
            ? {...d.score, 'initialScore': a.score['initialScore']}
            : d.score);
  }

  void changeComparison(VoidCallback action) {
    if (!isHud) {
      compareChange(action);
      return;
    }
    refresh(() {
      action();
      session.sync(compared(useB), true);
      if (session.review == null) {
        session.time = now;
        if (session.time < session.manual.end) animateHud();
      }
    });
  }

  Widget hudDifferences() {
    final a = pair!.first.design.hud!, b = pair!.last.design.hud!;
    return Column(children: [
      for (final key in [
        'maxHp',
        'initialHp',
        'initialScore',
        'delayMs',
        'followMs',
        'countMs'
      ])
        Text(
            '${hudLabels[key]}　A ${a.hp[key] ?? a.score[key]}${hudUnit(key)}　B ${b.hp[key] ?? b.score[key]}${hudUnit(key)}'),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('最大・初期値をAに固定'),
          value: session.matching,
          onChanged: (v) => changeComparison(() => session.matching = v))
    ]);
  }

  num get scenarioEnd {
    final s = session;
    num end(HudSettings d) => HudSimulation.length(d, s.sequence);
    return pair == null
        ? end(config)
        : math.max(end(compared(false)), end(compared(true)));
  }

  void animateHud() {
    if (!hudTicker.isActive) hudTicker.start();
  }

  void advanceHud() {
    final s = session;
    if (s.playing) {
      final limit = scenarioEnd;
      final t = s.origin + (now - s.started) * (s.slow ? 0.25 : 1);
      s.seek(math.min(limit, t), hudEffects);
      if (t >= limit) {
        s.playing = false;
        hudTicker.stop();
      }
    } else if (s.review == null) {
      s.time = now;
      if (s.time >= s.manual.end) {
        hudTicker.stop();
      }
    } else {
      hudTicker.stop();
    }
    refresh();
  }

  void manualInput(String source, int value, {bool absolute = false}) {
    final s = session;
    s.add(HudInput(now, source, value, absolute: absolute), hudEffects);
    if (pair == null) {
      s.inputs.clear();
      s.settledInputs = 0;
    }
    if (hudEffects) animateHud();
    refresh();
  }

  void resetTrial() {
    hudTicker.stop();
    session.reset(session.manual.config);
    refresh();
  }

  void scrub(num time) {
    hudTicker.stop();
    session.playing = false;
    session.seek(time, hudEffects);
    refresh();
  }

  void runScenario() {
    final s = session;
    if (s.playing) {
      advanceHud();
      hudTicker.stop();
      s.playing = false;
      refresh();
      return;
    }
    if (s.review == null || s.time >= scenarioEnd) s.seek(0, hudEffects);
    s.origin = s.time;
    s.started = now;
    s.playing = true;
    animateHud();
    refresh();
  }

  Widget hudLayout(BoxConstraints box) {
    final s = session;
    final preview = Stack(fit: StackFit.expand, children: [
      HudPreview(state: s.current, time: s.time, background: previewBackground),
      if (pair == null)
        Positioned(
            top: 0,
            right: 0,
            child: IconButton(
                tooltip: 'プレビューの背景色',
                icon: const Icon(Icons.palette_outlined,
                    color: Colors.white, shadows: [Shadow(blurRadius: 6)]),
                onPressed: chooseBackground))
    ]);
    final area = Column(children: [
      Expanded(child: preview),
      LayoutBuilder(builder: (_, bounds) {
        final cols = bounds.maxWidth < 510 ? 2 : 4;
        return Wrap(children: [
          for (final (label, callback) in <(String, VoidCallback)>[
            ('被弾 −20', () => manualInput('hp', -20)),
            ('回復 ＋10', () => manualInput('hp', 10)),
            ('加点 ＋100', () => manualInput('score', 100)),
            ('リセット', resetTrial)
          ])
            SizedBox(
                width: bounds.maxWidth / cols,
                height: 48,
                child: TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 4)),
                    onPressed: callback,
                    child: FittedBox(child: Text(label))))
        ]);
      })
    ]);
    if (box.maxHeight < 380 && box.maxWidth >= 520) {
      return Row(children: [Expanded(child: area), Expanded(child: editor())]);
    }
    return Column(children: [
      SizedBox(height: math.min(box.maxHeight * .55, 320), child: area),
      Expanded(child: editor())
    ]);
  }

  Widget trials() {
    final s = session, state = s.current;
    final end = scenarioEnd;
    return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('詳細試用'),
        children: [
          Wrap(children: [
            action(
                'HP指定',
                () => input('HP', s.manual.hp, 0, state.maximum,
                    (v) => manualInput('hp', v as int, absolute: true))),
            action(
                '得点指定',
                () => input('得点', s.manual.score, 0, 999999999,
                    (v) => manualInput('score', v as int, absolute: true))),
            action('減点 −100', () => manualInput('score', -100))
          ]),
          DropdownButton<String>(
              isExpanded: true,
              value: s.scenario,
              items: [
                for (final key in scenarios.keys)
                  DropdownMenuItem(value: key, child: Text(key))
              ],
              onChanged: (v) {
                s.scenario = v!;
                scrub(0);
              }),
          Wrap(children: [
            action(s.playing ? '一時停止' : '確認再生', runScenario),
            action(s.slow ? '0.25倍速' : '等速', () {
              if (s.playing) {
                advanceHud();
                s.origin = s.time;
                s.started = now;
              }
              refresh(() => s.slow = !s.slow);
            }),
            action(
                '時刻 ${s.review == null ? 0 : s.time.round()} ms',
                () => input('時刻 ms', s.review == null ? 0 : s.time.round(), 0,
                    end.ceil(), (v) => scrub(v as int))),
            action('手動に戻る', () {
              hudTicker.stop();
              s.stop();
              s.time = now;
              refresh();
            })
          ]),
          Slider(
              max: math.max(1, end.toDouble()),
              value: s.review == null
                  ? 0
                  : s.time.toDouble().clamp(0, end.toDouble()),
              onChanged: (v) => scrub(v.round())),
          Text('HP ${state.hp}　背面 ${state.back(s.time).toStringAsFixed(2)}'),
          Text(
              '目標 ${state.score}　表示 ${state.displayed(s.time).toStringAsFixed(2)}'),
          Text('直近　${state.last.join("、")}'),
          for (final e in state.counts.entries) Text('${e.key}　${e.value}回')
        ]);
  }

  Widget hudEditor() {
    if (pair != null) return Column(children: [comparison(), trials()]);
    if (tab == 2) return libraryPanel();
    if (tab == 1) return Form(key: colorForm, child: hudAppearanceEditor());
    return Column(children: [
      trials(),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('演出'),
          value: effects,
          onChanged: (v) {
            hudTicker.stop();
            session.stop();
            refresh(() => effects = v);
          }),
      Wrap(children: [
        for (final e in {'hp': 'HP', 'score': 'スコア', 'events': 'イベント'}.entries)
          ChoiceChip(
              label: Text(e.value),
              selected: hudGroup == e.key,
              onSelected: (_) => refresh(() => hudGroup = e.key))
      ]),
      if (hudGroup == 'events')
        hudEvents()
      else
        for (final entry
            in (hudGroup == 'hp' ? config.hp : config.score).entries)
          hudField(hudGroup, entry.key, entry.value),
      action('動きを戻す', () {
        hudUndo.clear();
        hudRedo.clear();
        edit(Design.hud(HudSettings(appearance: config.appearance)), true);
      })
    ]);
  }

  Widget hudAppearanceEditor() => Column(children: [
        action('外観を戻す', () {
          appearanceReset++;
          edit(Design.hud(config.copy(appearance: hudAppearance)), true);
        }),
        ColorField(
            key: ValueKey('背景$appearanceReset'),
            title: '背景',
            value: config.appearance['background'],
            onColor: (v) => edit(
                Design.hud(config.change('background', 'background', v)),
                true)),
        DropdownButton<String>(
            value: hudElement,
            isExpanded: true,
            items: [
              for (final e in elements.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value))
            ],
            onChanged: (v) => refresh(() => hudElement = v!)),
        for (final e in (config.appearance[hudElement] as Map).entries)
          hudField(hudElement, e.key, e.value)
      ]);
  Widget hudField(String group, String key, dynamic value) {
    final title = hudLabels[key]!;
    void change(Object v, [bool end = true]) {
      if (group == 'hp' &&
          ((key == 'initialHp' && (v as int) > config.hp['maxHp']) ||
              (key == 'maxHp' && (v as int) < config.hp['initialHp']))) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        notice('初期HPを最大HP以下にしてください');
        return;
      }
      edit(Design.hud(config.change(group, key, v)), end);
    }

    if (value is bool) {
      return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          value: value,
          onChanged: change);
    }
    final choices = hudChoices[key];
    if (choices != null) {
      return Column(children: [
        Text(title),
        DropdownButton<String>(
            isExpanded: true,
            value: value,
            items: [
              for (final v in choices)
                DropdownMenuItem(
                    value: v, child: Text(choiceLabels[v] ?? curves[v] ?? v))
            ],
            onChanged: (v) => change(v!))
      ]);
    }
    if (key == 'text') {
      return TextFormField(
          key: ValueKey('$group$appearanceReset'),
          initialValue: value,
          decoration: InputDecoration(labelText: title),
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (v) => v == null ||
                  v.trim().isEmpty ||
                  v.characters.length > 16 ||
                  v.contains(RegExp(r'[\r\n]'))
              ? '1〜16文字で入力してください'
              : null,
          onChanged: (v) {
            if (v.trim().isNotEmpty &&
                v.characters.length <= 16 &&
                !v.contains(RegExp(r'[\r\n]'))) {
              change(v, false);
            }
          },
          onEditingComplete: () {
            flush();
            FocusScope.of(context).unfocus();
          });
    }
    if (value is String) {
      return ColorField(
          key: ValueKey('$group.$key.$appearanceReset'),
          title: title,
          value: value,
          onColor: change);
    }
    final (min, max) = limits(group, key);
    final upper = key == 'initialHp' ? config.hp['maxHp'] as int : max;
    return Column(children: [
      action(
          '$title　$value${hudUnit(key)}',
          () => input(
              '$title${hudUnit(key)}',
              value,
              key == 'maxHp' ? config.hp['initialHp'].clamp(1, max) : min,
              upper,
              change)),
      Slider(
          key: ValueKey('$group.$key'),
          min: min.toDouble(),
          max: upper.toDouble(),
          divisions: math.min(1000, upper - min),
          value: value.toDouble(),
          onChanged: (v) => change(v.round(), false),
          onChangeEnd: (_) => flush())
    ]);
  }

  void updateHudClips(List<HudClip> next, {bool record = true}) {
    if (record) {
      hudRedo.clear();
      hudUndo.add(config.clips);
      if (hudUndo.length > 30) hudUndo.removeAt(0);
    }
    edit(Design.hud(config.copy(clips: List.unmodifiable(next))), true);
  }

  void undoHud(bool undo) {
    final from = undo ? hudUndo : hudRedo;
    (undo ? hudRedo : hudUndo).add(config.clips);
    updateHudClips(from.removeLast(), record: false);
  }

  Widget hudEvents() {
    final list = config.clips;
    final rows = list.where((c) => c.source == eventSource);
    final chosen =
        rows.where((c) => c.spec.id == studio.selection).firstOrNull ??
            rows.firstOrNull;
    void modify(Data patch) {
      final changed = chosen!.update(patch);
      updateHudClips([for (final c in list) c == chosen ? changed : c]);
    }

    void add(String target) {
      final id = nextId();
      final start = studio.head;
      final flash = target == 'flash';
      final c = HudClip(
          eventSource,
          eventSource == 'hp' ? 'gauge' : 'scoreValue',
          'increase',
          ClipSpec(id, 'release', target, start, math.min(120, 5000 - start),
              flash ? 0 : 'base',
              from: flash ? 60 : 'current', curve: 'linear'));
      studio.selection = id;
      updateHudClips([...list, c]);
    }

    Widget dropdown(String value, Map<String, String> labels,
            ValueChanged<String> change) =>
        DropdownButton<String>(
            isExpanded: true,
            value: value,
            items: [
              for (final e in labels.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value))
            ],
            onChanged: (v) => change(v!));
    final active = rows
        .where((c) =>
            c.element == chosen?.element &&
            (c.event == chosen?.event ||
                c.event ==
                    (chosen?.event == 'crossDown'
                        ? 'decrease'
                        : chosen?.event == 'crossUp'
                            ? 'increase'
                            : chosen?.event == 'increase'
                                ? 'crossUp'
                                : 'crossDown')))
        .map((v) => v.spec)
        .toList();
    final run = EventRun.review(active, 'release',
        chosen == null ? '#FFFFFF' : session.current.color(chosen.element), 0);
    return Column(children: [
      dropdown(eventSource, {'hp': 'HPイベント', 'score': 'スコアイベント'},
          (v) => refresh(() => eventSource = v)),
      Wrap(children: [
        action('取り消し', hudUndo.isEmpty ? null : () => undoHud(true)),
        action('やり直し', hudRedo.isEmpty ? null : () => undoHud(false)),
        action(
            '挿入位置 ${studio.head} ms',
            () => input('挿入位置 ms', studio.head, 0, 5000,
                (v) => refresh(() => studio.head = v as int))),
        PopupMenuButton<String>(
            onSelected: add,
            itemBuilder: (_) => [
                  for (final e in targets.entries)
                    if (e.key != 'depth')
                      PopupMenuItem(value: e.key, child: Text(e.value.$1))
                ],
            child:
                const Padding(padding: EdgeInsets.all(12), child: Text('＋追加')))
      ]),
      axis(rows.map((c) => c.spec).toList(), chosen?.spec, run),
      for (final conflict in run.conflicts)
        Text(conflict.replaceAll('クリック成立', '通過').replaceAll('解除', '増減')),
      for (final row in rows)
        ListTile(
            contentPadding: EdgeInsets.zero,
            selected: row == chosen,
            title: Text('${elements[row.element]} · ${valueEvents[row.event]}'),
            subtitle: Text(
                '${row.spec.id} · ${targets[row.spec.target]!.$1} ${row.spec.start}〜${row.spec.end} ms${row.spec.enabled ? "" : " 無効"}'),
            onTap: () => refresh(() => studio.selection = row.spec.id)),
      if (chosen != null) ...[
        dropdown(
            chosen.element,
            {
              for (final e in elements.entries)
                if (allowedElement(eventSource, e.key)) e.key: e.value
            },
            (v) => modify({'element': v})),
        dropdown(chosen.event, valueEvents, (v) => modify({'event': v})),
        dropdown(chosen.spec.target, {
          for (final e in targets.entries)
            if (e.key != 'depth') e.key: e.value.$1
        }, (v) {
          final c = chosen.spec;
          final next = ClipSpec(
              c.id, c.event, v, c.start, c.duration, v == 'flash' ? 0 : 'base',
              from: v == 'flash' ? 60 : 'current',
              enabled: c.enabled,
              curve: c.curve);
          changeClipTarget(chosen, next);
        }),
        details(chosen.spec)
      ]
    ]);
  }

  void changeClipTarget(HudClip original, ClipSpec next) {
    updateHudClips([
      for (final c in config.clips)
        c == original ? HudClip(c.source, c.element, c.event, next) : c
    ]);
  }
}
