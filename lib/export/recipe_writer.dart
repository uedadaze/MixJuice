import '../motion/timeline.dart';
import 'button_codec.dart';

typedef Checkpoint = ({String event, num ms, Data? frame});

List<Checkpoint> checkpoints(ButtonDocument doc) {
  final d = doc.design;
  final clips = d.timeline.resolve(d.motion);
  final result = <Checkpoint>[];
  for (final event in ['press', 'release', 'cancel']) {
    final run = EventRun.review(clips, event, d.appearance['fill'], 300);
    final times = <num>{0, run.length, if (event == 'press') 300};
    for (final c in clips.where((c) =>
        c.enabled &&
        (c.event == event || event == 'release' && c.event == 'click'))) {
      times.addAll([c.start, c.start + c.duration / 2, c.end]);
      if (c.target == 'flash' && c.start > 0) times.add(c.start - 1);
    }
    if (event == 'cancel') {
      for (final c in clips.where(
          (c) => c.enabled && c.event == 'click' && c.target == 'flash')) {
        times.addAll([
          if (c.start > 0) c.start - 1,
          c.start,
          c.start + c.duration / 2,
          c.end
        ]);
      }
    }
    for (final start in run.returns.values) {
      times.addAll([start, start + 45, start + 90]);
    }
    for (final ms in times.toList()..sort()) {
      result.add((
        event: event,
        ms: ms,
        frame: event == 'press' && ms > 300 ? null : run.sample(ms)
      ));
    }
  }
  return result;
}

String _number(num n) =>
    n.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
String _escape(String text) => text.replaceAllMapped(
    RegExp(r'[!-/:-@\[-`{-~]'), (m) => '&#${m[0]!.codeUnitAt(0)};');

String recipe(ButtonDocument doc) {
  final d = doc.design, a = d.appearance, m = d.motion;
  final clips = d.timeline.resolve(m);
  final base = idle(a['fill']);
  final out = StringBuffer();
  void line([String text = '']) => out.writeln(text);
  String on(String key) => a[key] ? 'オン' : 'オフ';
  line('# 決定ボタンの実装レシピ');
  line();
  line('## 1. 対象と基準');
  line();
  line('案名（ユーザー入力・表示専用）「${_escape(doc.name)}」');
  line();
  line('単一ボタンのラベルは「決定」。中心を原点とし、右と下を正、回転は時計回りを正とする。距離は論理px、時間はms、倍率100%は原寸。');
  line();
  line('## 2. 初期外観');
  line();
  line(
      '- 幅 ${a["width"]} px、高さ ${a["height"]} px、角丸 ${a["radius"]} px（短辺の半分まで）。背景 ${a["background"]}、塗り ${a["fill"]}。');
  line(
      '- 内側の枠 ${a["borderWidth"]} px・${a["borderColor"]}。中央の文字は ${a["text"]}、20 sp、太字（700）。');
  line(
      '- 光沢は${on("gloss")}。上端の白 ${a["glossOpacity"]}% から高さ ${a["glossHeight"]}% の位置で透明になる。');
  line(
      '- 影は${on("shadow")}。色 ${a["shadowColor"]}、濃さ ${a["shadowOpacity"]}%、X ${a["shadowX"]} px、Y ${a["shadowY"]} px、ぼかし ${a["shadowBlur"]} px、押下時の残量 ${a["shadowRestPercent"]}%。');
  line();
  line('## 3. 入力');
  line();
  line(
      '変形前の矩形で最初に押した主指だけを追跡する。左端と上端を含み右端と下端を除く。操作領域は各辺最低48 px。押下開始時の定義を使い、ほかの指に追跡を移さない。影や拡大部分は判定外。外からの進入は無効、途中で外へ出ても再進入して内側解除なら決定1回。外側解除と入力取消ではキャンセルだけを再生し、決定しない。読み上げ操作は同時刻の押下と内側解除とする。');
  line();
  line(
      '連打は「${doc.policy}」。${d.timeline.ignore ? "解除・クリック成立または取消の遅延と自動復帰を含む終端までは新しい指を無視し、終端ちょうどから受け付ける。" : "入力時刻で旧演出を評価して打ち切り、現在値から新しい押下を始める。明示した始値を優先する。"}');
  line();
  line(
      '演出を無効にすると待機に戻し、解除判定と決定だけを続ける。同じ押下中に再度有効にしても次の押下まで動かさない。非アクティブ化や案変更では追跡と再生を破棄し、復帰時は待機から始める。');
  line();
  line('## 4. イベント別の区間');
  line();
  line(
      '${doc.mode}モード。元の4値は押し込み ${m.pressScale}%・${m.pressMs} ms、反発 ${m.peakScale}%、復元 ${m.settleMs} ms。${d.timeline.custom == null ? "反発まで90 msとして生成した区間を示す。" : "下表の区間を正本とする。"} 行番号は元の配列順で1から数える。');
  for (final e in events.entries) {
    line();
    line('### ${e.value}（発生時を0 msとする）');
    line();
    final rows = clips.indexed.where((v) => v.$2.event == e.key);
    if (!rows.any((r) => r.$2.enabled)) {
      line(switch (e.key) {
        'press' => '明示区間なし。残った変化を待機値へ戻して保持する。',
        'click' => '追加演出なし。解除と同時に決定だけを数える。',
        'release' => '明示区間なし。クリック成立で指定のない属性は自動復帰する。',
        _ => '明示区間なし。全属性を待機値へ戻す。'
      });
    }
    for (final active in [true, false]) {
      final group = rows.where((v) => v.$2.enabled == active);
      if (group.isEmpty) continue;
      if (!active) {
        line();
        line('無効・再生対象外');
        line();
      }
      line('| 行 | 対象 | 開始 ms | 長さ ms | 終了 ms | 始値 | 終値 | 単位 | カーブ | 発光色 |');
      line('|---:|---|---:|---:|---:|---|---|---|---|---|');
      for (final (i, c) in group) {
        final t = targets[c.target]!;
        final ref = base[c.target] ?? 100;
        final first = c.from == 'current' ? '区間開始時の評価値（待機時 $ref）' : c.from;
        final last = c.to == 'base' ? '待機時の基準値（$ref）' : c.to;
        line(
            '| ${i + 1} | ${t.$1} | ${c.start} | ${c.duration} | ${c.end} | $first | $last | ${t.$4} | ${curves[c.curve]} | ${c.target == "flash" ? c.color : "—"} |');
      }
    }
  }
  line();
  line('## 5. 合成と復帰');
  line();
  line(
      '押下中は終値を保持する。内側解除では押下を打ち切り、解除とクリック成立を同じ直前値・同じ時刻から並行再生する。拡縮はX/Yに展開し、各属性で後から開始した区間を優先する。横だけの指定は縦に影響しない。同時ならクリック成立が解除に勝ち、同一イベントなら下の行が勝つ。敗者は復活しない。');
  line();
  line(
      '現在値は区間開始時点の先行区間から求める。同時開始では勝者だけを適用する。最初の区間まではイベント開始時の値、空白では直前の終値を保持する。短押しでは目標まで飛ばさない。');
  line();
  line(
      '暗黙の復帰は90 msのEaseOutQuad。新規押下・解除・取消で指定のない属性は直前値から直ちに復帰を始める。解除・取消で最後の終値が待機値と違う属性だけ、最後の区間の後にも復帰を付ける。待機時は縦横と不透明度が100%、塗りが初期色、ほかの数値は0。');
  line();
  line(
      '外側の影、塗り、光沢、枠、文字、フラッシュの順に描く。光沢とフラッシュは角丸内で切り取り、影を含む全体に不透明度を適用する。影の押し込み率を100で割ったdepth（0〜1）を使い、ずれとぼかしだけに 1 − depth × (1 − 残量% / 100) を掛ける。中心で拡縮して回転し、最後に画面軸で移動する。');
  line();
  line('## 6. 補間式');
  line();
  line(
      'u = clamp((t − 開始) / 長さ, 0, 1)、値 = 始点 + (終点 − 始点) × f(u)。長さ0 msは即時終値。終端では終値を正確に採用する。');
  line();
  line('- Linear は f(u) = u');
  line('- EaseOutQuad は f(u) = 1 − (1 − u)²');
  line('- EaseOutCubic は f(u) = 1 − (1 − u)³');
  line('- EaseOutBack は f(u) = 1 + 2.70158 × (u − 1)³ + 1.70158 × (u − 1)²');
  line();
  line(
      'Backによる超過は移動・回転・拡縮で許容し、負の倍率は0にする。不透明度・発光・影の押し込みは0〜100%。RGBは各成分を補間し、四捨五入して0〜255に制限する。');
  line();
  line('## 7. 再現チェック');
  line();
  line(
      '待機から300 ms保持して内側解除する。押下開始と解除はそれぞれ0 ms起点。別試行では同じ保持後に外側解除または入力取消を行う。クリック成立の区間は外側では発火しない。内側で1回、外側で0回。内側解除直後にもう一度押して内側で離すと、${d.timeline.ignore && EventRun.review(clips, "release", a["fill"], 300).length > 0 ? "終端前の入力は無視され合計1回" : "2回目も成立し合計2回"}。');
  line();
  line(
      '| 基準 | ms | 横 % | 縦 % | X px | Y px | 回転 ° | 不透明度 % | 塗り | 影の押し込み % | 発光 % | 発光色 |');
  line('|---|---:|---:|---:|---:|---:|---:|---:|---|---:|---:|---|');
  for (final row in checkpoints(doc)) {
    final f = row.frame;
    final prefix = '| ${events[row.event]} | ${_number(row.ms)} |';
    if (f == null) {
      line('$prefix 未到達（300 msで解除） | — | — | — | — | — | — | — | — | — |');
      continue;
    }
    final values = [
      for (final k in [
        'scaleX',
        'scaleY',
        'x',
        'y',
        'rotation',
        'opacity',
        'fill',
        'depth',
        'flash'
      ])
        f[k] is num ? _number(f[k]) : f[k],
      f['flash'] == 0 ? '—' : f['color']
    ];
    line('$prefix ${values.join(" | ")} |');
  }
  return out.toString();
}
