# ビルドと保守

## Windows 11 でのビルドとテスト

Docker Desktop の Linux コンテナと WSL2 Ubuntu を使います。Git、Docker、ネット接続が必要です。

Windows の PowerShell でリポジトリのルートに移動し、`wsl` を実行します。以降のコマンドは Ubuntu の Bash で実行します。作業用のディレクトリは Linux 側に作ります。

```bash
base=$(mktemp -d "$HOME/roba-build.XXXXXXXX")
mkdir "$base/repo"
cp -r boards config zephyr build.yaml scripts patches tests "$base/repo/"
image=zmkfirmware/zmk-build-arm:stable@sha256:edb1c953438c6f720ddb79c3762f3972013b7fbbaf4fff3592fc869983e7afc5
docker run --rm -v "$base:/work" -w /work/repo "$image" \
  python3 scripts/build.py /work/west
explorer.exe "$(wslpath -w "$base/west/firmware")"
```

1件だけビルドする場合は `python3 scripts/build.py /work/west` の末尾に `--shield roBa_R`、`--shield roBa_L`、`--shield settings_reset` のいずれかを追加します。

ビルドのたびに新しいディレクトリをワークスペースに指定します。再ビルドするときも上のコマンドを最初の行から実行します。既存の環境で reset や clean を実行する必要はありません。

テストはビルドに使った Bash で次のコマンドを実行します。テスト用に別のコンテナを起動するので、その中で Zephyr を再登録します。

```bash
docker run --rm -v "$base:/work" -w /work/west "$image" bash -ec '
  west zephyr-export
  bash /work/repo/scripts/test-studio.sh
'
```

- [公式ワークフロー](https://github.com/zmkfirmware/zmk/blob/603bc3c75759ae59ead26d7e772f91157833a2e8/.github/workflows/build-user-config.yml) の再利用ジョブには、west update と CMake の間にパッチを適用する処理を挿入できません。そこで、公式ワークフローのうち roBa に必要な処理を `scripts/build.py` にまとめ、ローカルと CI の両方で使います。ビルドの組み合わせは `build.yaml` で、ジョブと成果物の統合は `.github/workflows/build.yml` で管理します。`draw.yml` は変更していません。
- roBa には `zephyr/module.yml` があるため、Zephyr 本体とディレクトリを分け、新しい west ワークスペースには config だけをコピーします。[West manifest](https://docs.zephyrproject.org/west/latest/manifest.html) の import から公式の messages を除外し、roBa の manifest で指定したバージョンを取得します。`west update --fetch-opt=--filter=tree:0` の後に `west list` と `west manifest --freeze --active-only -o frozen.yml` を実行します。非アクティブで取得していない babblesim なども含めると freeze が失敗するため、ビルド対象の依存関係だけを記録します。
- `scripts/apply-patches.sh` は ZMK と messages のパスを固定せず、`west list` で実際のパスを調べます。manifest、HEAD、作業ツリー、custom.proto を確認してから `series` の順に各パッチを処理します。[git apply --check](https://git-scm.com/docs/git-apply) が成功したら `git apply` で適用して次のパッチに進みます。途中で失敗すると適用済みのパッチが残る場合があるため、新しいワークスペースでやり直します。パッチとスクリプトの改行コードは `.gitattributes` で LF に固定しています。
- `west zephyr-export` の後、右のビルドでは `west build -s zmk/app -b xiao_ble//zmk -d build/roBa_R -S studio-rpc-usb-uart -- -DSHIELD=roBa_R -DZMK_CONFIG=/work/west/config -DZMK_EXTRA_MODULES=/work/repo` に相当するコマンドを実行します。左と reset のビルドにはスニペットを指定しません。ビルドごとに `build/<shield>/zephyr/` の `.config`、`zephyr.dts`、`zmk.elf`、`zmk.uf2` を確認します。配布用のファイル名に変更した UF2 は `firmware/` にあります。
- `scripts/test-studio.sh` は公式 Studio と各モジュールのテストを別々のディレクトリでビルドして実行します。エンコーダーのテストではコピー先でファイル名だけを変更します。[NVS の追加試験用パッチ](../tests/fast-keymap-nvs.patch) は [Fast Keymap 21d9af3](https://github.com/cormoran/zmk-feature-fast-keymap/commit/21d9af3c2ad694f823ad007b361b091c1e366eee) のコピーだけに適用します。このパッチは [MIT ライセンス](../tests/LICENSE) の試験コードで識別子専用の模擬ストアを NVS に置き換え、保存・破棄の後に RPC で未保存位置を再取得する試験を追加します。配布用のファームウェアには含めません。

### 「接続」画面のモジュールとパッチ

右の `.config` で `CONFIG_ZMK_BLE_MANAGEMENT_STUDIO_RPC`、`CONFIG_ZMK_OS_DETECTION_STUDIO_RPC`、`CONFIG_ZMK_DEFAULT_LAYER_STUDIO_RPC` がすべて `y` か確認します。

OS に応じてレイヤーを選ぶのは `CONFIG_ZMK_DEFAULT_LAYER_OS_DETECTION` です。2つのモジュールが同時にレイヤーを切り替えないよう、`CONFIG_ZMK_OS_DETECTION_LAYER_AUTO_SWITCH` は無効のままにします。

`scripts/apply-patches.sh` は ZMK 本体に [series](../patches/series) の順でパッチを適用した後、各モジュールの SHA と作業ツリーを確認します。`zmk-module-ble-management` には[左右のペアリング解除を無効にするパッチ](../patches/ble-management-split.patch)を適用します。

レイヤー数を変える場合は、`config/roBa.keymap` の末尾に予約枠をまとめ、右の `CONFIG_ZMK_DEFAULT_LAYER_MAX_INDEX` を最後のレイヤー番号に合わせます。現在はレイヤー7〜15の9枠を予約しています。

パッチの更新にはこのモジュールの新しいクローンを使います。`src/studio/ble_management_handler.c` で左右のペアリング解除要求がホストの登録を消さないように修正し、`git diff -- src/studio/ble_management_handler.c` の出力でパッチを更新します。

### 診断機能と Settings RPC

左右の `.config` で `CONFIG_ZMK_SPLIT_RELAY_EVENT_DATA_LEN=256` と `CONFIG_ZMK_SPLIT_RELAY_EVENT_TYPE_NAME_LEN=8` を確認します。左右ともキー診断、Watchdog、Settings RPC の設定が必要です。Studio との通信と PMW3610 の診断は右だけで有効にします。通常版では Watchdog の試験で異常を起こす機能を無効にします。

`zmk-module-settings-rpc` には[通知処理のパッチ](../patches/settings-rpc.patch)を適用します。更新時は `src/studio/settings_rpc_handler.c` の通知関数の戻り値を確認します。上流で修正済みならパッチと適用処理を外します。

エンコーダーと Settings RPC の試験では、コピーした設定とキーマップのファイル名を `native_posix_64` から `native_sim` に変更します。[電源設定の保存試験](../tests/settings-nvs.patch)だけは別のコピーで保存待ち時間を20 ms に短縮し、設定変更後に NVS から値を読み直します。実機用の保存待ち時間は左右とも60秒です。

## SHA とパッチの更新

比較用にリポジトリを新しくクローンし、その中で差分を調べます。`main` を使うのは調査のときだけです。採用したコミットの40桁の SHA を [config/west.yml](../config/west.yml) に記入します。

```bash
git clone https://github.com/zmkfirmware/zmk.git review-zmk
cd review-zmk
git fetch https://github.com/cormoran/zmk 'refs/heads/main+*:refs/remotes/cor/*'
official=$(git rev-parse origin/main)
rpc=$(git rev-parse cor/custom-studio-protocol)
fast=$(git rev-parse cor/custom-studio-protocol+fast-keymap)
dya=$(git rev-parse cor/dya)
compare_zmk() {
    ancestor=$(git merge-base "$1" "$2") || return 1
    echo "$1 $2 $ancestor"
    git log --oneline "$ancestor..$2"
    git diff --stat "$ancestor" "$2"
    git diff "$ancestor" "$2" -- app
}
compare_zmk "$official" "$rpc"
compare_zmk "$rpc" "$fast"
compare_zmk "$rpc" "$dya"
git switch -c port-studio "$official"
```

1. 比較する組ごとに公式側の更新も確認します。すでに公式に取り込まれた修正は移植対象から外し、[パッチ一覧](../patches/README.md) の単位で独自の変更だけを移植します。`git diff "$ancestor" "$rpc" -- <対象ファイル>` のように対象を指定するときは、その組の共通祖先を使います。Kconfig など複数のパッチで変更するファイルでは必要なハンクだけを選びます。ブランチの先端同士の差分全体や fork 側の west.yml は適用しません。
2. 比較用のクローンでパッチの目的ごとに変更を記録します。追加したファイルも含め、01の場合は `git add app`、`git diff --cached --check`、`git diff --cached > /path/to/roBa/patches/01-custom-studio.patch`、`git commit -m "Port custom Studio RPC"` の順に実行してから次のパッチに進みます。`series`、パッチの由来、ライセンス、テスト用パッチも更新します。
3. 公式が指定するメッセージ定義との差分と、custom.proto、custom.options.in、各モジュールの Kconfig、実際の API 呼び出しを照合します。追加するプロジェクトについてもブランチが指すコミットの SHA を調べます。Zephyr は公式の app/west.yml から `v4.1.0+zmk-fixes` を継承しているため、ビルドごとに `frozen.yml` に記録された SHA を比較します。
4. 新しいワークスペースで左右と reset の全3件をビルドし、Studio の試験を実行します。実機では左右の打鍵、トラックボール、USB と BLE での接続を確認します。パッチの適用に失敗したときの動作は、試験用の使い捨てコピーで02のコンテキスト行を変更して確かめます。01だけが適用され、02のファイル名と対象の SHA が表示されることを確認します。

## エラーや通信不良の調べ方

- `custom.proto` がない場合は `west list -f '{name} {abspath} {sha} {url}' zmk zmk-studio-messages` の出力を確認します。依存関係を取得した後で app/west.yml を変更しても、取得済みのメッセージ定義は差し替わりません。
- DeviceTree のエラーが出た場合は `xiao_ble//zmk`、`ZMK_EXTRA_MODULES`、`cormoran,pmw3610` と入力プロセッサーの include を確認します。旧 PMW3610 ドライバの追加や旧設定の `automouse-layer` の併記は避けます。
- 通信が不安定な場合は、右の USB 接続、右の BLE 接続、左右間だけの接続の順に試します。`.config` では Studio の通信方式とスレッドのスタックサイズ、TX / RX、カスタム要求のサイズを比較します。必要に応じて別のビルドでログを有効にします。
- Studio のロックを確認するときは、右の `.config` で `CONFIG_ZMK_STUDIO_LOCKING=y` を確認します。初期配列では BT（レイヤー6）の F の位置に `&studio_unlock` を割り当てています。変換キーを押しながら F を押し、解除前後で使える操作を拡張機能ごとに確認します。
