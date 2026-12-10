-- the beat: an oscillator that locks onto the player's attacks.
--
-- After Large and Kolen (1994), "Resonance and the perception of musical
-- meter": an oscillator with a phase and a period hears each attack at
-- some phase of its cycle (0 on the beat, -0.5..0.5) and corrects both,
-- by an amount shaped by its focus of attention:
--
--   F(phi) = sech^2(gamma (cos 2 pi phi - 1)) sin(2 pi phi) / 2 pi
--   next beat += eta_phi w F(phi) p        p *= 1 + eta_p w F(phi)
--
-- An attack near the beat pulls it and stretches or shrinks the period;
-- one far from it (an off-beat eighth) barely counts, the more so as the
-- oscillator is sure of itself (gamma grows with the confidence). w is
-- how much the attack weighs: a chord or a left-hand note more than a
-- melody note, a loud one more than a soft one.
--
-- Three things are added for rubato. The period also learns from the time
-- between attacks that fall on beats (the oscillator's own correction is
-- too slow for a ritardando). The drift: each beat, the corrections
-- of the last beat are smoothed into a trend that carries on by itself
-- (an accelerando goes on accelerating, a ritardando goes on slowing,
-- until the player says otherwise). And the snap: an attack that comes
-- just before a beat that is due fires the beat with it (the band plays
-- with the player, not a moment after).

local Tm = {}

Tm.MIN_P, Tm.MAX_P = 0.25, 1.6     -- 240 to 37.5 bpm

local function clamp(x, a, b) return math.min(math.max(x, a), b) end

function Tm.new(period)
  return { p = period or 0.6, last = nil, next = nil, c = 0, trend = 0, acc = 0, n = 0, nb = 0 }
end

-- the focus of attention
function Tm.focus(phi, gamma)
  local x = gamma * (math.cos(2 * math.pi * phi) - 1)
  local ch = (math.exp(x) + math.exp(-x)) / 2
  return 1 / (ch * ch)
end

-- the beat at t, period p
function Tm.start(o, t, p, c)
  o.p = clamp(p or o.p, Tm.MIN_P, Tm.MAX_P)
  o.last = t
  o.next = t + o.p
  o.trend, o.acc = 0, 0
  o.c = c or o.c
  o.nb, o.on_idx, o.on_t = 0, nil, nil
end

-- the tempo was set from outside: what the period learnt from the attacks
-- before is forgotten
function Tm.reset(o)
  o.trend, o.acc = 0, 0
  o.on_idx, o.on_t = nil, nil
end

-- the phase of time t against the nearest beat (-0.5..0.5), and whether
-- that beat is the last one or the next one
function Tm.phase(o, t)
  if not o.last then return 0, "next" end
  local a = (t - o.last) / o.p
  if a < 0.5 then return a, "last" end
  return (t - o.next) / o.p, "next"
end

-- where t falls, in beats since the last beat (0..1 between beats)
function Tm.pos(o, t)
  if not o.last then return 0 end
  return (t - o.last) / o.p
end

-- an attack at t, weighing w (0..1); follow (0..1): how readily the
-- band moves with the player. Returns its phase. (phi: the phase it came
-- at, when the beat has already been moved to it; then only the period
-- learns from it.)
function Tm.attack(o, t, w, follow, phi, period_only)
  if not o.last then return 0 end
  follow = follow or 0.6
  phi = phi or Tm.phase(o, t)
  local gamma = 0.5 + 1.0 * o.c
  local g = Tm.focus(phi, gamma)
  local F = g * math.sin(2 * math.pi * phi) / (2 * math.pi)
  local eta_phi = clamp((0.3 + 0.7 * w) * (0.55 + 0.75 * follow), 0, 1)
  local eta_p = (0.04 + 0.2 * w) * (0.4 + 0.9 * follow) * (1 - 0.3 * o.c)
  if not period_only then o.next = o.next + eta_phi * F * o.p end
  local dp = eta_p * F * o.p
  -- the time since the last attack on a beat, over the beats between (an
  -- attack a little early may be an anticipation; one late, a ritardando)
  if phi > -0.15 and phi < 0.3 and w >= 0.28 then
    local idx = (phi >= 0 or period_only) and o.nb or (o.nb + 1)
    if o.on_idx and idx > o.on_idx and idx - o.on_idx <= 4 then
      local pm = (t - o.on_t) / (idx - o.on_idx)
      if pm > 0.7 * o.p and pm < 1.45 * o.p then
        dp = dp + (0.15 + 0.4 * follow) * math.min(1, w * 1.2) * (pm - o.p)
      end
    end
    if not o.on_idx or idx > o.on_idx then o.on_idx, o.on_t = idx, t end
  end
  o.p = clamp(o.p + dp, Tm.MIN_P, Tm.MAX_P)
  o.acc = o.acc + dp
  -- the confidence: what the attacks that mean a beat say of it (an
  -- off-beat attack says nothing either way)
  if math.abs(phi) < 0.25 and w >= 0.5 then
    local a = math.exp(-(phi / 0.07) ^ 2)
    o.c = o.c + 0.22 * w * (a - o.c)
  end
  o.n = o.n + 1
  return phi
end

-- the beat fires at t: the drift carries on, the next beat is predicted
function Tm.fire(o, t)
  o.trend = 0.85 * o.trend + 0.3 * o.acc
  o.acc = 0
  o.trend = clamp(o.trend, -0.04 * o.p, 0.04 * o.p)
  o.p = clamp(o.p + 0.6 * o.trend, Tm.MIN_P, Tm.MAX_P)
  o.last = t
  o.next = t + o.p
  o.nb = (o.nb or 0) + 1
end

-- the tempo from the first two attacks: the gap is 1/2, 1, 2, 3 or 4
-- beats, whichever puts the beat nearest the period the band expects
function Tm.guess(gap, prior)
  local best, bk = nil, 1
  for _, k in ipairs({ 0.5, 1, 2, 3, 4 }) do
    local p = gap / k
    if p >= 0.3 and p <= 1.3 then
      local d = math.abs(math.log(p / prior))
      if not best or d < best then best, bk = d, k end
    end
  end
  if not best then return clamp(gap, 0.3, 1.3), 1 end
  return gap / bk, bk
end

-- the trend as a word: "accel", "rit" or nil
function Tm.drift(o)
  local r = o.trend / o.p
  if r < -0.006 then return "accel" end
  if r > 0.006 then return "rit" end
  return nil
end

function Tm.bpm(o) return 60 / o.p end

return Tm
