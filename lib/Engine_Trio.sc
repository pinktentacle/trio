// Engine_Trio -- a piano under the player's hands, and an upright bass and
// a drummer with brushes who follow.
//
// THE PIANO. Each note is a struck string, modelled by its modes: eight
// partials, a little sharp as they rise (the stiffness of the wire), their
// strengths those of a string struck an eighth of the way along (the
// hammer's place), each dying sooner than the one below. A felt hammer
// pushes the string for a moment: soft, it rounds the blow (the partials
// above a few times the note barely sound); hard, the blow is brighter.
// The first four partials are struck twice, a hair apart and dying fast:
// the unison strings beating, the loud attack that falls away to the
// long, quiet aftersound. The damper stops a note when the key is let go
// (the top octaves have none). Then a soundboard: a little warmth, less
// glare, the lid's first reflection.
//
// THE BASS. An upright, plucked: ten modes of a string pulled by the side
// of a finger near the end of the fingerboard (a quarter of the way from
// the bridge), soft as flesh, sharp for an instant (the string stretched by
// the pull), the high partials gone in a moment and the fundamental
// booming on. The finger leaving the string, the body knocked; then the
// body itself: the air inside (60 Hz), the top (115, 210 Hz), less box at
// 420 Hz. One note at a time: a new one stops the last, as the left hand
// lifts. A dead note (mute 1) is the finger stopping the string at once.
//
// THE BRUSHES. A sweep: the wire brush drawn across a coated head, noise
// through the bristles' grain, brighter and louder as the stroke speeds
// up, travelling across the stereo field like the hand. A tap: the brush
// struck on the head, its bristles, the head and the wires. A feathered
// kick, a hi-hat closed by the foot, a ride touched with the brush.
//
//   piano_on(note, vel), piano_off(note, release), piano_free()
//   bass(freq, vel, mute), bass_off(release)
//   brush(kind, vel, dur, pan, var)   0 sweep (var: the stroke's push, pan:
//                                     its direction) 1 tap (var: 0 tap,
//                                     1 slap) 2 kick 3 hi-hat foot 4 ride
//   mix(part, level)                  0 piano 1 bass 2 brushes
//   fx(name, x)                       room damp bass treble comp ptone
//   space(x), level(x)

Engine_Trio : CroneEngine {
	var bus, pbus, grpP, grpB, body, master, pnode, puntil, bnode, buntil = 0,
		pianoAmp = 1, bassAmp = 1, brushAmp = 1, ptone = 1;

	*new { arg context, doneCallback;
		^super.new(context, doneCallback);
	}

	// how long a piano note lives: its fundamental's decay
	*pianoLife { arg freq;
		^(9 * ((261.63 / freq) ** 0.55)).clip(1.2, 14);
	}

	*defs {
		^[
			// ----------------------------------------------------------- the piano
			SynthDef(\trio_piano, {
				var f = \freq.ir(261.63), v = \vel.ir(0.6).clip(0.02, 1.25), gate = \gate.kr(1);
				var hard = v ** 1.2;
				var life = (9 * ((261.63 / f) ** 0.55)).clip(1.2, 14);
				var cut = (f * (3 + (14 * v)) * \ptone.ir(1)).clip(300, 14000);
				var exc = LPF.ar(LPF.ar(Impulse.ar(0), cut), cut);
				var inh = (0.00008 * ((f / 65.4) ** 0.9)).clip(0.00004, 0.002);
				var parts = Array.fill(8, { arg i;
					var k = i + 1;
					var fk = f * k * (1 + (inh * k * k)).sqrt;
					var a = (((k * pi / 7.5).sin.abs + 0.08) / (k ** 0.6)) * (fk < 10000);
					var after = Ringz.ar(exc, fk.min(12000), life / (1 + (0.45 * i)), a * 0.35);
					// the attack: the first partials struck again, a hair sharp, dying fast
					var prompt = (k <= 4).if({
						Ringz.ar(exc, (fk * 1.0009).min(12000), (life / (1 + (0.45 * i))) * 0.1, a * 0.65)
					}, { 0 });
					after + prompt
				});
				var knock = LPF.ar(WhiteNoise.ar, 600) * EnvGen.ar(Env.perc(0.0008, 0.018)) * 0.35;
				var rel = \rel.kr(0);
				var damp = (f > 1400).if(2.5, (0.1 + (0.22 * ((261.63 / f) ** 0.5))).clip(0.08, 0.5));
				var env = EnvGen.ar(Env.asr(0.0005, 1, (rel > 0).if(rel, damp), -4), gate, doneAction: 2);
				var sig = (Mix(parts) + knock) * env * hard * 0.1;
				Line.kr(0, 0, life + 0.3, doneAction: 2);
				Out.ar(\out.ir(0), Pan2.ar(sig, ((f / 261.63).log2 / 6).clip(-0.45, 0.45)));
			}),

			// the soundboard and the lid
			SynthDef(\trio_pbody, {
				var sig = In.ar(\in.ir(0), 2);
				sig = BPeakEQ.ar(sig, 230, 0.9, 2);
				sig = BPeakEQ.ar(sig, 2600, 1.2, -2);
				sig = BHiShelf.ar(sig, 7000, 1, -4);
				sig = sig + (DelayN.ar([sig[1], sig[0]], 0.02, [0.011, 0.0137]) * 0.16);
				Out.ar(\out.ir(0), sig * \amp.kr(1).lag(0.1));
			}),

			// ------------------------------------------------------------ the bass
			SynthDef(\trio_bass, {
				var f = \freq.ir(55), v = \vel.ir(0.7).clip(0.02, 1.3), mute = \mute.ir(0), gate = \gate.kr(1);
				var hard = v ** 1.1;
				var bend = EnvGen.kr(Env([1 + (0.008 * hard), 1], [0.07], -3));
				var cut = (400 + (2200 * hard)) * (1 - (0.6 * mute));
				var exc = LPF.ar(LPF.ar(Impulse.ar(0), cut), cut);
				var t1 = (3.0 * ((41.2 / f) ** 0.3)) * (1 - (0.93 * mute));
				var parts = Array.fill(10, { arg i;
					var n = i + 1;
					var fn = f * n * (1 + (0.00025 * n * n)).sqrt;
					var a = ((n * pi * 0.27).sin.abs + 0.04) / (n ** (1.35 - (0.3 * hard)));
					Ringz.ar(exc, (fn * bend).min(9000), t1 / (1 + (0.7 * i)), a)
				});
				var finger = BPF.ar(WhiteNoise.ar, 1300, 1.4) * EnvGen.ar(Env.perc(0.001, 0.016)) * 0.07 * (hard + mute);
				var thump = LPF.ar(WhiteNoise.ar, 190) * EnvGen.ar(Env.perc(0.002, 0.03)) * 0.25 * hard;
				var env = EnvGen.ar(Env.asr(0.0008, 1, \rel.kr(0.05), -4), gate, doneAction: 2);
				var sig = Mix(parts) + finger + thump;
				sig = BPeakEQ.ar(sig, 62, 1.2, 3);
				sig = BPeakEQ.ar(sig, 115, 1.5, 3.5);
				sig = BPeakEQ.ar(sig, 210, 2, 2);
				sig = BPeakEQ.ar(sig, 420, 1.5, -3);
				sig = LPF.ar(sig, 2600 + (1600 * hard));
				sig = (sig * 1.3).tanh / 1.3;
				Line.kr(0, 0, t1 + 0.4, doneAction: 2);
				Out.ar(\out.ir(0), Pan2.ar(sig * env * hard * \amp.ir(1) * 0.16, -0.12));
			}),

			// --------------------------------------------------------- the brushes
			// a sweep: one arc of the brush across the head
			SynthDef(\trio_sweep, {
				var dur = \dur.ir(1).max(0.08), v = \vel.ir(0.5), dir = \pan.ir(1), push = \vary.ir(0.5);
				var ph = Line.kr(0, 1, dur);
				var speed = (ph * pi).sin.max(0) ** 0.7;
				var lift = 1 + (push * 0.6 * ((ph * 2pi) - 0.5pi).sin.max(0));
				var noise = WhiteNoise.ar * ((LFNoise2.ar(260) * 0.5) + 0.75);
				var head = BPF.ar(noise, (1800 + (3200 * speed)) * (0.85 + (0.3 * v)), 1.3);
				var hiss = HPF.ar(noise, 7000) * 0.3;
				var sig = (head + hiss) * speed * lift * v * \amp.ir(1) * 0.16;
				Line.kr(0, 0, dur + 0.02, doneAction: 2);
				Out.ar(\out.ir(0), Pan2.ar(sig, ((ph * 2) - 1) * dir.sign * 0.4));
			}),
			// a tap of the brush on the head (var 1: a slap, the brush pressed flat)
			SynthDef(\trio_tap, {
				var v = \vel.ir(0.6), slap = \vary.ir(0);
				var noise = WhiteNoise.ar;
				var bristles = BPF.ar(noise, 3800, 0.9) * EnvGen.ar(Env.perc(0.001, 0.035 + (0.05 * slap), 1, -5)) * 1.2;
				var air = HPF.ar(noise, 6000) * EnvGen.ar(Env.perc(0.0005, 0.02)) * 0.5;
				var head = Mix(Ringz.ar(LPF.ar(Impulse.ar(0), 1500), [185, 330], [0.09, 0.05], [0.12, 0.06])) * (0.4 + slap);
				var wires = BPF.ar(noise, 5200, 1.8) * EnvGen.ar(Env.perc(0.002, 0.11 + (0.06 * slap), 1, -4)) * 0.45;
				var sig = (bristles + air + head + wires) * v * \amp.ir(1) * 0.3;
				Line.kr(0, 0, 0.3, doneAction: 2);
				Out.ar(\out.ir(0), Pan2.ar(sig, \pan.ir(0.1)));
			}),
			// a feathered kick: the beater barely touching the head
			SynthDef(\trio_kick, {
				var v = \vel.ir(0.4);
				var f = 54 * EnvGen.kr(Env([1.4, 1], [0.03], -4));
				var body = SinOsc.ar(f, 0.5pi) * EnvGen.ar(Env.perc(0.004, 0.25, 1, -5));
				var tick = LPF.ar(WhiteNoise.ar, 900) * EnvGen.ar(Env.perc(0.001, 0.012)) * 0.2;
				Line.kr(0, 0, 0.35, doneAction: 2);
				Out.ar(\out.ir(0), Pan2.ar((body + tick) * v * \amp.ir(1) * 0.25, 0));
			}),
			// the hi-hat closed by the foot
			SynthDef(\trio_hat, {
				var v = \vel.ir(0.4);
				var sq = Mix(LFPulse.ar([205.35, 304.41, 369.64, 522.71, 540.54, 812.21] * 1.4, 0, 0.5)) - 3;
				var metal = BPF.ar(sq, 8200, 0.7) + (BPF.ar(sq, 5600, 1.2) * 0.4);
				var chick = BPF.ar(WhiteNoise.ar, 1200, 1.5) * EnvGen.ar(Env.perc(0.001, 0.01)) * 0.6;
				var sig = (HPF.ar(metal, 4000) + chick) * EnvGen.ar(Env.perc(0.001, 0.045, 1, -4));
				Line.kr(0, 0, 0.15, doneAction: 2);
				Out.ar(\out.ir(0), Pan2.ar(sig * v * \amp.ir(1) * 0.1, 0.35));
			}),
			// the ride, touched with the brush: struck metal, a soft blow, a wash
			SynthDef(\trio_ride, {
				var v = \vel.ir(0.4);
				var exc = LPF.ar(WhiteNoise.ar, 4500) * EnvGen.ar(Env.perc(0.002, 0.012));
				var metal = Klank.ar(`[[389, 571, 852, 1109, 1472, 1903, 2511, 3305],
					[1, 0.8, 0.6, 0.5, 0.4, 0.3, 0.22, 0.15], [2.6, 2.2, 1.9, 1.6, 1.3, 1.1, 0.9, 0.7]], exc);
				var wash = HPF.ar(WhiteNoise.ar, 5000) * EnvGen.ar(Env.perc(0.004, 0.5, 1, -4)) * 0.05;
				Line.kr(0, 0, 2.8, doneAction: 2);
				Out.ar(\out.ir(0), Pan2.ar(((metal * 0.03) + wash) * v * \amp.ir(1), -0.35));
			}),

			// ---------------------------------------------------------- the master
			// at their defaults the shelves are flat; the compression is gentle
			SynthDef(\trio_master, {
				var sig = In.ar(\in.kr(0), 2);
				var comp = \comp.kr(0.3).lag(0.1).clip(0, 1);
				var thresh = (-24 * comp).dbamp, slope = 1 / (1 + (2.5 * comp));
				var makeup = thresh.pow((slope - 1) * 0.5);
				var verb;
				sig = BLowShelf.ar(sig, 120, 1, \bass.kr(0).lag(0.1).clip(-15, 15));
				sig = BHiShelf.ar(sig, 5000, 1, \treble.kr(0).lag(0.1).clip(-15, 15));
				sig = Compander.ar(sig, sig[0].abs.max(sig[1].abs), thresh, 1, slope, 0.01, 0.15) * makeup;
				verb = FreeVerb2.ar(sig[0], sig[1], 1, \room.kr(0.55).clip(0, 1), \damp.kr(0.5).clip(0, 1));
				sig = sig + (verb * \space.kr(0.18));
				// the trim: none needed (measured with the demo pianist: RMS 0.074 to
				// 0.095, peaks under 0.7)
				sig = Limiter.ar(LeakDC.ar(sig) * \level.kr(1).lag(0.1) * 1.0, 0.95, 0.01);
				Out.ar(\out.kr(0), sig);
			})
		]
	}

	alloc {
		var s = context.server;
		Engine_Trio.defs.do(_.add);
		s.sync;
		bus = Bus.audio(s, 2);
		pbus = Bus.audio(s, 2);
		grpP = Group.head(context.xg);
		body = Synth.after(grpP, \trio_pbody, [\in, pbus, \out, bus]);
		grpB = Group.after(body);
		master = Synth.tail(context.xg, \trio_master, [\in, bus, \out, context.out_b]);
		pnode = Array.newClear(128);
		puntil = Array.fill(128, 0);

		this.addCommand("piano_on", "if", { arg msg;
			var n = msg[1].asInteger.clip(0, 127), vel = msg[2].clip(0, 1.3);
			var f = n.midicps, now = SystemClock.seconds;
			// the same key struck again: its string is stopped a moment first
			if (pnode[n].notNil and: { now < puntil[n] }) { pnode[n].set(\rel, 0.03, \gate, 0) };
			pnode[n] = Synth.tail(grpP, \trio_piano, [\freq, f, \vel, vel, \ptone, ptone, \out, pbus]);
			puntil[n] = now + Engine_Trio.pianoLife(f) + 0.3;
		});
		this.addCommand("piano_off", "if", { arg msg;
			var n = msg[1].asInteger.clip(0, 127);
			if (pnode[n].notNil and: { SystemClock.seconds < puntil[n] }) {
				pnode[n].set(\rel, msg[2].clip(0, 3), \gate, 0);
			};
			pnode[n] = nil;
		});
		this.addCommand("piano_free", "", {
			128.do({ arg n;
				if (pnode[n].notNil and: { SystemClock.seconds < puntil[n] }) { pnode[n].set(\rel, 0.08, \gate, 0) };
				pnode[n] = nil;
			});
		});

		this.addCommand("bass", "fff", { arg msg;
			var f = msg[1].clip(20, 1000), vel = msg[2].clip(0, 1.4), mute = msg[3].clip(0, 1);
			var now = SystemClock.seconds;
			if (bnode.notNil and: { now < buntil }) { bnode.set(\rel, 0.04, \gate, 0) };
			bnode = Synth.tail(grpB, \trio_bass, [\freq, f, \vel, vel, \mute, mute, \amp, bassAmp, \out, bus]);
			buntil = now + ((3.0 * ((41.2 / f) ** 0.3)) * (1 - (0.93 * mute))) + 0.4;
		});
		this.addCommand("bass_off", "f", { arg msg;
			if (bnode.notNil and: { SystemClock.seconds < buntil }) { bnode.set(\rel, msg[1].clip(0.01, 4), \gate, 0) };
			bnode = nil;
		});

		this.addCommand("brush", "iffff", { arg msg;
			var k = msg[1].asInteger, vel = msg[2].clip(0, 1.5), dur = msg[3].clip(0.05, 8);
			var pan = msg[4].clip(-1, 1), var_ = msg[5].clip(0, 1);
			var def = [\trio_sweep, \trio_tap, \trio_kick, \trio_hat, \trio_ride][k.clip(0, 4)];
			Synth.tail(grpB, def, [\vel, vel, \dur, dur, \pan, pan, \vary, var_, \amp, brushAmp, \out, bus]);
		});

		this.addCommand("mix", "if", { arg msg;
			var part = msg[1].asInteger, x = msg[2].clip(0, 4);
			case
			{ part == 0 } { pianoAmp = x; body.set(\amp, x) }
			{ part == 1 } { bassAmp = x }
			{ part == 2 } { brushAmp = x };
		});
		this.addCommand("fx", "sf", { arg msg;
			var k = msg[1].asSymbol;
			if (k == \ptone) { ptone = msg[2].clip(0.3, 3) };
			if ([\room, \damp, \bass, \treble, \comp].includes(k)) { master.set(k, msg[2]) };
		});
		this.addCommand("space", "f", { arg msg; master.set(\space, msg[1].clip(0, 1)) });
		this.addCommand("level", "f", { arg msg; master.set(\level, msg[1].clip(0, 2)) });
	}

	free {
		if (master.notNil) { master.free; master = nil };
		if (grpB.notNil) { grpB.free; grpB = nil };
		if (body.notNil) { body.free; body = nil };
		if (grpP.notNil) { grpP.free; grpP = nil };
		[bus, pbus].do({ arg b; if (b.notNil) { b.free } });
	}
}
