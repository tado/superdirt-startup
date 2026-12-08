/*
midi.scd - MIDI による Ableton Live などとの連携（IAC Driver 経由）

TidalCycles から
  d1 $ s "midi" # note "c5 e5 g5"
  d1 $ s "midi" # note "c5" # midichan 1    # midichan は MIDI チャンネル（0 = チャンネル 1）
*/

if (MIDIClient.initialized.not) { MIDIClient.init };

~midiOut = MIDIClient.destinations
	.detect { |ep| ep.device.contains("IAC") }
	!? { |ep| MIDIOut.newByName(ep.device, ep.name) };

if (~midiOut.notNil) {
	~midiOut.latency = 0;
	~dirt.soundLibrary.addMIDI(\midi, ~midiOut);
	"*** MIDI out ready: % / % ***".format(
		MIDIClient.destinations[~midiOut.port].device,
		MIDIClient.destinations[~midiOut.port].name
	).postln;
} {
	"IAC Driver が見つかりません。Audio MIDI設定で「装置はオンライン」を確認してください".warn;
};
