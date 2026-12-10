-- the chords: which one the player holds, and which one comes next.
--
-- RECOGNITION. The held notes are folded onto the twelve pitch classes and
-- matched against chord templates on every root (pitch-class templates,
-- after Fujishima 1999): each tone of the template that is held counts
-- (the root and the third most, the seventh nearly as much, the fifth
-- little: it is often left out), each one missing costs (the root least:
-- pianists leave it to the bassist), each held note foreign to the
-- chord costs (a ninth, an eleventh on a minor chord, a thirteenth on a
-- dominant cost less: they are colours). The lowest note decides between
-- relatives (C E G A is C6 over C, Am7 over A) and names an inversion
-- (C/E). The chord the band expects breaks a tie.
--
-- PREDICTION. The band remembers the changes it has heard: which chord
-- followed which (and which followed which two), in this tune, and also
-- in any key (a ii-V learnt in C is known in F). What it has not heard it
-- guesses round the circle of fifths: a minor seventh goes to the
-- dominant a fifth below, a dominant to the chord a fifth below as the
-- key has it (the key from the notes played, against Krumhansl and
-- Kessler's profiles), the tonic to its relative minor.

local Ch = {}

Ch.NAMES = { "C", "Db", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B" }

-- interval -> weight (how much it says), miss (what its absence costs)
local W = {
  [0] = { 1.0, 0.5 },   -- root
  [3] = { 1.0, 0.8 }, [4] = { 1.0, 0.8 },   -- third
  [7] = { 0.5, 0.1 }, [6] = { 0.9, 0.6 }, [8] = { 0.9, 0.6 },   -- fifths
  [10] = { 0.9, 0.7 }, [11] = { 0.9, 0.7 }, [9] = { 0.9, 0.6 },  -- sevenths, sixth
  [2] = { 0.5, 0.6 }, [5] = { 1.0, 0.8 }, [1] = { 0.6, 0.6 },   -- ninth, fourth (sus), flat nine
}

-- q: the name's suffix; class: what the band hears it as
Ch.TEMPLATES = {
  { q = "", iv = { 0, 4, 7 }, class = "maj7", pref = 0.01 },
  { q = "m", iv = { 0, 3, 7 }, class = "m7", pref = 0.01 },
  { q = "7", iv = { 0, 4, 7, 10 }, class = "7", pref = 0.03 },
  { q = "maj7", iv = { 0, 4, 7, 11 }, class = "maj7", pref = 0.02 },
  { q = "m7", iv = { 0, 3, 7, 10 }, class = "m7", pref = 0.02 },
  { q = "m7b5", iv = { 0, 3, 6, 10 }, class = "m7b5", pref = 0 },
  { q = "dim7", iv = { 0, 3, 6, 9 }, class = "dim7", pref = 0 },
  { q = "6", iv = { 0, 4, 7, 9 }, class = "maj7", pref = 0 },
  { q = "m6", iv = { 0, 3, 7, 9 }, class = "m7", pref = 0 },
  { q = "sus4", iv = { 0, 5, 7 }, class = "sus4", pref = 0 },
  { q = "7sus4", iv = { 0, 5, 7, 10 }, class = "sus4", pref = 0 },
  { q = "9", iv = { 0, 4, 7, 10, 2 }, class = "7", pref = 0 },
  { q = "m9", iv = { 0, 3, 7, 10, 2 }, class = "m7", pref = 0 },
  { q = "maj9", iv = { 0, 4, 7, 11, 2 }, class = "maj7", pref = 0 },
  { q = "7b9", iv = { 0, 4, 7, 10, 1 }, class = "7", pref = 0 },
  { q = "+", iv = { 0, 4, 8 }, class = "aug", pref = 0 },
  { q = "mmaj7", iv = { 0, 3, 7, 11 }, class = "mmaj7", pref = 0 },
}
local BY_Q = {}
for _, t in ipairs(Ch.TEMPLATES) do BY_Q[t.q] = t end
Ch.BY_Q = BY_Q

-- the colours each class takes without a cost (beyond its template)
local COLOURS = {
  maj7 = { [2] = true, [9] = true, [6] = true }, m7 = { [2] = true, [5] = true },
  ["7"] = { [2] = true, [9] = true, [1] = true, [3] = true, [8] = true, [6] = true },
  m7b5 = { [5] = true, [8] = true }, dim7 = { [2] = true, [11] = true }, sus4 = { [2] = true, [9] = true },
  aug = { [10] = true }, mmaj7 = { [2] = true, [9] = true },
}

-- the class's chord tones (for the bass) and its scale
Ch.TONES = {
  maj7 = { 0, 4, 7, 11 }, m7 = { 0, 3, 7, 10 }, ["7"] = { 0, 4, 7, 10 }, m7b5 = { 0, 3, 6, 10 },
  dim7 = { 0, 3, 6, 9 }, sus4 = { 0, 5, 7, 10 }, aug = { 0, 4, 8, 10 }, mmaj7 = { 0, 3, 7, 11 },
}
Ch.SCALES = {
  maj7 = { 0, 2, 4, 5, 7, 9, 11 }, m7 = { 0, 2, 3, 5, 7, 9, 10 }, ["7"] = { 0, 2, 4, 5, 7, 9, 10 },
  m7b5 = { 0, 1, 3, 5, 6, 8, 10 }, dim7 = { 0, 2, 3, 5, 6, 8, 9, 11 }, sus4 = { 0, 2, 4, 5, 7, 9, 10 },
  aug = { 0, 2, 4, 6, 8, 10 }, mmaj7 = { 0, 2, 3, 5, 7, 9, 11 },
}
-- the class's usual name
Ch.CLASS_Q = { maj7 = "maj7", m7 = "m7", ["7"] = "7", m7b5 = "m7b5", dim7 = "dim7", sus4 = "7sus4", aug = "+", mmaj7 = "mmaj7" }

function Ch.make(root, q, bass)
  local t = BY_Q[q] or BY_Q["7"]
  return { root = root % 12, q = t.q, class = t.class, bass = bass and (bass % 12) or nil }
end

function Ch.name(c)
  if not c then return "" end
  local s = Ch.NAMES[c.root + 1] .. c.q
  if c.bass and c.bass ~= c.root then s = s .. "/" .. Ch.NAMES[c.bass + 1] end
  return s
end

-- the chord as the band hears it (for remembering and comparing)
function Ch.id(c)
  if not c then return nil end
  return c.root .. ":" .. c.class
end

function Ch.from_id(id)
  if not id then return nil end
  local r, cl = id:match("^(%d+):(.+)$")
  if not r then return nil end
  return Ch.make(tonumber(r), Ch.CLASS_Q[cl] or "7")
end

-- the score of root r, template t over the held pitch classes
local function score(pcs, lowest, r, t)
  local s, inside = t.pref, {}
  for _, iv in ipairs(t.iv) do
    inside[iv] = true
    local w = W[iv] or { 0.5, 0.3 }
    if pcs[(r + iv) % 12] then s = s + w[1] else s = s - w[2] end
  end
  local col = COLOURS[t.class] or {}
  for pc in pairs(pcs) do
    local iv = (pc - r) % 12
    if not inside[iv] then s = s - (col[iv] and 0.15 or 0.5) end
  end
  if lowest then
    local lv = (lowest - r) % 12
    if lv == 0 then s = s + 0.6 elseif inside[lv] then s = s + 0.1 end
  end
  return s
end

-- notes: a list of MIDI notes held; expect: the chord the band expects
-- (or nil). Returns the chord, its score, and the second best's score.
function Ch.recognize(notes, expect)
  local pcs, n, lowest = {}, 0, nil
  for _, m in ipairs(notes) do
    local pc = m % 12
    if not pcs[pc] then pcs[pc] = true; n = n + 1 end
    if not lowest or m < lowest then lowest = m end
  end
  if n < 2 then return nil, 0, 0 end
  local best, bs, second = nil, -math.huge, -math.huge
  for r = 0, 11 do
    if pcs[r] or n >= 3 then
      for _, t in ipairs(Ch.TEMPLATES) do
        local s = score(pcs, lowest, r, t)
        if expect and expect.root == r and expect.class == t.class then s = s + 0.25 end
        if s > bs then
          second = bs
          best, bs = { root = r, q = t.q, class = t.class }, s
        elseif s > second then
          second = s
        end
      end
    end
  end
  if best and lowest % 12 ~= best.root then
    -- an inversion: the bass on a chord tone
    local t = BY_Q[best.q]
    for _, iv in ipairs(t.iv) do
      if (best.root + iv) % 12 == lowest % 12 then best.bass = lowest % 12 end
    end
  end
  return best, bs, second
end

-- how well a chord fits the notes (for keeping the one held)
function Ch.fit(notes, c)
  if not c then return -math.huge end
  local pcs, lowest = {}, nil
  for _, m in ipairs(notes) do
    pcs[m % 12] = true
    if not lowest or m < lowest then lowest = m end
  end
  return score(pcs, lowest, c.root, BY_Q[c.q])
end

-- ------------------------------------------------------------------------
-- the key: Krumhansl and Kessler's profiles against the notes heard

local KK_MAJ = { 6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88 }
local KK_MIN = { 6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17 }

function Ch.key_new()
  local h = {}
  for i = 0, 11 do h[i] = 0 end
  return { h = h, tonic = 0, minor = false }
end

local function corr(h, prof, k)
  local mh, mp = 0, 0
  for i = 0, 11 do mh = mh + h[i]; mp = mp + prof[i + 1] end
  mh, mp = mh / 12, mp / 12
  local sxy, sxx, syy = 0, 0, 0
  for i = 0, 11 do
    local x, y = h[(i + k) % 12] - mh, prof[i + 1] - mp
    sxy, sxx, syy = sxy + x * y, sxx + x * x, syy + y * y
  end
  if sxx <= 0 then return 0 end
  return sxy / math.sqrt(sxx * syy)
end

-- the notes of an attack heard
function Ch.key_hear(key, notes, vel)
  for i = 0, 11 do key.h[i] = key.h[i] * 0.96 end
  for _, m in ipairs(notes) do key.h[m % 12] = key.h[m % 12] + (vel or 0.7) end
  local best, bt, bm = -2, 0, false
  for k = 0, 11 do
    local a, b = corr(key.h, KK_MAJ, k), corr(key.h, KK_MIN, k)
    if a > best then best, bt, bm = a, k, false end
    if b > best then best, bt, bm = b, k, true end
  end
  key.tonic, key.minor = bt, bm
end

-- the major scale the key lives in (a minor key: its relative major)
function Ch.key_home(key)
  return key.minor and ((key.tonic + 3) % 12) or key.tonic
end

local DIA = { [0] = "maj7", [2] = "m7", [4] = "m7", [5] = "maj7", [7] = "7", [9] = "m7", [11] = "m7b5" }

-- the chord on root r as the key has it (nil: r is not in the key)
function Ch.diatonic(key, r)
  local home = key and Ch.key_home(key) or 0
  local cl = DIA[(r - home) % 12]
  if not cl then return nil end
  return Ch.make(r, Ch.CLASS_Q[cl])
end

-- the next chord round the circle of fifths
function Ch.fifths(c, key)
  if not c then return nil end
  local r5 = (c.root + 5) % 12
  local home = key and Ch.key_home(key) or c.root
  if c.class == "m7" or c.class == "m7b5" then return Ch.make(r5, "7") end
  if c.class == "7" or c.class == "sus4" or c.class == "aug" then return Ch.diatonic(key, r5) or Ch.make(r5, "maj7") end
  if c.class == "dim7" then return Ch.diatonic(key, (c.root + 1) % 12) or Ch.make(c.root + 1, "m7") end
  if c.class == "maj7" then
    if c.root == home then return Ch.make(c.root + 9, "m7") end
    return Ch.make(home + 2, "m7")
  end
  return Ch.make(r5, "maj7")
end

-- ------------------------------------------------------------------------
-- the changes remembered: every change heard, in order, each chord with
-- how many beats it lasted; and counts of what followed what. To guess the
-- next chord, the band looks for the longest stretch of the last changes
-- (chords and lengths) that it has heard before, and takes what came after
-- it then, and when (a variable-order Markov model, the longest context
-- that matches, as in Pachet's Continuator, 2003). A form played twice is
-- known: even the G7 that goes to Em7 in one bar and to Gm7 in another.
-- Without such a stretch: what most often followed this chord, the moves
-- the player likes (from a minor seventh, up a fourth...), the fifths.

function Ch.memory_new()
  return { t1 = {}, t2 = {}, rel = {}, n = 0, hist = {} }
end

local function bump(t, a, b)
  t[a] = t[a] or {}
  t[a][b] = (t[a][b] or 0) + 1
end

-- a change heard: from a (which lasted dur beats) to b (prev: the chord
-- before a, or nil)
function Ch.learn(mem, prev, a, b, dur)
  if not (a and b) then return end
  local ia, ib = Ch.id(a), Ch.id(b)
  if ia == ib then return end
  mem.hist[#mem.hist + 1] = { id = ia, dur = dur or 0 }
  if #mem.hist > 192 then table.remove(mem.hist, 1) end
  bump(mem.t1, ia, ib)
  if prev then bump(mem.t2, Ch.id(prev) .. ">" .. ia, ib) end
  bump(mem.rel, a.class, ((b.root - a.root) % 12) .. ":" .. b.class)
  mem.n = mem.n + 1
end

local function best_of(t)
  if not t then return nil, 0, 0 end
  local best, bc, tot = nil, 0, 0
  for k, c in pairs(t) do
    tot = tot + c
    if c > bc or (c == bc and best and k < best) then best, bc = k, c end
  end
  return best, bc, tot
end

-- the longest stretch of the changes just heard (ending on the chord ia,
-- which has just begun) heard before: what came after it, how long the
-- stretch is, and how many beats ia lasted then
local function recall(mem, ia)
  local h = mem.hist
  local n = #h
  local best, bs, bl
  for i = n - 1, 1, -1 do
    if h[i].id == ia then
      -- the chords must match; the lengths that match too count half
      local L, D = 0, 0
      while L < 12 and i - 1 - L >= 1 and h[i - 1 - L].id == h[n - L].id do
        if h[i - 1 - L].dur == h[n - L].dur then D = D + 1 end
        L = L + 1
      end
      local sc = L + 0.5 * D
      if not bs or sc > bs then best, bs, bl = i, sc, L end
    end
  end
  if best then return h[best + 1].id, bl, h[best].dur end
  return nil, 0, nil
end

-- the next chord after a (prev before it): the chord, where the guess
-- comes from ("learnt", "style" or "fifths"), how sure (the length of the
-- stretch recalled, or how often the change was heard), and how many beats
-- a should last (when the stretch says so)
function Ch.predict(mem, prev, a, key)
  if not a then return nil, nil, 0 end
  local ia = Ch.id(a)
  local rid, L, dur = recall(mem, ia)
  if rid and L >= 1 then return Ch.from_id(rid), "learnt", L, dur end
  if prev then
    local b, c, tot = best_of(mem.t2[Ch.id(prev) .. ">" .. ia])
    if b and c >= 1 and c / tot >= 0.5 then return Ch.from_id(b), "learnt", c end
  end
  local b, c, tot = best_of(mem.t1[ia])
  if b and c >= 1 and c / tot >= 0.4 then return Ch.from_id(b), "learnt", c end
  local rb, rc = best_of(mem.rel[a.class])
  if rb and rc >= 2 then
    local iv, cl = rb:match("^(%d+):(.+)$")
    return Ch.make(a.root + tonumber(iv), Ch.CLASS_Q[cl] or "7"), "style", rc
  end
  return Ch.fifths(a, key), "fifths", 0
end

-- how many changes are remembered
function Ch.known(mem)
  local n = 0
  for _, t in pairs(mem.t1) do for _ in pairs(t) do n = n + 1 end end
  return n
end

-- ------------------------------------------------------------------------
-- a voicing to play the chord (the grid, the demo pianist): the left hand
-- the root and the seventh (or the third), the right hand the colours

function Ch.voicing(c, top)
  local t = Ch.TONES[c.class] or Ch.TONES.maj7
  local r = c.root
  local lo = 41 + ((r - 41) % 12)          -- the root, F2 to E3
  if lo > 50 then lo = lo - 12 end
  local seventh = t[4]
  if c.q == "6" or c.q == "m6" then seventh = 9 end
  if c.q == "" or c.q == "m" or c.q == "+" then seventh = t[2] + 12 end
  local out = { lo, lo + seventh }
  if c.bass and c.bass ~= c.root then out[1] = 41 + ((c.bass - 41) % 12) end
  -- the right hand: third, fifth or thirteenth, seventh or ninth, around middle C
  local rh = { t[2], (c.class == "7" and 9) or t[3], (c.class == "7" or c.class == "m7") and 14 or t[4] }
  if c.q == "" or c.q == "m" or c.q == "+" then rh = { t[2], t[3], 12 } end
  if c.q == "6" or c.q == "m6" then rh = { t[2], 9, 14 } end
  local base = 60 + ((r - 60) % 12)
  if base > 62 then base = base - 12 end
  for _, iv in ipairs(rh) do
    local m = base + iv
    while m < 58 do m = m + 12 end
    while m > (top or 76) do m = m - 12 end
    out[#out + 1] = m
  end
  table.sort(out)
  local uniq = {}
  for _, m in ipairs(out) do if uniq[#uniq] ~= m then uniq[#uniq + 1] = m end end
  return uniq
end

return Ch
