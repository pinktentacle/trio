-- the demo pianist: an original tune on changes in the style of a
-- standard (ii-V-Is in C and in F, a minor iv on the way home), played
-- three times round: the head, a solo over the left hand's comping, the
-- head again. Rubato all through (each beat a little longer or shorter,
-- the ends of phrases taking their time), an accelerando through the
-- solo, a ritardando at the end and a fermata on the last chord; then a
-- breath, and again (the solo is new each time).
--
-- The pianist does not listen to the band: it is the metronome. Its notes
-- reach the script exactly as a keyboard's would.

local Dm = {}

-- the changes: a bar, one chord or two (on 1 and 3)
Dm.FORM = {
  { "Cmaj7" }, { "Am7" }, { "Dm7" }, { "G7" },
  { "Em7" }, { "A7" }, { "Dm7" }, { "G7" },
  { "Gm7" }, { "C7" }, { "Fmaj7" }, { "Fm7", "Bb7" },
  { "Em7" }, { "A7" }, { "Dm7", "G7" }, { "Cmaj7" },
}

-- the tune: { position in the bar (1 = beat 1, 1.5 = its swung eighth),
-- note, length in beats }
Dm.HEAD = {
  { { 1, 67, 1 }, { 2, 71, 1 }, { 3, 76, 1.5 }, { 4.5, 74, 0.5 } },
  { { 1, 72, 1.5 }, { 2.5, 71, 0.5 }, { 3, 69, 1 }, { 4, 67, 1 } },
  { { 1, 65, 1 }, { 2, 69, 1 }, { 3, 72, 1 }, { 4, 76, 1 } },
  { { 1, 74, 1.5 }, { 2.5, 71, 0.5 }, { 3, 67, 1.5 }, { 4.5, 71, 0.5 } },
  { { 1, 67, 1 }, { 2, 71, 1 }, { 3, 74, 1.5 }, { 4.5, 76, 0.5 } },
  { { 1, 79, 2 }, { 3, 77, 0.5 }, { 3.5, 76, 0.5 }, { 4, 73, 1 } },
  { { 1, 74, 1.5 }, { 2.5, 72, 0.5 }, { 3, 69, 1 }, { 4, 65, 1 } },
  { { 1, 71, 1 }, { 2, 74, 1 }, { 3, 77, 1.5 }, { 4.5, 74, 0.5 } },
  { { 1, 70, 1 }, { 2, 74, 1 }, { 3, 77, 1.5 }, { 4.5, 76, 0.5 } },
  { { 1, 76, 1.5 }, { 2.5, 74, 0.5 }, { 3, 70, 1 }, { 4, 67, 1 } },
  { { 1, 69, 2 }, { 3, 72, 1 }, { 4, 76, 1 } },
  { { 1, 68, 1 }, { 2, 72, 1 }, { 3, 74, 1 }, { 4, 68, 1 } },
  { { 1, 67, 1.5 }, { 2.5, 71, 0.5 }, { 3, 74, 1 }, { 4, 76, 1 } },
  { { 1, 79, 1.5 }, { 2.5, 76, 0.5 }, { 3, 73, 1 }, { 4, 69, 1 } },
  { { 1, 77, 1 }, { 2, 76, 1 }, { 3, 74, 1 }, { 4, 71, 1 } },
  { { 1, 72, 4 } },
}

-- the bars whose chord is pushed: struck on the eighth before the bar
local PUSHED = { [5] = true, [11] = true, [13] = true }
-- the bars where the right hand strikes the chord again (the Charleston)
local AGAIN = { [2] = true, [6] = true, [9] = true, [14] = true }

Dm.BASE, Dm.FAST = 100, 128
Dm.HOLD = 4.6       -- the fermata, seconds
Dm.BREATH = 2.4     -- then silence before it starts again

local NAMES = { C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11 }

local function parse(Ch, s)
  local r = NAMES[s:sub(1, 1)]
  local i = 2
  local a = s:sub(2, 2)
  if a == "b" then r = r - 1; i = 3 elseif a == "#" then r = r + 1; i = 3 end
  return Ch.make(r % 12, s:sub(i))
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

function Dm.new(Ch, seed, t0)
  local d = { Ch = Ch, seed = seed or 1, loop = 1, chorus = 1, bar = 1, T = t0, rub = 0, id = 0,
    beats = {}, form = {}, mel = { m = 72, d = 1, run = 0 } }
  for i, bar in ipairs(Dm.FORM) do
    d.form[i] = {}
    for k, s in ipairs(bar) do d.form[i][k] = { beat = (k == 1) and 1 or 3, chord = parse(Ch, s), name = s } end
  end
  d.rnd = rng_new(d.seed * 31 + 7)
  return d
end

-- the chord sounding at a position of a bar
local function chord_at(d, bar, pos)
  local cs = d.form[bar]
  local c = cs[1]
  for _, x in ipairs(cs) do if pos >= x.beat then c = x end end
  return c.chord
end

local function bpm_of(d, bar, beat)
  local b = (bar - 1) * 4 + (beat - 1)
  local base
  if d.chorus == 1 then
    base = Dm.BASE
  elseif d.chorus == 2 then
    local x = util.clamp(b / 32, 0, 1)
    base = Dm.BASE + (Dm.FAST - Dm.BASE) * x * x * (3 - 2 * x)
  else
    base = Dm.FAST - 6 * util.clamp(b / 16, 0, 1)
    if bar >= 13 then
      local x = util.clamp((b - 48) / 12, 0, 1)
      base = base * (1 - 0.45 * x ^ 1.4)
    end
  end
  if bar % 4 == 0 and beat >= 3 and not (d.chorus == 3 and bar >= 13) then base = base * 0.95 end
  return base * (1 + d.rub)
end

-- this bar's events: { t, kind ("on", "off", "ped"), note, vel, id, down }
function Dm.next_bar(d)
  local Ch, rnd = d.Ch, d.rnd
  local ev = {}
  local bar, chorus = d.bar, d.chorus
  local head = chorus ~= 2
  -- the beats' times
  local Tb = { d.T }
  for k = 1, 4 do
    d.rub = 0.8 * d.rub + (rnd() - 0.5) * ((chorus == 2) and 0.012 or 0.022)
    Tb[k + 1] = Tb[k] + 60 / bpm_of(d, bar, k)
  end
  local swing = (chorus == 2 and bar > 6) and 0.6 or 0.64
  local function at(pos)
    local k = math.floor(pos)
    local f = pos - k
    if math.abs(f - 0.5) < 0.01 then f = swing end
    if k >= 5 then return Tb[5] + (pos - 5) * (Tb[5] - Tb[4]) end
    return Tb[k] + f * (Tb[k + 1] - Tb[k])
  end
  local function beat_len(pos) local k = util.clamp(math.floor(pos), 1, 4); return Tb[k + 1] - Tb[k] end
  local function note(t, n, vel, dur_s)
    d.id = d.id + 1
    ev[#ev + 1] = { t = t, kind = "on", note = n, vel = util.clamp(vel, 0.05, 1), id = d.id }
    ev[#ev + 1] = { t = t + math.max(0.06, dur_s), kind = "off", note = n, id = d.id }
  end
  local function hum(s) return (rnd() - 0.5) * 2 * s end
  for k = 1, 4 do
    d.beats[#d.beats + 1] = { t = Tb[k], loop = d.loop, chorus = chorus, bar = bar, beat = k, chord = Ch.id(chord_at(d, bar, k)) }
  end
  while #d.beats > 400 do table.remove(d.beats, 1) end
  local last = (chorus == 3 and bar == 16)

  -- the melody
  local top = {}
  if head then
    for _, n in ipairs(Dm.HEAD[bar]) do
      local t = at(n[1]) + hum(0.007)
      local dur = n[3] * beat_len(n[1]) * 0.93
      if last then dur = Dm.HOLD end
      local vel = 0.56 + 0.012 * (n[2] - 67) + hum(0.04)
      if chorus == 3 and bar >= 13 then vel = vel * (1 - 0.05 * (bar - 12)) end
      note(t, n[2], vel, dur)
      top[#top + 1] = n
    end
  else
    -- the solo: swung eighths in two-bar phrases, chord tones on the beats,
    -- a semitone into the next chord, a long note to end each phrase
    local m = d.mel
    local slots = {}
    local A = (bar % 2 == 1)
    if A then
      local p0 = (rnd() < 0.5) and 1.5 or 1
      for p = p0, 4.5, 0.5 do slots[#slots + 1] = { p, 0.42 } end
      if m.run == 0 then
        -- a phrase begins on a chord tone near the middle
        local c = chord_at(d, bar, p0)
        local best, bd = 72, 99
        for _, iv in ipairs(Ch.TONES[c.class]) do
          for o = 60, 84, 12 do
            local x = o + (c.root + iv) % 12
            if math.abs(x - 71) < bd then best, bd = x, math.abs(x - 71) end
          end
        end
        m.m, m.d = best, (rnd() < 0.5) and 1 or -1
      end
      m.run = 1
    else
      for p = 1, 2.5, 0.5 do slots[#slots + 1] = { p, 0.42 } end
      slots[#slots + 1] = { 3, 1.3 }
      m.run = 0
    end
    for i, s in ipairs(slots) do
      local pos = s[1]
      local c = chord_at(d, bar, pos)
      local tones, scale = Ch.TONES[c.class], Ch.SCALES[c.class]
      local function is_in(set, x) for _, v in ipairs(set) do if (c.root + v) % 12 == x % 12 then return true end end return false end
      local nxt = slots[i + 1]
      local nc = nxt and chord_at(d, bar, nxt[1]) or chord_at(d, bar % 16 + 1, 1)
      if m.m > 83 then m.d = -1 elseif m.m < 64 then m.d = 1 elseif rnd() < 0.16 then m.d = -m.d end
      local x
      if pos == math.floor(pos) then
        -- on the beat: a chord tone, a step or a third away
        for k = 1, 4 do
          if not x and is_in(tones, m.m + m.d * k) then x = m.m + m.d * k end
        end
      elseif nxt and nxt[1] == math.floor(nxt[1]) and Ch.id(nc) ~= Ch.id(c) then
        -- before a new chord: a semitone into one of its tones
        local best, bd = nil, 99
        for _, iv in ipairs(Ch.TONES[nc.class]) do
          for o = 60, 84, 12 do
            local y = o + (nc.root + iv) % 12
            local dd = math.abs(y - (m.m + 2 * m.d))
            if dd < bd then best, bd = y, dd end
          end
        end
        x = best - m.d
      end
      if not x then
        x = is_in(scale, m.m + m.d) and (m.m + m.d) or (m.m + 2 * m.d)
      end
      m.m = x
      local off = (pos ~= math.floor(pos))
      local vel = (off and 0.6 or 0.54) + hum(0.05) + 0.004 * (x - 70)
      note(at(pos) + hum(0.006), x, vel, s[2] * beat_len(pos))
      top[#top + 1] = { pos, x, s[2] }
    end
  end

  -- the comping: the left hand's root and seventh, the right hand's colours
  -- under the tune (the solo: the left hand alone)
  local strikes = {}
  for k, x in ipairs(d.form[bar]) do
    if not (k == 1 and PUSHED[bar] and not (bar == 1)) then strikes[#strikes + 1] = { pos = x.beat, c = x.chord, k = k } end
  end
  local nb = bar % 16 + 1
  if PUSHED[nb] and not (bar == 16) then strikes[#strikes + 1] = { pos = 4.5, c = d.form[nb][1].chord, k = 9 } end
  -- under the solo the left hand comps on 1 and, lighter, on 3
  if not head and #d.form[bar] == 1 and not AGAIN[bar] then
    strikes[#strikes + 1] = { pos = 3, c = d.form[bar][1].chord, k = 2, soft = true }
    table.sort(strikes, function(a, b) return a.pos < b.pos end)
  end
  local function under(pos)
    -- the lowest note of the tune near this position
    local lo = 99
    for _, n in ipairs(top) do
      if n[1] >= pos - 0.6 and n[1] <= pos + 1.6 then lo = math.min(lo, n[2]) end
    end
    return lo
  end
  for i, s in ipairs(strikes) do
    local v = Ch.voicing(s.c)
    local notes = { v[1], v[2] }
    if head then
      -- the right hand under the tune (a note above it, an octave down)
      local lim = under(s.pos) - 2
      local have = { [v[1]] = true, [v[2]] = true }
      for j = 3, #v do
        local m = v[j]
        if m > lim then m = m - 12 end
        if m <= lim and m > v[2] and not have[m] then notes[#notes + 1] = m; have[m] = true end
      end
    else
      -- under the solo, the left hand alone: root, seventh and third
      local third = (s.c.root + Ch.TONES[s.c.class][2]) % 12
      for j = 3, #v do if v[j] % 12 == third and #notes < 3 then notes[#notes + 1] = v[j] end end
    end
    local nxt = strikes[i + 1]
    local span = (nxt and nxt.pos or 5) - s.pos
    if s.k == 9 then span = 0.5 + (#d.form[nb] > 1 and 2 or 4) - 0.25 end
    local len = head and math.max(0.5, span - 0.08) or 1.2
    if last then len = 0 end
    local t0 = at(s.pos) + hum(0.006)
    local vel = (head and 0.46 or 0.44) + hum(0.04) - (s.soft and 0.07 or 0)
    if chorus == 3 and bar >= 13 then vel = vel * (1 - 0.05 * (bar - 12)) end
    for j, n in ipairs(notes) do
      local t = t0 + (j - 1) * (0.004 + rnd() * 0.005)
      note(t, n, vel + ((j <= 2) and 0.03 or 0), last and Dm.HOLD or (len * beat_len(s.pos) * 0.97))
    end
    if head then
      -- the pedal: changed just after each chord
      ev[#ev + 1] = { t = t0 - 0.03, kind = "ped", down = false }
      ev[#ev + 1] = { t = t0 + 0.06, kind = "ped", down = true }
    end
    if AGAIN[bar] and s.k == 1 and #d.form[bar] == 1 and not last then
      local t2 = at(2.5) + hum(0.006)
      for j = (head and 3 or 1), #notes do
        note(t2 + (j - 1) * 0.004, notes[j], vel - 0.08, 0.4 * beat_len(2.5))
      end
    end
  end
  if last then
    ev[#ev + 1] = { t = Tb[1] + Dm.HOLD + 0.05, kind = "ped", down = false }
    d.fermata = { t = Tb[1], till = Tb[1] + Dm.HOLD }
  end

  -- the next bar
  table.sort(ev, function(a, b)
    if a.t ~= b.t then return a.t < b.t end
    local o = { off = 1, ped = 2, on = 3 }
    return o[a.kind] < o[b.kind]
  end)
  if last then
    d.T = Tb[1] + Dm.HOLD + Dm.BREATH
    d.chorus, d.bar, d.loop = 1, 1, d.loop + 1
    d.rub = 0
    d.rnd = rng_new(d.seed * 31 + 7 + d.loop * 101)
  else
    d.T = Tb[5]
    d.bar = bar + 1
    if d.bar > 16 then d.bar, d.chorus = 1, d.chorus + 1 end
  end
  d.next_t = d.T
  return ev
end

-- the true beats lately, for whoever wants to check the band
function Dm.beats(d) return d.beats end

return Dm
