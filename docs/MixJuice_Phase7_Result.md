# MixJuice Phase 7 実装結果

[仕様書](MixJuice_Phase7.md) ・ [試遊と自動検証の手順](../samples/web/README.md) ・ [2案連携ページ](../samples/web/index.html)

**実装とPCブラウザの自動検証まで完了。スマホ実機での試用合格は判定待ち。**

## 出力物

| 案 | 単体試遊 | 組み込み | 導入手順 |
|---|---|---|---|
| 遅延 | [MJDelayButton.html](../test/fixtures/phase7/MJDelayButton.html) | [MJDelayButton.js](../test/fixtures/phase7/MJDelayButton.js) | [MJDelayButton.setup.md](../test/fixtures/phase7/MJDelayButton.setup.md) |
| 余韻 | [MJAfterglowHud.html](../test/fixtures/phase7/MJAfterglowHud.html) | [MJAfterglowHud.js](../test/fixtures/phase7/MJAfterglowHud.js) | [MJAfterglowHud.setup.md](../test/fixtures/phase7/MJAfterglowHud.setup.md) |

編集画面か保存一覧から「出力 → Web」を選ぶ。生成名の MJ 以降を編集すると3種類が連動する。Unityの名前は独立。保存・コピーは既存の DocumentIO を使用し、Androidは text/html と text/javascript を追加。iOSは指定したファイル名で一時ファイルを書き出す既存処理を使用。スマホOSの保存画面からブラウザまでの経路は未確認。

[Web生成処理](../lib/export/web/) はUnityと同じ Definition、RowSpec を使用する。DartのHUD時刻列をレシピと共用し、ブラウザの評価と描画は分離した。DOMはShadow DOMに閉じ、試遊には組み込みJSそのものを収録。手動個体の値を保持したまま確認再生できる。出力物の実行に外部依存はない。内部v3、両交換形式v1、既存レシピ、Unity固定例4ファイルの変更なし。

## 実行結果

仕様書記載の基準は 5155986、作業開始時の main は fcf507e。macOS 27.2.1、Flutter 3.50.3、Dart 3.14.3、Node.js 24.20.0、Playwright 1.66.1 を使用した。

| 試験 | 結果 |
|---|---|
| Flutter | 整形、解析指摘なし。既存89件を含む94件合格。AndroidデバッグAPK、iOSシミュレーターのビルド成功 |
| 出力画面 | テスト用I/Oで下書きと保存版、3種類の拡張子とコピー、取消、失敗、再試行、未保存状態を確認。320×568と390×844、文字倍率1.0と1.3で末尾と操作ボタンに到達 |
| 固定時刻 | 固定例72行はDartの出力値とJSの全比較項目で最大差0。追加8案を含む360行が許容差内。空の詳細、簡易、同時刻競合、0 ms、Back、5090 ms復帰、長時間追従、continue、全非表示、タグ風ラベルを含む |
| PCブラウザ | Google Chrome 159.0.8154.113 と Firefox 162.0.1 のヘッドレス実行。HTMLを一時フォルダにコピーして file URL で開き、連携ページはリポジトリから開いた。両ブラウザとも外部リクエスト0件、未処理例外0件 |
| 操作 | 320×568、390×844、1200×820で内外解除、再進入、右クリック、タッチ模擬、Enter・Space・Tab、逆シーク、手動復帰、HUDの連打とリセットを確認。取消・追加指・blur・pagehideと復帰はイベント注入。連携、重複設置拒否、破棄、再設置、フレーム予約解除も確認 |

## 3環境での照合

[遅延](../test/fixtures/phase4_delay.json)・[余韻](../test/fixtures/phase5_hud.json) の入力時刻を直接指定した。描画フレームの待機時間は判定に使っていない。

| 対象 | Flutter / Dart 基準 | JS 今回 | C# 今回のMono再試験 |
|---|---|---|---|
| 内側解除後79、80、140、200 ms | 発光0、60、30、0%。90 msで110%、240 msで原寸 | 一致 | 一致 |
| 外側解除 | 発光と決定0、90 msで原寸 | 一致 | 一致 |
| 400 msの回復 | 背面85から50、60、70。増加3件 | 一致 | 一致 |
| 加点450、750 ms | 目標1000、表示497から1,000。増加後に上向き通過 | 一致 | 一致 |
| 危険域 | HP20で下向き通過、30は危険継続、40で上向き通過 | 一致 | 一致 |

[Phase 5の丸め済み時刻表](../test/fixtures/phase5_expected.md) 全41行への最大絶対誤差はJSとMonoの双方で約4.44923×10⁻⁷。整数、表示文字列、イベント順は一致した。[Phase 6のUnity 6000.7.1f1での記録](MixJuice_Phase6_Result.md) は同じ誤差。今回は生成済みC#の純粋評価部をMonoで再実行し、Unity Editor自体は再実行していない。新規案のHTMLには「Unity未測定」と表示する。

## 再現コマンド

~~~sh
bash tool/prepare.sh
dart format lib test
flutter analyze --no-pub
flutter test --no-pub -r expanded
flutter build apk --debug --no-pub
flutter build ios --simulator --debug --no-pub
flutter test --no-pub --dart-define=REGENERATE=true --dart-define=WEB_CASES=true test/web_test.dart
node samples/web/check.cjs build/phase7_cases
node samples/web/browser.cjs build/phase7_cases
bash samples/unity/check.sh
~~~

REGENERATE は固定例を明示的に更新するときだけ指定する。ブラウザ準備は [Web試験手順](../samples/web/README.md)、Unity Editorでの再試験は [Phase6Checks.Run と Play Mode の手順](../samples/unity/README.md) を参照。

## 未確認事項

| 試用項目 | 残る確認 |
|---|---|
| P7-01、02 | スマホ機内モードでの保存と転送。同名回避、拡張子、閲覧アプリの制限をブラウザの実行結果と分けて記録する |
| P7-03〜08 | iOS Safari、Android Chromeでの実指入力、実際のタブ移動と復帰、低速再生、連携、フォーカス枠の目視確認 |
| P7-09、10 | スマホとPC、Unityの実画面を比較。CSSとUnityの補助Sprite、システムフォントとTMPの字形・太さ、ぼかし、色空間による外観差は未測定 |

| 以前の項目 | 引き継ぎ |
|---|---|
| P1-01〜09 | 実機未確認 |
| P2-01〜09 | 実機未確認 |
| P3-01〜10 | 実機未確認 |
| P4-01〜10 | 実機未確認 |
| P5-01〜10 | 実機未確認 |
| P6-01〜10 | スマホ保存、Unity優先版6000.3.5f1、Input Systemによる手操作、外観比較等を継続 |

Phase 8では model.dart の replay、checks.dart の時刻付き入力、view.dart の描画と破棄、api.dart の個体ごとのフレーム管理を再利用できる。Webでは右・下・時計回りを正とする。
