-- Where each piece of the HUD stands (0.11.0), at what size and how opaque at rest.
--
-- The frame F is the part of the screen the HUD may use, in game units: the 1024 by 768 screen, or
-- wider with RQ MOD's wide mode (set_frame). Each piece stands at one of F's nine points, its
-- anchor, moved by an offset in game units from that point to the same point of the piece's box;
-- its box is its box at size 1 times its size. So a piece anchored at F's right keeps its distance
-- from the right edge when F grows. A piece's popups open toward F's middle: side() says which half
-- of F its middle is in.
--
-- One layout for each shape of the window, 4:3 and wide, kept in rq.store.global as a line each
-- ("layout-43", "layout-wide"), written when the edit mode closes. Each piece's entry is its
-- anchor, offset, size, opacity at rest and whether it is shown; a piece not named in the line has
-- its default. The defaults at 4:3 put every piece where 0.10.0 had it, to the hundredth of a
-- pixel.

local L = {}

local floor, min, max = math.floor, math.min, math.max

-- The nine points of a box, as fractions of its width and height.
local ANCHOR = {
  tl = { 0, 0 }, t = { 0.5, 0 }, tr = { 1, 0 },
  l = { 0, 0.5 }, c = { 0.5, 0.5 }, r = { 1, 0.5 },
  bl = { 0, 1 }, b = { 0.5, 1 }, br = { 1, 1 },
}
L.ANCHOR = ANCHOR

L.PIECES = { "cards", "drawer", "party", "map", "encounter", "magnum", "menu", "tabs" }

-- Each piece's box at size 1, in game units at 4:3 (the 0.10.0 places): what its anchor and offset
-- place, and what the edit mode outlines.
-- * cards: the five cards' bodies, 240 by 80 design pixels at 0.82, the front ones from x 8 every
--   202.8 at y 664.4 and the back ones 32 lower;
-- * drawer: open (its top at the screen's top), 300 by 183;
-- * party: the PARTY tab shut, 68 wide (its left 12 off the screen) and 184 high;
-- * map: the area map shut, its square of 52;
-- * encounter: the plate, 230 by 34 (its width its own: w);
-- * (cards: wide, their row's width their own too, w, so the steps between them grow.)
-- * magnum: the bar, 12 by 198;
-- * menu: its button, 34 square.
-- * tabs (0.14.0): the other mods' buttons on the map, four of 34 square, 6 apart.
local BOX = {
  cards = { w = 4 * 202.8 + 240 * 0.82, h = 32 + 80 * 0.82 },
  drawer = { w = 300, h = 183 },
  party = { w = 68, h = 184 },
  map = { w = 52, h = 52 },
  encounter = { w = 230, h = 34 },
  magnum = { w = 12, h = 198 },
  menu = { w = 34, h = 34 },
  tabs = { w = 4 * 34 + 3 * 6, h = 34 },
}
L.BOX = BOX

-- What each piece may change. The drawer moves along the top edge only; the PARTY tab and the
-- Magnum bar stay on their own edge (their frames are drawn for that side, and a picture cannot be
-- flipped when it is composed).
L.MOVES = {
  cards = "any", drawer = "top", party = "left", map = "any", encounter = "any", magnum = "right",
  menu = "any", tabs = "any",
}

L.SIZE_MIN, L.SIZE_MAX = 0.75, 1.5
L.ALPHA_MIN, L.ALPHA_MAX = 0.3, 1
L.W_MIN, L.W_MAX = 180, 400   -- the encounter bar's width
-- The pieces with a width of their own (w, at size 1) and its range: the encounter bar's plate, and
-- the cards' row, from the four steps of 202.8 at 4:3 up to steps of 365 (wide, 0.12.0).
L.WIDTH = {
  encounter = { L.W_MIN, L.W_MAX },
  cards = { 4 * 202.8 + 240 * 0.82, 4 * 365 + 240 * 0.82 },
}

local function entry(a, dx, dy, extra)
  local e = { a = a, dx = dx, dy = dy, size = 1, alpha = 1, shown = true }
  for k, v in pairs(extra or {}) do
    e[k] = v
  end
  return e
end

-- The defaults: at 4:3 the places of 0.10.0. Wide (0.12.0), the mockups': the cards at their design
-- size (1 / 0.82 of the 4:3 cards) spread along the bottom, a step of 267.5 between them, and the
-- encounter bar 300 wide; the rest at the same corners and edges.
local CARDS_WIDE = 1 / 0.82
local DEFAULTS = {
  ["43"] = {
    cards = entry("b", 0, -6),
    drawer = entry("t", 0, 0),
    party = entry("bl", -12, -156),
    map = entry("tr", -12, 12),
    encounter = entry("tl", 12, 6, { w = 230 }),
    magnum = entry("tr", 0, 100),
    menu = entry("tr", -73, 12),
    tabs = entry("tr", -113, 12),
  },
  wide = {
    cards = entry("b", 0, -6, { size = CARDS_WIDE, w = 4 * 267.5 / CARDS_WIDE + 240 * 0.82 }),
    drawer = entry("t", 0, 0),
    party = entry("bl", -12, -156),
    map = entry("tr", -12, 12),
    encounter = entry("tl", 12, 6, { w = 300 }),
    magnum = entry("tr", 0, 100),
    menu = entry("tr", -73, 12),
    tabs = entry("tr", -113, 12),
  },
}

local STORE = { ["43"] = "layout-43", wide = "layout-wide" }

local F = { x = 0, y = 0, w = 1024, h = 768 }
local shape = "43"
local cur = {}          -- shape -> name -> entry
local listeners = {}
-- Each change of the layout in use, the frame or the shape counts one, and what is worked out from
-- them (the boxes, the overlaps, the preset) is kept until the next.
local version = 0
local memo = { v = -1 }

local function fresh()
  if memo.v ~= version then
    memo = { v = version, box = {}, over = {} }
  end
  return memo
end

local function copy(e)
  local c = {}
  for k, v in pairs(e) do
    c[k] = v
  end
  return c
end

local function clamp(v, lo, hi)
  return max(lo, min(hi, v))
end

local function num(s)
  local v = tonumber(s)
  if v and v == v and v ~= math.huge and v ~= -math.huge then
    return v
  end
end

-- A number as the line keeps it: up to two decimals, no trailing zeros.
local function fmt(v)
  local s = ("%.2f"):format(v)
  s = s:gsub("0+$", ""):gsub("%.$", "")
  if s == "-0" then
    s = "0"
  end
  return s
end

-- An entry checked: a known anchor, the size, opacity and width in their ranges, and only what its
-- piece may change moved off its default.
local function checked(name, e, def)
  local out = copy(def)
  if ANCHOR[e.a] then
    out.a = e.a
  end
  out.dx = num(e.dx) or def.dx
  out.dy = num(e.dy) or def.dy
  out.size = clamp(num(e.size) or def.size, L.SIZE_MIN, L.SIZE_MAX)
  out.alpha = clamp(num(e.alpha) or def.alpha, L.ALPHA_MIN, L.ALPHA_MAX)
  if e.shown ~= nil then
    out.shown = e.shown and true or false
  end
  local wr = L.WIDTH[name]
  if def.w and wr then
    out.w = clamp(num(e.w) or def.w, wr[1], wr[2])
  end
  local moves = L.MOVES[name]
  if moves == "top" then
    out.a, out.dy = def.a, def.dy
  elseif moves == "left" or moves == "right" then
    out.a, out.dx = def.a, def.dx
  end
  return out
end

-- The line kept for a layout: "name=anchor,dx,dy,size,alpha,shown[,w];..." for each piece off its
-- default.
local function to_line(lay, defs)
  local parts = {}
  for _, name in ipairs(L.PIECES) do
    local e, d = lay[name], defs[name]
    local same = e.a == d.a and e.dx == d.dx and e.dy == d.dy and e.size == d.size
      and e.alpha == d.alpha and e.shown == d.shown and e.w == d.w
    if not same then
      local s = ("%s=%s,%s,%s,%s,%s,%d"):format(name, e.a, fmt(e.dx), fmt(e.dy), fmt(e.size),
        fmt(e.alpha), e.shown and 1 or 0)
      if e.w then
        s = s .. "," .. fmt(e.w)
      end
      parts[#parts + 1] = s
    end
  end
  return table.concat(parts, ";")
end

local function from_line(line, defs)
  local lay = {}
  for _, name in ipairs(L.PIECES) do
    lay[name] = copy(defs[name])
  end
  for name, rest in tostring(line or ""):gmatch("([%w_]+)=([^;]*)") do
    local d = defs[name]
    if d then
      local f = {}
      for v in rest:gmatch("[^,]+") do
        f[#f + 1] = v
      end
      lay[name] = checked(name, { a = f[1], dx = f[2], dy = f[3], size = f[4], alpha = f[5],
        shown = f[6] ~= "0", w = f[7] }, d)
    end
  end
  return lay
end

local function layout_of(sh)
  local lay = cur[sh]
  if not lay then
    local ok, line = pcall(rq.store.global.get, STORE[sh], "")
    lay = from_line(ok and line or "", DEFAULTS[sh])
    cur[sh] = lay
  end
  return lay
end

local function changed(names)
  version = version + 1
  for _, fn in ipairs(listeners) do
    local ok, err = pcall(fn, names)
    if not ok then
      rq.log("modern-ui: layout: " .. tostring(err))
    end
  end
end

-- ---- Reading ----

---The frame F: x, y, w, h in game units.
function L.frame()
  return F.x, F.y, F.w, F.h
end

---The window's shape the layout in use is for: "43" or "wide".
function L.shape()
  return shape
end

---A piece's entry in the layout in use (a copy): a, dx, dy, size, alpha, shown, and w for the
---encounter bar.
function L.get(name)
  return copy(layout_of(shape)[name])
end

---A piece's default entry for the shape in use (a copy).
function L.default(name)
  return copy(DEFAULTS[shape][name])
end

---Whether a piece is shown.
function L.shown(name)
  return layout_of(shape)[name].shown
end

---A piece's size (1 is the default), as its box takes it: never larger than F.
function L.size(name)
  return select(5, L.box(name))
end

---A piece's opacity at rest (1 is the default).
function L.alpha(name)
  return layout_of(shape)[name].alpha
end

-- A piece's box at an entry: x, y, w, h and the size (L.box with the entry in use).
local function box_of(name, e)
  local b = BOX[name]
  -- never larger than F: the cards' 1008 at 4:3 take a size of 1.016 at most
  local w1 = e.w or b.w
  local s = min(e.size, F.w / w1, F.h / b.h)
  local w, h = w1 * s, b.h * s
  local p = ANCHOR[e.a]
  -- a piece on its edge overhangs it by its own design (the PARTY tab's frame 12 off the screen):
  -- that overhang grows with it
  local dx = e.dx
  if L.MOVES[name] == "left" or L.MOVES[name] == "right" then
    dx = dx * s
  end
  local x, y = F.x + F.w * p[1] + dx - p[1] * w, F.y + F.h * p[2] + e.dy - p[2] * h
  -- inside F (a line kept for a larger window, or a size grown past an edge); a piece on its edge
  -- keeps its overhang
  if L.MOVES[name] ~= "left" and L.MOVES[name] ~= "right" then
    x = max(F.x, min(x, F.x + F.w - w))
  end
  y = max(F.y, min(y, F.y + F.h - h))
  return x, y, w, h, s
end

---A piece's box on the screen: x, y, w, h in game units, and its size. The encounter bar's box is
---its own width.
function L.box(name)
  local m = fresh()
  local b = m.box[name]
  if not b then
    b = { box_of(name, layout_of(shape)[name]) }
    m.box[name] = b
  end
  return b[1], b[2], b[3], b[4], b[5]
end

---A number that changes with every change of the layout in use, the frame or the shape.
function L.version()
  return version
end

---Which half of F a piece's middle is in: "left" or "right", and "top" or "bottom". Its popups
---open toward the other half.
function L.side(name)
  local x, y, w, h = L.box(name)
  local h_side = x + w / 2 < F.x + F.w / 2 and "left" or "right"
  local v_side = y + h / 2 < F.y + F.h / 2 and "top" or "bottom"
  return h_side, v_side
end

---A box (x, y, w, h) moved inside F, as a popup is: its left and top kept inside when it is larger.
function L.clamp(x, y, w, h)
  x = max(F.x, min(x, F.x + F.w - w))
  y = max(F.y, min(y, F.y + F.h - h))
  return x, y
end

---The line kept for the layout in use (what is off its defaults).
function L.line()
  return to_line(layout_of(shape), DEFAULTS[shape])
end

-- ---- Changing ----

---Calls fn(names) after a change, with the names of the pieces whose entry changed (a set), or of
---every piece when the frame or the shape changed. Returns a remover.
function L.on_change(fn)
  listeners[#listeners + 1] = fn
  return function()
    for i, f in ipairs(listeners) do
      if f == fn then
        table.remove(listeners, i)
        return
      end
    end
  end
end

local function all_names()
  local set = {}
  for _, name in ipairs(L.PIECES) do
    set[name] = true
  end
  return set
end

---Changes a piece's entry in the layout in use (the fields given; the rest stay), checked as a
---kept line is. Not kept until save(). Returns whether it changed.
function L.set(name, fields)
  local lay = layout_of(shape)
  local e = lay[name]
  if not e then
    error("modern-ui: no piece " .. tostring(name), 2)
  end
  local want = copy(e)
  for k, v in pairs(fields) do
    want[k] = v
  end
  local now = checked(name, want, DEFAULTS[shape][name])
  local diff = false
  for k, v in pairs(now) do
    if e[k] ~= v then
      diff = true
    end
  end
  if diff then
    lay[name] = now
    changed({ [name] = true })
  end
  return diff
end

---A piece back to its default in the layout in use; with no name, every piece.
function L.reset(name)
  local lay = layout_of(shape)
  local names = {}
  for _, n in ipairs(L.PIECES) do
    if name == nil or n == name then
      lay[n] = copy(DEFAULTS[shape][n])
      names[n] = true
    end
  end
  changed(names)
end

---Keeps the layout in use in rq.store.global (its line; nothing when it is all defaults).
function L.save()
  local line = to_line(layout_of(shape), DEFAULTS[shape])
  local key = STORE[shape]
  local ok, was = pcall(rq.store.global.get, key, "")
  if ok and was == line then
    return
  end
  if line == "" then
    pcall(rq.store.global.delete, key)
  else
    rq.store.global.set(key, line)
  end
end

---Forgets the changes not saved: the layout in use read again from what is kept.
function L.revert(sh)
  sh = sh or shape
  cur[sh] = nil
  if sh == shape then
    changed(all_names())
  end
end

---The frame and the shape (the wide mode): x, y, w, h in game units. Every piece is told.
function L.set_frame(x, y, w, h, sh)
  sh = sh or (w > 1024 + 0.5 and "wide" or "43")
  if F.x == x and F.y == y and F.w == w and F.h == h and shape == sh then
    return
  end
  F.x, F.y, F.w, F.h = x, y, w, h
  shape = sh
  changed(all_names())
end

-- ---- For the edit mode (0.13.0) ----

local function round2(v)
  return floor(v * 100 + 0.5) / 100
end

-- F's point nearest a box by thirds: the anchor a piece takes where the edit mode puts it. A piece
-- on an edge keeps its own.
local function anchor_for(name, x, y, w, h)
  if L.MOVES[name] ~= "any" then
    return DEFAULTS[shape][name].a
  end
  local cx, cy = x + w / 2 - F.x, y + h / 2 - F.y
  local ax = cx < F.w / 3 and 1 or (cx > 2 * F.w / 3 and 3 or 2)
  local ay = cy < F.h / 3 and 1 or (cy > 2 * F.h / 3 and 3 or 2)
  return ({ { "tl", "t", "tr" }, { "l", "c", "r" }, { "bl", "b", "br" } })[ay][ax]
end

---The anchor, offset and box a piece takes with its box's top left at x, y (game units), its size
---kept: inside F, on its own edge for the drawer, the PARTY tab and Magnum, anchored at F's point
---nearest it by thirds. Returns { a, dx, dy } for L.set, and the box x, y, w, h it gives.
function L.entry_at(name, x, y)
  local e = layout_of(shape)[name]
  local want = copy(e)
  local _, _, w, h = box_of(name, e)
  x = max(F.x, min(x, F.x + F.w - w))
  y = max(F.y, min(y, F.y + F.h - h))
  local a = anchor_for(name, x, y, w, h)
  local p = ANCHOR[a]
  want.a = a
  local moves = L.MOVES[name]
  if moves ~= "left" and moves ~= "right" then
    want.dx = round2(x + p[1] * w - F.x - F.w * p[1])
  end
  if moves ~= "top" then
    want.dy = round2(y + p[2] * h - F.y - F.h * p[2])
  end
  local now = checked(name, want, DEFAULTS[shape][name])
  local bx, by, bw, bh = box_of(name, now)
  return { a = now.a, dx = now.dx, dy = now.dy }, bx, by, bw, bh
end

---A piece's size as the edit mode shows it (its size over its default's, 1 is 100%) and its range:
---75 to 150%, the cards 75 to 100% (they fill the frame's width at their default), never past F.
function L.rel_size(name)
  local e, d = layout_of(shape)[name], DEFAULTS[shape][name]
  local b = BOX[name]
  local top = name == "cards" and 1 or L.SIZE_MAX / d.size
  top = min(top, F.w / ((e.w or b.w) * d.size), F.h / (b.h * d.size))
  local lo = max(L.SIZE_MIN, 0.75 * d.size) / d.size
  local _, _, _, _, s = box_of(name, e)
  return s / d.size, lo, max(lo, top)
end

---The size L.set takes for a size as the edit mode shows it (rel_size's scale).
function L.abs_size(name, rel)
  local _, lo, hi = L.rel_size(name)
  return DEFAULTS[shape][name].size * max(lo, min(hi, rel))
end

---The layout's presets, in the order the edit mode lists them, with their names and lines.
L.PRESETS = {
  { id = "default", name = "Default", text = "The places it came with." },
  { id = "compact", name = "Compact", text = "All at 85%, close to the edges." },
  { id = "spread", name = "Spread", text = "Out to the corners. The tab and Magnum halfway up." },
  { id = "minimal", name = "Minimal", text = "No encounter bar and no Magnum. The rest at 60%." },
}

---A preset's layout for the shape in use: an entry for each piece.
function L.preset(id)
  local def = DEFAULTS[shape]
  local lay = {}
  for _, n in ipairs(L.PIECES) do
    lay[n] = copy(def[n])
  end
  if id == "compact" then
    local k, m = 0.85, 4
    for _, n in ipairs(L.PIECES) do
      lay[n].size = def[n].size * k
    end
    local mw = BOX.map.w * k
    lay.encounter.a, lay.encounter.dx, lay.encounter.dy = "tl", m, m
    lay.map.a, lay.map.dx, lay.map.dy = "tr", -m, m
    lay.menu.a, lay.menu.dx, lay.menu.dy = "tr", -(m + mw + 6), m
    lay.tabs.a, lay.tabs.dx, lay.tabs.dy = "tr", -(m + mw + 6 + (BOX.menu.w + 6) * k), m
    lay.magnum.dy = m + mw + 26
    lay.cards.a, lay.cards.dx, lay.cards.dy = "b", 0, 0
    lay.party.dy = -(BOX.cards.h * lay.cards.size + 14)
  elseif id == "spread" then
    lay.encounter.a, lay.encounter.dx, lay.encounter.dy = "tl", 0, 0
    lay.map.a, lay.map.dx, lay.map.dy = "tr", 0, 0
    lay.menu.a, lay.menu.dx, lay.menu.dy = "tr", 0, BOX.map.h + 6
    lay.tabs.a, lay.tabs.dx, lay.tabs.dy = "tr", -(BOX.menu.w + 6), BOX.map.h + 6
    lay.magnum.dy = (F.h - BOX.magnum.h) / 2
    lay.party.dy = -(F.h - BOX.party.h) / 2
    lay.cards.a, lay.cards.dx, lay.cards.dy = "b", 0, 0
  elseif id == "minimal" then
    lay.encounter.shown, lay.magnum.shown = false, false
    for _, n in ipairs(L.PIECES) do
      lay[n].alpha = 0.6
    end
  end
  for _, n in ipairs(L.PIECES) do
    lay[n] = checked(n, lay[n], def[n])
    lay[n].dx, lay[n].dy = round2(lay[n].dx), round2(lay[n].dy)
  end
  return lay
end

---A piece's box in a layout given (a preset's): x, y, w, h and the size.
function L.box_in(lay, name)
  return box_of(name, lay[name])
end

---The preset the layout in use is (its id), or nil when it is none: each piece's box within half a
---unit, its opacity and whether it is shown the same.
function L.preset_now()
  local m = fresh()
  if m.preset == nil then
    m.preset = L.preset_find() or false
  end
  return m.preset or nil
end

function L.preset_find()
  local lay = layout_of(shape)
  for _, p in ipairs(L.PRESETS) do
    local pl, same = L.preset(p.id), true
    for _, n in ipairs(L.PIECES) do
      local a, b = lay[n], pl[n]
      if a.shown ~= b.shown or math.abs(a.alpha - b.alpha) > 0.005 then
        same = false
        break
      end
      local x1, y1, w1, h1 = box_of(n, a)
      local x2, y2, w2, h2 = box_of(n, b)
      if math.abs(x1 - x2) > 0.5 or math.abs(y1 - y2) > 0.5 or math.abs(w1 - w2) > 0.5
          or math.abs(h1 - h2) > 0.5 then
        same = false
        break
      end
    end
    if same then
      return p.id
    end
  end
  return nil
end

---Puts a whole layout in use (a preset's, or the one saved before an edit), its pieces told once.
---Not kept until save().
function L.use(lay)
  local now = layout_of(shape)
  local names, any = {}, false
  for _, n in ipairs(L.PIECES) do
    if lay[n] then
      local e = checked(n, lay[n], DEFAULTS[shape][n])
      for k, v in pairs(e) do
        if now[n][k] ~= v then
          names[n], any = true, true
        end
      end
      now[n] = e
    end
  end
  if any then
    changed(names)
  end
  return any
end

---A copy of the layout in use, for L.use.
function L.copy()
  local lay, out = layout_of(shape), {}
  for _, n in ipairs(L.PIECES) do
    out[n] = copy(lay[n])
  end
  return out
end

---The shown pieces a shown piece lies over (more than 3 units into each other), by name. The list is
---kept until the layout changes: read it, do not change it.
function L.overlaps(name)
  local m = fresh()
  local out = m.over[name]
  if not out then
    out = L.overlaps_find(name)
    m.over[name] = out
  end
  return out
end

function L.overlaps_find(name)
  local lay = layout_of(shape)
  local out = {}
  if not lay[name].shown then
    return out
  end
  local x, y, w, h = box_of(name, lay[name])
  x, y, w, h = x + 3, y + 3, w - 6, h - 6
  for _, n in ipairs(L.PIECES) do
    if n ~= name and lay[n].shown then
      local ox, oy, ow, oh = box_of(n, lay[n])
      if x < ox + ow - 0.5 and ox < x + w - 0.5 and y < oy + oh - 0.5 and oy < y + h - 0.5 then
        out[#out + 1] = n
      end
    end
  end
  return out
end

-- For the Test Lab: a layout line read as the one in use, not kept (nil: what is kept again).
function L.test_line(line)
  if line == nil then
    cur[shape] = nil
  else
    cur[shape] = from_line(line, DEFAULTS[shape])
  end
  changed(all_names())
end

-- For the Test Lab: the line kept for a shape, and a line kept in its place ("" for none).
function L.kept(sh)
  local ok, line = pcall(rq.store.global.get, STORE[sh or shape], "")
  return ok and line or ""
end

function L.set_kept(sh, line)
  if line == nil or line == "" then
    pcall(rq.store.global.delete, STORE[sh])
  else
    rq.store.global.set(STORE[sh], line)
  end
  L.revert(sh)
end

L.to_line, L.from_line = to_line, from_line

return L
