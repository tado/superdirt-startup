/*
battery.scd - Battery 4

TidalCycles から
  d1 $ s "battery*4" # n "0 4 2 4"        # n はパッドの番号（0 = MIDI ノート 36 = Battery の C1）
  d1 $ s "battery" # note "c3"            # note で MIDI ノートを直接指定（c3 = 36、c5 = 60）
  # amp はベロシティ（2.0 で最大の 127。省略すると 1.6）
  # gain / # pan / # hpf / # bpf / # lpf は Battery 4 の出力全体に掛かる
  # room / # delay などは、最後に battery を鳴らした d（オービット）のエフェクトを通る

SuperCollider から（// の後ろを選択して Cmd+Return）
*/
//~batteryGui.();                // キットを選ぶウィンドウを開く
//~batteryKits.();               // キットの一覧を番号付きで表示する
//~batteryKits.("808");          // 名前に 808 が入るキットだけ表示する
//~batteryKit.("909 Detailed");  // 名前でキットを選ぶ（一部だけでもよい）
//~batteryKit.(5);               // 番号でキットを選ぶ
//~batterySaveDefault.();        // 今のキットをデフォルトとして保存する（次の起動から読み込まれる）
//~batteryEditor.();             // Battery 4 の画面を開く（ここで変えた音も ~batterySaveDefault で保存される。キットを選び直すと閉じる）
//~batteryLoad.();               // Battery 4 を読み込み直す


~batteryDir = Platform.userAppSupportDir +/+ "battery";
~batteryFirstKit = "808 Detailed Kit";  // デフォルトをまだ保存していないときのキット
~batteryDefaultFile = ~batteryDir +/+ "default.vstpreset";
~batteryDefaultName = ~batteryDir +/+ "default.txt";

// キットのファイルの一覧（名前順。並び順がキットの番号になる）
// battery/kits の .vstpreset は、付属キットを battery/convert_kits.py で変換したもの
~batteryKitFiles = PathName(~batteryDir +/+ "kits").files
	.select { |f| f.extension == "vstpreset" }
	.sort { |a, b| a.fileName.toLower < b.fileName.toLower };
~batteryKitNames = ~batteryKitFiles.collect { |f| f.fileNameWithoutExtension };

// 名前の一部、または番号からキットの番号を探す（見つからなければ nil）
~batteryFind = { |kit|
	if (kit.isNumber) {
		if (kit >= 0 and: { kit < ~batteryKitNames.size }) { kit.asInteger }
	} {
		var key = kit.asString.toLower;
		var names = ~batteryKitNames.collect(_.toLower);
		names.detectIndex { |x| x == key or: { x == (key ++ " kit") } }
		?? { names.detectIndex { |x| x.beginsWith(key) } }
		?? { names.detectIndex { |x| x.contains(key) } }
	}
};

~batteryKits = { |word = ""|
	~batteryKitNames.do { |name, i|
		if (name.toLower.contains(word.toLower)) {
			"%: %%".format(i, name, if (name == ~batteryName) { "  <- 選択中" } { "" }).postln;
		};
	};
	"";
};

~batteryReady = { |post = true|
	var ok = ~batteryCtrl.notNil and: { ~batteryCtrl.isOpen };
	if (ok.not and: post) { "Battery 4 が読み込まれていません。~batteryLoad.(); を実行してください".warn };
	ok
};

// キットを読み込んだ Battery 4 を新しく開き、準備ができたら今のものと入れ替える
// （鳴っている Battery 4 にキットを読み込み直すと、サーバーごと固まることがあるため。
// 入れ替わるまでは前のキットが鳴り続けるので、演奏中に切り替えても音は途切れない）
// 読み込み中に選ばれたものは、終わってから最後の1つだけ読み込む
~batteryRead = { |path, name|
	if (~batteryBusy == true) {
		~batteryNext = [path, name];
	} {
		~batteryBusy = true;
		fork {
			var synth = Synth.head(~dirt.group, \batteryHost, [\dryBus, ~dirt.orbits[0].dryBus.index]);
			var ctrl = VSTPluginController(synth, id: \battery);
			var finish = { |ok|
				var next = ~batteryNext;
				if (ok) {
					~batteryFreeSynth.(~batterySynth, 2);  // 前のキットは余韻が消えてから閉じる
					~batterySynth = synth;
					~batteryCtrl = ctrl;
					~batteryName = name;
					~batteryPath = path;
					"*** Battery 4: % ***".format(name).postln;
				} {
					~batteryFreeSynth.(synth);
					"Battery 4: 読み込めませんでした: %".format(path).warn;
				};
				~batteryBusy = false;
				~batteryNext = nil;
				next !? { ~batteryRead.(*next) };
			};
			s.sync;
			ctrl.open("Battery 4.vst3", editor: true, verbose: false, action: { |c, opened|
				if (opened) { c.readProgram(path, { |c, ok| finish.(ok) }) } { finish.(false) };
			});
		};
	};
};

// シンセを解放する（Cmd+. の後などで既にないときのエラーは表示しない）
~batteryFreeSynth = { |synth, delay = 0|
	synth !? {
		SystemClock.sched(delay, {
			s.sendBundle(nil, ['/error', -1], ['/n_free', synth.nodeID], ['/error', -2]);
			nil
		});
	};
};

// キットを選ぶ（名前の一部、または番号）
~batteryKit = { |kit|
	var i = ~batteryFind.(kit);
	if (i.isNil) {
		"キットが見つかりません: %".format(kit).warn;
	} {
		if (~batteryReady.value) { ~batteryRead.(~batteryKitFiles[i].fullPath, ~batteryKitNames[i]) };
	};
	"";
};

// 今の Battery 4 の状態をデフォルトとして保存する
~batterySaveDefault = {
	if (~batteryReady.value) {
		~batteryCtrl.writeProgram(~batteryDefaultFile, { |ctrl, ok|
			if (ok) {
				File.use(~batteryDefaultName, "w") { |f| f.write(~batteryName) };
				"*** Battery 4: % をデフォルトとして保存しました ***".format(~batteryName).postln;
			} {
				"Battery 4: デフォルトを保存できませんでした".warn;
			};
		});
	};
	"";
};

~batteryEditor = {
	if (~batteryReady.value) { ~batteryCtrl.editor(true) };
	"";
};

// キットを選ぶウィンドウ（矢印キーかクリックで切り替わる）
~batteryGui = {
	{
		var search, list, shown, pending;
		~batteryWindow !? { |w| if (w.isClosed.not) { w.close } };
		~batteryWindow = Window("Battery 4", Rect(100, 200, 320, 520));
		search = TextField().string_("").toolTip_("名前で絞り込み");
		list = ListView();
		shown = { |word|
			list.items = ~batteryKitNames.select { |x| x.toLower.contains(word.toLower) };
			list.value = list.items.indexOfEqual(~batteryName);
		};
		search.keyUpAction = { shown.(search.string) };
		// 矢印キーを押し続けたときは、止まったところのキットだけ読み込む
		list.action = {
			pending !? { |x| x.stop };
			pending = {
				0.2.wait;
				list.item !? { |name| if (name != ~batteryName) { ~batteryKit.(name) } };
			}.fork(AppClock);
		};
		~batteryWindow.layout = VLayout(
			search,
			list,
			HLayout(
				Button().states_([["デフォルトに保存"]]).action_({ ~batterySaveDefault.() }),
				Button().states_([["Battery の画面"]]).action_({ ~batteryEditor.() })
			)
		);
		shown.("");
		~batteryWindow.front;
	}.defer;
	"";
};

// SuperDirt から s "battery" で呼ばれる処理。イベントの中では ~ 変数がイベントの値になるので、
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
		cutoff = 0, resonance = 0, hcutoff = 0, hresonance = 0, bandf = 0, bandq = 10|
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
		Out.ar(dryBus, DirtPan.ar(sig, ~dirt.numChannels, pan.lag(0.01), 2.sqrt * gain.lag(0.01)));
	}).add;

	OSCdef(\batteryWake, { |msg|
		~dirt.orbits[msg[2].asInteger].globalEffects.select(_.alwaysRun).do(_.resume);
	}, '/batteryWake', s.addr);
};

// Battery 4 を読み込んで SuperDirt に登録する（起動時と、Cmd+. の後に自動で実行される）
~batteryLoad = {
	~batteryLoading !? { |x| x.stop };
	// 先に s "battery" を登録しておく（Battery が開くまでは何も鳴らさない）。
	// 登録が遅れると、その間に Tidal から届いた音で "no synth or sample named 'battery'" と出る
	if (~dirt.soundLibrary.synthEvents[\battery].isNil) {
		~dirt.soundLibrary.addSynth(\battery, (play: ~batteryPlay));
	};
	~batteryLoading = fork {
		var searched = Condition(false);
		0.5.wait;  // Cmd+. でサーバーの音が消えるのを待つ
		~batteryFreeSynth.(~batterySynth);
		~batterySynth = nil;
		~batteryCtrl = nil;
		~batteryBusy = false;
		~batteryNext = nil;
		~batteryAddDef.value;
		~vstSearch.({ searched.test = true; searched.signal });
		searched.wait;
		s.sync;
		case
		{ ~batteryPath.notNil } { ~batteryRead.(~batteryPath, ~batteryName) }
		{ File.exists(~batteryDefaultFile) } {
			~batteryRead.(~batteryDefaultFile, if (File.exists(~batteryDefaultName)) {
				File.readAllString(~batteryDefaultName)
			} { "default" });
		}
		{ ~batteryFind.(~batteryFirstKit) !? { |i| ~batteryRead.(~batteryKitFiles[i].fullPath, ~batteryKitNames[i]) } };
	};
	"";
};

CmdPeriod.remove(~batteryOnCmdPeriod);
~batteryOnCmdPeriod = { if (~dirt.notNil and: { s.serverRunning }) { ~batteryLoad.value } };
CmdPeriod.add(~batteryOnCmdPeriod);

~batteryLoad.value;
