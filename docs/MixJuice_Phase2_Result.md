# MixJuice Phase 2 実装結果

2026-12-30 ｜ **実装済み・実機確認待ち** ｜ 作業開始時点 `60a95a7`

## 実装内容

- `lib/editor/editor_page.dart` で動き・外観・保存一覧を切り替える。動きと外観は個別に戻せる。上部の保存アイコンで新規保存または上書き、メニューで別名保存と初期化を行う。作業名の * は保存版との差を示す。
- `lib/editor/appearance.dart` と `preview_button.dart` で寸法、色、枠、光沢、影を編集・描画する。押下中は外観を保持する。影と最大反発を含めて縮小し、比較中は共通倍率を使う。
- `lib/motion/button_motion.dart` で倍率と押し込み進行度を独立に計算する。従来の4値と反発90 msを維持。
- `lib/editor/library_panel.dart` で保存一覧、複製、改名、削除、変更の破棄確認、A/B比較を提供する。比較は別カウンターを使い、終了時に編集中の内容を再表示する。
- `lib/main.dart` と `lib/presets/` で初期読み込み、入力検証、保存と復旧を行う。`pubspec.yaml` とロックファイルを更新し、保存先取得に path_provider、名前の文字数判定に characters を直接依存に追加。識別子、署名、VS Code設定に変更なし。

## 保存先と復旧

アプリ専用の `getApplicationSupportDirectory()` 配下に `mixjuice.json` をUTF-8で保存。schemaVersion 1、presets、draftで構成する。各案はID・名前・UTCの作成更新日時・motion・appearanceを持つ。下書きはsourceIdと動き・外観だけを保持する。演出のオン／オフ、決定回数、比較、入力と描画の状態は保存しない。

スライダーの最終変更から400 ms後、操作終了時、非アクティブ化時、明示保存時に書き込む。一時ファイルを再読・検証し、旧版を .bak に退避して置換する。書き込み失敗時は上部の再試行アイコンを使う。破損原本は .broken-日時番号 に退避し、正常なバックアップを自動復元して通知する。復旧できない場合は .blocked を残し、未知の新形式も含めて一時編集に制限する。

仕様上の機能省略なし。書き込み順の保証には同期ファイル処理を採用した。大量の案を保存した場合の応答時間は未測定。保存完了前の強制終了では直近の編集が失われる可能性がある。

## 検証

macOS 27.2.1、Flutter 3.50.3、Dart 3.14.3。リポジトリ直下で実行。

| コマンド | 結果 |
|---|---|
| `bash tool/prepare.sh` | 成功 |
| `dart format lib` と `dart format test` | 実施済み |
| `flutter analyze --no-pub` | 指摘なし |
| `flutter test --no-pub -r expanded` | 27件合格。既存14件、追加13件 |
| `flutter build apk --debug --no-pub` | 成功。標準出力先は `build/app/outputs/flutter-apk/app-debug.apk` |
| `flutter build ios --simulator --debug --no-pub` | 成功。標準出力先は `build/ios/iphonesimulator/Runner.app` |

`test/editor_page_test.dart` の初期化経路を更新。`test/phase2_test.dart` では影の時間変化、押下中の寸法変更、両リセット、保存ダイアログ、複製と独立性、削除取消、保存順、失敗と再試行、破損・新形式、バックアップ、比較と復帰を検証。320 × 568、390 × 844それぞれ文字倍率1.0・1.3で最大寸法、影、反発130%と編集欄末尾への到達を確認した。保存復元は一時ディレクトリと画面の再生成で検証した。

## 実機での再現手順

iOS 27.2.1のiPhoneを検出。実機へのインストール、シミュレータ操作、VS CodeのF5、機内モードでのプロセス再起動は未実施。Android実機は未接続。両OSとも [P1-01〜09](MixJuice_Phase1.md#7-検証と完了条件) と [P2-01〜09](MixJuice_Phase2.md#7-検証と完了条件) は全件未確認。実機1台以上で両方を完了して試用合格とする。

1. AndroidはAPKをインストール。iPhoneは署名環境で `flutter devices` を実行し、`flutter run --release -d <端末ID>` で起動できる。P1の初回オフライン試験は初回起動前に機内モードにする。
2. 「決定」を押し、外観で影をオン、Yを8、濃さ40%、残量25%にして「石板」として保存する。
3. 保存一覧の石板のメニューから複製し「キャンディ」と入力。複製を開き、影の濃さ15%、反発120%にして上書きする。
4. 比較でAに石板、Bにキャンディを選ぶ。押したまま切り替え、誤決定がないことを確認する。外観をAに固定して交互に押す。
5. 比較を終了し、キャンディの光沢をオンにする。上書きせず「下書き保存済み」を待ち、終了して機内モードで再起動。下書きは光沢あり、一覧からキャンディを開いて変更を破棄すると光沢なしになることを確認する。

## Phase 3と試用メモ

[移行テスト用JSON](../test/fixtures/phase2.json) は個人データを含まない上記2案と光沢付き下書き。motionのpressScale・pressMsで押し込み、peakScaleと固定90 msで反発、settleMsで復元を生成できる。appearanceは別に引き継ぐ。

- 端末・OS・試用日 __________
- 外観ありで好きな案 __________
- 外観固定で好きな案 __________
- その理由 __________
- 不具合・再現手順 __________
