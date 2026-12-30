const warning = 'HTMLはファイル閲覧アプリでは動かないことがあります。スクリプトを実行できるブラウザで開いてください';

String guide(
    String name, String summary, List<Map<String, dynamic>> tests, bool hud) {
  final out = StringBuffer('''# $name の導入

$summary

## 最小例

$name.js と下記のページを同じフォルダに置きます。OSがファイル名に番号を付けた場合は src を実際の名前に合わせてください。

~~~html
<div id="game"></div>
<script src="$name.js"></script>
<script>
  const widget = window.MixJuice.$name.mount(document.querySelector('#game')${hud ? '' : ', {onConfirmed: () => console.log("決定")}'});
  ${hud ? 'widget.changeHp(-20);' : '// widget.confirm();'}
  // 終了時に widget.destroy() を呼びます。
</script>
~~~

試遊は $name.html 単独で可能です。$warning。ローカルファイルのJS実行や埋め込み先のスクリプト制約で停止する場合があります。保存成功と起動成功は別です。外部通信・追加CSS・ライブラリは不要です。

## API

- mount(host, options) は空き要素に独立した個体を追加します。mount(null) と同じホストへの二重設置はエラーです。同名で別定義を読み込むとエラーになるため別名で再生成します。
- getState() で現在値のコピーを取得します。setEffectsEnabled(false) で演出を停止。true で以後の演出を有効にします。
- 非表示前に setVisible(false)、再表示時に setVisible(true) を呼びます。destroy() で解除後は再設置できます。setVisible(1) は型エラーです。
- ${hud ? 'setHp(n) と setScore(n) は絶対値、changeHp(delta) と addScore(delta) は差分です。resetHud() で初期化します。安全な整数のみ使用でき、addScore(0.5) はエラーです。hp、maxHp、back、score、displayed、text、peak、last、frames を参照できます。' : 'onConfirmed は決定ごとに1回。confirm() は仮想決定、cancelPress() は取消、resetVisual() は回数と姿勢の初期化です。scaleX、scaleY、flash、confirmed を参照できます。'}
- 1 CSS px を1単位として中央から変形します。システムフォントの日本語字形・太さ、ぼかし、色空間、Unityの補助Spriteで見た目は異なります。

## Flutter・JS・Unity 共通確認表

Dartの期待値です。HTMLの確認表でJS実測値と比較できます。Unity未測定。時刻はms、倍率と発光は%。許容差0.0001、整数・文字・順序は完全一致です。
${hud ? '各シナリオを初期値から開始し、同時刻も上から順に入力します。' : '300 ms保持後の解除が0 msです。負の時刻は保持中です。'}
''');
  for (final test in tests) {
    out.writeln('\n### ${test["title"]}\n');
    out.writeln(
        hud ? '|ms|操作|HP|背面|目標|補間|表示|倍率|直近イベント|' : '|ms|操作|横倍率|縦倍率|発光|決定回数|');
    out.writeln(hud
        ? '|---|---|---|---|---|---|---|---|---|'
        : '|---|---|---|---|---|---|');
    for (final row in test['rows']) {
      final s = row[3];
      final fields = hud
          ? [
              s['hp'],
              s['back'],
              s['score'],
              s['displayed'],
              s['text'],
              s['peak'],
              s['last'].join(' → ')
            ]
          : [s['scaleX'], s['scaleY'], s['flash'], s['confirmed']];
      out.writeln('|${row[0]}|${row[2]}|${fields.join("|")}|');
    }
  }
  return out.toString();
}
