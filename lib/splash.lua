-- the opening: a keyboard at the bottom strikes four chords, out of time
-- and hurrying; waves rise from it. A bass on the left and a snare drum on
-- the right hear them. The title gathers: "t" from the keyboard, "r" from
-- the bass, "i" from the drum, and the "o" is the band's beat, a hand
-- going round it: late at the first chords, it catches up, and from the
-- fourth on it is at the top as each chord falls. Then the three play
-- together on that beat. Silent; any key skips it.

local Title = include("lib/title")

local S = {}

S.DUR = 3.3
local WORD = "trio"
local SC = 3
local TY = 6
local STRIKES = { 0.35, 0.95, 1.45, 1.85 }   -- the player, hurrying
local LATE = { 0.34, 0.18, 0.07, 0 }         -- how far behind the band's hand is
local P = 0.4                                -- then the beat, locked
local CHORDS = { { 0, 4, 9 }, { 2, 6, 10 }, { 1, 5, 8 }, { 3, 7, 11 } }

local function lv(x) return util.clamp(math.floor(x + 0.5), 0, 15) end
local function ease(x) x = util.clamp(x, 0, 1); return 1 - (1 - x) ^ 3 end

local x0, offs, OX, OY, OR
local function layout()
  if x0 then return end
  x0 = math.floor(64 - Title.cells(WORD) * SC / 2)
  offs = Title.offsets(WORD, SC)
  -- the "o": its body is rows 2 to 6, columns 0 to 4
  OX = x0 + offs[4] + 2.5 * SC
  OY = TY + 4.5 * SC
  OR = 2.5 * SC
end

-- the band's hand: where it is in its turn (0 the top)
local function hand(t)
  if t < STRIKES[1] then return nil end
  if t >= STRIKES[4] then return (t - STRIKES[4]) / P end
  for k = 1, 3 do
    if t < STRIKES[k + 1] then
      local u = (t - STRIKES[k]) / (STRIKES[k + 1] - STRIKES[k])
      return -LATE[k] + u * (1 + LATE[k] - LATE[k + 1])
    end
  end
end

-- the beats after the lock
local function pulse(t)
  if t < STRIKES[4] then return 0 end
  local a = (t - STRIKES[4]) % P
  return math.exp(-a / 0.08)
end

local function strike_age(t)
  local best
  for k, s in ipairs(STRIKES) do if t >= s then best = { k = k, a = t - s } end end
  if t >= STRIKES[4] + P then
    local n = math.floor((t - STRIKES[4]) / P)
    best = { k = 4 + n, a = (t - STRIKES[4]) - n * P }
  end
  return best
end

local function ellipse(cx, cy, rx, ry, a0, a1, n)
  n = n or 16
  for i = 0, n do
    local a = a0 + (a1 - a0) * i / n
    local x, y = cx + math.cos(a) * rx, cy + math.sin(a) * ry
    if i == 0 then screen.move(x, y) else screen.line(x, y) end
  end
end

-- the bass: scroll, neck, body; its string shakes when it plays
local function bass(l, shake, t)
  local cx = 13
  screen.level(lv(l * 0.7))
  screen.move(cx + 2, 8)
  screen.circle(cx, 8, 2)
  screen.stroke()
  screen.level(lv(l * 0.8))
  screen.move(cx - 1, 10)
  screen.line(cx - 1, 31)
  screen.move(cx + 1, 10)
  screen.line(cx + 1, 31)
  screen.stroke()
  screen.level(lv(l))
  ellipse(cx, 37, 7, 6, math.pi * 1.15, math.pi * 1.85)
  screen.stroke()
  ellipse(cx - 1.5, 37, 5.5, 6, math.pi * 0.85, math.pi * 1.15)
  ellipse(cx + 1.5, 37, 5.5, 6, -math.pi * 0.15, math.pi * 0.15)
  screen.stroke()
  ellipse(cx, 47, 9, 8, -math.pi * 0.2, math.pi * 1.2, 20)
  screen.stroke()
  -- the waist
  screen.move(cx - 7, 41)
  screen.line(cx - 6, 43)
  screen.line(cx - 8.5, 45)
  screen.move(cx + 7, 41)
  screen.line(cx + 6, 43)
  screen.line(cx + 8.5, 45)
  screen.stroke()
  -- f-holes and the bridge
  screen.level(lv(l * 0.5))
  screen.move(cx - 4, 41)
  screen.line(cx - 4, 46)
  screen.move(cx + 4, 41)
  screen.line(cx + 4, 46)
  screen.move(cx - 3, 48)
  screen.line(cx + 3, 48)
  screen.stroke()
  -- the strings, shaking
  screen.level(lv(l * 0.9))
  for k = -1, 1, 2 do
    local sx = cx + k * 0.5
    screen.move(sx, 10)
    for i = 1, 8 do
      local y = 10 + i * 5
      local u = i / 8
      local dx = shake * 1.6 * math.sin(math.pi * u) * math.sin(t * 90 + k)
      screen.line(sx + dx, y)
    end
    screen.stroke()
  end
end

-- the snare drum, and the brush drawing its arc on the head
local function drum(l, sweep, t)
  local cx, cy = 114, 42
  screen.level(lv(l))
  ellipse(cx, cy, 10, 3, 0, 2 * math.pi, 20)
  screen.stroke()
  screen.level(lv(l * 0.7))
  screen.move(cx - 10, cy)
  screen.line(cx - 10, cy + 8)
  screen.move(cx + 10, cy)
  screen.line(cx + 10, cy + 8)
  screen.stroke()
  ellipse(cx, cy + 8, 10, 3, 0, math.pi, 10)
  screen.stroke()
  -- the stand
  screen.level(lv(l * 0.4))
  screen.move(cx, cy + 11)
  screen.line(cx, 58)
  screen.move(cx - 6, 62)
  screen.line(cx, 58)
  screen.line(cx + 6, 62)
  screen.stroke()
  -- the sweep: an arc across the head, the brush at its tip
  if sweep then
    local a0 = math.pi * 0.9
    local a1 = a0 + sweep.u * math.pi * 1.1 * sweep.dir
    screen.level(lv(l * 0.9 * sweep.fade))
    ellipse(cx, cy, 6.5, 1.8, a0, a1, 12)
    screen.stroke()
    local bx, by = cx + math.cos(a1) * 6.5, cy + math.sin(a1) * 1.8
    screen.level(lv(15 * sweep.fade))
    screen.move(bx, by)
    screen.line(bx + 4, by - 11)
    screen.stroke()
    for k = -1, 1 do
      screen.move(bx, by)
      screen.line(bx + k * 1.5, by + 2)
    end
    screen.stroke()
  end
end

-- the keyboard: two octaves, the chord's keys struck
local function keyboard(l, lit)
  local kx = 29
  for i = 0, 13 do
    local on = lit and lit[i % 7]
    screen.level(lv(on and 15 or l))
    screen.rect(kx + i * 5, 56, 4, 8)
    screen.fill()
  end
  screen.level(0)
  for i = 0, 13 do
    local w = i % 7
    if w ~= 2 and w ~= 6 then screen.rect(kx + i * 5 + 3, 56, 3, 4) end
  end
  screen.fill()
end

function S.draw(t)
  layout()
  screen.clear()
  screen.line_width(1)
  local fade = 1
  if t > S.DUR - 0.35 then fade = util.clamp((S.DUR - t) / 0.35, 0, 1) end
  local p = pulse(t)
  local st = strike_age(t)
  -- the keyboard fades away before the line under the title
  local kb = util.clamp((t - 0.05) / 0.3, 0, 1) * util.clamp((2.3 - t) / 0.3, 0, 1)
  -- the waves from the keyboard (the player's four chords)
  for k, s in ipairs(STRIKES) do
    local a = t - s
    if a >= 0 and a < 0.8 then
      local r = 6 + a * 70
      screen.level(lv(7 * (1 - a / 0.8) * fade))
      screen.arc(64, 60, r, math.pi * 1.05, math.pi * 1.95)
      screen.stroke()
    end
  end
  if kb > 0 then
    local lit
    if st and st.a < 0.18 then
      local ch = CHORDS[(st.k - 1) % 4 + 1]
      lit = { [ch[1] % 7] = true, [ch[2] % 7] = true, [ch[3] % 7] = true }
    end
    keyboard(5 * kb * fade, lit)
  end
  -- the bass and the drum: they hear, then play on the beat
  local appear = util.clamp((t - 0.4) / 0.4, 0, 1)
  if appear > 0 then
    local shake = 0
    if t >= STRIKES[3] then
      local a = t - STRIKES[3]
      if t >= STRIKES[4] then a = (t - STRIKES[4]) % P end
      shake = math.exp(-a / 0.12)
    end
    bass((4 + 8 * appear + 3 * shake) * fade, shake, t)
    local sweep
    if t >= STRIKES[4] then
      local n = math.floor((t - STRIKES[4]) / P)
      local u = ((t - STRIKES[4]) % P) / P
      sweep = { u = u, dir = (n % 2 == 0) and 1 or -1, fade = 1 }
    end
    drum((4 + 8 * appear + 3 * p) * fade, sweep, t)
  end
  -- the title: t from the keyboard, r from the bass, i from the drum
  local FROM = { { 64, 58 }, { 14, 30 }, { 114, 40 } }
  for i = 1, 3 do
    local s = STRIKES[i + 1]
    local a = t - s
    if a >= 0 then
      local e = ease(a / 0.3)
      local tx, ty = x0 + offs[i], TY
      local fx, fy = FROM[i][1] - 6, FROM[i][2] - 12
      local x = fx + (tx - fx) * e
      local y = fy + (ty - fy) * e - math.sin(e * math.pi) * 8
      local land = (a > 0.3) and math.exp(-(a - 0.3) / 0.1) or 0
      local sz = (e < 0.5) and 2 or 3
      local l = ((a < 0.3) and 15 or (11 + 4 * land + 3 * p)) * fade
      local ch = WORD:sub(i, i)
      if sz == 3 then
        Title.draw(ch, x, y + p, sz, function() return 0, 0, l end, true)
      else
        Title.draw(ch, x + 2, y + 2, sz, function() return 0, 0, l end, false)
      end
    end
  end
  -- the "o": the band's beat, its hand catching up with the chords
  local h = hand(t)
  if h then
    local come = util.clamp((t - STRIKES[1]) / 0.25, 0, 1)
    local near = 0
    if st then near = math.exp(-st.a / 0.1) end
    screen.level(lv((6 + 6 * come + 3 * p) * fade))
    screen.move(OX + OR, OY)
    screen.circle(OX, OY, OR)
    screen.stroke()
    screen.move(OX + OR - 1, OY)
    screen.circle(OX, OY, OR - 1)
    screen.stroke()
    -- the beat at the top, and where each chord fell on the circle
    for k, s in ipairs(STRIKES) do
      if t >= s then
        local age = t - s
        local an = -math.pi / 2 - 2 * math.pi * LATE[k]
        screen.level(lv(12 * math.max(0.25, 1 - age / 1.5) * fade))
        screen.move(OX + math.cos(an) * (OR + 2), OY + math.sin(an) * (OR + 2))
        screen.line(OX + math.cos(an) * (OR + 5), OY + math.sin(an) * (OR + 5))
        screen.stroke()
      end
    end
    local an = -math.pi / 2 + 2 * math.pi * h
    screen.level(lv(15 * fade))
    screen.rect(math.floor(OX + math.cos(an) * OR - 1 + 0.5), math.floor(OY + math.sin(an) * OR - 1 + 0.5), 3, 3)
    screen.fill()
  end
  -- the line under it
  if t > 2.35 then
    local a = util.clamp((t - 2.35) / 0.4, 0, 1)
    screen.font_face(1)
    screen.font_size(8)
    screen.level(lv(7 * a * fade))
    -- between the bass and the drum
    screen.move(64, 52)
    screen.text_center("you are")
    screen.move(64, 61)
    screen.text_center("the metronome")
  end
  screen.update()
end

return S
