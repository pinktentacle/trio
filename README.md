# trio

![the opening: three chords out of time, the bass and the drum hear them, and the band's beat (the "o") catches up with the player](screenshots/opening.png)

Play a keyboard freely, with rubato: hurry, hold back, hold a chord as
long as you like. An upright bass and a drummer with brushes play with
you. They lock onto your attacks, hear the chord you hold, and walk to
the next one before you play it. There is no click to follow: the
metronome is you. No keyboard at hand? K2, and the demo pianist plays an
original tune on standard changes, with rubato, an accelerando, a
ritardando and a fermata. The grid is a chord keyboard.

## Install

- **norns-js**: open the scripts store (the bag button, top right), find it on the *made for
  norns-js* shelf, press **get**, then **restart** when the page asks.
- **norns**: in maiden, `;install https://github.com/pinktentacle/trio`,
  then SYSTEM > RESTART once so its engine is loaded.

Plug in a MIDI keyboard (and choose it in PARAMETERS > *midi in* if it
is not the first device). A sustain pedal works.

## Play

| | |
|---|---|
| K2 | the demo pianist plays / stops |
| K3 | the band walks / plays in two |
| K1 + K2 | the band in / out (out, it only listens) |
| K1 + K3 | forget the changes it has learnt |
| E1 | page: the trio, the changes, the band |

**Start** with a chord, then another: the band comes in on your second
attack, at the tempo those two gave. Then play as you like. Chords and
left-hand notes tell the band where the beat is more than a melody note
does; loud notes more than soft ones. Slow down and the band slows with
you; push and it follows. Hold the last chord and it holds with you, and
comes back in with your next one. Play a tune twice and the band knows
its changes: the bass walks to each chord before you strike it.

**The trio** — E2 the bass's level, E3 the brushes'. Top left, the beat:
a hand goes round the circle once a beat, and each of your attacks
leaves a mark where it fell; gathered at the top, the band is with you.
The ring brightens as the band grows sure, the tempo is inside it. Next
to it the chord you hold, as on a lead sheet, and under it the one the
band expects next (a dotted arrow: guessed by the circle of fifths; a
plain one: learnt from you; it flashes when the chord it saw coming
comes). Below, the three of you along a line of beats (tall: the bar
lines): your attacks; the bass, a step a beat, and dotted the steps it
still means to take up to the next chord (the square); the brushes'
arcs, the taps under them. *accel.* or *rit.* when the band hears you
hurry or slow down, *fermata* when it holds. The three small pictures at the
left of the line say whose line each is.

![the trio: the beat's circle and the attacks on it, the chord held, the one expected next, and the three along a line of beats: the attacks, the walking bass and its steps to come, the brushes' arcs](screenshots/trio.png)

In this picture the pianist hurries: *accel.* shows at the right and the band
goes with it.

![the solo: the pianist hurries, the band goes with it (accel.)](screenshots/solo.png)

Here the pianist holds a chord: *fermata* shows at the right, and the band
holds with the pianist.

![the fermata: the band holds with the pianist](screenshots/fermata.png)

**The changes** — the bars as the band heard them (a lit tick by each
chord it saw coming), the bar it is in, and the bars it expects next.
*guessed*: how many of your changes it saw coming. E2 *follow*, E3
*swing*. On the screen, each box is a bar with its chord, and the small square
before a chord is the lit tick for a chord the band saw coming. The shaded box
is the bar it is in, with its beats at the bottom, and the dimmer chords are
its guesses for the bars to come.

![the changes: the bars as the band heard them, a lit tick by each chord it saw coming, and its guesses for the bars to come](screenshots/changes.png)

**The band** — E2 a field, E3 its value, K3 back to its default: feel
(walking, in two, or by tempo: in two under 76 bpm), swing, follow,
fermata, ride, bass skips, the piano, your tempo. On the screen, the field you
are on is the bright line, and its value is at the right.

![the band: how it plays](screenshots/band.png)

**MIDI** — notes, the sustain pedal (CC 64) and all notes off (CC 120,
123). Play a note while the demo pianist plays and it stops: your turn.

**The grid** — a chord keyboard: twelve columns for the roots C to B
(the naturals faintly lit, like white keys), eight rows for the chords:
maj7, 6, 7, 9, 7sus4, m7, m7b5, dim7. Hold a key as long as the chord
lasts. The chord the band hears is lit, the one it expects blinks; the
last column shows the beat; bottom right, the feel, the band in or out,
and the demo pianist.

On a grid of 256, five rows more: the major and the minor triad, m6, mmaj7
and the augmented one. On a grid of 64, four keyboards of two rows, the
sharps above the naturals, from C to C: maj7, 7, m7 and m7b5. Where a piano
has no black key, hold a key to change the chord: the first one makes the
maj7 a 6, the 7 a 9 and the m7b5 a dim7, the fourth one makes the 7 a
7sus4. The last key of the four upper rows is the beat, then the feel, the
band and the demo pianist.

## How it plays

**The beat.** An oscillator that locks onto your attacks, after Large
and Kolen (1994), *Resonance and the perception of musical meter*: it
hears each attack at a phase of its cycle and corrects its phase and its
period, the more as the attack falls near the beat and weighs (a chord
of three notes 1, two notes 0.75, a left-hand note 0.8, a melody note
0.35, times the velocity); the off-beat eighths of a swung line fall out
of its focus. Added for rubato: the period also learns from the time
between attacks that fall on beats (the oscillator alone is too slow for
a ritardando); a drift carries an accelerando or a ritardando on by
itself; an attack just before a beat fires the beat with it (the band
plays with you, not a moment after); on the beats where you usually
strike, the band waits a moment for you, longer when your attacks have
been coming late. A chord struck on the eighth before the beat (a push)
is heard as an anticipation, not as a change of tempo.

**Starting and stopping.** Your first two attacks give the tempo: the gap
between them is taken as a half, one, two, three or four beats,
whichever is nearest *your tempo*. A held whole note and a fermata sound
the same until the next bar comes, so the band plays on under a held
chord and waits for you a moment on the next one; if you do not come,
it holds: the bass lets a note of the chord ring, the brushes stop.
After a ritardando it holds sooner (two beats without an attack, and a
moment's wait for the third), and when you let go of the keys, after
three. It comes back with your next chord or left-hand note, at the
tempo you had before the ritardando, and corrects it from your next
attack; if you strike within a beat of its stopping, it was only a long
note, and the band goes on where it was. (*fermata after* sets a fixed
wait instead.)

**The chords.** Templates of pitch classes, after Fujishima (1999): for
each root, major, minor, 7, maj7, m7, m7b5, dim7, 6, m6, sus4, 7sus4, 9,
m9, maj9, 7b9, augmented, minor-major; each tone present counts for
what it says (the third much, the fifth little), each one missing
costs, and each kind of chord takes its colours (ninths, thirteenths)
for free. The lowest note gives the inversion. A chord you strike is
heard by itself, over the left hand still held (a pianist's legato
overlaps the chord before); a melody note alone does not change the
harmony. The key is followed with Krumhansl and Kessler's profiles.

**The next chord.** Every change is remembered with how many beats the
chord lasted. To guess the next one the band looks for the longest
stretch of the last changes, chords and lengths, that it has heard
before, and takes what came after it then, and when (a variable-order
model, as in Pachet's *Continuator*, 2003): a form played once is known
the second time, even a G7 that goes to Em7 in one bar and to Gm7 in
another. Before that: what most often followed the chord, the moves you
like, then the circle of fifths (ii to V, V to I, I to vi...).

**The walking bass.** As bass players are taught: the root on the beat
the chord starts (or the bass note you play), chord tones and steps of
the chord's scale between, and on the last beat before the change an
approach to the next root: a semitone below or above it, its fifth, or a
step of the scale. The line aims at the approach without leaping or
repeating itself, from E1 to D3. It is planned again every beat: if your
chord comes elsewhere than expected, the line bends to it; if it is not
the one the bass guessed, the bass corrects at once. Now and then a
dead note on the swung eighth (a skip), more as you play louder. In two:
half notes.

**The brushes.** The left hand sweeps the head without stopping, an arc
every two beats, one way then back, swelling to the middle of the
stroke; the right hand taps on 2 and 4 (pressed flat, a slap, when you
play louder), lighter on 1 and 3, and the skip before 3 and 1 as the
music gets going; on the ride when loud. A feathered kick on every beat,
the hi-hat closed by the foot on 2 and 4, a short quick sweep at the end
of every fourth bar. All of it follows your loudness.

**The sound.** The piano is modelled: eight partials of a struck string,
a little sharp as they rise, struck an eighth of the way along; a felt
hammer that rounds a soft blow and brightens a hard one; the first
partials struck twice, the loud attack falling to the long aftersound;
dampers; a soundboard and the lid. The bass: ten modes of a string
plucked by the side of a finger, sharp for an instant as it is pulled,
the finger leaving it, the body's resonances. The brushes are noise
shaped by the stroke. A gentle compressor, a reverb and a limiter on
the whole. Turn the piano off (*piano*) to play your own synth: the band
still listens to your MIDI.

**The demo pianist.** An original tune on sixteen bars of changes in
the manner of a standard (Cmaj7 Am7 Dm7 G7, Em7 A7 Dm7 G7, Gm7 C7 Fmaj7
Fm7 Bb7, Em7 A7 Dm7 G7 Cmaj7), played three times: the head at 100 bpm
with rubato and pushed chords, a solo in swung eighths over the left
hand that accelerates to 128, the head again slowing to a fermata. A
breath, and again, with a new solo. It does not listen to the band: it
is the metronome.

## Measured

In the browser build of norns, with the real engine and the demo
pianist for a whole round: RMS 0.074 to 0.095, peaks under 0.7; the
band followed the head at 100 bpm, the solo's accelerando to about 127,
the ritardando and the fermata, and came back with the next round. The
engine at 4.3 % CPU on average, 6.8 % at its peak. Not tried here: a real
MIDI keyboard, a sustain pedal, MIDI out, a grid -- the band's feel
under your hands is for you to judge.

## Parameters

- **trio**: the pianist (you, the demo pianist), midi in, midi channel,
  your tempo (to start), follow (steady to elastic), fermata after
  (auto, 1.5 to 4 beats)
- **the band**: the band (listens, plays), feel, swing, ride, bass
  skips, bass, brushes
- **the piano**: piano (off: your own synth, on), piano level, piano
  brightness
- **effects**: reverb, reverb size, reverb darkness, compression, bass
  eq, treble, level
- **midi out**: bass and drums to another instrument (the bass on its
  channel, the drums on channel 10 as General MIDI: tap 38, sweep 40,
  kick 36, pedal hi-hat 44, ride 51), out device, bass channel

Only the settings are kept, in `dust/data/trio/`.

## Licence

MIT.
