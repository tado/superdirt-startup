/*
startup.scd - SuperDirt の起動
参考: https://tidalcycles.org/docs/getting-started/tidal_start/

追加の機能は startup フォルダの別ファイルに分けてある
使うものは、下の「追加の機能」で行頭の // を外し、使わないものには // を付ける
*/

s = Server.local;

// サーバーオプションの設定
s.options.numBuffers = 1024 * 256;    // サンプルを多く読み込むため
s.options.memSize = 8192 * 32;        // "alloc failed" と出たら増やす
s.options.numWireBufs = 2048;         // "exceeded number of interconnect buffers" と出たら増やす
s.options.maxNodes = 1024 * 32;       // "too many nodes" と出たら増やす

// startup フォルダのファイルを読み込む（起動した後に ~loadModule.("midi") のように評価してもよい）
~loadModule = { |name| (Platform.userAppSupportDir +/+ "startup" +/+ (name ++ ".scd")).load };

// VST プラグインを探し、終わったら action を呼ぶ（massive / battery / kontakt が使う）
// 同時に探すと "already searching!" と "Failed to read tmp file!" になるので、
// 探している途中で呼ばれたら、新しくは探さずに、今の検索が終わるのを待つ
~vstSearch = { |action|
	var top = topEnvironment;
	top[\vstSearchWaiting] = top[\vstSearchWaiting].add(action);
	if (top[\vstSearchWaiting].size == 1) {
		VSTPlugin.search(s, dir: "/Library/Audio/Plug-Ins/VST3", verbose: false, action: {
			var actions = top[\vstSearchWaiting];
			top[\vstSearchWaiting] = nil;
			actions.do(_.value);
		});
	};
};

// リコンパイル時は古いノードを消去してクリーンにする
if (s.serverRunning) { s.freeAll };

s.waitForBoot {
	s.volume = -3.0;   // 全体の音量（dB）

	// SuperDirt を作る（出力 2 チャンネル。2 より多くのチャンネルでパンしたいときは増やす）
	~dirt = SuperDirt(2, s);

	// サンプル（標準の Dirt-Samples と samples-extra）
	~dirt.loadSoundFiles;
	~dirt.loadSoundFiles(Platform.userAppSupportDir +/+ "samples-extra/*");

	// シンセ（SuperDirt 標準のシンセは SuperDirt(2, s) で読み込まれる）
	// my-synths.scd の中で ~dirt を使うので、SuperDirt(2, s) より後に読み込む
	(Platform.userAppSupportDir +/+ "synth-extra/my-synths.scd").load;

	// サンプルの読み込みと SynthDef の登録がサーバーで終わるまで待つ
	// （待たずに Tidal からの受信を始めると、最初の音が鳴らないことがある）
	s.sync;

	// ポート 57120 で Tidal からの受信を始める
	// オービットを 12 個作り、すべてハードウェア出力 0 番から出す（0 ! 12 は [0, 0, ..., 0]）
	~dirt.start(57120, 0 ! 12);
	SuperDirt.default = ~dirt;   // ほかのコードから SuperDirt.default で参照できるようにする

	"*** SuperDirt is ready. ***".postln;

	// ---------- 追加の機能（// を付け外しして切り替える） ----------
	~loadModule.("osc");         // OSC で外部プログラムと連携
	~loadModule.("midi");     // MIDI で Ableton Live などと連携
	~loadModule.("massive");  // Massive XL
	~loadModule.("battery");     // Battery 4
	~loadModule.("kontakt");     // Kontakt 8
};
