-- the walking bass: a note a beat, from this chord to the next.
--
-- The way bass players are taught to walk: the root on the beat a chord
-- starts (or the note the pianist puts in the bass), chord tones or steps
-- of the chord's scale on the beats between, and on the last beat before
-- the change an approach to the next root: a semitone below or above it,
-- its fifth (a dominant approach), or a step of the scale. The line aims
-- at the approach from where it starts, without leaping or repeating
-- itself, and keeps to the instrument's register (E1 to D3). Each beat the
-- plan is drawn again for the beats that are left: if the chord changes
-- where it was not expected, or the band guesses the next chord again,
-- the line bends to it.

local W = {}

W.LO, W.HI = 28, 50          -- E1 .. D3
local ROOT_HI = 45           -- a root is played no higher than A2

local function in_set(set, x)
  for _, v in ipairs(set) do if v == x then return true end end
  return false
end

-- the pitch of pitch class pc nearest to `near`, within lo..hi
local function nearest(pc, near, lo, hi)
  local best, bd = nil, math.huge
  for m = lo, hi do
    if m % 12 == pc then
      local d = math.abs(m - near)
      if d < bd then best, bd = m, d end
    end
  end
  return best
end

-- ctx: chord, next (chords of lib/chords), left (the beats until the
-- change, this one included), first (this beat starts the chord), last
-- (the note before, or nil), beat (this beat in the bar, 1-4), two (the
-- band plays in two: one slot a half note), rnd (a function 0..1),
-- Ch (lib/chords). Returns the notes, and the target (the next root).
function W.plan(ctx)
  local Ch, rnd = ctx.Ch, ctx.rnd or math.random
  local c = ctx.chord
  local tones = Ch.TONES[c.class] or Ch.TONES.maj7
  local scale = Ch.SCALES[c.class] or Ch.SCALES.maj7
  local left = math.max(1, ctx.left or 1)
  local last = ctx.last or 36
  local bpc = c.bass or c.root
  -- where the line starts
  local s
  if ctx.first then
    s = nearest(bpc, last, W.LO, ROOT_HI)
  else
    local best, bs = nil, -math.huge
    for m = W.LO, W.HI do
      local iv = (m - c.root) % 12
      if in_set(tones, iv) and m ~= last then
        local sc = -math.abs(m - last) + rnd() * 2
        if math.abs(m - last) > 7 then sc = sc - 4 end
        if sc > bs then best, bs = m, sc end
      end
    end
    s = best or nearest(bpc, last, W.LO, ROOT_HI)
  end
  -- where it goes: the next root, above or below as the line has room
  local n = ctx.next or c
  local tpc = n.bass or n.root
  local up = nearest(tpc, s + 6, W.LO, 45)
  local down = nearest(tpc, s - 6, W.LO, 45)
  local target
  if up and down then
    if s >= 38 then target = (math.abs(down - s) <= 9) and down or up
    else target = (math.abs(up - s) <= 9) and up or down end
  else
    target = up or down or s
  end
  if math.abs(target - s) > 9 then target = nearest(tpc, s, W.LO, 45) or target end
  local notes = { s }
  if left == 1 then
    if not ctx.first then
      local a1 = target + ((s > target) and 1 or -1)
      if a1 < W.LO or a1 > W.HI then a1 = 2 * target - a1 end
      notes[1] = a1
    end
    return notes, target
  end
  -- the approach, on the last beat before the change
  local prev_guess = s
  local choices = {}
  -- the dominant approach: the target's fifth, above or below, whichever
  -- the line reaches more easily
  local dom = target + 7
  if dom > W.HI or (target - 5 >= W.LO and math.abs(target - 5 - s) < math.abs(dom - s)) then dom = target - 5 end
  local function add(m, w)
    if m and m >= W.LO and m <= W.HI and m ~= target then choices[#choices + 1] = { m, w } end
  end
  if ctx.two then
    add(dom, 1.0)
    for _, iv in ipairs(tones) do add(nearest((c.root + iv) % 12, target, target - 5, target + 5), 0.5) end
  else
    add(target - 1, 1.2)
    add(target + 1, 0.9)
    add(dom, 0.7)
    -- a step of this chord's scale next to the target
    for _, iv in ipairs(scale) do
      local m = nearest((c.root + iv) % 12, target, target - 2, target + 2)
      if m and m ~= target then add(m, 0.5) end
    end
  end
  local tot = 0
  for _, ch in ipairs(choices) do
    if left == 2 and ch[1] == s then ch[2] = 0 end
    tot = tot + ch[2]
  end
  local a = target - 1
  if tot > 0 then
    local x = rnd() * tot
    for _, ch in ipairs(choices) do
      x = x - ch[2]
      if x <= 0 then a = ch[1]; break end
    end
  end
  -- the beats between: from the start towards the approach
  for i = 2, left - 1 do
    local f = (i - 1) / (left - 1)
    local ideal = s + (a - s) * f
    local prev = notes[i - 1]
    local beat = ((ctx.beat or 1) - 1 + (i - 1) * (ctx.two and 2 or 1)) % 4 + 1
    local best, bs = nil, -math.huge
    for m = W.LO, W.HI do
      local iv = (m - c.root) % 12
      if in_set(scale, iv) or in_set(tones, iv) then
        local sc = -0.6 * math.abs(m - ideal)
        local tone = in_set(tones, iv)
        if tone then sc = sc + 1.2 end
        if tone and beat == 3 then sc = sc + 0.6 end
        if m == prev then sc = sc - 3 end
        if math.abs(m - prev) > 7 then sc = sc - 2 end
        if i == left - 1 and m == a then sc = sc - 2 end
        sc = sc + rnd() * 0.9
        if sc > bs then best, bs = m, sc end
      end
    end
    notes[i] = best or prev
    prev_guess = notes[i]
  end
  if a == notes[left - 1] then
    local dd = (a < target) and -1 or 1
    if a + dd < W.LO or a + dd > W.HI then dd = -dd end
    a = a + dd
  end
  notes[left] = a
  return notes, target, prev_guess
end

return W
