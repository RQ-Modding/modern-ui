-- Modern UI's bands (0.14.0): what fills the wide frame's sides where the game draws nothing.
--
-- With RQ MOD's wide frame (rq.ui.set_wide) the game's picture stays 1024 by 768 in the middle and
-- its sprites are cut at its edges, so a band shows only the 3D and the mods' sprites, else black.
-- * In a fight the 3D is drawn wider at the top (y 0 to 378); under it the bands were black. CG
--   10021, the game's panel of green bricks in a gold line (376 by 764 with a shadow of 4), fills
--   them from y 378 down: its gold line on the side toward the game's picture (none along the top),
--   its bricks repeated past the panel's foot down to the band's. On the result screen after a win
--   (CG 10300 at 0, 0) the result's blue goes on across the bands over the 3D, the bricks under it.
-- * On every other screen that stays 4:3 (the title, as Moru's picture of a 16:9 title has it, the
--   town, the menus, the scenes) the bricks fill both bands from top to bottom.
-- * On the quest storage screen (CG 11319, Abandon's question with the storage, and 11320, the
--   storage alone) the dark leaves the CG lays over the map, at its alpha (153), go on into the
--   bands: 11320's left part (x 0 to 474, no window on it at any height).
-- Each band is one sprite of a picture composed from those CGs for its width (whole game units, at
-- the CGs' own size: HD mode enlarges it as it does the game's picture), under the HUD's pieces and
-- over the 3D. Nothing is drawn while the frame is not shown.

local B = {}

local image, sprite = rq.image, rq.sprite
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local Z = 290                                   -- under the cards (300), over the 3D
local BRICK, BRICK_IN = 10021, 375              -- the panel, and its width up to its black line
-- Its gold line along the top is left out (only the side's is drawn): a band starts at its first whole
-- course of bricks, row 19, under the top edge and the first mortar row (17 and 18).
local BRICK_FROM = 19
-- Its bricks go on past the panel's foot (its gold line at 762) to the band's foot: from a mortar row
-- near the foot back to one 9 double courses up, the same bond, so the seam lies in the mortar.
local WRAP_END, WRAP_TO = 753, 465
local HALF = 188                                -- a band's inner part: its gold line, its bricks
local TILE_X, TILE_W = 6, 181                   -- the bricks between the lines, for a wider band
local FIGHT_Y = 378                             -- the fight's 3D's foot
local LEAVES, LEAVES_W = 11320, 474             -- the leaves with no window on them
-- A fight's result screen (CG 10300, 1024 by 378 at 0, 0): its blue, darker and less clear toward
-- its foot, with no text or line in its first and last 12 columns, repeated across the band.
local RESULT, RESULT_H, RESULT_COL = 10300, 378, 12

local st = nil
local made = {}       -- key -> CG, composed once each
local composed = 0

local function r(v)
  return floor(v + 0.5)
end

local function log(fmt, ...)
  rq.log("modern-ui: " .. fmt:format(...))
end

-- A band of bricks `w` wide from y `y0` to 768; `left` the band left of the picture (its gold line at
-- its right). From the top a whole course of bricks, with no line along it.
local function brick_layers(layers, w, y0, left, oy)
  local h = 768 - y0
  -- n rows of the panel from its row sy, at the band's row dy, the bricks repeated past the foot
  local function body(sx, sw, dx, dy, sy, n)
    while n > 0 do
      if sy >= WRAP_END then
        sy = sy - (WRAP_END - WRAP_TO)
      end
      local take = min(n, WRAP_END - sy)
      layers[#layers + 1] = { cg = BRICK, src = { sx, sy, sw, take }, x = dx, y = dy + oy }
      dy, sy, n = dy + take, sy + take, n - take
    end
  end
  local function col(sx, sw, dx)
    body(sx, sw, dx, 0, BRICK_FROM, h)
  end
  local inner = min(w, HALF)
  if left then
    col(BRICK_IN - inner, inner, w - inner)
    local x = w - inner
    while x > 0 do
      local tw = min(TILE_W, x)
      col(TILE_X + TILE_W - tw, tw, x - tw)
      x = x - tw
    end
  else
    col(0, inner, 0)
    local x = inner
    while x < w do
      local tw = min(TILE_W, w - x)
      col(HALF, tw, x)
      x = x + tw
    end
  end
end

local function bricks(w, y0, left)
  local key = ("modern-ui:bands-bricks-%s-%d-%d"):format(left and "l" or "r", w, y0)
  if made[key] then
    return made[key]
  end
  local layers = {}
  brick_layers(layers, w, y0, left, 0)
  local cg = image.compose(key, layers, { w = w, h = 768 - y0 })
  made[key] = cg
  composed = composed + 1
  return cg
end

-- A band of a fight's result screen: the result's blue over the fight's 3D, the bricks under it.
local function result_band(w, left)
  local key = ("modern-ui:bands-result-%s-%d"):format(left and "l" or "r", w)
  if made[key] then
    return made[key]
  end
  local layers = {}
  local sx = left and 0 or 1024 - RESULT_COL
  local x = 0
  while x < w do
    local tw = min(RESULT_COL, w - x)
    layers[#layers + 1] = { cg = RESULT, src = { left and sx + RESULT_COL - tw or sx, 0, tw, RESULT_H },
      x = left and w - x - tw or x, y = 0 }
    x = x + tw
  end
  brick_layers(layers, w, FIGHT_Y, left, FIGHT_Y)
  local cg = image.compose(key, layers, { w = w, h = 768 })
  made[key] = cg
  composed = composed + 1
  return cg
end

-- A band of the storage screen's leaves, `w` wide (up to 474).
local function leaves(w, left)
  local key = ("modern-ui:bands-leaves-%s-%d"):format(left and "l" or "r", w)
  if made[key] then
    return made[key]
  end
  local sw = min(w, LEAVES_W)
  local layers = { { cg = LEAVES, src = { left and LEAVES_W - sw or 0, 0, sw, 768 }, x = 0, y = 0 } }
  local cg = image.compose(key, layers, { w = w, h = 768 })
  made[key] = cg
  composed = composed + 1
  return cg
end

local function put(name, t)
  local s = st.s[name]
  local last = st.set[name]
  local changed = nil
  for k, v in pairs(t) do
    if last[k] ~= v then
      changed = changed or {}
      changed[k] = v
      last[k] = v
    end
  end
  if changed and s:alive() then
    s:set(changed)
  end
end

local function hide(name)
  put(name, { show = false })
end

function B.start()
  if st then
    return
  end
  st = { s = nil, set = {}, kind = nil, shows = 0 }
end

-- The two sprites, made at their first showing (not while the mod loads).
local function make_sprites()
  for _, s in pairs(st.s or {}) do
    if s:alive() then
      s:remove()
    end
  end
  st.s = {}
  for _, name in ipairs({ "left", "right" }) do
    st.s[name] = sprite.new({ cg = BRICK, x = 0, y = 0, z = Z, show = false })
    st.set[name] = { show = false }
  end
end

function B.stop()
  if not st then
    return
  end
  for _, s in pairs(st.s or {}) do
    if s:alive() then
      s:remove()
    end
  end
  st = nil
end

---Shows the bands for `kind` ("fight", "result", "screen", "storage"; nil for none) in the frame's bands `l`
---and `r` (game units, as rq.ui.wide gives them; nil while the frame is not shown). Cheap when
---nothing changed.
function B.show(kind, l, r_)
  if not st then
    return
  end
  if not kind or not l or not r_ or l < 1 or r_ < 1 then
    if st.kind and st.s then
      hide("left")
      hide("right")
      st.kind = nil
    end
    return
  end
  -- made again when the game took them away (the title removes the mods' sprites)
  if not st.s or not st.s.left:alive() or not st.s.right:alive() then
    make_sprites()
    st.sig = nil
  end
  local wl, wr = ceil(l), ceil(r_)
  local sig = ("%s|%d|%d"):format(kind, wl, wr)
  if sig == st.sig and st.kind then
    return
  end
  st.sig, st.kind = sig, kind
  st.shows = st.shows + 1
  local ok, err = pcall(function()
    if kind == "result" then
      put("left", { cg = result_band(wl, true), x = -wl, y = 0, w = wl, h = 768, show = true })
      put("right", { cg = result_band(wr, false), x = 1024, y = 0, w = wr, h = 768, show = true })
    elseif kind == "storage" then
      put("left", { cg = leaves(wl, true), x = -wl, y = 0, w = wl, h = 768, show = true })
      put("right", { cg = leaves(wr, false), x = 1024, y = 0, w = wr, h = 768, show = true })
    else
      local y0 = kind == "fight" and FIGHT_Y or 0
      put("left", { cg = bricks(wl, y0, true), x = -wl, y = y0, w = wl, h = 768 - y0, show = true })
      put("right", { cg = bricks(wr, y0, false), x = 1024, y = y0, w = wr, h = 768 - y0, show = true })
    end
  end)
  if not ok then
    log("the bands (%s): %s", kind, tostring(err))
    hide("left")
    hide("right")
  end
end

function B.debug()
  if not st then
    return { on = false }
  end
  local out = { on = true, kind = st.kind, shows = st.shows, composed = composed, sprites = {} }
  for name, s in pairs(st.s or {}) do
    if s:alive() then
      local g = s:get()
      out.sprites[name] = { x = g.x, y = g.y, w = g.w, h = g.h, cg = g.cg, shown = g.show, z = g.z }
    end
  end
  return out
end

B.FIGHT_Y, B.Z = FIGHT_Y, Z

return B
