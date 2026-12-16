-- the screen: three pages.
--   the trio     the beat's circle (the attacks land on it: gathered at the
--                top when the band is locked to the player), the chord held,
--                and the three musicians along a line of beats: the
--                player's attacks, the bass stepping towards the next chord,
--                the brushes' arcs
--   the changes  the bars as the band heard them, and its guesses ahead
--   the band     how it plays

local Title = include("lib/title")

local V = {}

local function lv(x) return util.clamp(math.floor(x + 0.5), 0, 15) end

local function text(x, y, s, l, align)
  screen.level(lv(l))
  screen.move(x, y)
  if align == "r" then screen.text_right(s)
  elseif align == "c" then screen.text_center(s)
  else screen.text(s) end
end

local function page_dots(page)
  for i = 1, 3 do
    screen.level((i == page) and 12 or 2)
    screen.rect(117 + (i - 1) * 4, 0, 2, 2)
    screen.fill()
  end
end

-- ------------------------------------------------------------------------
-- the musicians, small (lit when they play)

local function icon_piano(x, y, l)
  screen.level(lv(l))
  screen.rect(x, y, 7, 6)
  screen.fill()
  screen.level(0)
  screen.rect(x + 2, y, 1, 3)
  screen.rect(x + 4, y, 1, 3)
  screen.fill()
end

local function icon_bass(x, y, l)
  screen.level(lv(l))
  screen.rect(x + 3, y, 1, 4)          -- the neck
  screen.rect(x + 2, y, 3, 1)          -- the scroll
  screen.rect(x + 1, y + 4, 5, 2)      -- the upper bout
  screen.rect(x + 2, y + 6, 3, 1)      -- the waist
  screen.rect(x, y + 7, 7, 3)          -- the lower bout
  screen.fill()
  screen.level(0)
  screen.rect(x + 3, y + 5, 1, 4)      -- a string, dark against the body
  screen.fill()
end

local function icon_brush(x, y, l)
  screen.level(lv(l))
  screen.move(x + 0.5, y + 6.5)
  screen.line(x + 3.5, y + 3.5)
  screen.stroke()
  for k = 0, 3 do
    screen.move(x + 3.5, y + 3.5)
    screen.line(x + 3.5 + k * 1.2, y + 0.5 - (3 - k) * 0.1)
    screen.stroke()
  end
end

-- ------------------------------------------------------------------------
-- the beat's circle

local CX, CY, R = 15, 15, 9

local function fermata(x, y, l)
  screen.level(lv(l))
  screen.arc(x, y + 2, 6, math.pi, 2 * math.pi)
  screen.stroke()
  screen.rect(x - 1, y, 2, 2)
  screen.fill()
end

local function circle(d, now)
  local playing = d.state == "playing"
  local flash = playing and math.exp(-d.beat_age / 0.09) or 0
  local conf = util.clamp(d.conf or 0, 0, 1)
  -- the ring: dim while it is unsure, bright when locked
  screen.level(lv((playing and (3 + 8 * conf) or 2) + 4 * flash))
  screen.move(CX + R, CY)
  screen.circle(CX, CY, R)
  screen.stroke()
  -- a ripple on each beat
  if playing and d.beat_age < 0.25 then
    local a = d.beat_age / 0.25
    screen.level(lv(7 * (1 - a)))
    screen.move(CX + R + 1 + a * 5, CY)
    screen.circle(CX, CY, R + 1 + a * 5)
    screen.stroke()
  end
  -- the beat, at the top
  screen.level(lv(6 + 9 * flash))
  screen.rect(CX - 1, CY - R - 3, 2, 2)
  screen.fill()
  -- where the attacks landed: gathered at the top, the band is locked
  for _, m in ipairs(d.marks) do
    local age = now - m.t
    if age < 3 then
      local a = -math.pi / 2 + 2 * math.pi * m.phi
      local r0, r1 = R + 2, R + 2.5 + 3.5 * m.w
      screen.level(lv((2 + 13 * m.w) * (1 - age / 3)))
      screen.move(CX + math.cos(a) * r0, CY + math.sin(a) * r0)
      screen.line(CX + math.cos(a) * r1, CY + math.sin(a) * r1)
      screen.stroke()
    end
  end
  if d.state == "hold" then
    fermata(CX, CY - 2, 12)
    return
  end
  -- the hand, going round once a beat
  if playing and d.phase then
    local a = -math.pi / 2 + 2 * math.pi * d.phase
    local x, y = CX + math.cos(a) * R, CY + math.sin(a) * R
    screen.level(15)
    screen.rect(math.floor(x - 1 + 0.5), math.floor(y - 1 + 0.5), 3, 3)
    screen.fill()
    text(CX, CY + 3, string.format("%d", math.floor(d.bpm + 0.5)), 6 + 6 * conf, "c")
  else
    text(CX, CY + 3, (d.state == "listening") and "..." or "", 6, "c")
  end
  -- the beats of the bar
  for i = 1, 4 do
    local on = playing and i == d.bt
    screen.level(on and lv(9 + 6 * flash) or 2)
    screen.rect(CX - 8 + (i - 1) * 5, 31, 3, 2)
    screen.fill()
  end
end

-- ------------------------------------------------------------------------
-- the chord, as on a lead sheet: the root large, the rest after it

local function chord_width(c, s1, s2)
  local w = Title.cells(c.root) * s1 + s2
  if c.acc ~= "" then w = w + Title.cells((c.acc == "b") and "b" or "#") * s2 + s2 end
  if c.q ~= "" then w = w + Title.cells(c.q) * s2 + s2 end
  if c.bass then w = w + Title.cells("/" .. c.bass) * s2 end
  return w
end

function V.chord(c, x, y, l, dy)
  if not c then return end
  dy = dy or 0
  local s2 = 2
  if chord_width(c, 3, 2) > 127 - x then s2 = 1 end
  local function lvl() return 0, 0, l end
  Title.draw(c.root, x, y + dy, 3, lvl, true)
  local cx = x + Title.cells(c.root) * 3 + s2
  if c.acc ~= "" then
    local a = (c.acc == "b") and "b" or "#"
    Title.draw(a, cx, y + dy, s2, lvl, false)
    cx = cx + Title.cells(a) * s2 + s2
  end
  -- the quality sits on the root's baseline (row 7 of 9)
  local base = y + dy + 7 * 3
  if c.q ~= "" then
    Title.draw(c.q, cx, base - 7 * s2, s2, function() return 0, 0, l * 0.8 end, false)
    cx = cx + Title.cells(c.q) * s2 + s2
  end
  if c.bass then
    Title.draw("/" .. c.bass, cx, base - 7 * s2, s2, function() return 0, 0, l * 0.6 end, false)
  end
end

local function arrow(x, y, l, dotted)
  screen.level(lv(l))
  if dotted then
    for k = 0, 5, 2 do screen.rect(x + k, y, 1, 1) end
    screen.fill()
  else
    screen.move(x, y + 0.5)
    screen.line(x + 6, y + 0.5)
    screen.stroke()
  end
  screen.move(x + 4, y - 1.5)
  screen.line(x + 6.5, y + 0.5)
  screen.line(x + 4, y + 2.5)
  screen.stroke()
end

-- ------------------------------------------------------------------------
-- the line of beats

local NOW_X, PX = 82, 14
local X0 = 10                -- the musicians' place, left of the line
local PY0, PY1 = 37, 43      -- the piano's lane
local BY0, BY1 = 46, 55      -- the bass's
local DY0, DY1 = 57, 63      -- the brushes'

local function xof(d, pos) return NOW_X + (pos - d.now_pos) * PX end
-- the bass's notes on its lane: the span of the notes in view (an octave
-- at least) fills it, so that the line's shape shows
local blo, bspan = 28, 22
local function bass_span(d)
  local lo, hi = 99, 0
  local function see(n) if n then lo = math.min(lo, n); hi = math.max(hi, n) end end
  for _, b in ipairs(d.bass) do if xof(d, b.pos + b.len) >= X0 then see(b.note) end end
  for _, f in ipairs(d.future or {}) do see(f.note) end
  if d.target then see(d.target.note) end
  if hi < lo then lo, hi = 28, 50 end
  local span = math.max(12, hi - lo)
  local mid = (lo + hi) / 2
  -- (it glides there: the lane does not jump when a note leaves the view)
  local tlo = mid - span / 2
  blo = blo + 0.15 * (tlo - blo)
  bspan = bspan + 0.15 * (span - bspan)
end
local function yof_bass(n) return BY1 - util.clamp((n - blo) * (BY1 - BY0) / bspan, 0, BY1 - BY0) end

local function dotted_h(x0, x1, y)
  for x = math.floor(x0), math.floor(x1), 2 do
    if x >= X0 and x <= 127 then screen.rect(x, y, 1, 1) end
  end
  screen.fill()
end

local function timeline(d, now)
  local playing = d.state == "playing"
  -- the beats and the bar lines
  local first = math.floor(d.now_pos - (NOW_X - X0) / PX)
  local last = math.ceil(d.now_pos + (128 - NOW_X) / PX)
  local bars = {}
  screen.level(1)
  for p = first, last do
    local x = math.floor(xof(d, p) + 0.5)
    if x >= X0 and x <= 127 then
      local downbeat = ((d.bar_bt - 1 + (p - d.B)) % 4) == 0
      if downbeat and d.B > 0 then
        bars[#bars + 1] = { x, p }
      else
        for y = 37, 63, 3 do screen.rect(x, y, 1, 1) end
      end
    end
  end
  screen.fill()
  for _, b in ipairs(bars) do
    screen.level(b[2] <= d.now_pos and 3 or 2)
    screen.rect(b[1], 36, 1, 28)
    screen.fill()
  end
  -- now
  screen.level(playing and 6 or 3)
  screen.move(NOW_X - 2, 35)
  screen.line(NOW_X + 3, 35)
  screen.line(NOW_X + 0.5, 37.5)
  screen.close()
  screen.fill()
  -- the player's attacks
  for _, a in ipairs(d.att) do
    if a.pos then
      local x = math.floor(xof(d, a.pos) + 0.5)
      if x >= X0 and x <= 127 then
        local h = 2 + math.floor(4 * a.w + 0.5)
        local fresh = math.exp(-(now - a.t) / 0.15)
        screen.level(lv(5 + 6 * a.v + 4 * fresh))
        screen.rect(x, PY1 - h + 1, (a.n >= 3) and 2 or 1, h)
        screen.fill()
      end
    end
  end
  if #d.held > 0 and playing then
    screen.level(3)
    local la = d.att[#d.att]
    local x0 = la and la.pos and xof(d, la.pos) or NOW_X - 10
    screen.rect(math.max(X0, math.floor(x0 + 2)), PY1 + 1, math.max(1, NOW_X - math.floor(x0 + 2)), 1)
    screen.fill()
  end
  -- the bass: steps, and the steps to come towards the next chord
  bass_span(d)
  local px, py
  for i, b in ipairs(d.bass) do
    local x0, x1 = xof(d, b.pos), xof(d, b.pos + b.len) - 2
    local y = math.floor(yof_bass(b.note) + 0.5)
    if x1 >= X0 and x0 <= 127 then
      local fresh = (i == #d.bass) and math.exp(-(d.lit.bass) / 0.15) or 0
      if px and math.abs(px - x0) < PX * 0.6 then
        screen.level(4)
        screen.rect(math.floor(x0 + 0.5), math.min(py, y), 1, math.abs(py - y) + 1)
        screen.fill()
      end
      screen.level(lv(((i == #d.bass) and 11 or 7) + 4 * fresh))
      local a = math.max(X0, math.floor(x0 + 0.5))
      local w = math.max(1, math.floor(x1 + 0.5) - a + 1)
      screen.rect(a, y, w, 2)
      screen.fill()
    end
    px, py = xof(d, b.pos + b.len), y
  end
  if d.future then
    local ly = py
    for _, f in ipairs(d.future) do
      local x = xof(d, f.pos)
      local y = math.floor(yof_bass(f.note) + 0.5)
      screen.level(3)
      dotted_h(x, x + PX - 3, y)
      ly = y
    end
    if d.target then
      local x = math.floor(xof(d, d.target.pos) + 0.5)
      local y = math.floor(yof_bass(d.target.note) + 0.5)
      if x <= 124 then
        local pulse = 0.5 + 0.5 * math.cos(now * 6)
        screen.level(lv(6 + 6 * pulse))
        screen.rect(x + 0.5, y - 0.5, 3, 3)
        screen.stroke()
      end
    end
  end
  -- the brushes: each sweep an arc, the brush at its tip; taps, feet
  for _, b in ipairs(d.brush) do
    local x0 = xof(d, b.pos)
    if b.kind == 0 then
      local x1 = xof(d, b.pos + b.dur)
      if x1 >= X0 and x0 <= 127 then
        local upto = util.clamp((d.now_pos - b.pos) / b.dur, 0, 1)
        local n = 10
        local prevx, prevy
        local drawn = false
        screen.level(lv(3 + 6 * b.vel))
        for k = 0, n do
          local u = k / n
          if u > upto + 1e-6 then break end
          local x = x0 + (x1 - x0) * u
          local y = DY1 - 0.5 - (DY1 - DY0 - 1) * math.sin(math.pi * u)
          if prevx and x >= X0 then
            if not drawn then screen.move(math.max(prevx, X0), prevy); drawn = true end
            screen.line(x, y)
          end
          prevx, prevy = x, y
        end
        if drawn then screen.stroke() end
        if upto < 1 and prevx and prevx >= X0 then
          screen.level(15)
          screen.rect(math.floor(prevx), math.floor(prevy) - 1, 2, 2)
          screen.fill()
        end
      end
    else
      local x = math.floor(x0 + 0.5)
      if x >= X0 and x <= 127 and b.pos <= d.now_pos + 0.05 then
        if b.kind == 1 or b.kind == 4 then
          screen.level(lv(4 + 9 * b.vel))
          screen.rect(x, DY1 - 3, 1, 4)
          screen.fill()
        elseif b.kind == 2 then
          screen.level(lv(2 + 5 * b.vel))
          screen.rect(x, DY1, 2, 1)
          screen.fill()
        elseif b.kind == 3 then
          screen.level(lv(2 + 5 * b.vel))
          screen.rect(x, DY0, 1, 1)
          screen.fill()
        end
      end
    end
  end
  -- the musicians, at the left
  screen.level(0)
  screen.rect(0, 36, X0, 28)
  screen.fill()
  icon_piano(0, PY0, 4 + 11 * math.exp(-d.lit.piano / 0.12))
  icon_bass(0, BY0 - 1, d.band_in and (4 + 11 * math.exp(-d.lit.bass / 0.12)) or 1)
  icon_brush(0, DY0, d.band_in and (4 + 11 * math.exp(-d.lit.brush / 0.12)) or 1)
end

-- ------------------------------------------------------------------------
-- the trio

local STATE_WORD = { waiting = "", listening = "listening", hold = "fermata", rest = "waiting for you" }

function V.trio(d, now)
  page_dots(1)
  circle(d, now)
  if d.chord then
    V.chord(d.chord, 34, 3, 15, 0)
  elseif not d.demo then
    -- the first moment: what to do
    local w = math.sin(now * 2.5) * 0.5 + 0.5
    text(34, 13, "play a chord", 9 + 3 * w)
    text(34, 24, "K2: the demo pianist", 5)
  end
  -- what the band expects next
  if d.guess and d.state ~= "waiting" then
    -- (a dotted arrow: guessed by the fifths; a plain one: learnt; it
    -- flashes when the chord the band saw coming has come)
    local l = (d.guess_src == "learnt") and 9 or 5
    if d.guess_ok then l = 15 end
    arrow(35, 29, l, d.guess_src == "fifths")
    text(45, 32, d.guess.name, (d.guess_src == "learnt") and 10 or 6)
  end
  local word = STATE_WORD[d.state]
  if d.state == "playing" then
    word = d.drift == "accel" and "accel." or (d.drift == "rit" and "rit." or (d.two and "in two" or ""))
  end
  if not d.band_in then word = "band out" end
  if word and word ~= "" then text(127, 32, word, 4, "r") end
  timeline(d, now)
end

-- ------------------------------------------------------------------------
-- the changes: the bars heard (a lit dot by each chord the band saw
-- coming), this one, and the next ones as the band guesses them

function V.changes(d, now)
  page_dots(2)
  text(0, 6, "changes", 10)
  local tot = d.total or 0
  local s = (tot > 0) and string.format("guessed %d/%d", d.right, tot) or "listening"
  text(113, 6, s, 5, "r")
  -- eight bars: the last ones heard, this one, the guesses after it
  local cells = {}
  local sh = d.sheet or {}
  local cur_i = nil
  for i = math.max(1, #sh - 5), #sh do
    cells[#cells + 1] = { bar = sh[i], past = true }
    if sh[i].n == d.bar then cur_i = #cells end
  end
  if d.ahead then
    for k = 1, 2 do
      if #cells < 8 and d.ahead[k] then cells[#cells + 1] = { guess = d.ahead[k], src = d.ahead_src } end
    end
  end
  for i = 1, 8 do
    local col, row = (i - 1) % 4, (i - 1) // 4
    local x, y = col * 32, 10 + row * 27
    local c = cells[i]
    screen.level(c and 4 or 1)
    screen.rect(x, y, 1, 24)
    screen.fill()
    if c then
      if i == cur_i then
        screen.level(2)
        screen.rect(x + 2, y, 29, 24)
        screen.fill()
        -- the beat in the bar
        for b = 1, 4 do
          screen.level((b == d.bt) and 15 or 4)
          screen.rect(x + 5 + (b - 1) * 6, y + 21, 3, 1)
          screen.fill()
        end
      end
      if c.bar then
        for k, ch in ipairs(c.bar.chords) do
          if k <= 2 then
            local yy = y + 9 + (k - 1) * 9
            local name = ch.name or ""
            local fresh = math.exp(-(now - (ch.t or 0)) / 0.3)
            text(x + 5, yy, name, 11 + 4 * fresh)
            if ch.ok then screen.level(12); screen.rect(x + 2, yy - 4, 2, 2); screen.fill() end
          end
        end
      elseif c.guess then
        text(x + 5, y + 9, c.guess.name, (c.src == "learnt") and 6 or 3)
        if c.src ~= "learnt" then text(x + 5, y + 18, "?", 2) end
      end
    end
  end
end

-- ------------------------------------------------------------------------
-- the band

function V.band(d, now)
  page_dots(3)
  text(0, 6, "the band", 10)
  for i, f in ipairs(d.fields) do
    local y = 7 + i * 7
    if i == d.focus then
      screen.level(2)
      screen.rect(0, y - 6, 128, 7)
      screen.fill()
    end
    text(2, y, f.label, (i == d.focus) and 15 or 4)
    text(126, y, f.value, (i == d.focus) and 15 or 9, "r")
  end
end

-- ------------------------------------------------------------------------

function V.message(s)
  local a, b = s, nil
  if screen.text_extents(s) > 112 then
    -- two lines, parted at the space nearest the middle
    local at
    for i in s:gmatch("() ") do
      if not at or math.abs(i - #s / 2) < math.abs(at - #s / 2) then at = i end
    end
    if at then a, b = s:sub(1, at - 1), s:sub(at + 1) end
  end
  local w = math.min(124, math.max(screen.text_extents(a), b and screen.text_extents(b) or 0) + 12)
  local h = b and 24 or 15
  local x = math.floor(64 - w / 2)
  screen.level(0)
  screen.rect(x, 23, w, h)
  screen.fill()
  screen.level(8)
  screen.rect(x + 0.5, 23.5, w - 1, h - 1)
  screen.stroke()
  text(64, 33, a, 15, "c")
  if b then text(64, 42, b, 15, "c") end
end

function V.draw(d, now)
  screen.clear()
  screen.font_face(1)
  screen.font_size(8)
  screen.line_width(1)
  if d.page == 1 then V.trio(d, now)
  elseif d.page == 2 then V.changes(d, now)
  else V.band(d, now) end
  if d.msg then V.message(d.msg) end
  screen.update()
end

return V
