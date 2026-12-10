-- the drummer, with brushes: what each beat gets.
--
-- The left hand sweeps the head without stopping: one arc every two beats,
-- one way then back (a stroke speeds up to the middle and slows, so it
-- swells and fades). The right hand taps: on 2 and 4 always (pressed flat
-- when the player plays louder: a slap), lighter on 1 and 3, and the
-- skip just before 3 and 1 (the swung eighth of the ride pattern) as the
-- music gets going; on the ride cymbal instead when it is loud. The feet:
-- a feathered kick on every beat, barely heard (on 1 and 3 in two), the
-- hi-hat closed on 2 and 4. At the end of every fourth bar a short,
-- quick sweep leads into the next. In two (a ballad) only the sweeps, the
-- taps on 2 and 4, the kick on 1 and 3.
--
-- Everything follows e, the player's loudness lately (0..1).

local Br = {}

Br.SWEEP, Br.TAP, Br.KICK, Br.HAT, Br.RIDE = 0, 1, 2, 3, 4

-- ctx: beat (1-4), bar, e, two, ride (1 off, 2 when loud, 3 always),
-- swing (where the skip falls in the beat, 0.5-0.75), rnd.
-- Returns { at (beats after this one), kind, vel, dur (beats), pan, var }
function Br.beat(ctx)
  local ev = {}
  local e, b = ctx.e or 0.5, ctx.beat or 1
  local rnd = ctx.rnd or math.random
  local function add(at, kind, vel, dur, pan, var)
    ev[#ev + 1] = { at = at, kind = kind, vel = vel, dur = dur, pan = pan or 0, var = var or 0 }
  end
  local ride = (ctx.ride == 3) or (ctx.ride == 2 and e > 0.72)
  local hand = ride and Br.RIDE or Br.TAP
  -- the left hand
  if b == 1 or b == 3 then
    add(0, Br.SWEEP, 0.35 + 0.45 * e, 1.96, (b == 1) and 1 or -1, 0.3 + 0.5 * e)
  end
  -- the right hand
  if b == 2 or b == 4 then
    add(0, hand, (ctx.two and 0.38 or 0.45) + 0.5 * e, 0.2, 0.12, ride and 0 or util.clamp((e - 0.45) * 2, 0, 1))
    if not ctx.two and e > 0.42 and rnd() < 0.3 + 0.6 * e then
      add(ctx.swing or 0.64, hand, 0.16 + 0.24 * e, 0.1, 0.12, 0)
    end
  elseif not ctx.two and e > 0.3 then
    add(0, hand, 0.18 + 0.22 * e, 0.15, 0.12, 0)
  end
  -- the feet
  if not ctx.two or b == 1 or b == 3 then add(0, Br.KICK, 0.25 + 0.3 * e, 0.3, 0, 0) end
  if (b == 2 or b == 4) and e > 0.25 then add(0, Br.HAT, 0.3 + 0.4 * e, 0.1, 0.35, 0) end
  -- into the next phrase
  if b == 4 and (ctx.bar or 0) % 4 == 0 and e > 0.3 and not ctx.two then
    add(0.5, Br.SWEEP, 0.4 + 0.4 * e, 0.48, -1, 0.9)
  end
  return ev
end

return Br
