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

// リコンパイル時は古いノードを消去してクリーンにする
if (s.serverRunning) { s.freeAll };

s.waitForBoot {
	s.volume = -3.0;

	~dirt !? { ~dirt.free };
	~dirt = SuperDirt(2, s);

	// サンプル
	~dirt.loadSoundFiles;
	~dirt.loadSoundFiles(Platform.userAppSupportDir +/+ "samples-extra/*");

	// シンセ（SuperDirt 標準のシンセは SuperDirt(2, s) で読み込まれる）
	(Platform.userAppSupportDir +/+ "synth-extra/my-synths.scd").load;
	s.sync;

	~dirt.start(57120, 0 ! 12);
	s.sync;

	"*** SuperDirt is ready. ***".postln;

	// ---------- 追加の機能（// を付け外しして切り替える） ----------
	~loadModule.("osc");         // OSC で外部プログラムと連携
	~loadModule.("midi");     // MIDI で Ableton Live などと連携
	// ~loadModule.("massive");  // Massive XL
	~loadModule.("battery");     // Battery 4
};
