# パッチの由来と適用条件

公式 ZMK の [main 603bc3c75759ae59ead26d7e772f91157833a2e8](https://github.com/zmkfirmware/zmk/commit/603bc3c75759ae59ead26d7e772f91157833a2e8) に [series](series) の順でパッチを適用します。いずれも ZMK の [MIT ライセンス](LICENSE) に従い、元の著作権表示を残しています。

[公式リリース](https://github.com/zmkfirmware/zmk/releases) と `git ls-remote --tags https://github.com/zmkfirmware/zmk.git 'refs/tags/v0.4*'` で確認した時点では、最新の正式版は v0.3.0 で、v0.4 系のタグはありませんでした。

## 比較したソース

| 比較元 → 比較先 | 比較先の取得時の SHA | merge-base |
|---|---|---|
| 公式 → [RPC](https://github.com/cormoran/zmk/commit/1e342d5bf9942953fcfa6071d1029564724a402e) | `1e342d5bf9942953fcfa6071d1029564724a402e` | `ed56d81db79cf3a6e5dc02697277c0fad880ad34` |
| RPC → [Fast Keymap](https://github.com/cormoran/zmk/commit/472a79baf5c3fadfd2ece718a21913eb44cc52db) | `472a79baf5c3fadfd2ece718a21913eb44cc52db` | `cd13a5c2bed93457b2d2ae1d90b9a728c0185689` |
| RPC → [main+dya](https://github.com/cormoran/zmk/commit/6a60b90ffc776e5552dc86c19c4dc66b0e131753) | `6a60b90ffc776e5552dc86c19c4dc66b0e131753` | `1fc72aaff7a42bd533c1f4c9b3f23c5317c745f4` |

各組の共通祖先を起点に、比較先に固有のコミットとファイルの差分を調べました。公式側の変更のうち、`keymap.c` の位置番号を32ビットにする変更と、センサー名が NULL の場合のログ修正も残しています。

1. [01-custom-studio](01-custom-studio.patch) は RPC ブランチの先端から[カスタム RPC](https://github.com/cormoran/zmk/commit/e0ad0fbaeab2913091be7a245d0cfd57ff00cc38)と応答バッファの共有機能を取り込んだものです。CMake、リンカ、ヘッダ、ハンドラ、Kconfig、共有応答テストを採用しました。広告用の Kconfig は03に分け、`app/west.yml` は含めていません。

   [拡張 proto](https://github.com/cormoran/zmk-studio-messages/commit/89b81d2e587fce807b668dff2a6967a40beef421) は公式指定の `6cb4c283e76209d59c45fbcb218800cd19e9339d` に custom.proto、custom.options.in、studio.proto の custom フィールドを追加したものです。取得時のブランチ先端との差は README だけです。

2. [02-studio-tx](02-studio-tx.patch) は01を適用した後の RPC が対象です。同じ RPC ブランチの先端から `rpc.c` と `gatt_rpc_transport.c` の変更を取り込み、[フレーム境界](https://github.com/cormoran/zmk/commit/c7175fce0fb4ce45fbfa8cf992ff3ed3edf6eff9)、[満杯の TX の排出](https://github.com/cormoran/zmk/commit/338388a744f0ce74907214c333ab0ed6640f23cd)、[BLE のワークキュー対策](https://github.com/cormoran/zmk/commit/97ddf3b661c254c4f6ed70f3a633cbf5a30e2eae)をまとめました。

   さらに手作業で送信処理を修正しました。ペイロードの送信でも待機が連続1000回に達すると失敗を返します。送信バッファが満杯なら通知の閾値に達していなくてもデータの送出を要求します。送信中にセマフォを取得できなかったときは接続への参照を解放します。実機での連続通信試験は別途必要です。

3. [03-ble](03-ble.patch) は RPC ブランチの先端から[解除時広告](https://github.com/cormoran/zmk/commit/09a43fd30dcc1a6431c0963b6c20e3edd7b6ff69)と[接続可能広告への変更](https://github.com/cormoran/zmk/commit/daedbe10840e43b885a415b9bbd1ce191d4b1b56)を取り込み、01の Kconfig に設定を追加します。設定名には DIRECT とありますが、実際に使う広告は `ZMK_ADV_CONN` です。ロックと BLE がともに有効な場合は解除時の広告が既定で有効になります。roBa の既定では従来どおりロックが無効なので、解除時の追加広告も無効です。

   [購読ごとの探索状態分離](https://github.com/cormoran/zmk/commit/50057a827532ac08eafab0e7540b837df17e4f50)のうち、キー、センサー、電池の処理だけを手作業で移植しました。ペアリング処理は従来どおりです。

4. [04-fast-keymap](04-fast-keymap.patch) は[初期配列](https://github.com/cormoran/zmk/commit/a74176be6bed43bd6945fb36cb396bddb051d0a1)と[未保存位置](https://github.com/cormoran/zmk/commit/472a79baf5c3fadfd2ece718a21913eb44cc52db)の2コミットを取り込んだものです。共通祖先からの差分のうち `keymap.h` と `keymap.c` だけを使い、追加の手修正はしていません。01、設定ストレージ、Fast Keymap モジュール、`CONFIG_ZMK_FAST_KEYMAP_DEFAULT_LAYER=y` を組み合わせて使います。

5. [05-ble-relay](05-ble-relay.patch) は RPC ブランチから[左から右への転送](https://github.com/cormoran/zmk/commit/3ab2fd0c66debd4aac3f3893690cb3b41a1f1575)、[右から左への転送](https://github.com/cormoran/zmk/commit/b8952ac381ab454823e333eff053929069660f9c)、[BLE での分割と再構成](https://github.com/cormoran/zmk/commit/8625e53b314c062100cb0b8150ecbcf0a6d4e6cb)、[イベントの変換処理](https://github.com/cormoran/zmk/commit/9fa532d370bdc463ca16d2e4b6479b5500ab3322)を取り込んだものです。03の適用後に使います。公式側の入力キューを残し、親機が使う送信関数を宣言したヘッダを追加しました。有線分割の変更は含めていません。

6. [06-activity](06-activity.patch) は main+dya の[アイドルとスリープの時間設定](https://github.com/cormoran/zmk/commit/3b8e4223ebbe8711acf09759c5c8e149213a9e83)と[設定保存を無効にした場合の修正](https://github.com/cormoran/zmk/commit/364019e697e0625231c559538b186d5ddacfc097)を取り込んだものです。Settings RPC から時間を変更し、左右それぞれで `activity/s` に保存します。

7. [07-reserved-layer-order](07-reserved-layer-order.patch) は roBa 用の修正です。Studio は現在のレイヤー順と保存済みのレイヤー順を比べて、未保存の変更があるかを判定します。起動直後に空き枠が変更と判定されないよう、両方の予約枠を同じ値で初期化します。

[settings-rpc.patch](settings-rpc.patch) の適用先は [Settings RPC モジュール](https://github.com/cormoran/zmk-module-settings-rpc/blob/78f86df9e6c5edaf57bef3ccbd7f360cfdf49291/src/studio/settings_rpc_handler.c)です。通知先が見つからないときに `void` 関数からエラー番号を返していた箇所を修正しました。

親機だけに電源設定を問い合わせたときは、応答を組み立てる前に `result.has_settings` を `true` にします。このフラグがないと、設定値を読み取れても応答に含まれません。DYA Studio が使う一括取得では、もともと左右の通知にこのフラグが付いています。

## 「接続」画面に使うモジュール

[DYA Studio の接続設定](https://studio.dya.cormoran.works/developer-guide/modules/connection)に合わせて BLE 管理、OS 検出、デフォルトレイヤーを右の親機に追加しました。各モジュールの SHA は [west.yml](../config/west.yml) にあります。デフォルトレイヤーには、ガイドが示す `codex/custom-rpc-rewrite` と比べて[設定のアクセス権に差があるコミット](https://github.com/cormoran/zmk-feature-default-layer/commit/993097c643c999675ceb505c268cd4d78608875d)を採用しました。

[ble-management-split.patch](ble-management-split.patch) は [BLE 管理モジュール](https://github.com/cormoran/zmk-module-ble-management/blob/57738cc4fc6ba80e82a7ac57741a0339cb186cd4/src/studio/ble_management_handler.c)に適用します。元の `ForgetSplitBondRequest` は `zmk_ble_clear_all_bonds()` を呼びます。この関数は[採用した ZMK](https://github.com/zmkfirmware/zmk/blob/603bc3c75759ae59ead26d7e772f91157833a2e8/app/src/ble.c)では全ホストの登録を消去するので、該当の要求には失敗を返します。指定したホストのペアリングを解除する操作は残しています。

## main+dya との差

| 今回利用できない機能 | 理由 |
|---|---|
| 有線 Event Relay、左への汎用 Custom Settings 転送 | 左右の BLE 中継を使うのはキー診断、Watchdog、Settings RPC です。左 EC11 の通常入力には引き続き標準 split BLE の sensor state を使い、割り当てと保存は右で行います。 |
| 有線分割、半二重 UART、接続監視、独自 Zephyr | 左右の接続には引き続き BLE を使います。右の USB Studio は左右間の通信から独立しています。 |
| 電池電圧補正、電池履歴 | 通常の電池表示と BT プロファイルキーは引き続き使えます。 |
| hold-tap / tap-dance の ignore-keys、input_two_axis や BT プロファイルの追加メタデータ修正 | 今回の入力処理にはこれらの独自変更が不要なため、公式版の仕様に従います。 |
| センサー CPI の永続設定、左への PMW3610 転送 | 右のトラックボールで診断用の `ZMK_PMW3610_STUDIO_RPC` を有効にしました。センサー設定を保存する `ZMK_PMW3610_CUSTOM_SETTINGS` は無効です。ソフトウェア側の倍率は編集できます。 |

依存関係を調べる際に [DYA 開発ガイド](https://studio.dya.cormoran.works/developer-guide/level-2)、[実験 PR](https://github.com/kumamuk-git/zmk-config-roBa/pull/114)、[別フォーク](https://github.com/chau-san/zmk-config-roBa/pull/1/files)を参考にしました。配列、オートマウス、スロット数には roBa の設定と必要なモジュールの既定値を使っています。パッチを更新する場合は[更新・再生成手順](../docs/maintenance.md)を参照してください。
