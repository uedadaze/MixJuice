# MJAfterglowHud の導入

Unity 6（6000.3.5f1推奨）・uGUI・TextMeshPro
HP・スコア / HP・スコア　有効 2 件・無効 1 件を除外
再現　入力順、時刻、倍率、移動、回転、透明度、RGB、発光、HP・背面・得点・危険判定
角丸 16 px は9スライスSpriteで近似。素材なしは矩形。
ゲージ角丸 9 px はマスクで近似。
日本語TMPフォントを指定。字幅・太さ・ガンマ差は目視比較。背景Imageは任意。
対象外　編集履歴、比較、低速操作UI、保存一覧

## 空シーン

1. MJAfterglowHud.cs を Assets 配下に一度だけ配置。OSが番号を付けた場合は元の MJAfterglowHud.cs に戻す。既存クラスと重複する場合は別名で再生成する。
2. Canvas（Screen Space - Overlay）、Canvas Scaler（Scale With Screen Size、参照解像度390×844）、Graphic Raycaster を配置。EventSystemは1個。Input Systemなら Input System UI Input Module のみを使用。
3. TMP Essential Resources と「決定」「低HP」、ラベル、数字を含むフォントを各TMPに設定。全子Graphicの Raycast Target はオフ。
4. 下表の順に配置。比較時は390×844で1 px＝1単位。親直下は中央アンカー、中央ピボット、回転0、倍率1。演出用グループ内は全面Stretch、余白0。右が正、YとZ回転は自動で符号反転。任意欄は未接続で省略可。

| 親/オブジェクト | コンポーネント・寸法 | Inspector | 接続 |
|---|---|---|---|
| Canvas/Background | Image 全面・最背面 | background | 任意 |
| Canvas/HUD | MJAfterglowHud　288×147　余白 16 | 取付先 | 必須 |
| HUD/Panel | CanvasGroup 全面 | panel.group | 必須 |
| Panel/Border | Image | border | 任意 |
| Panel/Body | Image | panel.body | 必須 |
| Panel/Flash | Image | panel.flash | 任意 |
| HUD/HpLabel | CanvasGroup 92×20 左 | hpLabel.group | 必須 |
| HpLabel/Body | TMP_Text | hpLabel.body | 必須 |
| HpLabel/Flash | Image | hpLabel.flash | 任意 |
| HUD/ScoreLabel | CanvasGroup 92×41 左 | scoreLabel.group | 必須 |
| ScoreLabel/Body | TMP_Text | scoreLabel.body | 必須 |
| ScoreLabel/Flash | Image | scoreLabel.flash | 任意 |
| HUD/Gauge | CanvasGroup 256×18 上下8 | gauge.group | 必須 |
| Gauge/Empty | Image | empty | 必須 |
| Gauge/Back | Image 白Sprite | back | 必須 |
| Gauge/Front | Image 白Sprite | gauge.body | 必須 |
| Gauge/Flash | Image | gauge.flash | 必須 |
| HUD/HpValue | CanvasGroup 164×20 右 | hpValue.group | 必須 |
| HpValue/Body | TMP_Text | hpValue.body | 必須 |
| HpValue/Flash | Image | hpValue.flash | 任意 |
| HUD/ScoreValue | CanvasGroup 164×41 右 | scoreValue.group | 必須 |
| ScoreValue/Body | TMP_Text | scoreValue.body | 必須 |
| ScoreValue/Flash | Image | scoreValue.flash | 必須 |
| HUD/LowHp | TMP_Text 256×20 左寄せ | lowHp | 必須 |

Panelは装飾専用。他のグループは兄弟として上からHP行、低HP用空間、ゲージ、得点行の順。非表示の行は省略。BackとFrontには白のSpriteが必須。左起点のHorizontal Filledは自動設定。
uGUI Buttonを4個作り、OnClickにHUDを登録し、ChangeHp(-20)、ChangeHp(10)、AddScore(100)、ResetHud() を各1個に設定。
初期HP 100、初期得点 0。被弾3回、回復3回、加点10回後はHP 70、得点 1000 に収束。
ゲームからは hud.SetHp(playerHp) と hud.SetScore(totalScore) で同期。同じ変更に差分入力を併用しない。CurrentHp、MaxHp、TargetScoreで確認。
SetEffectsEnabled(false) で演出を停止し、trueで再開。古い演出は復活しない。
