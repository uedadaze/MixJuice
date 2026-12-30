# MJDelayButton の導入

Unity 6（6000.3.5f1推奨）・uGUI・TextMeshPro
決定ボタン / 詳細　有効 9 件・無効 0 件を除外
再現　入力順、時刻、倍率、移動、回転、透明度、RGB、発光、影の進行度
角丸 16 px は9スライスSpriteで近似。素材なしは矩形。
日本語TMPフォントを指定。字幅・太さ・ガンマ差は目視比較。背景Imageは任意。
対象外　編集履歴、比較、低速操作UI、保存一覧

## 空シーン

1. MJDelayButton.cs を Assets 配下に一度だけ配置。OSが番号を付けた場合は元の MJDelayButton.cs に戻す。既存クラスと重複する場合は別名で再生成する。
2. Canvas（Screen Space - Overlay）、Canvas Scaler（Scale With Screen Size、参照解像度390×844）、Graphic Raycaster を配置。EventSystemは1個。Input Systemなら Input System UI Input Module のみを使用。
3. TMP Essential Resources と「決定」「低HP」、ラベル、数字を含むフォントを各TMPに設定。全子Graphicの Raycast Target はオフ。
4. 下表の順に配置。比較時は390×844で1 px＝1単位。親直下は中央アンカー、中央ピボット、回転0、倍率1。演出用グループ内は全面Stretch、余白0。右が正、YとZ回転は自動で符号反転。任意欄は未接続で省略可。

| 親/オブジェクト | コンポーネント・寸法 | Inspector | 接続 |
|---|---|---|---|
| Canvas/Background | Image 全面・最背面 | background | 任意 |
| Canvas/HitArea | MJDelayButton + 透明Image Raycast Target ON　176×64（最低48×48） | 取付先 | 必須 |
| HitArea/Visual | CanvasGroup 原寸 | visual.group | 必須 |
| Visual/Shadow | Image | shadow | 任意 |
| Visual/Border | Image | border | 任意 |
| Visual/Fill | Image | visual.body | 必須 |
| Visual/Gloss | Image | gloss | 任意 |
| Visual/Label | TMP_Text | label | 必須 |
| Visual/Flash | Image | visual.flash | 必須 |

Visualは中央、HitAreaと同寸。光沢・Flashは形状内に収め、影はマスクの外に置く。角丸時は各ImageのSpriteを合わせる。
onConfirmed に決定処理を1回だけ接続。Button.onClickとの二重接続を避ける。ゲームからは Confirm()、CancelPress()、ResetVisual() を使用。
300 ms保持して内側で離すと1回決定、外側では0回。外へ出て戻れば有効。解除後80 msから120 ms発光。
SetEffectsEnabled(false) で演出を停止し、trueで再開。古い演出は復活しない。
