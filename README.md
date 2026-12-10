# superdirt-startup

[TidalCycles](https://tidalcycles.org/) で使う [SuperDirt](https://github.com/musikinformatik/SuperDirt) の起動ファイルです（macOS 用）。

`startup.scd` で SuperDirt を起動し、サンプルとシンセを読み込みます。そのほかの機能は `startup` フォルダのファイルに分けてあり、必要なものだけ読み込めます。

## ファイル構成

| ファイル | 内容 |
|---|---|
| `startup.scd` | SuperDirt の起動、サンプルとシンセの読み込み |
| `startup/osc.scd` | OSC で外部プログラムと連携 |
| `startup/midi.scd` | MIDI で Ableton Live などと連携 |
| `startup/massive.scd` | Massive XL |
| `startup/battery.scd` | Battery 4 |
| `startup/kontakt.scd` | Kontakt 8 |
| `battery/convert_kits.py` | Battery 4 のキットを SuperCollider で読める形に変換するスクリプト |
| `battery/template.vstpreset` | 変換に使う、空の Battery 4 の状態 |

## 機能の ON / OFF

`startup.scd` の末尾で、使う機能は行頭の `//` を外し、使わない機能には `//` を付けます。変更は次に SuperCollider を起動したときに反映されます。

```supercollider
~loadModule.("osc");
~loadModule.("midi");
// ~loadModule.("massive");
~loadModule.("battery");
~loadModule.("kontakt");
```

OFF にした機能も、起動後に次のように評価すれば、その場で読み込めます。

```supercollider
~loadModule.("massive");
```

## 使い方

### OSC

Tidal から SuperDirt に届いたメッセージ（`/dirt/play`）を、`localhost` のポート 3333 にも送ります。送り先は `startup/osc.scd` の `~oscAddr` で変えられます。

### MIDI

IAC Driver を通して MIDI を送ります。「Audio MIDI 設定」で IAC Driver の「装置はオンライン」をオンにしておきます。

```haskell
d1 $ s "midi" # note "c5 e5 g5"
```

### Massive XL

```haskell
d1 $ s "massive" # n "0" # note "c5"
```

- `# n` はプリセットの番号、`# note` は音程
- `# amp` はベロシティ（2.0 で最大）
- 同時に別々のプリセットを鳴らせるのは 3 つの `d` まで

プリセットの保存や画面の表示は、`startup/massive.scd` の下部にあるブロックを評価して行います。

### Battery 4

#### キットの準備

Battery 4 のキット（`.nbkt`）は、SuperCollider の VSTPlugin では直接読み込めません。最初に一度、付属のキットを変換しておきます。

```bash
/usr/bin/python3 ~/Library/Application\ Support/SuperCollider/battery/convert_kits.py
```

- `/Users/Shared/Battery 4 Factory Library/Kits` のキットを変換し、`battery/kits` に `.vstpreset` として書き出す（付属の 143 キットで 10 秒ほど）
- 別のフォルダのキットを変換するときは、そのフォルダを引数で指定する
- Battery 4 のライブラリを更新したときは、もう一度実行する
- 変換できるのは付属のキットと同じ形式のもの。Battery 4 で自分で保存したキットは確認していない

変換では、`template.vstpreset`（空の Battery 4 の状態）の中のキットを `.nbkt` の中身に差し替え、キットからの相対パスで書かれたサンプルの場所を絶対パスに直しています。

#### 演奏

```haskell
d1 $ s "battery*4" # n "0 4 2 4"
```

- `# n` はパッドの番号（0 = MIDI ノート 36）
- `# amp` はベロシティ（2.0 で最大）

キットは SuperCollider から選びます。

```supercollider
~batteryGui.();                // キットを選ぶウィンドウを開く
~batteryKits.("808");          // 名前に 808 が入るキットを番号付きで表示する
~batteryKit.("909 Detailed");  // 名前の一部、または番号でキットを選ぶ
~batterySaveDefault.();        // 今のキットをデフォルトとして保存する
~batteryEditor.();             // Battery 4 の画面を開く
```

### Kontakt 8

```haskell
d1 $ s "kontakt*4" # note "c3 d3 e3 d3"
```

- `# note` でキットの中の音を選ぶ（`c5` = MIDI ノート 60、`c3` = 36）
- `# amp` はベロシティ（2.0 で最大）

キットは Kontakt の画面で読み込み、デフォルトとして保存すると、次の起動から読み込まれます。

```supercollider
~kontaktEditor.();        // Kontakt の画面を開く（ここでキットを読み込む）
~kontaktSaveDefault.();   // 今の Kontakt の状態をデフォルトとして保存する
```

## 必要なもの

- [SuperCollider](https://supercollider.github.io/) と SuperDirt（Dirt-Samples を含む）
- [samples-extra](https://github.com/tado/samples-extra)：追加のサンプル
- [synth-extra](https://github.com/tado/synth-extra)：追加のシンセ。[sc3-plugins](https://github.com/supercollider/sc3-plugins)、[PortedPlugins](https://github.com/madskjeldgaard/portedplugins)、[Feedback](https://github.com/supercollider-quarks/Feedback) Quark も必要
- Massive XL、Battery 4、Kontakt 8 を使う場合：それぞれの VST3 プラグインと、SuperCollider の拡張 [VSTPlugin](https://git.iem.at/pd/vstplugin)

次のデータは、このリポジトリには含まれていません。

- `massive-presets`：Massive XL のプリセット
- `battery/kits`：変換した Battery 4 のキット（Native Instruments の付属キットから作るので含めていない。上の「キットの準備」で作る）
- `battery/default.vstpreset`、`battery/default.txt`：`~batterySaveDefault` で保存したデフォルトのキット
- `kontakt/default.vstpreset`：`~kontaktSaveDefault` で保存したデフォルトの Kontakt 8 の状態

## インストール

SuperCollider のユーザーフォルダに入れます。`startup.scd` がすでにある場合は、先に名前を変えておきます。

```bash
cd ~/Library/Application\ Support/SuperCollider
git init -b main
git remote add origin https://github.com/tado/superdirt-startup.git
git pull origin main
git branch --set-upstream-to=origin/main
git clone https://github.com/tado/samples-extra.git
git clone https://github.com/tado/synth-extra.git
```

Battery 4 を使う場合は、続けてキットを変換します（上の「キットの準備」）。

## ライセンス

[MIT License](LICENSE)
