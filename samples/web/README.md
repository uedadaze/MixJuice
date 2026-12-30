# MixJuice Web 試遊

## HTMLだけで試す

1. [遅延](../../test/fixtures/phase7/MJDelayButton.html) または [余韻](../../test/fixtures/phase7/MJAfterglowHud.html) を保存する。MixJuice内では案を選び「出力 → Web → 試遊HTML → ファイルに保存」と進む。
2. HTMLだけを別のフォルダへ移し、通信を切ってブラウザの「ファイルを開く」で開く。プレビュー専用のファイル閲覧アプリやソースコード表示画面では動かない場合がある。サーバー、CDN、外部素材は不要。
3. 「遅延」は長押しして内側・外側で解除する。確認再生では解除が0 ms。時刻欄に80、79の順で入力して確定し、発光が60%から0%に戻ることを確認する。手動に戻ると元の決定回数を保持する。
4. 「余韻」は被弾3回、回復3回、加点10回でHP70、得点1,000になる。確認再生のシナリオを切り替え、400 msの回復3件と450 msの得点通過を表で確認する。時刻指定はその時刻の全入力後、表は入力1件ごとの結果を示す。

## ゲームへの組み込み

[連携サンプル](index.html) はリポジトリの相対位置を保ったまま開く。[ボタン](../../test/fixtures/phase7/MJDelayButton.js) と [HUD](../../test/fixtures/phase7/MJAfterglowHud.js) を読み込み、決定1回につき100点加える。ボタンを取り外した後も「加点 ＋100」は使える。

単独で使う場合は [ボタン導入手順](../../test/fixtures/phase7/MJDelayButton.setup.md) または [HUD導入手順](../../test/fixtures/phase7/MJAfterglowHud.setup.md) の最小例を参照。ファイルを移動した場合は script の src を合わせる。

## 開発用試験

リポジトリ直下で実行する。通常の試験は固定例を書き換えない。追加ケースは build/phase7_cases にだけ生成する。

~~~sh
flutter test --no-pub --dart-define=WEB_CASES=true test/web_test.dart
node samples/web/check.cjs build/phase7_cases
~~~

Node.js 24とPlaywright 1.66.1で検証した。ブラウザ試験だけにPlaywrightが必要。以下は一時フォルダへ導入する例。ダウンロードは準備時のみで、試験中のブラウザはオフラインに設定される。

~~~sh
tools=$(mktemp -d)
npm install --prefix "$tools" playwright@1.66.1
export NODE_PATH="$tools/node_modules"
export PLAYWRIGHT_BROWSERS_PATH="$tools/browsers"
"$tools/node_modules/.bin/playwright" install chromium firefox
node samples/web/browser.cjs build/phase7_cases
~~~

ローカルのChromeを使う場合は CHROMIUM 環境変数に実行ファイルを指定する。両試験とも引数のディレクトリを省くと固定例のみ使用する。固定例を更新する場合だけ次を実行する。

~~~sh
flutter test --no-pub --dart-define=REGENERATE=true test/web_test.dart
~~~

固定時刻の入力列は [Dart側の確認表](../../lib/export/web/checks.dart) から取得する。HTMLとJSのコード一致、Dartの全属性、[Phase 5の期待値](../../test/fixtures/phase5_expected.md) を照合する。Unityの再試験は [Phase 6の手順](../unity/README.md) に従う。
