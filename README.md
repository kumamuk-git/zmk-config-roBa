# zmk-config-roBa

分割キーボード roBa 用の ZMK ファームウェアです。右が親機、左が子機です。

## キー配列を変える

右側を USB で接続し、[ZMK Studio](https://zmk.studio/) または [DYA Studio](https://studio.dya.cormoran.works/) を開きます。初期配列では <kbd>変換</kbd> を押しながら <kbd>F</kbd> を押すと Studio のロックが解除されます。

キーを編集したら変更を保存してください。DYA Studio ではトラックボールや接続先ごとの配列も設定できます。

## ファームウェアを更新する

更新前に、現在の左右の UF2 ファイルを保管してください。Studio で保存した配列や設定は UF2 に含まれないため、別にバックアップします。

1. 初期配列を変える場合は、自分のリポジトリで [config/roBa.keymap](config/roBa.keymap) の `bindings` を編集し、GitHub にプッシュします。
2. GitHub Actions で成功したビルドを開き、Artifacts から `firmware` をダウンロードして展開します。
3. データ通信対応の USB ケーブルで片側だけを接続し、リセットボタンを素早く2回押します。
4. 表示されたドライブに、接続した側の UF2 をコピーします。再起動したら、同じビルドのもう一方の UF2 を使って反対側も更新します。

| 接続した側 | コピーするファイル |
|---|---|
| 右（親機） | `roBa_R-seeeduino_xiao_ble-zmk.uf2` |
| 左（子機） | `roBa_L-seeeduino_xiao_ble-zmk.uf2` |

**通常の更新では `settings_reset` を使わないでください。** 保存した配列や設定、BLE のペアリング情報が消えます。

[Studio の使い方と復旧手順](docs/usage.md) · [ビルドと保守](docs/maintenance.md)

## 初期配列

![roBa の初期配列](keymap-drawer/roBa.svg)
