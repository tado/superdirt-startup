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

	~dirt = SuperDirt(2, s); // two output channels, increase if you want to pan across more channels
	~dirt.loadSoundFiles;

	// サンプル
	~dirt.loadSoundFiles;
	~dirt.loadSoundFiles(Platform.userAppSupportDir +/+ "samples-extra/*");

	// シンセ（SuperDirt 標準のシンセは SuperDirt(2, s) で読み込まれる）
	(Platform.userAppSupportDir +/+ "synth-extra/my-synths.scd").load;
	s.sync;

	~dirt.start(57120, 0 ! 12);   // start listening on port 57120, create two busses each sending audio to channel 0
	SuperDirt.default = ~dirt;

	// optional, needed for convenient access from sclang:
	(
		~d1 = ~dirt.orbits[0]; ~d2 = ~dirt.orbits[1]; ~d3 = ~dirt.orbits[2];
		~d4 = ~dirt.orbits[3]; ~d5 = ~dirt.orbits[4]; ~d6 = ~dirt.orbits[5];
		~d7 = ~dirt.orbits[6]; ~d8 = ~dirt.orbits[7]; ~d9 = ~dirt.orbits[8];
		~d10 = ~dirt.orbits[9]; ~d11 = ~dirt.orbits[10]; ~d12 = ~dirt.orbits[11];
	);

	"*** SuperDirt is ready. ***".postln;

	// ---------- 追加の機能（// を付け外しして切り替える） ----------
	~loadModule.("osc");         // OSC で外部プログラムと連携
	~loadModule.("midi");     // MIDI で Ableton Live などと連携
	~loadModule.("massive");  // Massive XL
	~loadModule.("battery");     // Battery 4
};
