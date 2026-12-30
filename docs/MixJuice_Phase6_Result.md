# MixJuice Phase 6 実装結果

[仕様書](MixJuice_Phase6.md) ・ [生成例4ファイル](../test/fixtures/phase6/) ・ [Unityへの導入と検証](../samples/unity/README.md)

**生成、Unity同時コンパイル、固定時刻試験、Play Mode自動試験まで確認。実機試用と外観比較は未確認。**

## 変更内容

編集画面と保存一覧の「出力 → Unity C#」で、案を検証して自己完結した .cs と日本語の .setup.md を生成する。クラス名の MJ は固定で、その後の部分を編集する。コードと手順は個別にコピー・保存できる。Androidの保存画面では .cs に text/x-csharp を指定した。iOSは既存の一時ディレクトリとファイル名を使ってコピーを書き出す。

[変換処理](../lib/export/unity/) では有効な区間だけを元の順で取り出し、簡易案は7区間に展開する。比較状態や再生位置は入力に含めない。従来の内部v3、交換用の両形式v1、Markdownを維持した。Flutterの依存追加なし。Unity側はuGUIとTMPを使用し、外部Tweenや外部JSONライブラリは不要。

## 再生成と検証

リポジトリ直下で実行する。REGENERATE を付けた試験だけが固定例を書き換える。通常の試験は4ファイルを全文比較する。

```sh
bash tool/prepare.sh
flutter test --no-pub -r expanded --dart-define=REGENERATE=true test/unity_test.dart
dart format lib test
flutter analyze --no-pub
flutter test --no-pub -r expanded
bash samples/unity/check.sh
flutter build apk --debug --no-pub
flutter build ios --simulator --debug --no-pub
```

macOS 27.2.1、Flutter 3.50.3、Dart 3.14.3 で実行。

| 検証 | 結果 |
|---|---|
| 準備・整形・静的解析 | 成功、解析指摘なし |
| Flutter | 既存81件を含む88件合格。固定例、無効行、全非表示、識別子、文字列、Inspector必須欄の生成、期待時刻の全行を確認 |
| 出力画面 | 320×568・390×844、文字倍率1.0・1.3。キーボード、長文末尾、折り返し、下書きと保存版、コピー、拡張子、取消、失敗後の再試行をテスト用I/Oで確認 |
| ビルド | AndroidデバッグAPK、iOSシミュレーターとも成功 |
| 独立したC#評価 | Mono 6.12.0.0、de-DE。最大絶対誤差 4.4492287543107523×10⁻⁷ |
| Unityコンパイル | 6000.7.1f1、組み込みuGUI 2.7.0。一時検証プロジェクトで2クラスと検証コードを同時にコンパイル成功 |
| Unity固定時刻 | Phase6Checks.Run 成功。最大絶対誤差 4.4492287543107523×10⁻⁷。許容値0.0001以内。イベント順、整数、表示文字列も一致 |
| Play Mode | バッチ・描画なしで Phase6Play.Run 成功。PointerEventDataを直接送信。入力モジュール未使用、TMP Essential Resources の LiberationSans SDF。二本指、外側解除、再進入、無効化、コールバック中の非表示、HUD連続入力・復帰・リセットを確認 |

「遅延」は解除後79、80、140、200 msで発光0、60、30、0%。90 msで110%、240 msで原寸。「余韻」は回復直前85、同時刻の3入力後70。450 msで得点表示497、750 msで1,000。危険域の往復も期待値と一致した。

## 試用判定

| 項目 | 残る確認 |
|---|---|
| P6-01〜02 | スマホ実機の機内モード、OSピッカーの拡張子・同名保存・取消・再試行、クリップボード |
| P6-03〜05 | 優先版6000.3.5f1、Inspector手動接続と参照不足時の通知、Input System UI Input Module経由の指操作 |
| P6-06〜08 | 4個の実ボタンからの連打、減点、途中リセットと非表示の目視確認 |
| P6-09 | 日本語TMPフォント、文字幅・太さとガンマ差、角丸9スライス・内枠、光沢と影の補助Spriteを含む実画面比較。素材なしは矩形、白帯、ぼかしなしの影 |
| P6-10 | 既存ゲームに近い入力元からの手動接続と二重発火の確認 |

| 以前の試用項目 | 引き継ぎ |
|---|---|
| P1-01〜09 | 実機未確認 |
| P2-01〜09 | 実機未確認 |
| P3-01〜10 | 実機未確認 |
| P4-01〜10 | 実機未確認 |
| P5-01〜10 | 実機未確認 |

## Phase 7 への引き継ぎ

[遅延](../test/fixtures/phase4_delay.json)、[余韻](../test/fixtures/phase5_hud.json)、[時刻表](../test/fixtures/phase5_expected.md)、[入力列と検証値](../samples/unity/Phase6Checks.cs) を共用する。時刻はms、位置は右と下が正、回転は時計回りが正。Unityに渡す直前にYとZ回転を反転する。論理1 pxをCanvasの1単位として中央ピボットで比較する。

実装時にUnityスキルの create-ui、uGUI guide、unity-cli、build-run-test.md と、uGUI同梱の Canvas、Designing UI for Multiple Resolutions、Canvas Scaler、Basic Layout、Rect Transform、Image、Supported Events を参照した。
