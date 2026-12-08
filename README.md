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

## 機能の ON / OFF

`startup.scd` の末尾で、使う機能は行頭の `//` を外し、使わない機能には `//` を付けます。変更は次に SuperCollider を起動したときに反映されます。

```supercollider
~loadModule.("osc");
~loadModule.("midi");
// ~loadModule.("massive");
~loadModule.("battery");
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

## 必要なもの

- [SuperCollider](https://supercollider.github.io/) と SuperDirt（Dirt-Samples を含む）
- [samples-extra](https://github.com/tado/samples-extra)：追加のサンプル
- [synth-extra](https://github.com/tado/synth-extra)：追加のシンセ。[sc3-plugins](https://github.com/supercollider/sc3-plugins)、[PortedPlugins](https://github.com/madskjeldgaard/portedplugins)、[Feedback](https://github.com/supercollider-quarks/Feedback) Quark も必要
- Massive XL または Battery 4 を使う場合：それぞれの VST3 プラグインと、SuperCollider の拡張 [VSTPlugin](https://git.iem.at/pd/vstplugin)

次のデータは、このリポジトリには含まれていません。

- `massive-presets`：Massive XL のプリセット
- `battery`：Battery 4 のキットを SuperCollider で読める形に変換したもの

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

## ライセンス

[MIT License](LICENSE)
