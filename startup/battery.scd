/*
battery.scd - Battery 4

TidalCycles から
  d1 $ s "battery*4" # n "0 4 2 4"        # n はパッドの番号（0 = MIDI ノート 36 = Battery の C1）
  d1 $ s "battery" # note "c3"            # note で MIDI ノートを直接指定（c3 = 36、c5 = 60）
  d1 $ s "bt*4" # n "0 4 2 4"             # battery は bt と短く書いてもよい（同じ Battery 4 が鳴る）
  # amp はベロシティ（2.0 で最大の 127。省略すると 1.6）
  # gain / # pan / # hpf / # bpf / # lpf は Battery 4 の出力全体に掛かる
  # room / # delay などは、最後に battery を鳴らした d（オービット）のエフェクトを通る

キットは Battery 4 の画面で読み込み、~batterySaveDefault で保存すると次の起動から読み込まれる

SuperCollider から（// の後ろを選択して Cmd+Return）
*/
//~batteryEditor.();        // Battery 4 の画面を開く（ここでキットを読み込む）
//~batterySaveDefault.();   // 今の Battery 4 の状態をデフォルトとして保存する（次の起動から読み込まれる）
//~batteryLoad.();          // Battery 4 を読み込み直す


~batteryDir = Platform.userAppSupportDir +/+ "battery";
~batteryDefaultFile = ~batteryDir +/+ "default.vstpreset";

// Battery 4 の出力の音量（倍率）。1 で Battery 4 の出力そのまま
// 起動後に変えるときは ~batterySynth.set(\level, 2); のようにする
~batteryLevel = 1.5;

~batteryReady = {
	var ok = ~batteryCtrl.notNil and: { ~batteryCtrl.isOpen };
	if (ok.not) { "Battery 4 が読み込まれていません。~batteryLoad.(); を実行してください".warn };
	ok
};

~batteryEditor = {
	if (~batteryReady.value) { ~batteryCtrl.editor(true) };
	"";
};

// 今の Battery 4 の状態をデフォルトとして保存する
~batterySaveDefault = {
	if (~batteryReady.value) {
		File.mkdir(~batteryDir);
		~batteryCtrl.writeProgram(~batteryDefaultFile, { |ctrl, ok|
			if (ok) {
				"*** Battery 4: デフォルトとして保存しました ***".postln;
			} {
				"Battery 4: デフォルトを保存できませんでした".warn;
			};
		});
	};
	"";
};

// SuperDirt から s "battery"（または s "bt"）で呼ばれる処理。イベントの中では ~ 変数がイベントの値になるので、
// Battery 4 側の変数は topEnvironment から読む
~batteryPlay = { |dirtEvent|
	var top = topEnvironment, ctrl = top[\batteryCtrl], host = top[\batterySynth];
	var orbit = dirtEvent.orbit;
	var n = if (~n.isNumber) { ~n } { 0 };
	var midinote = (if (~note.notNil) { 60 + ~note } { 36 + n }).round.asInteger;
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

// Battery 4 を入れて、オービットへ音を出すシンセ
~batteryAddDef = {
	SynthDef(\batteryHost, { |dryBus = 0, orbitIndex = 0, pan = 0, gain = 1,
		cutoff = 0, resonance = 0, hcutoff = 0, hresonance = 0, bandf = 0, bandq = 10, level = 1|
		var sig = VSTPlugin.ar(nil, 2, id: \battery);
		// 周波数が 0 のフィルタはバイパスする。オン・オフはクロスフェードしてクリックを防ぐ
		var withFilter = { |in, freq, makeFilter|
			var on = freq.abs > 0;
			var f = Gate.kr(freq.abs, on).clip(20, SampleRate.ir / 2).lag(0.02);
			var mix = on.lag(0.02);
			(makeFilter.(in, f) * mix) + (in * (1 - mix))
		};
		// 音が出ている間はオービットのモニターを起こしておく（Battery の画面でパッドを叩いたとき用）
		SendReply.kr(Impulse.kr(4) * (Amplitude.kr(sig.abs.sum) > 0.0001), '/batteryWake', [0], orbitIndex);
		sig = withFilter.(sig, hcutoff, { |in, f| RHPF.ar(in, f, hresonance.lag(0.02).linexp(0, 1, 1, 0.001)) });
		sig = withFilter.(sig, bandf, { |in, f| var q = max(1, bandq).lag(0.02); BPF.ar(in, f, 1 / q) * q });
		sig = withFilter.(sig, cutoff, { |in, f| RLPF.ar(in, f, resonance.lag(0.02).linexp(0, 1, 1, 0.001)) });
		Out.ar(dryBus, DirtPan.ar(sig, ~dirt.numChannels, pan.lag(0.01), 2.sqrt * gain.lag(0.01) * level.lag(0.01)));
	}).add;

	OSCdef(\batteryWake, { |msg|
		~dirt.orbits[msg[2].asInteger].globalEffects.select(_.alwaysRun).do(_.resume);
	}, '/batteryWake', s.addr);
};

// Battery 4 を読み込んで SuperDirt に登録する（起動時と、Cmd+. の後に自動で実行される）
~batteryLoad = {
	~batteryLoading !? { |x| x.stop };
	// 先に s "battery" と、短い別名の s "bt" を登録しておく（Battery が開くまでは何も鳴らさない）。
	// 登録が遅れると、その間に Tidal から届いた音で "no synth or sample named 'battery'" と出る
	[\battery, \bt].do { |name|
		if (~dirt.soundLibrary.synthEvents[name].isNil) {
			~dirt.soundLibrary.addSynth(name, (play: ~batteryPlay));
		};
	};
	~batteryLoading = fork {
		var searched = Condition(false);
		0.5.wait;  // Cmd+. でサーバーの音が消えるのを待つ
		~batterySynth !? { |x| s.sendBundle(nil, ['/error', -1], ['/n_free', x.nodeID], ['/error', -2]) };
		~batterySynth = nil;
		~batteryCtrl = nil;
		~batteryAddDef.value;
		~vstSearch.({ searched.test = true; searched.signal });
		searched.wait;
		s.sync;
		~batterySynth = Synth.head(~dirt.group, \batteryHost, [\dryBus, ~dirt.orbits[0].dryBus.index, \level, ~batteryLevel]);
		~batteryCtrl = VSTPluginController(~batterySynth, id: \battery);
		s.sync;
		~batteryCtrl.open("Battery 4.vst3", editor: true, verbose: false, action: { |ctrl, ok|
			case
			{ ok.not } { "Battery 4 を開けませんでした".warn }
			{ File.exists(~batteryDefaultFile) } {
				ctrl.readProgram(~batteryDefaultFile, { |c, read|
					if (read) { "*** Battery 4: デフォルトを読み込みました ***".postln } { "Battery 4: デフォルトを読み込めませんでした".warn };
				});
			}
			{ "*** Battery 4: ~batteryEditor.(); で画面を開いてキットを読み込み、~batterySaveDefault.(); で保存してください ***".postln };
		});
	};
	"";
};

CmdPeriod.remove(~batteryOnCmdPeriod);
~batteryOnCmdPeriod = { if (~dirt.notNil and: { s.serverRunning }) { ~batteryLoad.value } };
CmdPeriod.add(~batteryOnCmdPeriod);

~batteryLoad.value;
