part of 'editor_page.dart';

extension _LibraryPanel on _EditorPageState {
  Future<String?> ask(String title, List<String> choices) => showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(title: Text(title), actions: [
            for (final c in ['キャンセル', ...choices])
              TextButton(onPressed: () => Navigator.pop(ctx, c), child: Text(c))
          ]));
  Future<String?> nameDialog(String title, String initial,
      [String? except]) async {
    final form = GlobalKey<FormState>();
    var input = initial;
    return showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(title),
                content: Form(
                    key: form,
                    child: TextFormField(
                        initialValue: initial,
                        autofocus: true,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: '名前'),
                        onChanged: (v) => input = v,
                        validator: (v) => library.error(v ?? '', except))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('キャンセル')),
                  FilledButton(
                      onPressed: () {
                        if (form.currentState!.validate()) {
                          Navigator.pop(ctx, input.trim());
                        }
                      },
                      child: const Text('保存'))
                ]));
  }

  Future<bool> save({bool asNew = false}) async {
    final existing = asNew ? null : library.source;
    final name = existing?.name ?? await nameDialog('名前を付けて保存', '');
    if (!mounted || name == null) return false;
    return commit(library.save(name, library.draft, replace: existing));
  }

  Future<void> newProject() async {
    final kind = await ask('新規', ['決定ボタン', 'HP・スコア']);
    if (!mounted || kind == null || kind == 'キャンセル') return;
    await open(null, hud: kind == 'HP・スコア');
  }

  Future<void> open(Preset? item, {bool? hud}) async {
    if (library.dirty) {
      final choice = await ask('編集中の変更があります', ['保存して続行', '破棄']);
      if (!mounted || choice == null || choice == 'キャンセル') return;
      if (choice == '保存して続行' && !await save()) return;
    }
    if (!mounted) return;
    final current =
        library.items.where((p) => p.id == item?.id).firstOrNull ?? item;
    final next = current == null && (hud ?? isHud)
        ? library.open(null).edit(const Design.hud())
        : library.open(current);
    void apply() {
      cancel();
      studio.clear();
      hudTicker.stop();
      trial = null;
      savedTrial = null;
      hudUndo.clear();
      hudRedo.clear();
      hudGroup = 'hp';
      hudElement = 'panel';
      eventSource = 'hp';
      appearanceReset++;
      switchPanel(0);
      if (item == null) {
        count = 0;
        effects = true;
      }
    }

    if (widget.storage?.blocked != false) {
      library = next;
      pending = false;
      apply();
    } else {
      commit(next, success: apply);
    }
  }

  void exportButton([Preset? saved]) {
    if (saved == null) {
      final bad = colorForm.currentState?.validateGranularly();
      if (bad != null && bad.isNotEmpty) {
        Scrollable.ensureVisible(bad.first.context, alignment: .5);
        return;
      }
    }
    final name = saved?.name ?? library.source?.name ?? '無題のボタン';
    final snapshot = saved?.design ?? library.draft;
    final doc = ButtonDocument(
        name, Design.parse({'kind': snapshot.kind, ...snapshot.toJson()}, 3));
    final source = saved != null
        ? ((standards.contains(saved) || hudStandards.contains(saved))
            ? '標準見本'
            : '保存版')
        : (library.dirty
            ? '編集中・保存版と差あり'
            : library.source == null
                ? '編集中・新規'
                : '編集中・保存版と一致');
    halt();
    refresh();
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                ExportPage(document: doc, source: source, io: widget.io)));
  }

  Future<void> importButton() async {
    final name = await Navigator.push<String>(
        context,
        MaterialPageRoute(
            builder: (_) => ImportPage(
                io: widget.io,
                library: library,
                add: (name, design) {
                  final error = library.error(name);
                  if (error != null) return error;
                  final next = library.save(name, design, select: false);
                  final store = widget.storage;
                  if (store == null || store.blocked) return '保存先を復旧してください';
                  try {
                    store.write(next);
                  } catch (_) {
                    return '保存に失敗しました。追加を押して再試行できます';
                  }
                  timer?.cancel();
                  refresh(() {
                    library = next;
                    pending = false;
                    failed = false;
                    retry = null;
                    status = '下書き保存済み';
                  });
                  return null;
                })));
    if (!mounted || name == null) return;
    final added = library.items.first;
    scroll.jumpTo(0);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('「$name」を追加しました'),
        action: SnackBarAction(
            label: '開く',
            onPressed: () {
              if (library.items.contains(added)) open(added);
            })));
  }

  Future<void> manage(Preset p, String action) async {
    if (action == 'この案を出力') {
      exportButton(p);
      return;
    }
    if (action == '削除') {
      if (await ask('「${p.name}」を削除しますか？', ['削除']) == '削除' && mounted) {
        commit(library.remove(p));
      }
      return;
    }
    final rename = action == '改名';
    final name = await nameDialog(action,
        rename ? p.name : library.copyName(p.name), rename ? p.id : null);
    if (name != null && mounted) {
      commit(library.save(name, p.design,
          replace: rename ? p : null, select: false));
    }
  }

  Widget entry(Preset p, bool custom) {
    final d = p.design;
    return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
            radius: 14,
            backgroundColor: colorOf(
                d.hud?.appearance['gauge']['front'] ?? d.appearance['fill'])),
        title: Text(p.name),
        subtitle: Text(
            '${d.kindLabel}　${d.hud == null ? "反発 ${d.motion.peakScale}%" : "最大HP ${d.hud!.hp['maxHp']}"}${custom ? "\n${p.updated.toLocal().toString().substring(0, 16)}" : ""}'),
        onTap: () => open(p),
        trailing: PopupMenuButton<String>(
            tooltip: '${p.name}の操作',
            onSelected: (v) => manage(p, v),
            itemBuilder: (_) => [
                  for (final v in [
                    'この案を出力',
                    if (custom) ...['複製', '改名', '削除']
                  ])
                    PopupMenuItem(value: v, child: Text(v))
                ]));
  }

  Widget libraryPanel() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OutlinedButton.icon(
            icon: const Icon(Icons.file_open_outlined),
            onPressed: widget.storage?.blocked == false ? importButton : null,
            label: const Text('JSONを読み込む')),
        if (widget.storage?.blocked != false) const Text('保存先の復旧後に追加できます'),
        const Text('自作', style: TextStyle(fontWeight: FontWeight.bold)),
        if (library.items.isEmpty) const Text('上部の保存ボタンから追加できます'),
        for (final p in library.items) entry(p, true),
        const Divider(),
        const Text('標準見本', style: TextStyle(fontWeight: FontWeight.bold)),
        for (final p in [...standards, ...hudStandards]) entry(p, false)
      ]);
  Future<void> startComparison() async {
    final options = [...library.items, ...standards, ...hudStandards]
        .where((p) => p.design.kind == library.draft.kind);
    final chosen = <Preset>[];
    for (final label in ['A', 'B']) {
      if (!mounted) return;
      final p = await showDialog<Preset>(
          context: context,
          builder: (ctx) => SimpleDialog(title: Text('$label を選択'), children: [
                const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text("同じ種類の案だけ比較できます")),
                for (final p in options)
                  if (!chosen.contains(p))
                    ListTile(
                        title: Text(p.name), onTap: () => Navigator.pop(ctx, p))
              ]));
      if (p == null) return;
      chosen.add(p);
    }
    if (mounted) {
      compareChange(() {
        if (isHud) {
          hudTicker.stop();
          savedTrial = session..stop();
          trial = HudSession(chosen.first.design.hud!);
        }
        pair = chosen;
        locked = false;
        useB = false;
        comparisonCount = 0;
        switchPanel(tab);
      });
    }
  }

  Widget comparison() {
    final ab = pair!;
    return Column(children: [
      for (final (i, p) in ab.indexed)
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(useB == (i == 1)
                ? Icons.radio_button_checked
                : Icons.radio_button_off),
            title: Text('${i == 0 ? "A" : "B"} ${p.name}'),
            selected: useB == (i == 1),
            onTap: () => changeComparison(() => useB = i == 1)),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('外観をAに固定'),
          value: locked,
          onChanged: (v) => changeComparison(() => locked = v)),
      if (isHud)
        hudDifferences()
      else
        for (final p in Parameter.values)
          Builder(builder: (_) {
            final a = p.read(ab.first.design.motion),
                b = p.read(ab.last.design.motion);
            return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Wrap(spacing: 10, children: [
                  Text(p.label),
                  Text('A $a${p.unit} → B $b${p.unit}',
                      style: TextStyle(
                          fontWeight:
                              a == b ? FontWeight.normal : FontWeight.bold))
                ]));
          })
    ]);
  }
}
