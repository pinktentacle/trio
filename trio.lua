-- trio
-- play freely, with rubato:
-- an upright bass and a drummer
-- with brushes follow your tempo
-- and your chords
--
-- play a MIDI keyboard (or the
--   grid's chords): the band
--   locks onto your attacks
-- K2 the demo pianist plays/stops
-- K3 walking / in two
-- K1+K2 the band in / out
-- K1+K3 forget the changes
-- E1 page
-- trio: E2 bass E3 brushes
-- changes: what the band heard,
--   E2 follow E3 swing
-- band: E2 field E3 value,
--   K3 its default
--
-- grid: a chord keyboard, roots
--   across, chords down

engine.name = "Trio"

local Tm = include("lib/tempo")
local Ch = include("lib/chords")
local Wk = include("lib/walk")
local Br = include("lib/brushes")
local Dm = include("lib/demo")
local View = include("lib/view")
local Splash = include("lib/splash")
local splash_t0 = nil      -- the opening plays until splash_t0 + Splash.DUR, or a key

local function splashing()
  return splash_t0 ~= nil and util.time() < splash_t0 + Splash.DUR
end
local function skip_splash()
  if splashing() then splash_t0 = nil; return true end
  return false
end

local g = grid.connect()
-- the grid's keys across and down: 8 x 8, 16 x 8 or 16 x 16
local function grid_size()
  local c, r = g.cols or 0, g.rows or 0
  return c > 0 and math.min(c, 16) or 16, r > 0 and math.min(r, 16) or 8
end
local m_in, m_out

local DATA = _path.data .. "trio/"
local GROUP = 0.03         -- notes struck this close together are one attack
local SPLIT = 55           -- under G3: the left hand
local MAXP = 14            -- piano voices at most

-- ------------------------------------------------------------------------
-- state

local tm = Tm.new(0.6)     -- the beat
local state = "waiting"    -- waiting listening playing hold rest
local B, bt, bar = 0, 0, 0 -- beats played, the beat in the bar, bars
local first_attack = nil   -- (listening) the attack that may start it
local fresh = nil          -- just started again: the next attack may set a new tempo
local p_atempo = nil       -- the period when the tempo holds still
local last_attack_t = -99
local grace = false        -- (wait_until) the band waits for the one after a long note
local hold_t = nil         -- when the band stopped to wait
local struck = { 0.5, 0.5, 0.5, 0.5 }   -- how often the player strikes on each beat of the bar
local seen_cur, seen_next = false, false -- this beat (the next) was struck
local late = 0             -- where the player's attacks fall lately, in beats (> 0: behind the band)
local wait_until = nil     -- the band holds this beat for the player until then

local held = {}            -- keys down: held[note] = { t, vel }
local sustained = {}       -- keys up but held by the pedal: sustained[note] = when struck
local pedal = false
local voices = {}          -- the piano's voices: { note, until }
local group = nil          -- the attack being gathered

local chord = nil          -- the chord the player holds
local chord_t = 0
local beat_chord, beat_prev = nil, nil   -- the chord of the beats (and the one before)
local span_B = 0           -- the beat this chord began
local durations = {}       -- chords' lengths lately, in beats
local misalign = 0
local mem = Ch.memory_new()
local tonality = Ch.key_new()   -- the key the player is in (heard)
local guess, guess_src, guess_n, guess_dur = nil, nil, 0, nil
local guessed = { right = 0, total = 0, flash = 0, ok = false }
local sheet = {}           -- the bars as the band heard them: { n, chords = { { beat, chord, ok } } }

local plan = nil           -- the bass line to the next chord
local bass_last = nil
local bass_pending = nil   -- a beat whose bass waits for the chord being struck
local energy = 0.5         -- the player's loudness lately

local band_in = true
local demo_on, demo_co, demo = false, nil, nil
local demo_held = {}       -- demo_held[note] = the id of its last note on
local demo_loops = 0

-- what is drawn
local marks = {}           -- attacks on the beat's circle: { phi, w, t }
local hist = { att = {}, bass = {}, brush = {} }
local lit = { piano = 0, bass = 0, brush = 0 }
local beat_flash = 0
local page = 1
local k1 = false
local focus = 1            -- the band page's field
local msg, msg_until = nil, 0
local woke = false
local loaded = false
local grid_held = {}

local function say(s, dur)
  msg = s
  msg_until = util.time() + (dur or 1.6)
end

local function rng_new(seed)
  local M = 2147483647.0   -- (floats: the products stay exact, no 32-bit wrap)
  local s = math.floor(math.abs(seed) * 7919 + 104729) % M
  for _ = 1, 3 do
    s = (s * 16807) % M
    local hi, lo = math.floor(s / 46341), s % 46341
    s = (hi * lo * 7 + s) % M
    if s == 0 then s = 1 end
  end
  return function()
    s = (s * 16807) % M
    return (s - 1) / (M - 1)
  end
end
local jit = rng_new(17)

local function follow() return params:get("follow") / 100 end
local function swing() return params:get("swing") / 100 end
local function two_feel()
  local f = params:get("feel")
  if f == 2 then return true end
  if f == 3 then return Tm.bpm(tm) < 76 end
  return false
end

-- ------------------------------------------------------------------------
-- the dispatcher: what is planned waits for its moment on the script's clock

local queue = {}

local function sched(t, f)
  local i = #queue
  while i > 0 and queue[i].t > t do i = i - 1 end
  table.insert(queue, i + 1, { t = t, f = f })
end

local function dispatcher()
  while true do
    local e = queue[1]
    if not e then
      clock.sleep(0.004)
    else
      local w = e.t - util.time()
      if w > 0.0012 then
        clock.sleep(math.min(w - 0.0008, 0.02))
      else
        table.remove(queue, 1)
        local ok, err = pcall(e.f)
        if not ok then print("trio: " .. tostring(err)) end
      end
    end
  end
end

-- ------------------------------------------------------------------------
-- sounding

local GM = { [0] = 40, [1] = 38, [2] = 36, [3] = 44, [4] = 51 }

local function midi_out_on() return params:get("midi_out") == 2 and m_out end

local function piano_life(n)
  local f = 440 * 2 ^ ((n - 69) / 12)
  return util.clamp(9 * (261.63 / f) ^ 0.55, 1.2, 14) + 0.3
end

local function piano_on(n, vel)
  if params:get("piano") == 1 then return end
  local now = util.time()
  local keep = {}
  for _, v in ipairs(voices) do
    if v.untl > now and v.note ~= n then keep[#keep + 1] = v end
  end
  voices = keep
  while #voices >= MAXP do
    local old = table.remove(voices, 1)
    engine.piano_off(old.note, 0.05)
  end
  engine.piano_on(n, util.clamp(vel, 0, 1.2))
  voices[#voices + 1] = { note = n, untl = now + piano_life(n) }
  lit.piano = now
end

local function piano_off(n)
  if params:get("piano") == 1 then return end
  engine.piano_off(n, 0)
  for i, v in ipairs(voices) do
    if v.note == n then table.remove(voices, i); break end
  end
end

local function bass_now(n, vel, mute)
  if not band_in then return end
  n = util.clamp(math.floor(n + 0.5), 24, 60)
  engine.bass(440 * 2 ^ ((n - 69) / 12), util.clamp(vel, 0, 1.3), mute or 0)
  if not mute or mute < 0.5 then bass_last = n end
  lit.bass = util.time()
  if midi_out_on() then
    local ch = params:get("bass_ch")
    local v = math.floor(util.clamp(vel, 0.05, 1) * 115 + 0.5)
    m_out:note_on(n, v, ch)
    local d = (mute and mute > 0.5) and 0.08 or tm.p * 0.9
    sched(util.time() + d, function() m_out:note_off(n, 0, ch) end)
  end
end

local function brush_now(kind, vel, dur, pan, var)
  if not band_in then return end
  engine.brush(kind, util.clamp(vel, 0, 1.3), util.clamp(dur, 0.05, 8), util.clamp(pan, -1, 1), util.clamp(var, 0, 1))
  lit.brush = util.time()
  if midi_out_on() then
    local v = math.floor(util.clamp(vel, 0.05, 1) * 115 + 0.5)
    m_out:note_on(GM[kind], v, 10)
    sched(util.time() + 0.05, function() m_out:note_off(GM[kind], 0, 10) end)
  end
end

-- ------------------------------------------------------------------------
-- the harmony: changes heard, the next guessed, the line planned

local function harmonic_rhythm()
  if #durations == 0 then return 4 end
  local s = {}
  for i, d in ipairs(durations) do s[i] = d end
  table.sort(s)
  local m = s[math.max(1, math.floor(#s / 2 + 0.5))]
  if m <= 2.5 then return 2 elseif m <= 5 then return 4 end
  return 8
end

-- the beat (absolute) at which this chord is expected to give way: when
-- it gave way the last time the changes went this way, or else at the next
-- bar (or half bar, when the chords lately lasted two beats)
local function expected_change(from_B, from_bt, age0)
  if guess_src == "learnt" and guess_dur and guess_dur >= 1 and span_B + guess_dur > from_B then
    return span_B + guess_dur
  end
  local typical = harmonic_rhythm()
  local minlen = (typical == 8) and 8 or 2
  for j = 1, 16 do
    local b = (from_bt - 1 + j) % 4 + 1
    local a = age0 + j
    if (b == 1 or (typical == 2 and b == 3)) and a >= minlen then return from_B + j end
  end
  return from_B + 4
end

local function replan(first)
  if not beat_chord then plan = nil; return end
  local age = B - span_B
  local chg = expected_change(B, bt, age)
  local two = two_feel()
  local left = chg - B
  if two then left = math.max(1, math.ceil(left / 2)) end
  local rnd = rng_new(span_B * 131 + B * 7 + (guess and guess.root or 0))
  local notes, target = Wk.plan({ Ch = Ch, chord = beat_chord, next = guess or beat_chord, left = left,
    first = first, last = bass_last, beat = bt, two = two, rnd = rnd })
  plan = { span = span_B, guess = Ch.id(guess), from = B, chg = chg, notes = notes, target = target, two = two }
end

-- the note of beat B
local function plan_note()
  if not plan then return nil end
  if B == plan.chg then return plan.target, "land" end
  local k = B - plan.from
  if plan.two then
    if k % 2 ~= 0 then return nil end
    k = k // 2
  end
  local n = plan.notes[k + 1]
  if not n then return nil end
  return n, (k + 1 == #plan.notes and #plan.notes > 1) and "approach" or ((k == 0) and "root" or "walk")
end

local function sheet_add(c, ok)
  local cur = sheet[#sheet]
  if not cur or cur.n ~= bar then
    cur = { n = bar, chords = {} }
    sheet[#sheet + 1] = cur
    while #sheet > 12 do table.remove(sheet, 1) end
  end
  local beat = bt
  if cur.chords[#cur.chords] and cur.chords[#cur.chords].beat == beat then table.remove(cur.chords) end
  cur.chords[#cur.chords + 1] = { beat = beat, name = Ch.name(c), ok = ok, t = util.time() }
end

-- a change heard at beat B: remembered, checked against the guess
local function register_change(c)
  if beat_chord then
    local d = B - span_B
    if d > 0 then
      durations[#durations + 1] = d
      while #durations > 8 do table.remove(durations, 1) end
    end
    Ch.learn(mem, beat_prev, beat_chord, c, d)
  end
  local ok = nil
  if guess then
    ok = Ch.id(guess) == Ch.id(c)
    guessed.total = guessed.total + 1
    if ok then guessed.right = guessed.right + 1 end
    guessed.flash, guessed.ok = util.time(), ok
  end
  beat_prev = beat_chord
  beat_chord = c
  span_B = B
  guess, guess_src, guess_n, guess_dur = Ch.predict(mem, beat_prev, c, tonality)
  sheet_add(c, ok)
end

local function play_bass(t)
  if not band_in then return end
  if not plan or plan.span ~= span_B then replan(B == span_B)
  elseif plan.guess ~= Ch.id(guess) or B > plan.chg or plan.two ~= two_feel() then replan(false) end
  local n, kind = plan_note()
  if not n then
    if plan and plan.two then return end
    replan(false)
    n, kind = plan_note()
  end
  if not n then return end
  local vel = 0.55 + 0.4 * energy + ((bt == 1) and 0.07 or 0) + (jit() - 0.5) * 0.06
  if kind == "approach" then vel = vel - 0.04 end
  bass_now(n, vel, 0)
  hist.bass[#hist.bass + 1] = { pos = B, note = n, len = plan.two and 2 or 1 }
  while #hist.bass > 24 do table.remove(hist.bass, 1) end
  -- a skip: a dead note on the swung eighth before the next beat
  local nxt = plan.notes[B - plan.from + 2]
  local sk = params:get("skips") / 100
  if not plan.two and nxt and energy > 0.3 and jit() < sk * (0.08 + 0.18 * energy) then
    local at = t + swing() * tm.p
    local pitch = (jit() < 0.5) and n or nxt
    sched(at, function()
      if state == "playing" and band_in then bass_now(pitch, 0.32 + 0.2 * energy, 1) end
    end)
  end
end

local function play_brushes(t)
  if not band_in then return end
  local evs = Br.beat({ beat = bt, bar = bar, e = energy, two = two_feel(), ride = params:get("ride"),
    swing = swing(), rnd = jit })
  local p = tm.p
  for _, e in ipairs(evs) do
    local at = t + e.at * p
    local f = function()
      if state == "playing" or e.at == 0 then brush_now(e.kind, e.vel, e.dur * p, e.pan, e.var) end
    end
    if e.at == 0 then f() else sched(at, f) end
    hist.brush[#hist.brush + 1] = { pos = B + e.at, kind = e.kind, dur = e.dur, vel = e.vel }
  end
  while #hist.brush > 40 do table.remove(hist.brush, 1) end
end

-- ------------------------------------------------------------------------
-- the beat

local function beat_change()
  local c = chord
  if c and (not beat_chord or Ch.id(c) ~= Ch.id(beat_chord)) then
    -- a change: chords change on the one (or the three); a change struck
    -- on two or four, twice, and the band moves its bar line
    local struck = beat_chord and (util.time() - chord_t < 0.75 * tm.p)
    if struck and (bt == 2 or bt == 4) then
      misalign = misalign + 1
      if misalign >= 2 or B <= 3 then bt = 1; bar = bar + 1; misalign = 0 end
    else
      misalign = 0
    end
    register_change(c)
  elseif beat_chord and c and c.q ~= beat_chord.q then
    beat_chord = c
  end
end

local function fire_beat(t, defer_bass)
  -- the beat that ends: was it struck?
  if bt >= 1 and bt <= 4 then struck[bt] = struck[bt] + 0.25 * ((seen_cur and 1 or 0) - struck[bt]) end
  seen_cur, seen_next = seen_next, false
  Tm.fire(tm, t)
  -- the tempo when it holds still: the band comes back at it after a fermata
  if tm.c > 0.4 and math.abs(tm.trend / tm.p) < 0.004 then
    p_atempo = p_atempo and (0.9 * p_atempo + 0.1 * tm.p) or tm.p
  end
  B = B + 1
  bt = bt % 4 + 1
  if bt == 1 then bar = bar + 1 end
  wait_until = nil
  beat_change()
  beat_flash = util.time()
  if not band_in then return end
  play_brushes(t)
  if defer_bass then bass_pending = B else play_bass(t) end
end

local function keys_down()
  for _ in pairs(held) do return true end
  if pedal then for _ in pairs(sustained) do return true end end
  return false
end

-- the fermata: when does the band stop and wait? Not after a fixed time:
-- a whole note held over the bar is not a fermata, and the band can only
-- tell the two apart at the next one. So: after a ritardando (an ending,
-- a fermata coming), two beats without an attack and a moment's wait for
-- the third (a half note in a ritardando is not a fermata); with the keys
-- up, three;
-- with a chord held, the band plays on to the next one and waits for it a
-- moment there; if it does not come, it holds. (The fermata parameter
-- replaces all this by a fixed wait.)
local FIXED = { 1.5, 2, 3, 4 }
local function hold_rule(sil, nb)
  local f = params:get("fermata")
  if f > 1 then return (sil > FIXED[f - 1]) and "hold" or nil end
  if tm.trend / tm.p > 0.012 and sil > 1.9 then return (sil > 2.6) and "hold" or "grace" end
  if not keys_down() and sil > 3 then return "hold" end
  if nb == 1 and sil > 2.6 then return "grace" end
  if sil > 4.6 then return "hold" end
  return nil
end

local function enter_hold(now)
  wait_until = nil
  hold_t = now
  if keys_down() then
    state = "hold"
    -- the bass rests on a note of the chord, and lets it ring
    if band_in and beat_chord and bass_last then
      local iv = (bass_last - beat_chord.root) % 12
      local ok = false
      for _, x in ipairs(Ch.TONES[beat_chord.class] or {}) do if x == iv then ok = true end end
      if not ok then
        local r = 28 + ((beat_chord.root - 28) % 12)
        bass_now(r, 0.45 + 0.3 * energy, 0)
      end
    end
  else
    state = "rest"
    if band_in then engine.bass_off(0.35) end
  end
  bass_pending = nil
end

-- how long the band waits for the player at beat nb: a little where the
-- player usually strikes; more when the attacks have been coming late
local function lay_back(nb)
  local p = tm.p
  local w = 0
  if struck[nb] > 0.5 then w = math.min(0.08 * p, 0.045) * (struck[nb] - 0.5) / 0.5 end
  if late > 0.03 then
    w = w + math.min(0.3 * p, 0.22) * util.clamp((late - 0.03) / 0.1, 0, 1) * util.clamp((struck[nb] - 0.3) / 0.5, 0, 1)
  end
  if Tm.drift(tm) == "accel" then w = w * 0.5 end
  return w
end

-- the conductor: fires each beat as it comes, or holds for the player
local function conductor()
  while true do
    local now = util.time()
    if state == "playing" and now >= tm.next - 0.0015 then
      local sil = (now - last_attack_t) / tm.p
      local nb = bt % 4 + 1
      if not wait_until then
        local r = hold_rule(sil, nb)
        if r == "hold" then
          enter_hold(now)
        elseif r == "grace" then
          -- a long note: the band waits a moment for the one
          wait_until = tm.next + 0.35 * tm.p
          grace = true
        elseif sil > 0.25 and lay_back(nb) > 0.004 then
          -- a beat where the player usually strikes: the band listens a
          -- moment for it before it plays (longer when the player is
          -- slowing down: it plays with the player, not ahead)
          wait_until = tm.next + lay_back(nb)
          grace = false
        else
          fire_beat(now)
        end
      elseif now >= wait_until then
        -- (waited in vain: the player is not as late as the band thought)
        if grace then enter_hold(now) else late = late * 0.6; fire_beat(now) end
      end
    elseif state == "hold" then
      if not keys_down() and now - last_attack_t > 0.3 then
        state = "rest"
        if band_in then engine.bass_off(0.9) end
      end
    elseif state == "listening" then
      if first_attack and now - first_attack.t > 3 then state = "waiting"; first_attack = nil end
    end
    local w = 0.01
    if state == "playing" then w = (wait_until or tm.next) - util.time() end
    clock.sleep(util.clamp(w - 0.001, 0.0015, 0.01))
  end
end

-- ------------------------------------------------------------------------
-- listening: the attacks

local function weight(gr)
  local n, low = #gr.notes, false
  for _, m in ipairs(gr.notes) do if m < SPLIT then low = true end end
  local w = (n >= 3) and 1 or ((n == 2) and 0.75 or (low and 0.65 or 0.35))
  if low and n < 3 then w = w + 0.15 end
  return util.clamp(w * util.clamp(0.55 + 0.6 * gr.vmax, 0.6, 1.15), 0.1, 1)
end

local function chord_notes(now)
  local out = {}
  for n in pairs(held) do out[#out + 1] = n end
  if pedal then
    for n, t in pairs(sustained) do
      if not held[n] and now - t < 1.2 * tm.p then out[#out + 1] = n end
    end
  end
  return out
end

-- what the held notes say now: a new chord, or the same. A chord struck
-- (two notes or more, or a left-hand note) is heard by itself, with what
-- was struck just before it (a pianist's legato overlaps the chord before
-- it a moment) and, if it has no bass, over the left hand still held; a
-- melody note alone does not change the harmony, unless the player has
-- struck no chord for two bars (a line alone).
local last_strong = -99
local function update_chord(gr, t)
  local strong = #gr.notes >= 2 or gr.low
  if not strong and chord and t - last_strong < 8 * tm.p then return false end
  local notes, have, pcs = {}, {}, 0
  local function add(m)
    if have[m] then return end
    have[m] = true
    notes[#notes + 1] = m
  end
  for _, m in ipairs(gr.notes) do add(m) end
  if strong then
    last_strong = t
    for m, h in pairs(held) do if t - h.t < 0.5 * tm.p then add(m) end end
    if not gr.low then
      for m, h in pairs(held) do if m < 60 and h.t < gr.t0 then add(m) end end
      if pedal then for m, t0 in pairs(sustained) do if m < 60 and t - t0 < 2.5 * tm.p then add(m) end end end
    end
    local seen = {}
    for _, m in ipairs(notes) do if not seen[m % 12] then seen[m % 12] = true; pcs = pcs + 1 end end
  end
  if not strong or pcs < 3 then
    for _, m in ipairs(chord_notes(t)) do add(m) end
  end
  local c, s = Ch.recognize(notes, guess)
  if not c then return false end
  if chord and Ch.id(c) == Ch.id(chord) then
    chord = c
    return false
  end
  local cur = chord and Ch.fit(notes, chord) or -math.huge
  if not chord or (strong and s > cur + 0.2) or (s > cur + 1.0) then
    chord = c
    chord_t = t
    return true
  end
  return false
end

-- the first two attacks gave the tempo: the first was the one of a bar,
-- this one k beats after it (or its eighth)
local function start_band(t, p, k)
  state = "playing"
  if k < 1 then
    -- the band comes in on the next beat
    Tm.start(tm, first_attack.t, p, 0.25)
    B, bt, bar = 1, 1, 1
    return
  end
  -- the band comes in now, with the player
  Tm.start(tm, t - p, p, 0.25)
  late = 0
  B, bar = 0, 1
  bt = (math.floor(k) - 1) % 4 + 1
  fire_beat(t, true)
  tm.on_idx, tm.on_t = tm.nb, t
end

-- the player strikes within a beat of the band stopping: it was a long
-- note, not a fermata; the band goes on in the bar where it was, at the
-- tempo it had
local function resume(t)
  -- (late, it is most likely the beat the band was waiting for)
  local k = math.max(1, math.floor((t - tm.last) / tm.p + 0.25))
  for _ = 2, k do
    B = B + 1
    bt = bt % 4 + 1
    if bt == 1 then bar = bar + 1 end
  end
  state = "playing"
  fire_beat(t, true)
  tm.on_idx, tm.on_t = tm.nb, t
end

local function restart(t)
  if hold_t and t - hold_t < tm.p then return resume(t) end
  local p = p_atempo or tm.p
  tm.p = p
  tm.last, tm.next = t - p, t
  Tm.reset(tm)
  late = 0
  tm.c = math.min(tm.c, 0.35)
  state = "playing"
  bt = 4
  fire_beat(t, true)
  tm.on_idx, tm.on_t = tm.nb, t
  fresh = { t = t, B = B }
end

local function close_group(gr)
  if gr.closed then return end
  gr.closed = true
  if group == gr then group = nil end
  local t = gr.t0
  local w = weight(gr)
  local was_playing = (state == "playing")
  Ch.key_hear(tonality, gr.notes, gr.vmax)
  energy = energy + 0.12 * (util.clamp(gr.vmax * 1.15, 0, 1) - energy)
  local changed = update_chord(gr, t)
  -- the beat
  if state == "playing" then
    local phi
    if fresh and t - fresh.t > 0.15 and t - fresh.t < 3 and w >= 0.3 then
      -- the first attack after starting again: a new tempo? (the band came
      -- back at the old one; this attack says how many beats have passed)
      local p2, k = Tm.guess(t - fresh.t, tm.p)
      local fired = B - fresh.B
      fresh = nil
      if k >= 1 and math.abs(p2 / tm.p - 1) > 0.1 and fired <= k then
        tm.p = p2
        if fired < k and not gr.snapped then fire_beat(util.time()) end
        tm.last, tm.next = t, t + p2
        Tm.reset(tm)
        tm.on_idx, tm.on_t = tm.nb, t
        phi = 0
      end
    end
    if phi then
      -- (the tempo was set again)
    elseif changed and not gr.snapped and Tm.phase(tm, t) < -0.2 and Tm.phase(tm, t) > -0.5 then
      -- a new chord struck before the beat: pushed (anticipated), as in
      -- swing; it says nothing of the tempo
      phi = Tm.phase(tm, t)
      gr.pushed = true
    elseif gr.snapped then
      phi = gr.snapped
      Tm.attack(tm, t, w, follow(), gr.snapped, true)
    else
      phi = Tm.attack(tm, t, w, follow())
    end
    marks[#marks + 1] = { phi = phi, w = w, t = util.time() }
    while #marks > 24 do table.remove(marks, 1) end
    local pos = Tm.pos(tm, t)
    if w >= 0.28 and not gr.pushed then
      if pos < 0.2 then seen_cur = true elseif pos > 0.8 then seen_next = true end
      if phi > -0.15 and phi < 0.35 then late = late + 0.3 * (phi - late) end
    end
    -- a change struck just after the beat belongs to it
    if changed and pos < 0.3 and chord then
      if not (beat_chord and Ch.id(beat_chord) == Ch.id(chord)) then
        register_change(chord)
        replan(true)
        if bass_pending ~= B and band_in then
          local n = plan and plan.notes[1]
          if n and (not bass_last or bass_last % 12 ~= n % 12) then
            bass_now(n, 0.55 + 0.4 * energy, 0)
            hist.bass[#hist.bass + 1] = { pos = B + pos, note = n, len = 1 - pos }
          end
        end
      end
    end
    if bass_pending == B then
      bass_pending = nil
      play_bass(util.time())
    end
  elseif state == "hold" or state == "rest" then
    -- the next chord: the band comes back in with it
    if w >= 0.6 then restart(t) end
    if bass_pending == B then bass_pending = nil; play_bass(util.time()) end
  elseif state == "waiting" then
    if band_in then
      first_attack = { t = t, w = w }
      state = "listening"
    end
  elseif state == "listening" then
    local gap = t - first_attack.t
    if gap < 0.2 then
      first_attack.t = math.min(first_attack.t, t)
    elseif gap <= 3 and w >= 0.3 then
      local prior = 60 / params:get("tempo")
      local p, k = Tm.guess(gap, prior)
      start_band(t, p, k)
      if bass_pending == B then bass_pending = nil; play_bass(util.time()) end
    elseif gap > 3 then
      first_attack = { t = t, w = w }
    end
  end
  -- the attack, drawn
  local pos = (tm.last and state == "playing") and (B + Tm.pos(tm, t)) or nil
  hist.att[#hist.att + 1] = { pos = pos, w = w, v = gr.vmax, n = #gr.notes, t = util.time() }
  while #hist.att > 32 do table.remove(hist.att, 1) end
end

-- a note struck (the keyboard, the grid, the demo)
local function note_in(n, vel, src)
  local now = util.time()
  woke = true
  held[n] = { t = now, vel = vel }
  sustained[n] = nil
  piano_on(n, vel)
  -- a chord: notes close together (a rolled one: each close to the last)
  if group and not group.closed and (now - group.t_last > GROUP or now - group.t0 > 2.5 * GROUP) then
    close_group(group)
  end
  if group and not group.closed then
    local gr = group
    gr.notes[#gr.notes + 1] = n
    gr.vmax = math.max(gr.vmax, vel)
    gr.t_last = now
    if n < SPLIT then gr.low = true end
    return
  end
  local gr = { t0 = now, t_last = now, notes = { n }, vmax = vel, low = n < SPLIT, prev_attack = last_attack_t }
  group = gr
  last_attack_t = now
  -- just before a beat that is due (or held for the player): the beat
  -- goes with this attack. The bass plays the note it planned (the chord it
  -- guessed); if the chord heard a moment later is another, it corrects.
  if state == "playing" and band_in then
    local early = tm.next - now
    local win = math.min(0.06, 0.15 * tm.p)
    if (early >= 0 and early <= win) or (early < 0 and wait_until) then
      gr.snapped = Tm.phase(tm, now)
      fire_beat(now)
    end
  end
  local function try_close()
    if gr.closed then return end
    local due = math.min(gr.t_last + GROUP, gr.t0 + 2.5 * GROUP)
    if util.time() < due - 0.001 then sched(due, try_close) else close_group(gr) end
  end
  sched(now + GROUP, try_close)
end

local function note_up(n)
  local h = held[n]
  if not h then return end
  held[n] = nil
  if pedal then
    sustained[n] = h.t
  else
    piano_off(n)
  end
end

local function set_pedal(down)
  if down == pedal then return end
  pedal = down
  if not down then
    for n in pairs(sustained) do
      if not held[n] then piano_off(n) end
    end
    sustained = {}
  end
end

local function all_notes_off()
  for n in pairs(held) do note_up(n) end
  set_pedal(false)
  engine.piano_free()
  voices = {}
end

-- ------------------------------------------------------------------------
-- the demo pianist

local function demo_stop(why)
  if not demo_on then return end
  demo_on = false
  for n in pairs(demo_held) do note_up(n) end
  demo_held = {}
  set_pedal(false)
  if why then say(why, 1.5) end
end

local function demo_run()
  local d = Dm.new(Ch, demo_loops + 1, util.time() + 0.25)
  demo = d
  local pending = {}
  local function merge(evs)
    for _, e in ipairs(evs) do
      local i = #pending
      while i > 0 and pending[i].t > e.t do i = i - 1 end
      table.insert(pending, i + 1, e)
    end
  end
  merge(Dm.next_bar(d))
  while demo_on do
    if d.next_t - util.time() < 0.6 then merge(Dm.next_bar(d)) end
    local e = pending[1]
    if not e then
      clock.sleep(0.01)
    else
      local w = e.t - util.time()
      if w > 0.0012 then
        clock.sleep(math.min(w - 0.0008, 0.02))
      else
        table.remove(pending, 1)
        if not demo_on then break end
        if e.kind == "on" then
          demo_held[e.note] = e.id
          note_in(e.note, e.vel, "demo")
        elseif e.kind == "off" then
          if demo_held[e.note] == e.id then
            demo_held[e.note] = nil
            note_up(e.note)
          end
        elseif e.kind == "ped" then
          set_pedal(e.down)
        end
      end
    end
  end
end

local function demo_start()
  if demo_on then return end
  demo_on = true
  demo_loops = demo_loops + 1
  say("the pianist plays", 1.2)
  demo_co = clock.run(demo_run)
end

local function from_player()
  if demo_on then
    demo_stop("your turn")
    params:set("input", 1, true)
  end
end

-- ------------------------------------------------------------------------
-- MIDI in

local function midi_event(data)
  local m = midi.to_msg(data)
  if not m then return end
  local ch = params:get("midi_ch")
  if ch > 1 and m.ch and m.ch ~= ch - 1 then return end
  if m.type == "note_on" and m.vel > 0 then
    from_player()
    note_in(m.note, m.vel / 127, "midi")
  elseif m.type == "note_off" or (m.type == "note_on" and m.vel == 0) then
    note_up(m.note)
  elseif m.type == "cc" and m.cc == 64 then
    set_pedal((m.val or 0) >= 64)
  elseif m.type == "cc" and (m.cc == 120 or m.cc == 123) then
    all_notes_off()
  end
end

-- ------------------------------------------------------------------------
-- the screen

local function split_name(c)
  if not c then return nil end
  local r = Ch.NAMES[c.root + 1]
  local root, acc = r:sub(1, 1), r:sub(2)
  local bass = (c.bass and c.bass ~= c.root) and Ch.NAMES[c.bass + 1] or nil
  return { root = root, acc = acc, q = c.q, bass = bass, name = Ch.name(c) }
end

local function now_pos(now)
  if not tm.last then return B end
  if state ~= "playing" then return B + util.clamp((now - tm.last) / tm.p, 0, 0.5) end
  return B + util.clamp((now - tm.last) / tm.p, 0, 1.15)
end

function redraw()
  if splashing() then
    Splash.draw(util.time() - splash_t0)
    return
  end
  local now = util.time()
  if msg and now > msg_until then msg = nil end
  local playing = state == "playing"
  local d = {
    page = page, msg = msg, state = state, band_in = band_in, demo = demo_on,
    bpm = Tm.bpm(tm), conf = tm.c, drift = Tm.drift(tm),
    phase = (playing and tm.last) and util.clamp((now - tm.last) / tm.p, 0, 1) or nil,
    bt = bt, beat_age = now - beat_flash, marks = marks,
    chord = split_name(chord), guess = split_name(guess), guess_src = guess_src, guess_n = guess_n,
    guess_ok = (now - guessed.flash < 0.6) and guessed.ok or nil,
    now_pos = now_pos(now), B = B, bar_bt = bt,
    att = hist.att, bass = hist.bass, brush = hist.brush,
    lit = { piano = now - lit.piano, bass = now - lit.bass, brush = now - lit.brush },
    levels = { bass = params:get("bass_level"), brush = params:get("brush_level") },
    energy = energy, woke = woke, two = two_feel(),
    held = {},
  }
  for n in pairs(held) do d.held[#d.held + 1] = n end
  if playing and plan then
    -- the steps still to come, towards the next chord
    local fut = {}
    for k = B - plan.from + 2, #plan.notes do
      local pos = plan.from + (k - 1) * (plan.two and 2 or 1)
      if pos > B then fut[#fut + 1] = { pos = pos, note = plan.notes[k] } end
    end
    d.future = fut
    d.target = { pos = plan.chg, note = plan.target }
  end
  if page == 2 then
    d.sheet = sheet
    d.bar = bar
    d.known = Ch.known(mem)
    d.right, d.total = guessed.right, guessed.total
    -- the guesses for the bars to come
    if beat_chord and guess then
      local g2 = Ch.predict(mem, beat_chord, guess, tonality)
      d.ahead = { split_name(guess), split_name(g2) }
      d.ahead_src = guess_src
    end
    d.follow, d.swing = params:get("follow"), params:get("swing")
  elseif page == 3 then
    d.fields = {}
    local F = {
      { "feel", params:string("feel") }, { "swing", string.format("%d%%", params:get("swing")) },
      { "follow", string.format("%d%%", params:get("follow")) }, { "fermata", params:string("fermata") },
      { "ride", params:string("ride") }, { "skips", string.format("%d%%", params:get("skips")) },
      { "piano", params:string("piano") }, { "your tempo", string.format("%d bpm", params:get("tempo")) },
    }
    for i, f in ipairs(F) do d.fields[i] = { label = f[1], value = f[2] } end
    d.focus = focus
  end
  View.draw(d, now)
end

-- ------------------------------------------------------------------------
-- the grid: a chord keyboard (roots C to B across, chords down)

local QROWS = { "maj7", "6", "7", "9", "7sus4", "m7", "m7b5", "dim7" }
local NATURAL = { [0] = true, [2] = true, [4] = true, [5] = true, [7] = true, [9] = true, [11] = true }

-- sixteen rows: five chords more
local QMORE = { "maj7", "6", "7", "9", "7sus4", "m7", "m7b5", "dim7", "", "m", "m6", "mmaj7", "+" }

-- eight columns: four keyboards of two rows, the sharps above the naturals,
-- C to C. Where a piano has no black key (1 and 4), a key that turns the
-- keyboard's chord into its cousin while it is held.
local BANDS = {
  { q = "maj7", cousin = { [1] = "6" } },
  { q = "7", cousin = { [1] = "9", [4] = "7sus4" } },
  { q = "m7", cousin = {} },
  { q = "m7b5", cousin = { [1] = "dim7" } },
}
local SHARPS = { [2] = 1, [3] = 3, [5] = 6, [6] = 8, [7] = 10 }
local WHITES = { 0, 2, 4, 5, 7, 9, 11, 0 }

-- by the number of keys: the feel, the band in or out, the demo pianist, and
-- the keys of the beats
local LAYOUT = {
  [64] = { feel = { 8, 3 }, band = { 8, 5 }, demo = { 8, 7 }, beats = { { 8, 1 } } },
  [128] = { feel = { 14, 8 }, band = { 15, 8 }, demo = { 16, 8 },
    beats = { { 16, 1 }, { 16, 2 }, { 16, 3 }, { 16, 4 } } },
  [256] = { feel = { 14, 16 }, band = { 15, 16 }, demo = { 16, 16 },
    beats = { { 16, 1 }, { 16, 2 }, { 16, 3 }, { 16, 4 } } },
}

local function grid_layout()
  local cols, rows = grid_size()
  return LAYOUT[cols < 16 and 64 or (rows > 8 and 256 or 128)]
end

-- what a key plays: a root, a chord's name, its keyboard (eight columns); no
-- root: the key of a cousin
local function chord_key(x, y)
  local cols, rows = grid_size()
  if cols >= 12 then
    local q = (rows > 8 and QMORE or QROWS)[y]
    if x <= 12 and q then return x - 1, q end
    return
  end
  local b = BANDS[(y + 1) // 2]
  local root = WHITES[x]
  if y % 2 == 1 then
    root = SHARPS[x]
    if not root then return nil, b.cousin[x], b end
  end
  return root, b.held or b.q, b
end

-- the name a chord has on the grid: its own, or its family's
local function name_on_grid(c)
  local qs = QROWS
  local cols, rows = grid_size()
  if cols >= 12 and rows > 8 then qs = QMORE end
  for _, q in ipairs(qs) do if q == c.q then return q end end
  for _, q in ipairs(qs) do if q == Ch.CLASS_Q[c.class] then return q end end
  for _, q in ipairs(qs) do if Ch.BY_Q[q].class == c.class then return q end end
end

local function band_of(q)
  for _, b in ipairs(BANDS) do
    if b.q == q then return b end
    for _, k in pairs(b.cousin) do if k == q then return b end end
  end
end

local function grid_redraw()
  if not g then return end
  g:all(0)
  local now = util.time()
  local cols, rows = grid_size()
  if splashing() then
    -- the opening: three waves, out of time, then one locked pulse; drawn on
    -- sixteen by eight, whatever the grid's size
    local t = now - splash_t0
    for i, t0 in ipairs({ 0.3, 0.78, 1.18 }) do
      local a = t - t0
      if a >= 0 and a < 0.7 then
        local r = a * 26
        for x = 1, cols do
          for y = 1, rows do
            local gx, gy = (x - 0.5) * 16 / cols + 0.5, (y - 0.5) * 8 / rows + 0.5
            local dd = math.sqrt((gx - 8.5) ^ 2 + ((gy - 8.5) * 1.5) ^ 2)
            local l = math.floor(11 * (1 - a / 0.7) * math.max(0, 1 - math.abs(dd - r) / 1.6) + 0.5)
            if l > 0 then g:led(x, y, util.clamp(l, 0, 15)) end
          end
        end
      end
    end
    if t > 1.6 then
      local k = math.floor((t - 1.6) / 0.3) % 4 + 1
      for y = 1, rows do g:led(cols - 4 + k, y, 8) end
    end
    g:refresh()
    return
  end
  local blink = math.floor(now * 3) % 2 == 0
  local want = guess and blink and state == "playing" and name_on_grid(guess)
  local is = chord and name_on_grid(chord)
  -- a chord is on this key, under its name
  local function on(c, name, root, q, b)
    if not name then return false end
    if b then return band_of(name) == b and (root == c.root or (not root and q == name)) end
    return root == c.root and q == name
  end
  for x = 1, cols do
    for y = 1, rows do
      local root, q, b = chord_key(x, y)
      if q then
        local l = root and (NATURAL[root] and 2 or 0) or 1
        if want and on(guess, want, root, q, b) then l = 6 end
        if is and on(chord, is, root, q, b) then l = 12 end
        if not root and b.held == q then l = 15 end
        g:led(x, y, l)
      end
    end
  end
  for k in pairs(grid_held) do
    local x, y = k:match("(%d+),(%d+)")
    g:led(tonumber(x), tonumber(y), 15)
  end
  -- the beat, and what is switched
  local L = grid_layout()
  local n = #L.beats
  for i, p in ipairs(L.beats) do
    local l = 1
    if state == "playing" and (n == 1 or i == bt) then l = (now - beat_flash < 0.12) and (n == 1 and bt ~= 1 and 8 or 15) or (n == 1 and 2 or 8) end
    g:led(p[1], p[2], l)
  end
  g:led(L.demo[1], L.demo[2], demo_on and 12 or 4)
  g:led(L.band[1], L.band[2], band_in and 9 or 2)
  g:led(L.feel[1], L.feel[2], two_feel() and 9 or 4)
  g:refresh()
end

local function grid_key(x, y, z)
  if z == 1 and skip_splash() then return end
  if z == 1 then woke = true end
  local k = x .. "," .. y
  local root, q, b = chord_key(x, y)
  if root or grid_held[k] then
    if z == 1 then
      from_player()
      local c = Ch.make(root, q)
      local notes = Ch.voicing(c)
      grid_held[k] = notes
      for _, n in ipairs(notes) do note_in(n, 0.66, "grid") end
    else
      local notes = grid_held[k]
      grid_held[k] = nil
      if notes then for _, n in ipairs(notes) do note_up(n) end end
    end
    return
  end
  if q then
    if z == 1 then b.held = q elseif b.held == q then b.held = nil end
    return
  end
  if z ~= 1 then return end
  local L = grid_layout()
  local function at(what) return x == L[what][1] and y == L[what][2] end
  if at("demo") then
    if demo_on then demo_stop(); params:set("input", 1, true)
    elseif params:get("input") == 2 then demo_start()
    else params:set("input", 2) end
  elseif at("band") then
    params:set("band", band_in and 1 or 2)
  elseif at("feel") then
    params:set("feel", (params:get("feel") == 2) and 1 or 2)
  end
end

-- ------------------------------------------------------------------------
-- keys and encoders

-- the band page's fields, and their defaults (K3 there)
local FIELDS = {
  { id = "feel", def = 1 }, { id = "swing", def = 64 }, { id = "follow", def = 60 },
  { id = "fermata", def = 1 }, { id = "ride", def = 2 }, { id = "skips", def = 50 },
  { id = "piano", def = 2 }, { id = "tempo", def = 100 },
}

-- the first touch: the demo pianist starts if it was chosen (it never
-- starts on its own when the script loads)
local function first_touch()
  if woke then return false end
  woke = true
  if params:get("input") == 2 and not demo_on then
    demo_start()
    return true
  end
  return false
end

function key(n, z)
  if z == 1 and n > 1 and skip_splash() then return end
  if n == 1 then
    k1 = (z == 1)
    return
  end
  if z ~= 1 then return end
  if first_touch() then return end
  if n == 2 then
    if k1 then
      params:set("band", band_in and 1 or 2)
      say(band_in and "the band plays" or "the band listens", 1.2)
    elseif demo_on then
      demo_stop("the pianist stops")
      params:set("input", 1, true)
    elseif params:get("input") == 2 then
      demo_start()
    else
      params:set("input", 2)
    end
  elseif n == 3 then
    if k1 then
      mem = Ch.memory_new()
      guessed = { right = 0, total = 0, flash = 0, ok = false }
      sheet = {}
      if beat_chord then guess, guess_src, guess_n, guess_dur = Ch.predict(mem, beat_prev, beat_chord, tonality) end
      say("changes forgotten", 1.2)
    elseif page == 3 then
      params:set(FIELDS[focus].id, FIELDS[focus].def)
    else
      params:set("feel", (params:get("feel") == 2) and 1 or 2)
      say(two_feel() and "in two" or "walking", 1)
    end
  end
end

function enc(n, d)
  if skip_splash() then return end
  if first_touch() then return end
  if n == 1 then
    page = util.clamp(page + d, 1, 3)
    return
  end
  if page == 1 then
    if n == 2 then
      params:delta("bass_level", d)
      say(string.format("bass %d%%", params:get("bass_level")), 0.8)
    else
      params:delta("brush_level", d)
      say(string.format("brushes %d%%", params:get("brush_level")), 0.8)
    end
  elseif page == 2 then
    if n == 2 then params:delta("follow", d) else params:delta("swing", d) end
  else
    if n == 2 then
      focus = util.clamp(focus + d, 1, #FIELDS)
    else
      params:delta(FIELDS[focus].id, d)
    end
  end
end

-- ------------------------------------------------------------------------
-- parameters

local function add_params()
  params:add_separator("trio", "trio")
  params:add_option("input", "the pianist", { "you (midi, grid)", "the demo pianist" }, 1)
  params:set_action("input", function(v)
    if not loaded then return end
    if v == 2 then demo_start() else demo_stop() end
  end)
  params:add_number("midi_in", "midi in", 1, 16, 1)
  params:set_action("midi_in", function(v)
    if m_in then m_in.event = nil end
    m_in = midi.connect(v)
    m_in.event = midi_event
  end)
  params:add_option("midi_ch", "midi channel", { "all", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10",
    "11", "12", "13", "14", "15", "16" }, 1)
  params:add_number("tempo", "your tempo (to start)", 50, 200, 100)
  params:add_control("follow", "follow (steady-elastic)", controlspec.new(0, 100, "lin", 1, 60, "%"))
  params:add_option("fermata", "fermata after", { "auto", "1.5 beats", "2 beats", "3 beats", "4 beats" }, 1)

  params:add_separator("trio_band", "the band")
  params:add_option("band", "the band", { "listens", "plays" }, 2)
  params:set_action("band", function(v)
    band_in = (v == 2)
    if not band_in then engine.bass_off(0.3) end
  end)
  params:add_option("feel", "feel", { "walking", "in two", "by tempo" }, 1)
  params:add_control("swing", "swing", controlspec.new(50, 75, "lin", 1, 64, "%", 1 / 25))
  params:add_option("ride", "ride", { "off", "when loud", "always" }, 2)
  params:add_control("skips", "bass skips", controlspec.new(0, 100, "lin", 1, 50, "%"))
  params:add_control("bass_level", "bass", controlspec.new(0, 150, "lin", 1, 100, "%"))
  params:set_action("bass_level", function(v) engine.mix(1, v / 100) end)
  params:add_control("brush_level", "brushes", controlspec.new(0, 150, "lin", 1, 100, "%"))
  params:set_action("brush_level", function(v) engine.mix(2, v / 100) end)

  params:add_separator("trio_piano", "the piano")
  params:add_option("piano", "piano", { "off (your synth)", "on" }, 2)
  params:set_action("piano", function(v) if v == 1 then engine.piano_free(); voices = {} end end)
  params:add_control("piano_level", "piano level", controlspec.new(0, 150, "lin", 1, 100, "%"))
  params:set_action("piano_level", function(v) engine.mix(0, v / 100) end)
  params:add_control("piano_tone", "piano brightness", controlspec.new(30, 300, "exp", 1, 100, "%"))
  params:set_action("piano_tone", function(v) engine.fx("ptone", v / 100) end)

  params:add_separator("trio_fx", "effects")
  params:add_control("space", "reverb", controlspec.new(0, 1, "lin", 0.01, 0.18))
  params:set_action("space", function(v) engine.space(v) end)
  params:add_control("room", "reverb size", controlspec.new(0, 100, "lin", 1, 55, "%"))
  params:set_action("room", function(v) engine.fx("room", v / 100) end)
  params:add_control("damp", "reverb darkness", controlspec.new(0, 100, "lin", 1, 50, "%"))
  params:set_action("damp", function(v) engine.fx("damp", v / 100) end)
  params:add_control("comp", "compression", controlspec.new(0, 100, "lin", 1, 30, "%"))
  params:set_action("comp", function(v) engine.fx("comp", v / 100) end)
  params:add_control("bass_eq", "bass eq", controlspec.new(-12, 12, "lin", 0.5, 0, "dB", 1 / 48))
  params:set_action("bass_eq", function(v) engine.fx("bass", v) end)
  params:add_control("treble", "treble", controlspec.new(-12, 12, "lin", 0.5, 0, "dB", 1 / 48))
  params:set_action("treble", function(v) engine.fx("treble", v) end)
  params:add_control("level", "level", controlspec.new(0, 1.5, "lin", 0.01, 1))
  params:set_action("level", function(v) engine.level(v) end)

  params:add_separator("trio_midi", "midi out")
  params:add_option("midi_out", "midi out", { "off", "bass and drums" }, 1)
  params:add_number("midi_out_dev", "out device", 1, 16, 2)
  params:set_action("midi_out_dev", function(v) m_out = midi.connect(v) end)
  params:add_number("bass_ch", "bass channel", 1, 16, 2)
end

-- ------------------------------------------------------------------------

function init()
  splash_t0 = util.time()
  add_params()
  if util.file_exists(DATA .. "params.pset") then params:read(DATA .. "params.pset") end
  params:bang()
  loaded = true
  g.key = grid_key
  clock.run(conductor)
  clock.run(dispatcher)
  clock.run(function()
    while true do
      clock.sleep(1 / 30)
      local ok, err = pcall(function()
        redraw()
        grid_redraw()
      end)
      if not ok then print("trio: " .. tostring(err)) end
    end
  end)
  msg, msg_until = nil, 0
end

function cleanup()
  demo_on = false
  util.make_dir(DATA)
  params:write(DATA .. "params.pset")
end
