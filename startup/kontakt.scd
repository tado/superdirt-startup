/*
kontakt.scd - Kontakt 8

TidalCycles から
  d1 $ s "kontakt*4" # note "c3 d3 e3 d3"   # note でキットの中の音を選ぶ（c5 = MIDI ノート 60、c3 = 36）
  d1 $ s "kt*4" # note "c3 d3 e3 d3"        # kontakt は kt と短く書いてもよい（同じ Kontakt が鳴る）
  # note がなければ # n を使う（# n "-24" = c3）
  # amp はベロシティ（2.0 で最大の 127。省略すると 1.6）
  # gain / # pan / # hpf / # bpf / # lpf は Kontakt の出力全体に掛かる
  # room / # delay などは、最後に kontakt を鳴らした d（オービット）のエフェクトを通る

キット（音色）は Kontakt の画面で読み込み、~kontaktSaveDefault で保存すると次の起動から読み込まれる

SuperCollider から（// の後ろを選択して Cmd+Return）
*/
//~kontaktEditor.();        // Kontakt の画面を開く（ここでキットを読み込む）
//~kontaktSaveDefault.();   // 今の Kontakt の状態をデフォルトとして保存する（次の起動から読み込まれる）
//~kontaktLoad.();          // Kontakt を読み込み直す


~kontaktDir = Platform.userAppSupportDir +/+ "kontakt";
~kontaktDefaultFile = ~kontaktDir +/+ "default.vstpreset";

// Kontakt の出力の音量（倍率）。1 で Kontakt の出力そのまま
// 起動後に変えるときは ~kontaktSynth.set(\level, 3); のようにする
~kontaktLevel = 0.8;

~kontaktReady = {
	var ok = ~kontaktCtrl.notNil and: { ~kontaktCtrl.isOpen };
	if (ok.not) { "Kontakt が読み込まれていません。~kontaktLoad.(); を実行してください".warn };
	ok
};

~kontaktEditor = {
	if (~kontaktReady.value) { ~kontaktCtrl.editor(true) };
	"";
};

// 今の Kontakt の状態をデフォルトとして保存する
~kontaktSaveDefault = {
	if (~kontaktReady.value) {
		File.mkdir(~kontaktDir);
		~kontaktCtrl.writeProgram(~kontaktDefaultFile, { |ctrl, ok|
			if (ok) {
				"*** Kontakt: デフォルトとして保存しました ***".postln;
			} {
				"Kontakt: デフォルトを保存できませんでした".warn;
			};
		});
	};
	"";
};

// SuperDirt から s "kontakt"（または s "kt"）で呼ばれる処理。イベントの中では ~ 変数がイベントの値になるので、
// Kontakt 側の変数は topEnvironment から読む
~kontaktPlay = { |dirtEvent|
	var top = topEnvironment, ctrl = top[\kontaktCtrl], host = top[\kontaktSynth];
	var orbit = dirtEvent.orbit;
	var note = ~note ?? { if (~n.isNumber) { ~n } { 0 } };
	var midinote = (note + ((~octave ? 5) * 12)).round.asInteger;
	var amp = if (currentEnvironment.keys.includes(\amp)) { ~amp.value } { 1.6 };
	var velocity = (amp / 2 * 127).round.clip(0, 127).asInteger;

	if (ctrl.notNil and: { ctrl.isOpen } and: { midinote.inclusivelyBetween(0, 127) } and: { velocity > 0 }) {
		// ノートをサーバー側の時刻指定で送るので、サンプルと同じ精度で鳴る
		orbit.server.makeBundle(~latency, {
			orbit.globalEffects.do { |fx| fx.set(currentEnvironment) };
			host.set(
				\dryBus, orbit.dryBus.index, \orbitIndex, orbit.orbitIndex,
				\pan, ~pan, \gain, pow(~gain.min(2) + ~overgain, 4),
				\cutoff, ~cutoff ? 0, \resonance, ~resonance ? 0,
				\hcutoff, ~hcutoff ? 0, \hresonance, ~hresonance ? 0,
				\bandf, ~bandf ? 0, \bandq, ~bandq ? 10
			);
			ctrl.midi.noteOn(0, midinote, velocity);
		});
		orbit.server.makeBundle(~latency + ~sustain.value, { ctrl.midi.noteOff(0, midinote, 0) });
	};
	true
};

// Kontakt を入れて、オービットへ音を出すシンセ
~kontaktAddDef = {
	SynthDef(\kontaktHost, { |dryBus = 0, orbitIndex = 0, pan = 0, gain = 1,
		cutoff = 0, resonance = 0, hcutoff = 0, hresonance = 0, bandf = 0, bandq = 10, level = 1|
		var sig = VSTPlugin.ar(nil, 2, id: \kontakt);
		// 周波数が 0 のフィルタはバイパスする。オン・オフはクロスフェードしてクリックを防ぐ
		var withFilter = { |in, freq, makeFilter|
			var on = freq.abs > 0;
			var f = Gate.kr(freq.abs, on).clip(20, SampleRate.ir / 2).lag(0.02);
			var mix = on.lag(0.02);
			(makeFilter.(in, f) * mix) + (in * (1 - mix))
		};
		// 音が出ている間はオービットのモニターを起こしておく（Kontakt の画面の鍵盤で鳴らしたとき用）
		SendReply.kr(Impulse.kr(4) * (Amplitude.kr(sig.abs.sum) > 0.0001), '/kontaktWake', [0], orbitIndex);
		sig = withFilter.(sig, hcutoff, { |in, f| RHPF.ar(in, f, hresonance.lag(0.02).linexp(0, 1, 1, 0.001)) });
		sig = withFilter.(sig, bandf, { |in, f| var q = max(1, bandq).lag(0.02); BPF.ar(in, f, 1 / q) * q });
		sig = withFilter.(sig, cutoff, { |in, f| RLPF.ar(in, f, resonance.lag(0.02).linexp(0, 1, 1, 0.001)) });
		Out.ar(dryBus, DirtPan.ar(sig, ~dirt.numChannels, pan.lag(0.01), 2.sqrt * gain.lag(0.01) * level.lag(0.01)));
	}).add;

	OSCdef(\kontaktWake, { |msg|
		~dirt.orbits[msg[2].asInteger].globalEffects.select(_.alwaysRun).do(_.resume);
	}, '/kontaktWake', s.addr);
};

// Kontakt を読み込んで SuperDirt に登録する（起動時と、Cmd+. の後に自動で実行される）
~kontaktLoad = {
	~kontaktLoading !? { |x| x.stop };
	// 先に s "kontakt" と、短い別名の s "kt" を登録しておく（Kontakt が開くまでは何も鳴らさない）。
	// 登録が遅れると、その間に Tidal から届いた音で "no synth or sample named 'kontakt'" と出る
	[\kontakt, \kt].do { |name|
		if (~dirt.soundLibrary.synthEvents[name].isNil) {
			~dirt.soundLibrary.addSynth(name, (play: ~kontaktPlay));
		};
	};
	~kontaktLoading = fork {
		var searched = Condition(false);
		0.5.wait;  // Cmd+. でサーバーの音が消えるのを待つ
		~kontaktSynth !? { |x| s.sendBundle(nil, ['/error', -1], ['/n_free', x.nodeID], ['/error', -2]) };
		~kontaktSynth = nil;
		~kontaktCtrl = nil;
		~kontaktAddDef.value;
		~vstSearch.({ searched.test = true; searched.signal });
		searched.wait;
		s.sync;
		~kontaktSynth = Synth.head(~dirt.group, \kontaktHost, [\dryBus, ~dirt.orbits[0].dryBus.index, \level, ~kontaktLevel]);
		~kontaktCtrl = VSTPluginController(~kontaktSynth, id: \kontakt);
		s.sync;
		~kontaktCtrl.open("Kontakt 8.vst3", editor: true, verbose: false, action: { |ctrl, ok|
			case
			{ ok.not } { "Kontakt 8 を開けませんでした".warn }
			{ File.exists(~kontaktDefaultFile) } {
				ctrl.readProgram(~kontaktDefaultFile, { |c, read|
					if (read) { "*** Kontakt: デフォルトを読み込みました ***".postln } { "Kontakt: デフォルトを読み込めませんでした".warn };
				});
			}
			{ "*** Kontakt: ~kontaktEditor.(); で画面を開いてキットを読み込み、~kontaktSaveDefault.(); で保存してください ***".postln };
		});
	};
	"";
};

CmdPeriod.remove(~kontaktOnCmdPeriod);
~kontaktOnCmdPeriod = { if (~dirt.notNil and: { s.serverRunning }) { ~kontaktLoad.value } };
CmdPeriod.add(~kontaktOnCmdPeriod);

~kontaktLoad.value;
