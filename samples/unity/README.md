# Unity 6 で試す

1. [生成例](../../test/fixtures/phase6/) の MJDelayButton.cs と MJAfterglowHud.cs を各1本だけ Assets に配置する。サンプル一式の再コピーによるクラス重複に注意。
2. 空シーンに Screen Space - Overlay の Canvas と Graphic Raycaster、Canvas Scaler（390×844）を作る。EventSystem は1個、Input System UI Input Module を使う。TMP Essential Resources と日本語フォントを用意する。
3. [決定ボタン](../../test/fixtures/phase6/MJDelayButton.setup.md) と [HUD](../../test/fixtures/phase6/MJAfterglowHud.setup.md) の表に沿って配置し、Inspector の各参照を設定する。中央基準で HUD は Y=160、HitArea は Y=0 が目安。HUD 内は Panel を全面、HP 行を Y=47.5、LowHp を Y=27.5、Gauge を Y=0.5、得点行を Y=-37 とする。左右のラベルと値は X=-82、46。ゲージには白色の矩形 Sprite を割り当てる。
4. HitArea の onConfirmed にゲームの決定処理を1回だけ接続。300 ms 保持して内側で離し、反発と白い光を確認する。外側で離すと光らず、決定も発生しない。
5. 下部に uGUI Button を4個置き、HUD の ChangeHp(-20)、ChangeHp(10)、AddScore(100)、ResetHud() をそれぞれ OnClick に登録する。被弾3回、回復3回で70、加点10回で1,000、リセットで100／0を確認する。
6. 参照不足の試験では再生前に visual.group を外す。Console に欄名が1度だけ出てスクリプトが停止することを確認し、停止後に参照を戻す。

## 固定時刻の試験

[Phase6Checks.cs](Phase6Checks.cs) を追加し、Unity のバッチ起動引数に `-batchmode -nographics -quit -projectPath <検証プロジェクト> -executeMethod Phase6Checks.Run` を指定する。成功時はログに Phase 6 OK と最大誤差が出る。失敗時は例外が発生する。フレーム待ちは不要。

- 遅延の内側解除から79、80、140、200 msで白の濃さは0、60、30、0%。90 msで110%、240 msで100%。外側解除では全点0%、90 msで原寸。
- [余韻の入力・期待値全行](../../test/fixtures/phase5_expected.md) を照合する。各シナリオは初期状態から開始。同じ400 msの3件も個別に処理する。continue では400、600、800 msの背面値が85、77.5、70。
- Mono だけで試す場合はリポジトリ直下で `bash samples/unity/check.sh`。生成物から純粋な評価部分を一時ファイルに取り出し、同じ検証を実行する。

## Play Mode の自動試験

別の空シーンに [Phase6Play.cs](Phase6Play.cs) を追加し、空の GameObject に取り付けて再生する。試験用の Canvas と参照を実行時に生成し、入力ハンドラーと公開 API を直接呼び出す。成功時は Console に Phase 6 Play OK が出て、試験用オブジェクトを破棄する。手操作と描画の確認は上記の手順で別途行う。検証用2ファイルはゲームへの組み込み時に不要。
