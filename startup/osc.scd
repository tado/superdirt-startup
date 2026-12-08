/*
osc.scd - OSC による外部プログラムとの連携

Tidal から SuperDirt に届いたメッセージ（/dirt/play）を、外部のプログラムにもそのまま送る
*/

~oscAddr = NetAddr("localhost", 3333);  // 送り先

// fix を付けて、Cmd+. を押しても止まらないようにする
OSCdef(\tidalplay, { |msg| ~oscAddr.sendMsg(*msg) }, '/dirt/play').fix;

"*** OSC: /dirt/play -> %:% ***".format(~oscAddr.hostname, ~oscAddr.port).postln;
