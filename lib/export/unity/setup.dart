import 'dart:math';
import '../../hud/settings.dart';
import 'definition.dart';

String summary(Definition def) {
  final d = def.doc.design, h = d.hud, a = h?.appearance ?? d.appearance;
  final p = h == null ? a : a['panel'];
  return [
    'Unity 6（6000.3.5f1推奨）・uGUI・TextMeshPro',
    '${d.kindLabel} / ${def.doc.mode}　有効 ${def.rows.length} 件・無効 ${def.disabled} 件を除外',
    '再現　入力順、時刻、倍率、移動、回転、透明度、RGB、発光、${h == null ? "影の進行度" : "HP・背面・得点・危険判定"}',
    if ((p['visible'] ?? true) && p['radius'] > 0)
      '角丸 ${p["radius"]} px は9スライスSpriteで近似。素材なしは矩形。',
    if (h != null && a['gauge']['visible'] && a['gauge']['radius'] > 0)
      'ゲージ角丸 ${a["gauge"]["radius"]} px はマスクで近似。',
    if ((p['visible'] ?? true) && p['borderWidth'] > 0)
      '内枠 ${p["borderWidth"]} px。枠と塗りのSpriteを合わせる。',
    if (h == null && a['gloss']) '光沢は上部Image。素材なしは白帯。グラデーションはSpriteで調整。',
    if (h == null && a['shadow'])
      '影は背面Image。ぼかし ${a["shadowBlur"]} px はSpriteで近似。素材なしは硬い影。',
    '日本語TMPフォントを指定。字幅・太さ・ガンマ差は目視比較。背景Imageは任意。',
    '対象外　編集履歴、比較、低速操作UI、保存一覧',
  ].join('\n');
}

String guide(Definition def, String name, String info) {
  final d = def.doc.design, h = d.hud, a = d.appearance;
  final lines = <String>[];
  void row(String path, String type, String field, [bool required = true]) =>
      lines.add('| $path | $type | $field | ${required ? "必須" : "任意"} |');
  row('Canvas/Background', 'Image 全面・最背面', 'background', false);
  if (h == null) {
    row(
        'Canvas/HitArea',
        '$name + 透明Image Raycast Target ON　${a["width"]}×${a["height"]}（最低48×48）',
        '取付先');
    row('HitArea/Visual', 'CanvasGroup 原寸', 'visual.group');
    for (final (id, field, visible) in <(String, String, bool)>[
      ('Shadow', 'shadow', a['shadow']),
      ('Border', 'border', a['borderWidth'] > 0),
      ('Fill', 'visual.body', true),
      ('Gloss', 'gloss', a['gloss']),
      ('Label', 'label', true),
      ('Flash', 'visual.flash', def.glow(''))
    ]) {
      row('Visual/$id', id == 'Label' ? 'TMP_Text' : 'Image', field, visible);
    }
  } else {
    final v = h.appearance, p = v['panel'], g = v['gauge'];
    bool on(String e) => v[e]['visible'];
    final w = p['width'] - 2 * p['padding'];
    double height(String k) => on(k)
        ? v[k]['size'] *
            1.2 *
            (k == 'scoreValue' ? h.score['peakPercent'] / 100 : 1)
        : 0.0;
    final hp = max(height('hpLabel'), height('hpValue')).ceil(),
        score = max(height('scoreLabel'), height('scoreValue')).ceil();
    final low = on('gauge') || on('hpLabel') || on('hpValue');
    final bar = on('gauge') ? g['height'] + 16 : 0;
    final total = 2 * p['padding'] + hp + score + bar + (low ? 20 : 0);
    row('Canvas/HUD', '$name　${p["width"]}×$total　余白 ${p["padding"]}', '取付先');
    for (final id in elements.keys) {
      final title = id[0].toUpperCase() + id.substring(1);
      final label = id.endsWith('Label'), value = id.endsWith('Value');
      final size = id == 'panel'
          ? '全面'
          : id == 'gauge'
              ? '$w×${g["height"]} 上下8'
              : '${(w * (label ? 0.36 : 0.64)).round()}×${id.startsWith("hp") ? hp : score} ${label ? "左" : "右"}';
      row('HUD/$title', 'CanvasGroup $size', '$id.group', on(id));
      if (id == 'panel') {
        row('Panel/Border', 'Image', 'border', on(id) && p['borderWidth'] > 0);
      }
      if (id == 'gauge') {
        row('Gauge/Empty', 'Image', 'empty', on(id));
        row('Gauge/Back', 'Image 白Sprite', 'back', on(id));
      }
      row(
          '$title/${id == "gauge" ? "Front" : "Body"}',
          label || value
              ? 'TMP_Text'
              : id == 'gauge'
                  ? 'Image 白Sprite'
                  : 'Image',
          '$id.body',
          on(id));
      row('$title/Flash', 'Image', '$id.flash', on(id) && def.glow(id));
    }
    row('HUD/LowHp', 'TMP_Text $w×20 左寄せ', 'lowHp', low);
  }
  return '''# $name の導入

$info

## 空シーン

1. $name.cs を Assets 配下に一度だけ配置。OSが番号を付けた場合は元の $name.cs に戻す。既存クラスと重複する場合は別名で再生成する。
2. Canvas（Screen Space - Overlay）、Canvas Scaler（Scale With Screen Size、参照解像度390×844）、Graphic Raycaster を配置。EventSystemは1個。Input Systemなら Input System UI Input Module のみを使用。
3. TMP Essential Resources と「決定」「低HP」、ラベル、数字を含むフォントを各TMPに設定。全子Graphicの Raycast Target はオフ。
4. 下表の順に配置。比較時は390×844で1 px＝1単位。親直下は中央アンカー、中央ピボット、回転0、倍率1。演出用グループ内は全面Stretch、余白0。右が正、YとZ回転は自動で符号反転。任意欄は未接続で省略可。

| 親/オブジェクト | コンポーネント・寸法 | Inspector | 接続 |
|---|---|---|---|
${lines.join('\n')}

${h == null ? '''Visualは中央、HitAreaと同寸。光沢・Flashは形状内に収め、影はマスクの外に置く。角丸時は各ImageのSpriteを合わせる。
onConfirmed に決定処理を1回だけ接続。Button.onClickとの二重接続を避ける。ゲームからは Confirm()、CancelPress()、ResetVisual() を使用。
300 ms保持して内側で離すと1回決定、外側では0回。外へ出て戻れば有効。${def.rows.where((r) => r.event == 'click' && r.clip.target == 'flash').map((r) => '解除後${r.clip.start} msから${r.clip.duration} ms発光。').join()}''' : '''Panelは装飾専用。他のグループは兄弟として上からHP行、低HP用空間、ゲージ、得点行の順。非表示の行は省略。BackとFrontには白のSpriteが必須。左起点のHorizontal Filledは自動設定。
uGUI Buttonを4個作り、OnClickにHUDを登録し、ChangeHp(-20)、ChangeHp(10)、AddScore(100)、ResetHud() を各1個に設定。
初期HP ${h.hp["initialHp"]}、初期得点 ${h.score["initialScore"]}。被弾3回、回復3回、加点10回後はHP ${min(h.hp["maxHp"] as int, max(0, (h.hp["initialHp"] as int) - 60) + 30)}、得点 ${min(999999999, (h.score["initialScore"] as int) + 1000)} に収束。
ゲームからは hud.SetHp(playerHp) と hud.SetScore(totalScore) で同期。同じ変更に差分入力を併用しない。CurrentHp、MaxHp、TargetScoreで確認。'''}
SetEffectsEnabled(false) で演出を停止し、trueで再開。古い演出は復活しない。
''';
}
