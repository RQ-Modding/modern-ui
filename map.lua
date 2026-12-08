-- Modern UI's area map (0.5.0): the game's area map as a square at the screen's top right that opens
-- over the corner into the game's map at 1.8 times, the floor of a mod's quest of floors on a plate
-- under it, and the camera's bar, in the place of the panel's AREA DISPLAY, area map, scroll bar and
-- LOCKED.
--
-- How the game has them (its code, read for this):
-- * T_MapArea::create (a map with a number only) lays the base 11371 (110 by 110) at 695, 11, a found
--   area 11372 at 700 + 26 a column, 16 + 26 a row, a passage south (11374, +6, +20) and east (11375,
--   +20, +6), where the party is (11373, マップエリア番号()) and the goal (11376,
--   クエスト_ゴールエリア表示(quest), shown found or not), each drawn over the one before.
--   setAreaShow shows an area by クエスト_エリア表示_フラグ and its passages by クエスト_エリア表示_南
--   and _東.
-- * T_MapParts keeps whether it shows (m_bAreaShow, マップエリア表示(), the game's data kept with the
--   save); getAreaShow is false while ◆クエストエリア表示禁止 is 1 (set as a quest's map is
--   registered by the quests that show none, as 25's Epiphany Cave, 98 and 99). AREA
--   DISPLAY is two buttons in one place, 700001 on and 700002 off, M, the one shown by that state;
--   exec 700001 is setAreaShow(true) and 700002 setAreaShow(false), which end in setShow, as
--   updateStatus does at a new area.
-- * The camera: m_sScroll (T_ScrollBar, 117 long at 817, 95: Close 11321 and Far 11322 of two
--   pictures each, the groove in the panel's picture 11301, a thumb 10 wide from 10006) and LOCKED
--   (m_spLock, 11323 at 867, 95) while m_bLockCamera (a quest not cleared yet). Its value runs 0 to
--   25; T_ScrollBar::scroll(v) keeps it in range, sets it and calls back
--   T_MapParts::scrollCameraLength (the length 17.5 + 4.1 v, saved). An arrow steps once, then every
--   update, 10 ms apart at least, after 250 ms while it is held. The wheel (anywhere, with Modern UI)
--   and the keys' PgUp, PgDn, Home and End (the keys' mode) reach it while it is hidden: they ask
--   only for its m_bActive.
-- * The keys' mode's arrows go from the id the input check gave, 0 for a hidden button; from 0 the
--   map's moves go to getFirst(), the area map's button. M on a hidden button does nothing.
--
-- Modern UI's square is the game's map at 52 pixels, drawn from the game's pictures as the game lays
-- them. A click on it (or M or Enter in the keys' mode) runs the game's own AREA DISPLAY, so whether
-- it is open is the game's, kept with the save; open, the map grows over the corner to 198 pixels,
-- its top right corner held, and a click on it shuts it. A new area blinks for 3 s and lights the
-- square; the map does not open by itself. On a quest with no area map the square is grey and a
-- click shows the camera's bar alone. The bar sits under the map (and the floor's plate) while it is
-- open, and shows for a moment when the wheel or a key moves the camera while it is shut; its Close,
-- Far and thumb move the game's own bar, so the camera's length and its saving are the game's. The
-- game's pieces are hidden while the map's parts are the map's own, and given back when Modern UI
-- goes off. Agents find the square as area-show, the open map as area-hide, and the bar's arrows as
-- camera-close and camera-far.
--
-- Its place, size and opacity at rest come from the layout (0.11.0, layout.lua), read at start: the
-- square is the layout's box, and the map grows from the box's corner nearest the frame's corner on
-- its side (its top right by default; from the left corner in the frame's left half, upward in its
-- bottom half), the floor's plate and the camera's bar under it (over it, for a map that grows up
-- with no room under it), all of it kept inside the frame. Every length is times the size, and the
-- pictures are composed at twice the screen's at that size. The legends open toward the frame's
-- middle: at the left, their tail at their right, or at the right with the game's own tail at their
-- left. At rest the map is as opaque as the layout says, and whole while it is open or opening,
-- under the mouse or the keys' cursor, while its bar shows or while a new area blinks.

local A = {}

local ain, sprite, image, hud, input, agent = rq.ain, rq.sprite, rq.image, rq.hud, rq.input, rq.agent
local floor, max, min, abs, ceil = math.floor, math.max, math.min, math.abs, math.ceil

local pic = require("canvas")
local modal = require("modal")
local trans = require("trans")
local layout = require("layout")

local function yes(v)
  return v == true or v == 1
end

local function r(v)
  return floor(v + 0.5)
end

-- A design length in whole pixels of the pictures (at twice the screen's), so HD mode places them
-- one to one.
local function px(v)
  return r(v * 2) / 2
end

-- ---- Sizes ----

-- In design pixels, the screen's at 1024 by 768 at the layout's size 1; the pictures are composed at
-- twice the screen's, K pixels a design pixel (0.11.0: twice the size, set at start, so they stay
-- sharp at any size). The square's glow is composed at 2 at any size and stretched, as a blur gains
-- nothing from more pixels.
local PX = 2                          -- composed pixels a game unit, HD mode's scale
local GK = 2                          -- the square's glow
local K = 2
local SC = 1                          -- the layout's size, 0.75 to 1.5 (start)
local Z = 300                         -- "cards"
-- The corner the map grows from (0.11.0, from the layout at start): RX and TOP its place, GX -1 for
-- a map that grows to the left (RX its right edge) or 1 to the right (its left edge), GY 1 down (TOP
-- its top) or -1 up (its bottom). By default its top right corner, 12 from the screen's edges.
local RX, TOP = 1012, 12
local GX, GY = -1, 1
local TIP_TO = -1                     -- the legends open to the left (-1) or to the right (1)
local REST_A = 1                      -- the opacity at rest
local HIDDEN = false               -- hidden by the layout: started, the game's own part kept hidden, nothing drawn
local F_FOOT = 768                    -- the frame's bottom
local BOX, SIDE = nil, nil            -- the layout's box and side at start, for the Test Lab
local MAP = 110                       -- the game's map, 110 by 110
local QUAD, OPEN = 52, 198            -- the square, and the map open (1.8 times)
local SWITCH = 90                     -- from this size up the open picture is drawn
local INSET, STEP, CELL = 5, 26, 22   -- an area's square in the game's map
local BAR_W, BAR_H = 198, 20
local GROOVE_X, GROOVE_W = 40, 118
local FAR_X = 158
local THUMB_W = 10
local RUN = GROOVE_W - THUMB_W        -- the thumb's run over the groove
local LOCK_X, LOCK_W = 50, 147
local PLATE_H = 19
local PLATE_M = 9                     -- room round the plate's picture for its shadow and glow
local GLOW_M = 9                      -- room round the square's glow
local TIP_W, TIP_TAIL = 214, 10
local AREA_SHOW, AREA_HIDE = 700001, 700002
local TIP_SLOTS = 12                  -- the legends' pictures kept, each under a key of its own

-- ---- Times, in ms ----

local OPEN_MS, CLOSE_MS = 220, 160
local BAR_MS, BAR_IN_MS, BAR_OUT_MS = 1200, 100, 160
local BAR_FROM = 0.55                 -- the bar comes in as the map ends growing
local TIP_WAIT, TIP_MS, TIP_SLIDE = 150, 120, 10
local EVENT_MS, BLINK_MS = 3000, 500
local LOOK_MS = 250                   -- the party's area looked at again
local FADE_MS = 150
local INPUT_MS = 250                  -- the map's loop took input this recently
local PENDING_MS = 500                -- a click waits this long for the map's loop
local HOLD_MS = 400                   -- the camera moved by the game's own loop: the HUD stays
local REPEAT_FIRST, REPEAT_MS = 250, 10

-- ---- The pictures ----

local KEY = "modern-ui:map-"
local EDGE = 0.6                      -- the text's black edge: a pixel of the picture at 2x
local YELLOW = { r = 208, g = 230, b = 0 }    -- the map's line, for the floor's number
local BRIGHT = { r = 255, g = 255, b = 0 }    -- and brighter under the mouse
local MINT = { r = 82, g = 255, b = 155 }
local WHITE = { r = 255, g = 255, b = 255 }

local FLOOR_ST = { size = 10.5, bold = true, outline = EDGE, color = YELLOW }
local FLOOR_HOT_ST = { size = 10.5, bold = true, outline = EDGE, color = BRIGHT }
local NAME_ST = { size = 10.5, outline = EDGE }
local TITLE_ST = { size = 13.5, bold = true }
local TEXT_ST = { size = 11.5, color = { r = 212, g = 226, b = 255 } }
local KEY_ST = { size = 10.5, bold = true, color = MINT, align = "center" }

-- The rings and glows, shared with the other parts (canvas.lua).
local ring, glow_rings = pic.ring, pic.glow_rings

-- An area's place in the game's map (1 to 16, a row of 4 at a time).
local function area_xy(i)
  return INSET + STEP * ((i - 1) % 4), INSET + STEP * ((i - 1) // 4)
end

-- A new area's glow (the mockup's drop-shadow(0 0 1px #fff7a0) drop-shadow(0 0 3px
-- rgba(255,236,80,.95)) on the game's map, its pixels `k` composed pixels each).
local function new_glows(k)
  return {
    { color = { r = 255, g = 236, b = 80 }, a = 0.95, sigma = 1.5 * k },
    { color = { r = 255, g = 247, b = 160 }, a = 1, sigma = 0.5 * k },
  }
end

-- The game's map at `size` design pixels: its pieces where the game lays them, each over the one
-- before as the game draws them. While a new area blinks, `variant` "fresh" lights it and the
-- party's mark with their glow, and "blank" leaves them and the new passage out.
local function map_picture(g, size, variant, ev)
  local s = size / MAP
  local cv = pic.new(0, 0, K)
  local function at(cg, x, y, w, h)
    cv:part(cg, nil, x * s, y * s, w * s, h * s)
  end
  local fresh = ev and variant == "fresh"
  local blank = ev and variant == "blank"
  local function glow_at(ax, ay, mask)
    local bx, by, bw, bh = cv:box(ax * s, ay * s, CELL * s, CELL * s)
    glow_rings(cv.layers, bx, by, bw, bh, new_glows(s * K), mask)
  end
  at(11371, 0, 0, MAP, MAP)
  for i = 1, 16 do
    if g.found[i] and not (blank and i == ev.area) then
      local x, y = area_xy(i)
      if fresh and i == ev.area and i ~= g.here then
        glow_at(x, y, 0.35)   -- the found area's own alpha (11372 is 35% cyan)
      end
      at(11372, x, y, CELL, CELL)
    end
  end
  for i = 1, 16 do
    local x, y = area_xy(i)
    if g.ns[i] and (i - 1) // 4 < 3 and not (blank and ev.ns == i) then
      at(11374, x + 6, y + 20, 10, 8)
    end
    if g.ew[i] and (i - 1) % 4 < 3 and not (blank and ev.ew == i) then
      at(11375, x + 20, y + 6, 8, 10)
    end
  end
  if g.here >= 1 and g.here <= 16 and not (blank and g.here == ev.area) then
    local x, y = area_xy(g.here)
    if fresh and g.here == ev.area then
      glow_at(x, y, 1)
    end
    at(11373, x, y, CELL, CELL)
  end
  if g.goal >= 1 and g.goal <= 16 then
    local x, y = area_xy(g.goal)
    at(11376, x, y, CELL, CELL)
  end
  return cv:make(KEY .. size .. "-" .. variant, size, size)
end

-- The square on a quest with no area map: the game's map greyed (the mockup's grayscale(1) and
-- brightness .6, .75 when lit): its yellow line grey and its squares' lines darker, the dark glass
-- kept; made at the game's size, then drawn into the square.
local function off_picture(lit)
  local line = lit and 148 or 118
  local cell = lit and 153 or 122
  local layers = { { cg = 11371 } }
  ring(layers, { r = line, g = line, b = line, a = 255 }, 1, 1, MAP - 2, MAP - 2)
  for i = 1, 16 do
    local x, y = area_xy(i)
    ring(layers, { r = cell, g = cell, b = cell, a = 160 }, x, y, CELL, CELL, "copy")
  end
  local full = image.compose(KEY .. (lit and "off-lit-1x" or "off-1x"), layers, { w = MAP, h = MAP })
  local cv = pic.new(0, 0, K)
  cv:part(full, nil, 0, 0, QUAD, QUAD)
  return cv:make(KEY .. (lit and "off-lit" or "off"), QUAD, QUAD)
end

-- The square lit (the mockup's drop-shadow(0 0 2px rgba(255,245,100,.9)) drop-shadow(0 0 6px
-- rgba(255,236,80,.45))), or white on the grey square (drop-shadow(0 0 3px rgba(255,255,255,.55))),
-- in a picture GLOW_M larger on each side, the square's place left clear; at GK at any size, the
-- sprite stretched to it.
local function glow_picture(white)
  local S = (QUAD + 2 * GLOW_M) * GK
  local o = GLOW_M * GK
  local layers = {}
  local glows = white and { { color = WHITE, a = 0.55, sigma = 1.5 * GK } } or {
    { color = { r = 255, g = 236, b = 80 }, a = 0.45, sigma = 3 * GK },
    { color = { r = 255, g = 245, b = 100 }, a = 0.9, sigma = 1 * GK },
  }
  glow_rings(layers, o, o, QUAD * GK, QUAD * GK, glows, 1)
  return image.compose(KEY .. (white and "glow-white" or "glow"), layers, { w = S, h = S })
end

-- An area under the mouse in the open map: the mockup's box-shadow 0 0 0 1px #fff, 0 0 4px 1px
-- rgba(255,255,255,.75) on the area's square, in the map's pixels at 1.8 times; the square itself
-- left clear. At K, as its line is sharp (at the largest size 152 layers of a picture's 256).
local HOV_M = 14                       -- design pixels round the square
local function hover_picture()
  local k = OPEN / MAP * K             -- composed pixels a map pixel
  local cell = r(CELL * k)
  local o = r(HOV_M * K)               -- whole pixels at any size
  local S = cell + 2 * o
  local layers = {}
  local line = r(k)                    -- the white line, a map pixel
  glow_rings(layers, o - line, o - line, cell + 2 * line, cell + 2 * line,
    { { color = WHITE, a = 0.75, sigma = 2 * k } }, 1)
  for d = 1, line do
    ring(layers, { r = 255, g = 255, b = 255, a = 255 }, o - d, o - d, cell + 2 * d, cell + 2 * d)
  end
  return image.compose(KEY .. "hover", layers, { w = S, h = S }), S / K, o / K
end

-- The camera's bar as the panel draws it: Close, the groove, Far (their second picture under the
-- mouse) and LOCKED over it.
local function bar_picture(look)
  local cv = pic.new(0, 0, K)
  cv:part(11321, { look == "close" and 40 or 0, 0, 40, 20 }, 0, 0, 40, BAR_H)
  cv:part(11301, { 857, 95, GROOVE_W, 20 }, GROOVE_X, 0, GROOVE_W, BAR_H)
  cv:part(11322, { look == "far" and 40 or 0, 0, 40, 20 }, FAR_X, 0, 40, BAR_H)
  if look == "locked" then
    cv:part(11323, nil, LOCK_X, 0, LOCK_W, BAR_H)
  end
  return cv:make(KEY .. "bar-" .. look, BAR_W, BAR_H)
end

-- The thumb as T_ScrollBar draws it at its least: 8 pixels of 10006 and its 2 pixel right edge;
-- lighter under the mouse (the mockup's brightness 1.3; 10006 is opaque).
local function thumb_picture(hot)
  local cv = pic.new(0, 0, K)
  cv:part(10006, { 0, 0, 8, 20 }, 0, 0, 8, BAR_H)
  cv:part(10006, { 1022, 0, 2, 20 }, 8, 0, 2, BAR_H)
  if hot then
    cv:fill(0, 0, THUMB_W, BAR_H, { r = 255, g = 255, b = 255, a = 64 })
  end
  return cv:make(KEY .. (hot and "thumb-hot" or "thumb"), THUMB_W, BAR_H)
end

-- The floor's plate, `w` wide: the map's frame (11371's three lines) round a dark glass (the
-- mockup's rgba(0,0,0,.62)) with its shadow (0 1px 4px rgba(0,0,0,.55)); "lit" with the square's
-- glow (a new floor), "hot" under the mouse (brightness 1.25 and drop-shadow(0 0 2px
-- rgba(255,255,255,.55))). PLATE_M of room on each side.
local function plate_picture(w, look)
  local M = PLATE_M
  local cv = pic.new(-M, -M, K)
  local bx, by, bw, bh = cv:box(0, 0, w, PLATE_H)
  -- the shadow, a pixel down
  glow_rings(cv.layers, bx, by + r(K), bw, bh, { { color = { r = 0, g = 0, b = 0 }, a = 0.55,
    sigma = 2 * K } }, 1)
  if look == "lit" then
    glow_rings(cv.layers, bx, by, bw, bh, {
      { color = { r = 255, g = 236, b = 80 }, a = 0.45, sigma = 3 * K },
      { color = { r = 255, g = 245, b = 100 }, a = 0.9, sigma = 1 * K },
    }, 1)
  elseif look == "hot" then
    glow_rings(cv.layers, bx, by, bw, bh, { { color = WHITE, a = 0.55, sigma = 1 * K } }, 1)
  end
  cv:fill(3, 3, w - 6, PLATE_H - 6, { r = 0, g = 0, b = 0, a = 158 })
  -- the map's frame: its corners and sides at a pixel each
  cv:part(11371, { 0, 0, 3, 3 }, 0, 0, 3, 3)
  cv:part(11371, { 107, 0, 3, 3 }, w - 3, 0, 3, 3)
  cv:part(11371, { 0, 107, 3, 3 }, 0, PLATE_H - 3, 3, 3)
  cv:part(11371, { 107, 107, 3, 3 }, w - 3, PLATE_H - 3, 3, 3)
  cv:part(11371, { 3, 0, 104, 3 }, 3, 0, w - 6, 3)
  cv:part(11371, { 3, 107, 104, 3 }, 3, PLATE_H - 3, w - 6, 3)
  cv:part(11371, { 0, 3, 3, 104 }, 0, 3, 3, PLATE_H - 6)
  cv:part(11371, { 107, 3, 3, 104 }, w - 3, 3, 3, PLATE_H - 6)
  if look == "hot" then
    -- the yellow line brighter
    local c = { r = BRIGHT.r, g = BRIGHT.g, b = BRIGHT.b, a = 255 }
    cv:fill(1, 1, w - 2, 1, c)
    cv:fill(1, PLATE_H - 2, w - 2, 1, c)
    cv:fill(1, 2, 1, PLATE_H - 4, c)
    cv:fill(w - 2, 2, 1, PLATE_H - 4, c)
  end
  return cv:make(KEY .. "plate-" .. look, w + 2 * M, PLATE_H + 2 * M)
end

-- The plate's text: the floor's number in the map's yellow and its name, `fw` and `nw` wide.
local function plate_text_picture(fl, name, fw, nw, hot)
  local w = fw + (name and 5 + nw or 0) + 4
  local cv = pic.new(-2, 0, K)
  cv:text(fl, 0, 0, fw + 1, PLATE_H, hot and FLOOR_HOT_ST or FLOOR_ST)
  if name then
    cv:text(name, fw + 5, 0, nw + 1, PLATE_H, NAME_ST)
  end
  return cv:make(KEY .. (hot and "plate-text-hot" or "plate-text"), w, PLATE_H), w
end

local pics = nil

local function make_pics()
  if pics and pics.k ~= K then
    pics = nil   -- another size (0.11.0): each composed again under its key
  end
  if not pics then
    local hov, hov_s, hov_m = hover_picture()
    pics = {
      k = K,
      glow = glow_picture(false), glow_white = glow_picture(true), off = off_picture(false),
      off_lit = off_picture(true), hover = hov, hover_s = hov_s, hover_m = hov_m, navy = pic.navy(),
      bar = {}, thumb = thumb_picture(false), thumb_hot = thumb_picture(true),
    }
    for _, look in ipairs({ "normal", "close", "far", "locked" }) do
      pics.bar[look] = bar_picture(look)
    end
  end
  return pics
end

-- Lines of a text no wider than `w` in a style, cut between words.
local function wrap(cv, text, w, st)
  local lines, line = {}, nil
  for word in text:gmatch("%S+") do
    local try = line and (line .. " " .. word) or word
    local tw = cv:text_width(try, st) or #try * 6
    if line and tw > w then
      lines[#lines + 1] = line
      line = word
    else
      line = try
    end
  end
  if line then
    lines[#lines + 1] = line
  end
  return lines
end

-- A legend: a title with its keys in the game's mint, and a line or two, in the navy balloon with
-- its tail toward what it names: at its right for a legend that opens to the left, the game's tail
-- turned column by column, else at its left as the game's balloon has it (0.11.0). Returns the
-- picture and its height.
local function tip_picture(key, title, keys, text)
  local cv = pic.new(0, 0, K)
  local lines = wrap(cv, text, TIP_W - 21, TEXT_ST)
  local h = 35 + 14 * #lines
  local bx = TIP_TO < 0 and 0 or TIP_TAIL   -- the balloon's left
  cv:nine(pics.navy, { 0, 0, 260, 80 }, { 14, 14, 14, 14 }, bx, 0, TIP_W, h, 1)
  if TIP_TO < 0 then
    for j = 0, 13 do
      cv:part(10297, { 13 - j, 43, 1, 19 }, TIP_W - 4 + j, 8.5, 1, 19)
    end
  else
    cv:part(10297, { 0, 43, 14, 19 }, 0, 8.5, 14, 19)
  end
  local x, y = bx + 11, 8
  local tw = cv:text_width(title, TITLE_ST) or #title * 8
  cv:text(title, x, y, tw + 2, 16, TITLE_ST)
  local kx = x + tw + 6
  for n, k in ipairs(keys or {}) do
    local kw = max(15, (cv:text_width(k, KEY_ST) or #k * 6) + 8)
    cv:fill(kx, y + 1, kw, 14, { r = 0, g = 0, b = 0, a = 128 })
    local mint = { r = MINT.r, g = MINT.g, b = MINT.b, a = 255 }
    cv:fill(kx, y + 1, kw, 1, mint)
    cv:fill(kx, y + 14, kw, 1, mint)
    cv:fill(kx, y + 2, 1, 12, mint)
    cv:fill(kx + kw - 1, y + 2, 1, 12, mint)
    cv:text(k, kx, y + 1, kw, 14, KEY_ST)
    kx = kx + kw + 3
    if n > 3 then
      break
    end
  end
  for i, line in ipairs(lines) do
    cv:text(line, x, y + 19 + 14 * (i - 1), TIP_W - 21, 14, TEXT_ST)
  end
  return cv:make(KEY .. "tip-" .. key, TIP_W + TIP_TAIL, h), h
end

-- ---- What the map shows ----

local st = nil   -- while on

local function log(fmt, ...)
  rq.log("modern-ui: " .. fmt:format(...))
end

local said = {}

local function say_once(key, fmt, ...)
  if not said[key] then
    said[key] = true
    log(fmt, ...)
  end
end

local function alive(s)
  return s ~= nil and s:alive()
end

-- A picture composed again under its key keeps its number, so the sprites named are given it again
-- at their next `put`.
local function renew(...)
  if st and st.set then
    for _, name in ipairs({ ... }) do
      local last = st.set[name]
      if last then
        last.cg = nil
      end
    end
  end
end

local function on_map()
  local ok, active = pcall(rq.dungeon.active)
  return ok and active == true
end

local function parts_active()
  local ok, v = pcall(ain.global, "g_sMapParts", "m_bActive")
  return ok and yes(v)
end

-- The map's own parts on a quest's map: the result screen at a quest's end makes them again,
-- inactive, and stays the game's.
local function mine()
  return on_map() and parts_active()
end

local function key_mode()
  local ok, v = pcall(ain.global, "g_sMapParts", "m_bInputKey")
  return ok and yes(v)
end

local function call_int(fn, ...)
  local ok, v = pcall(ain.call, fn, ...)
  return ok and math.type(v) == "integer" and v or nil
end

local function call_yes(fn, ...)
  local ok, v = pcall(ain.call, fn, ...)
  return ok and yes(v)
end

local function global_int(...)
  local ok, v = pcall(ain.global, ...)
  return ok and math.type(v) == "integer" and v or nil
end

local PARTS = { "g_sMapParts" }
local BUTTONS = { "g_sMapParts", "m_sButton" }
local AREA = { "g_sMapParts", "m_sArea" }
local SCROLL = { "g_sMapParts", "m_sScroll" }
local LOCK = { "g_sMapParts", "m_spLock" }

local function sound(fn)
  if st then
    st.sounds[fn] = (st.sounds[fn] or 0) + 1
  end
  local ok, err = pcall(ain.call, fn)
  if not ok then
    say_once(fn, "the sound %s: %s", fn, tostring(err))
  end
end

-- The game's area map's button now (700002 while it shows, else 700001).
local function first_id()
  return call_int("マップ部品_先頭ＩＤ") or AREA_SHOW
end

-- The camera's bar's value (its most is read with the rest, as it never changes).
local function scroll_value()
  return global_int("g_sMapParts", "m_sScroll", "m_nValue") or 0
end

-- A floor's names, read once a quest.
-- The floors' names of a mod's quest of floors (`rq.quests.get`'s `map.floors`), kept per quest; nil
-- for a quest without floors.
local function floor_names(quest)
  local c = st.floor_cache[quest]
  if c == nil then
    local ok, q = pcall(rq.quests.get, quest)
    if not ok then
      return nil   -- asked again at the next read
    end
    c = false
    local fl = type(q) == "table" and type(q.map) == "table" and q.map.floors or nil
    if type(fl) == "table" and #fl > 0 then
      c = {}
      for i, f in ipairs(fl) do
        c[i] = type(f) == "table" and type(f.name) == "string" and f.name or false
      end
    end
    st.floor_cache[quest] = c
  end
  return c or nil
end

local function read_game()
  local g = { found = {}, ns = {}, ew = {} }
  local made = global_int("g_sMapParts", "m_sArea", "m_nQuestNo") or 0
  g.made = made > 0
  g.quest = made > 0 and made or (call_int("クエスト_攻略番号") or 0)
  g.forbid = global_int("◆クエストエリア表示禁止") == 1
  local ok, open = pcall(ain.method, PARTS, "T_MapParts@getAreaShow")
  g.open = ok and yes(open)
  g.area_show = yes(select(2, pcall(ain.global, "g_sMapParts", "m_bAreaShow")))
  g.here = call_int("マップエリア番号") or 0
  g.goal = 0
  if g.made then
    g.goal = call_int("クエスト_ゴールエリア表示", g.quest) or 0
    for i = 1, 16 do
      g.found[i] = call_yes("クエスト_エリア表示_フラグ", g.quest, i)
      g.ns[i] = call_yes("クエスト_エリア表示_南", g.quest, i)
      g.ew[i] = call_yes("クエスト_エリア表示_東", g.quest, i)
    end
  end
  g.locked = yes(select(2, pcall(ain.global, "g_sMapParts", "m_bLockCamera")))
  local most = global_int("g_sMapParts", "m_sScroll", "m_nMax") or 26
  local page = global_int("g_sMapParts", "m_sScroll", "m_nPage") or 1
  g.most = max(0, most - page)
  local oki, info = pcall(rq.dungeon.info)
  if oki and type(info) == "table" then
    local names = math.type(info.floor) == "integer" and floor_names(g.quest) or nil
    if names then
      g.floor, g.floors, g.floor_name = info.floor, #names, names[info.floor] or nil
    end
  end
  return g
end

-- What the pictures are made from.
local function sig(g)
  local t = { g.quest, g.made and 1 or 0, g.forbid and 1 or 0, g.here, g.goal, g.floor or 0 }
  for i = 1, 16 do
    t[#t + 1] = (g.found[i] and 1 or 0) + (g.ns[i] and 2 or 0) + (g.ew[i] and 4 or 0)
  end
  return table.concat(t, ",")
end

local function has_map(g)
  return g ~= nil and g.made and not g.forbid
end

-- ---- The game's pieces ----

-- Hidden, or given back as T_MapParts::setShow(show) has them.
local function game_pieces(show)
  local function m(obj, fn, ...)
    local ok, err = pcall(ain.method, obj, fn, ...)
    if not ok then
      say_once(fn, "%s: %s", fn, tostring(err))
    end
  end
  local forbid = global_int("◆クエストエリア表示禁止") == 1
  local area_on = yes(select(2, pcall(ain.global, "g_sMapParts", "m_bAreaShow")))
  local locked = yes(select(2, pcall(ain.global, "g_sMapParts", "m_bLockCamera")))
  if forbid then
    m(AREA, "T_MapArea@setShow", false)
    m(BUTTONS, "T_ButtonGroup@setButtonShow", AREA_SHOW, show)
    m(BUTTONS, "T_ButtonGroup@setButtonShow", AREA_HIDE, false)
  else
    m(AREA, "T_MapArea@setShow", show and area_on)
    m(BUTTONS, "T_ButtonGroup@setButtonShow", AREA_SHOW, show and not area_on)
    m(BUTTONS, "T_ButtonGroup@setButtonShow", AREA_HIDE, show and area_on)
  end
  m(SCROLL, "T_ScrollBar@setShow", show)
  m(LOCK, "T_Sprite@setShow", show and locked)
end

-- ---- New areas ----

-- What the party has found on each quest and floor, to blink what is new.
local function seen_key(g)
  return g.quest .. ":" .. (g.floor or 0)
end

local function remember(g)
  local s = { found = {}, ns = {}, ew = {} }
  for i = 1, 16 do
    s.found[i], s.ns[i], s.ew[i] = g.found[i], g.ns[i], g.ew[i]
  end
  st.seen[seen_key(g)] = s
end

local function found_count(t)
  local n = 0
  for i = 1, 16 do
    if t[i] then
      n = n + 1
    end
  end
  return n
end

-- A new area since the last look on the same quest and floor (the party's own first), with a new
-- passage beside it; on a floor the party comes to, its plate lit, and its arrival blinking the first
-- time in the run. Nothing on another quest, nor on a new run of the same one (fewer areas found on
-- the floor than the last look's), which forgets what the last run found and only starts what the
-- next look compares with.
local function news(old, g)
  if not has_map(g) or not old or old.quest ~= g.quest then
    return nil
  end
  local before = st.seen[seen_key(g)]
  if before and found_count(g.found) < found_count(before.found) then
    local pre = g.quest .. ":"
    for k in pairs(st.seen) do
      if k:sub(1, #pre) == pre then
        st.seen[k] = nil
      end
    end
    return nil
  end
  local rise = nil
  if old.floor ~= g.floor then
    rise = { floor = true }
    if not before and g.here >= 1 and g.found[g.here] then
      rise.area = g.here
    end
  end
  if before then
    local area = nil
    if g.here >= 1 and g.found[g.here] and not before.found[g.here] then
      area = g.here
    else
      for i = 1, 16 do
        if g.found[i] and not before.found[i] then
          area = i
          break
        end
      end
    end
    if area then
      rise = rise or {}
      rise.area = area
      for i = 1, 16 do
        if g.ns[i] and not before.ns[i] and (i == area or i + 4 == area) then
          rise.ns = i
        end
        if g.ew[i] and not before.ew[i] and (i == area or i + 1 == area) then
          rise.ew = i
        end
      end
    end
  end
  return rise
end

-- ---- Layout ----

local function ease(k)
  return k < 0.5 and 4 * k * k * k or 1 - (-2 * k + 2) ^ 3 / 2
end

local function ramp(x, a, b)
  return max(0, min(1, (x - a) / (b - a)))
end

-- Where everything is at the opening's `e` (0 shut, 1 open, eased): the map grown from its corner,
-- and the floor's plate and the camera's bar on the corner's side, under the map (0.11.0: a map
-- that grows up keeps them under it when they fit above the frame's bottom, else stacks them over
-- it); then all of it moved inside the frame.
local function place(e)
  local m = (QUAD + (OPEN - QUAD) * e) * SC
  local L = { e = e, m = m, x = GX < 0 and RX - m or RX, y = GY > 0 and TOP or TOP - m, s = m / MAP }
  local pw = st.plate_w0
  local w = pw and (pw + (max(pw, OPEN) - pw) * e) * SC
  local bw = BAR_W * SC
  local under = GY > 0 or TOP + ((pw and 4 + PLATE_H or 0) + 6 + BAR_H) * SC <= F_FOOT
  if under then
    local foot = L.y + m
    if pw then
      L.plate = { GX < 0 and RX - w or RX, foot + 4 * SC, w, PLATE_H * SC }
      foot = foot + 4 * SC + PLATE_H * SC
    end
    L.bar = { GX < 0 and RX - bw or RX, foot + 6 * SC, bw, BAR_H * SC }
  else
    local head = L.y
    if pw then
      head = head - 4 * SC - PLATE_H * SC
      L.plate = { GX < 0 and RX - w or RX, head, w, PLATE_H * SC }
    end
    L.bar = { GX < 0 and RX - bw or RX, head - 6 * SC - BAR_H * SC, bw, BAR_H * SC }
  end
  -- inside the frame: the box round the map, the plate and the bar
  local b, p = L.bar, L.plate
  local x0, y0 = min(L.x, b[1]), min(L.y, b[2])
  local x1, y1 = max(L.x + m, b[1] + b[3]), max(L.y + m, b[2] + b[4])
  if p then
    x0, y0 = min(x0, p[1]), min(y0, p[2])
    x1, y1 = max(x1, p[1] + p[3]), max(y1, p[2] + p[4])
  end
  local nx, ny = layout.clamp(x0, y0, x1 - x0, y1 - y0)
  if nx ~= x0 or ny ~= y0 then
    local dx, dy = nx - x0, ny - y0
    L.x, L.y = L.x + dx, L.y + dy
    b[1], b[2] = b[1] + dx, b[2] + dy
    if p then
      p[1], p[2] = p[1] + dx, p[2] + dy
    end
  end
  return L
end

local function inside(rc, x, y, pad)
  pad = pad or 0
  return x >= rc[1] - pad and x < rc[1] + rc[3] + pad and y >= rc[2] - pad and y < rc[2] + rc[4] + pad
end

local function cell_rect(L, i)
  local ax, ay = area_xy(i)
  return { L.x + ax * L.s, L.y + ay * L.s, CELL * L.s, CELL * L.s }
end

local function known(g, i)
  return has_map(g) and (i == g.here or i == g.goal or g.found[i] == true)
end

local function thumb_x(L, v, most)
  return L.bar[1] + GROOVE_X * SC + (most > 0 and RUN * SC * v / most or 0)
end

-- What is under the mouse: "floor", the bar's "close", "far", "thumb", "groove" or "lock", the
-- square ("quad"), the open map ("map") or one of its areas ("cell", with its number).
local function hit(L, mx, my, bar_on)
  if L.plate and inside(L.plate, mx, my) then
    return "floor"
  end
  if bar_on then
    local b = L.bar
    if inside(b, mx, my) then
      if st.game.locked then
        return "lock"
      end
      local tx = thumb_x(L, st.value, st.most)
      if inside({ tx, b[2], THUMB_W * SC, BAR_H * SC }, mx, my, 2 * SC) then
        return "thumb"
      end
      if mx < b[1] + GROOVE_X * SC then
        return "close"
      end
      if mx >= b[1] + FAR_X * SC then
        return "far"
      end
      return "groove"
    end
  end
  if not inside({ L.x, L.y, L.m, L.m }, mx, my) then
    return nil
  end
  if L.e < 0.5 then
    return "quad"
  end
  for i = 1, 16 do
    if inside(cell_rect(L, i), mx, my) then
      return "cell", i
    end
  end
  return "map"
end

-- ---- Legends ----

local MAP_TIP = { "Area Map", { "M" }, "Click to close the map." }

-- An area by its square on the area map, as players and the wiki name it: the row's letter from the
-- top, A to D, and the column's number from the left, 1 to 4 (area 1 is A1, area 16 D4). The party's
-- area by its square too, as the drawer and the floor's plate show its name.
local function square(i)
  return string.char(65 + (i - 1) // 4) .. ((i - 1) % 4 + 1)
end

local function tip_of(target, cell)
  local g = st.game
  if not target or not g then
    return nil
  end
  if target == "quad" then
    if not has_map(g) then
      return { "Area Map", { "M" }, st.bar_only and "Click to close."
        or "This quest shows no area map. Click for the camera." }
    end
    return { "Area Map", { "M" }, "The areas you have found. Click to open." }
  end
  if target == "map" then
    return MAP_TIP
  end
  if target == "floor" then
    return { ("Floor %d of %d"):format(g.floor or 1, g.floors or 1), nil,
      "Stairs lead to the other floors." }
  end
  if target == "cell" then
    if not known(g, cell) then
      return MAP_TIP
    end
    if cell == g.here then
      return { square(cell), nil, cell == g.goal and "You are here. The quest's goal is in this area."
        or "You are here." }
    end
    if cell == g.goal then
      return { square(cell), nil, "The quest's goal is in this area." }
    end
    return { square(cell), nil, "The party has been here." }
  end
  if target == "lock" then
    return { "Camera locked", nil, "Locked until you clear this quest once." }
  end
  return { "Camera", { "PgUp", "PgDn" }, "Close or far. The mouse wheel does it too." }
end

-- The legend's anchor: the edge of what it names on the side the legend opens (its left by default),
-- at its middle.
local function tip_anchor(L, target, cell)
  local right = TIP_TO > 0
  if target == "floor" then
    local p = L.plate
    return right and p[1] + p[3] or p[1], p[2] + p[4] / 2
  end
  if target == "quad" or target == "map" then
    return right and L.x + L.m or L.x, L.y + L.m / 2
  end
  if target == "cell" then
    local rc = cell_rect(L, cell)
    return right and L.x + L.m or L.x, rc[2] + rc[4] / 2
  end
  local b = L.bar
  return right and b[1] + b[3] or b[1], b[2] + b[4] / 2
end

-- A legend's picture, kept by its text in one of TIP_SLOTS keys: a new text takes a free key, else
-- the one shown longest ago.
local function tip_cg(t)
  local text = t[1] .. "|" .. table.concat(t[2] or {}, ",") .. "|" .. t[3]
  local c = st.tips[text]
  if not c then
    local slot
    if st.tip_n < TIP_SLOTS then
      st.tip_n = st.tip_n + 1
      slot = st.tip_n
    else
      local old_text, old = nil, nil
      for tx, e in pairs(st.tips) do
        if not old or e.used < old.used then
          old_text, old = tx, e
        end
      end
      slot = old.slot
      st.tips[old_text] = nil
    end
    local cg, h = tip_picture(tostring(slot), t[1], t[2], t[3])
    c = { cg = cg, h = h, slot = slot }
    st.tips[text] = c
    st.composed = st.composed + 1
    renew("tip")
  end
  st.tip_use = st.tip_use + 1
  c.used = st.tip_use
  return c
end

-- ---- The pictures as the map shows them now ----

local function map_cg(size, variant)
  local g = st.game
  if not has_map(g) then
    return variant == "lit" and pics.off_lit or pics.off
  end
  local by = st.maps[size]
  if not by then
    by = {}
    st.maps[size] = by
  end
  local c = by[variant]
  if not c then
    c = map_picture(g, size, variant, st.ev)
    by[variant] = c
    st.composed = st.composed + 1
    renew("map")
  end
  return c
end

-- The floor's plate and text for this quest and floor.
local function make_plate(g)
  st.plate = nil
  st.plate_w0 = nil
  if not g.floor then
    return
  end
  local cv = pic.new(0, 0, K)
  local fl = "F" .. g.floor
  local fw = cv:text_width(fl, FLOOR_ST) or 14
  local name = g.floor_name
  local nw = 0
  if name then
    nw = cv:text_width(name, NAME_ST) or #name * 6
    local room = OPEN - 18 - fw - 5
    if nw > room then
      -- cut, as the mockup's ellipsis (three dots: the game's font has its ellipsis full width)
      local cut = name
      while #cut > 1 and nw > room do
        cut = cut:sub(1, utf8.offset(cut, -1) - 1)
        nw = cv:text_width(cut .. "...", NAME_ST) or #cut * 6
      end
      name = cut .. "..."
    end
  end
  local w0 = min(OPEN, ceil(fw + (name and 5 + nw or 0) + 18))
  local full = max(w0, OPEN)
  local p = { w0 = w0, full = full, name = name, looks = {} }
  for _, look in ipairs({ "normal", "lit", "hot" }) do
    p.looks[look] = plate_picture(full, look)
  end
  p.text, p.text_w = plate_text_picture(fl, name, fw, nw, false)
  p.text_hot = plate_text_picture(fl, name, fw, nw, true)
  st.composed = st.composed + 5
  st.plate = p
  st.plate_w0 = w0
  renew("plate_l", "plate_r", "plate_t")
end

-- ---- Sprites ----

local function new_sprite(cg, z, extra)
  local t = { cg = cg, x = 0, y = 0, z = z, alpha = 0, show = false }
  for k, v in pairs(extra or {}) do
    t[k] = v
  end
  return sprite.new(t)
end

local function make_sprites()
  st.s = {
    glow = new_sprite(pics.glow, Z),
    map = new_sprite(pics.off, Z + 1),
    hover = new_sprite(pics.hover, Z + 2),
    plate_l = new_sprite(pics.glow, Z + 1),
    plate_r = new_sprite(pics.glow, Z + 1),
    plate_t = new_sprite(pics.glow, Z + 2),
    bar = new_sprite(pics.bar.normal, Z + 1),
    thumb = new_sprite(pics.thumb, Z + 2),
    tip = new_sprite(pics.glow, Z + 40),
  }
  st.set = {}
end

-- A value as the last one set: a table (a part, `src`) by its fields.
local function same(a, b)
  if a == b then
    return true
  end
  if type(a) ~= "table" or type(b) ~= "table" then
    return false
  end
  for k, v in pairs(a) do
    if b[k] ~= v then
      return false
    end
  end
  for k in pairs(b) do
    if a[k] == nil then
      return false
    end
  end
  return true
end

-- A sprite's values set only when they change.
local function put(name, t)
  local s = st.s[name]
  if not alive(s) then
    return
  end
  local last = st.set[name]
  if not last then
    last = {}
    st.set[name] = last
  end
  local changed = nil
  for k, v in pairs(t) do
    if not same(last[k], v) then
      changed = changed or {}
      changed[k] = v
      last[k] = v
    end
  end
  if changed then
    s:set(changed)
  end
end

local function hide(name)
  put(name, { show = false })
end

local function each_sprite(fn)
  if st.s then
    for _, s in pairs(st.s) do
      if alive(s) then fn(s) end
    end
  end
end

-- ---- Agents ----

local function agents_set(list)
  local want = {}
  for _, a in ipairs(list or {}) do
    local rc = { label = a.label, x = floor(a.rc[1]), y = floor(a.rc[2]), w = max(1, floor(a.rc[3])),
      h = max(1, floor(a.rc[4])) }
    want[a.id] = true
    local s = ("%d,%d,%d,%d,%s"):format(rc.x, rc.y, rc.w, rc.h, rc.label)
    if st.agents[a.id] ~= s then
      local ok, err = pcall(agent.control, a.id, rc)
      if ok then
        st.agents[a.id] = s
      else
        say_once("agent" .. a.id, "the agents' %s: %s", a.id, tostring(err))
      end
    end
  end
  for id in pairs(st.agents) do
    if not want[id] then
      pcall(agent.control, id)
      st.agents[id] = nil
    end
  end
end

-- ---- What the game has, taken in ----

-- Each read draws what the game has; what is new is looked for only `at_rest`, as the map waits for
-- input (T_Map@checkInput): during a move the game's data is part old, part new (a floor of a mod's
-- quest is swapped in before its area is entered and marked found), and two looks then would give
-- the floor and its area as two news, the second in the place of the first.
local function take(g, at_rest)
  local old = st.game
  st.game = g
  st.toggled = false
  if not old or old.quest ~= g.quest then
    st.bar_only = false
    st.ev, st.rise = nil, nil
  end
  if not old or old.quest ~= g.quest or old.floor ~= g.floor or old.floor_name ~= g.floor_name then
    make_plate(g)
  end
  local s = sig(g)
  if s ~= st.sig then
    st.sig = s
    st.maps = {}
    st.news_due = true
    if st.ev then
      st.ev = nil   -- the area map changed under it: the next news starts its own
    end
  end
  if at_rest and st.news_due then
    st.news_due = false
    local rise = news(st.base, g)
    if has_map(g) then
      remember(g)
    end
    st.base = g
    if rise then
      local was = st.rise
      if was then   -- not shown yet: one news of both
        rise.floor = rise.floor or was.floor
        if not rise.area then
          rise.area, rise.ns, rise.ew = was.area, was.ns, was.ew
        end
      end
      st.rise = rise
    end
  end
end

local function read_now(at_rest)
  st.dirty = false
  st.look_at = rq.time_ms() + LOOK_MS
  take(read_game(), at_rest)
end

-- ---- Each update ----

local function hide_all()
  if st.s then
    for name in pairs(st.s) do
      hide(name)
    end
  end
  agents_set(nil)
end

-- The game's own bar moved (T_ScrollBar::scroll: the value kept in range, then the camera's length
-- and its saving by T_MapParts::scrollCameraLength).
local function scroll_to(v)
  local ok, err = pcall(ain.method, SCROLL, "T_ScrollBar@scroll", v)
  if not ok then
    say_once("scroll", "the camera's bar: %s", tostring(err))
  end
  st.steps = st.steps + 1
  st.value = scroll_value()
end

local function step_value(dir)
  local v = scroll_value()
  local to = max(0, min(st.game.most, v + dir))
  if to == v then
    return false
  end
  scroll_to(to)
  return true
end

local function drag_value(L, mx)
  local most = st.game.most
  local run = RUN * SC
  local p = mx - (L.bar[1] + GROOVE_X * SC) - st.drag.grab
  local v = most > 0 and r(max(0, min(run, p)) / run * most) or 0
  if v ~= scroll_value() then
    scroll_to(v)
  end
end

-- A click on the map: the game's AREA DISPLAY at the map's next look (or the camera's bar alone on a
-- quest with no area map).
local function toggle(now)
  if has_map(st.game) then
    st.pending = { at = now }
  else
    st.bar_only = not st.bar_only
    st.toggles = st.toggles + 1
  end
end

local function frame()
  local now = rq.time_ms()
  local dt = now - (st.frame_at or now)
  st.frame_at = now
  if not mine() or HIDDEN then
    if st.shown_on or next(st.agents) then
      hide_all()
      st.shown_on = false
    end
    st.alpha, st.wheel, st.tip_k = 0, 0, 0
    st.press, st.pending, st.drag, st.hot, st.tip_t, st.enter_down = nil, nil, nil, nil, nil, nil
    st.dirty = true
    return
  end
  if st.dirty then
    read_now()
  elseif now >= st.look_at then
    st.look_at = now + LOOK_MS
    local here = call_int("マップエリア番号") or 0
    if not st.game or here ~= st.game.here then
      read_now()
    end
  end
  local g = st.game
  if not g then
    return
  end
  if not st.s then
    make_sprites()
  end
  -- the HUD's fade, as the cards'
  local live = rq.dungeon.exploring()
  local cut = trans.since(st.input_at)   -- after a transition of the game's, none at once (cards.lua)
  local want = not cut and not modal.held() and live   -- out under another mod's page (modal.lua)
    and (now - st.input_at <= INPUT_MS or now < st.hold_until or st.press ~= nil)
  local aim = want and 1 or 0
  if st.alpha ~= aim then
    local step = cut and 1 or dt / FADE_MS
    st.alpha = aim > st.alpha and min(1, st.alpha + step) or max(0, st.alpha - step)
  end
  local shown = st.alpha > 0
  -- a new area: its blink while the map shows
  if st.rise and shown then
    st.ev = { area = st.rise.area, ns = st.rise.ns, ew = st.rise.ew, floor = st.rise.floor, t = 0 }
    st.rise = nil
    st.events = st.events + 1
    if st.maps then
      for _, by in pairs(st.maps) do
        by.fresh, by.blank = nil, nil
      end
    end
  end
  local ev = st.ev
  if ev and shown then
    ev.t = ev.t + dt
    if ev.t >= EVENT_MS then
      st.ev = nil
      ev = nil
    end
  end
  -- open: the game's AREA DISPLAY (or, with no area map, the bar alone); animated while shown
  local mapped = has_map(g)
  local open = mapped and g.open or (not mapped and st.bar_only)
  local kt = open and 1 or 0
  if not shown then
    st.k = kt
  elseif st.k ~= kt then
    st.k = kt > st.k and min(1, st.k + dt / OPEN_MS) or max(0, st.k - dt / CLOSE_MS)
  end
  local ek = ease(st.k)
  local L = place(mapped and ek or 0)
  -- the camera's bar: in the open map, else for a moment after the camera moved
  local wt = now < st.bar_until and 1 or 0
  if st.wheel ~= wt then
    st.wheel = wt > st.wheel and min(1, st.wheel + dt / BAR_IN_MS) or max(0, st.wheel - dt / BAR_OUT_MS)
  end
  local bar_a
  if mapped then
    bar_a = st.k > 0 and ramp(ek, BAR_FROM, 1) or st.wheel
  else
    bar_a = max(ek, st.wheel)
  end
  st.most = g.most
  if bar_a > 0 or st.press then
    st.value = scroll_value()   -- read only while the bar shows
  end
  -- the mouse: it counts in the keys' mode only once the player moves it
  local mx, my, left, _, pressed, released = input.mouse()
  local keys = key_mode()
  if keys then
    if not st.keys_on then
      st.keys_on, st.mouse_moved = true, false
    elseif st.mx and (mx ~= st.mx or my ~= st.my) and not (st.warp and abs(mx - st.warp[1]) <= 3
        and abs(my - st.warp[2]) <= 3) then
      st.mouse_moved = true
    end
  else
    st.keys_on, st.sel_area = false, false
  end
  st.mx, st.my = mx, my
  -- none of it while a piece holds the mouse and the keys for itself (the menu's open card)
  local busy = modal.busy()
  local counts = shown and (not keys or st.mouse_moved) and not busy
  local target, cell = nil, nil
  if counts then
    target, cell = hit(L, mx, my, bar_a > 0.5)
  end
  if target or st.press then
    hud.block_game_input()
  end
  -- hover: the game's select sound on the square, the map and the bar's arrows
  local over = (target == "quad" or target == "map" or target == "cell") and "map" or target
  if over ~= st.over then
    if over == "map" or over == "close" or over == "far" then
      sound("効果音_選択")
    end
    st.over = over
  end
  -- presses; one held as a piece takes the mouse for itself is let go (a drag or a held arrow would
  -- go on moving the camera)
  if busy then
    st.press, st.drag = nil, nil
  end
  if shown and pressed and target and not modal.other_page() then   -- not under another mod's page
    if target == "quad" or target == "map" or target == "cell" then
      st.press = "map"
      sound("効果音_クリック")
    elseif target == "close" or target == "far" then
      local dir = target == "close" and -1 or 1
      if step_value(dir) then
        sound("効果音_クリック")
        st.press = target
        st.repeat_at = now + REPEAT_FIRST
      else
        sound("効果音_エラー")
        st.press = "dead"
      end
    elseif target == "thumb" or target == "groove" then
      local tx = thumb_x(L, st.value, st.most)
      st.drag = { grab = target == "thumb" and mx - tx or THUMB_W * SC / 2 }
      st.press = "drag"
      sound("効果音_ドラッグ")
      drag_value(L, mx)
    elseif target == "lock" then
      sound("効果音_エラー")
      st.press = "dead"
    end
  end
  if st.press then
    if not left or released then
      if st.press == "map" and released and (target == "quad" or target == "map" or target == "cell") then
        toggle(now)
      elseif st.press == "drag" then
        sound("効果音_ドロップ")
      end
      st.press, st.drag = nil, nil
    elseif st.press == "drag" then
      drag_value(L, mx)
    elseif (st.press == "close" or st.press == "far") and now >= st.repeat_at then
      if step_value(st.press == "close" and -1 or 1) then
        st.repeat_at = max(now, st.repeat_at + REPEAT_MS)
      else
        st.repeat_at = now + 1e9
      end
    end
    if not shown then
      st.press, st.drag = nil, nil
    end
  end
  -- the bar stays while the mouse is on it, or holds one of its parts, with the map shut (not while
  -- the map shrinks under the mouse after a click on it)
  local on_bar = target == "close" or target == "far" or target == "thumb" or target == "groove"
    or target == "lock"
  if (on_bar or (st.press and st.press ~= "map")) and not open and bar_a > 0 then
    st.bar_until = max(st.bar_until, now + 300)
  end
  -- Enter on the area map the game's key cursor is on (its own hidden button takes none)
  local enter = input.key(13)
  if keys and shown and not busy then
    if enter and not st.enter_was and not left and st.sel_area and not modal.other_page() then
      st.enter_down = true
      sound("効果音_クリック")
    end
    if st.enter_down and not enter then
      st.enter_down = nil
      toggle(now)
    end
  else
    st.enter_down = nil
  end
  st.enter_was = enter
  -- the legend: after a moment on the same thing
  local tip_target = target
  local tip_cell = cell
  if not tip_target and keys and st.sel_area and not busy then
    tip_target = L.e < 0.5 and "quad" or "map"
  end
  if st.press == "drag" then
    tip_target = "thumb"
  end
  local tkey = tip_target and (tip_target .. (tip_cell or "")) or nil
  if tkey ~= st.tip_t then
    st.tip_t, st.tip_held = tkey, 0
  else
    st.tip_held = st.tip_held + dt
  end
  st.tip_k = tkey and max(0, min(1, (st.tip_held - TIP_WAIT) / TIP_MS)) or 0
  -- the opacity at rest (0.11.0): whole while the map is open or opening, under the mouse or the
  -- keys' cursor, held, while its bar shows or while a new area blinks; the layout's at rest, each
  -- way over the fade's time
  local full = (open or st.k > 0 or target ~= nil or (keys and st.sel_area) or st.press ~= nil
    or bar_a > 0 or ev ~= nil) and 1 or 0
  if not shown then
    st.full = full
  elseif st.full ~= full then
    st.full = full > st.full and min(1, st.full + dt / FADE_MS) or max(0, st.full - dt / FADE_MS)
  end
  -- ---- the sprites ----
  local a = r(st.alpha * (REST_A + (1 - REST_A) * st.full) * 255)
  st.shown_on = shown
  if not shown then
    hide_all()
    return
  end
  -- the square lit: under the mouse, on the keys' cursor, or while a new area blinks, shut
  local lit = L.e < 0.5 and (target == "quad" or (keys and st.sel_area) or ev ~= nil)
  local variant = "normal"
  if ev and mapped and ev.area then
    variant = ev.t % 1000 < BLINK_MS and "fresh" or "blank"
  end
  local size = L.m >= SWITCH * SC and OPEN or QUAD
  st.variant, st.size = variant, size
  local mcg
  if mapped then
    mcg = map_cg(size, variant)
  else
    mcg = lit and pics.off_lit or pics.off
  end
  put("map", { cg = mcg, x = px(L.x), y = px(L.y), w = px(L.m), h = px(L.m), alpha = a, show = true })
  if lit then
    local gs = L.m / QUAD
    put("glow", { cg = mapped and pics.glow or pics.glow_white, x = px(L.x - GLOW_M * gs),
      y = px(L.y - GLOW_M * gs), w = px((QUAD + 2 * GLOW_M) * gs), h = px((QUAD + 2 * GLOW_M) * gs),
      alpha = a, show = true })
  else
    hide("glow")
  end
  -- an area under the mouse, outlined in the open map
  if target == "cell" and known(g, cell) and L.e >= 0.5 then
    local rc = cell_rect(L, cell)
    local hs = L.s / (OPEN / MAP)
    local hm = pics.hover_m * hs
    put("hover", { x = px(rc[1] - hm), y = px(rc[2] - hm), w = px(pics.hover_s * hs),
      h = px(pics.hover_s * hs), alpha = a, show = true })
  else
    hide("hover")
  end
  -- the floor's plate: its two halves part as it widens, the text in the middle
  local p = st.plate
  if p and L.plate then
    local look = "normal"
    if ev and ev.floor then
      look = (ev.t % 1000 < BLINK_MS) and "lit" or "normal"
    elseif target == "floor" then
      look = "hot"
    end
    st.plate_look = look
    local w = L.plate[3]
    local M = PLATE_M
    local full_px = r((p.full + 2 * M) * K)
    local ph = r((PLATE_H + 2 * M) * K)
    -- the halves meet on a whole game unit: the 1x frame halves a part's source and rounds its
    -- place, so a join on a half left a column of neither (a dark seam on "F1 Lab Map 1F"); a
    -- picture's pixel is half a game unit at any size
    local all = min(full_px, r((w / SC + 2 * M) * K))
    local lw = PX * floor(all / (2 * PX))
    local rw = all - lw
    local x0 = px(L.plate[1] - M * SC)
    put("plate_l", { cg = p.looks[look], src = { x = 0, y = 0, w = lw, h = ph },
      x = x0, y = px(L.plate[2] - M * SC), w = lw / PX, h = (PLATE_H + 2 * M) * SC, alpha = a,
      show = true })
    put("plate_r", { cg = p.looks[look], src = { x = full_px - rw, y = 0, w = rw, h = ph },
      x = x0 + lw / PX, y = px(L.plate[2] - M * SC), w = rw / PX, h = (PLATE_H + 2 * M) * SC,
      alpha = a, show = true })
    put("plate_t", { cg = look == "hot" and p.text_hot or p.text,
      x = px(L.plate[1] + (w - p.text_w * SC) / 2), y = px(L.plate[2]), w = p.text_w * SC,
      h = PLATE_H * SC, alpha = a, show = true })
  else
    st.plate_look = nil
    hide("plate_l")
    hide("plate_r")
    hide("plate_t")
  end
  -- the camera's bar
  local ba = r(a * bar_a)
  if ba > 0 then
    local look = "normal"
    if g.locked then
      look = "locked"
    elseif (target == "close" or st.press == "close") and st.value > 0 then
      look = "close"
    elseif (target == "far" or st.press == "far") and st.value < st.most then
      look = "far"
    end
    st.bar_look = look
    put("bar", { cg = pics.bar[look], x = px(L.bar[1]), y = px(L.bar[2]), w = BAR_W * SC,
      h = BAR_H * SC, alpha = ba, show = true })
    if g.locked then
      hide("thumb")
    else
      local hot = target == "thumb" or st.press == "drag"
      put("thumb", { cg = hot and pics.thumb_hot or pics.thumb, x = px(thumb_x(L, st.value, st.most)),
        y = px(L.bar[2]), w = THUMB_W * SC, h = BAR_H * SC, alpha = ba, show = true })
    end
  else
    st.bar_look = nil
    hide("bar")
    hide("thumb")
  end
  -- the legend
  local t = st.tip_k > 0 and tip_of(tip_target, tip_cell) or nil
  if t then
    local c = tip_cg(t)
    local ax, ay = tip_anchor(L, tip_target, tip_cell)
    local ta = r(a * st.tip_k)
    -- its tail's point 2 from what it names, sliding out from it; to the right mirrored (0.11.0),
    -- then inside the frame
    local tw, th = (TIP_W + TIP_TAIL) * SC, c.h * SC
    local tx
    if TIP_TO < 0 then
      tx = ax - (TIP_W + 12) * SC + (1 - st.tip_k) * TIP_SLIDE * SC
    else
      tx = ax + 2 * SC - (1 - st.tip_k) * TIP_SLIDE * SC
    end
    local ty
    tx, ty = layout.clamp(tx, ay - 22 * SC, tw, th)
    put("tip", { cg = c.cg, x = px(tx), y = px(ty), w = tw, h = th, alpha = ta, show = ta > 0 })
    st.tip_shown = t[1]
  else
    hide("tip")
    st.tip_shown = nil
  end
  st.L, st.bar_a, st.hot, st.hot_cell, st.lit = L, bar_a, target, cell, lit
  -- agents: the square or the open map under the game's ids, and the bar's arrows while it shows
  local list = {}
  if L.e < 0.5 then
    list[#list + 1] = { id = "area-show", label = "Area Display", rc = { L.x, L.y, L.m, L.m } }
  else
    list[#list + 1] = { id = "area-hide", label = "Area Display", rc = { L.x, L.y, L.m, L.m } }
  end
  if bar_a > 0.5 then
    list[#list + 1] = { id = "camera-close", label = "Camera Close", rc = { L.bar[1], L.bar[2], 40 * SC,
      BAR_H * SC } }
    list[#list + 1] = { id = "camera-far", label = "Camera Far", rc = { L.bar[1] + FAR_X * SC, L.bar[2],
      40 * SC, BAR_H * SC } }
  end
  agents_set(list)
end

-- ---- The map's loop ----

-- After T_Map::checkKey found nothing: a click on the map gives the map's loop the game's AREA
-- DISPLAY, so its exec is the game's; in the keys' mode M as the game's hidden button would take it
-- (the click sound, the key's release waited for).
local function check_key(h)
  if not st or (math.type(h.result) == "integer" and h.result > 0) or not mine() then
    return
  end
  local now = rq.time_ms()
  local p = st.pending
  if p then
    st.pending = nil
    if now - p.at <= PENDING_MS and has_map(st.game) then
      st.runs = st.runs + 1
      st.toggled = true
      h.result = first_id()
      return
    end
  end
  if not key_mode() or not input.key(77) then
    return
  end
  local okd, down = pcall(ain.call, "キー_押下", 77)
  if okd and yes(down) then
    sound("効果音_クリック")
    pcall(ain.call, "キー_離し待ち", 77, true)
    if has_map(st.game) then
      st.runs = st.runs + 1
      h.result = first_id()
    else
      st.bar_only = not st.bar_only
      st.toggles = st.toggles + 1
    end
  end
end

-- The arrows from the area map's hidden button: its id in the place of the 0 the input check gave,
-- so the map's moves (and Modern UI's column, and the map tabs) go on from it.
local function from_area(h)
  if not st or not st.sel_area or not key_mode() then
    return
  end
  local id = h.args[1]
  if math.type(id) == "integer" and id <= 0 then
    h.args[1] = first_id()
  end
end

-- ---- On and off ----

---Starts the area map.
function A.start()
  if st then
    return
  end
  -- its place, size and opacity at rest from the layout (0.11.0): the corner it grows from is the
  -- box's on the frame's nearer side, and its legends open toward the frame's middle
  local bx, by, bw, bh, s = layout.box("map")
  local hs, vs = layout.side("map")
  local _, fy, _, fh = layout.frame()
  SC, K = s, PX * s
  GX = hs == "right" and -1 or 1
  GY = vs == "top" and 1 or -1
  RX = GX < 0 and bx + bw or bx
  TOP = GY > 0 and by or by + bh
  TIP_TO = hs == "right" and -1 or 1
  REST_A = layout.alpha("map")
  HIDDEN = not layout.shown("map")
  F_FOOT = fy + fh
  BOX, SIDE = { x = bx, y = by, w = bw, h = bh, s = s }, { hs, vs, h = hs, v = vs }
  A.RX, A.TOP = RX, TOP
  make_pics()
  st = {
    full = 0,
    alpha = 0, k = 0, wheel = 0, tip_k = 0, tip_held = 0, input_at = -1e9, hold_until = -1e9,
    bar_until = -1e9, look_at = 0, dirty = true, agents = {}, seen = {}, floor_cache = {}, maps = {},
    tips = {}, tip_n = 0, tip_use = 0, composed = 0, events = 0, runs = 0, toggles = 0, steps = 0,
    moves = 0,
    sounds = {}, value = 0, most = 25, bar_only = false, sel_area = false,
  }
  local hook = ain.hook
  local function hide_game()
    if st and parts_active() then
      game_pieces(false)
    end
  end
  st.offs = {
    -- the game's pieces hidden whenever the map's parts show them, and what they show read again
    hook("T_MapParts@setShow", { after = function(h)
      if not st then return end
      st.dirty = true
      if yes(h.args[1]) then hide_game() end
    end }),
    hook("T_MapParts@resume", { after = function()
      hide_game()
      if st then st.dirty = true end
    end }),
    hook("マップ部品_作成", { after = function()
      hide_game()
      if st then st.dirty = true end
    end }),
    -- the map waits for input: the party stands in its area, so what is new is looked for here
    hook("T_Map@checkInput", { before = function()
      if not st then return end
      st.input_at = rq.time_ms()
      if st.news_due and mine() then
        read_now(true)
      end
    end }),
    hook("T_Map@checkKey", { after = check_key }),
    -- the camera moved: the bar shows a moment with the map shut, and the HUD stays while the
    -- game's own loop holds the map's (a held PgUp)
    hook("T_MapParts@scrollCameraLength", { before = function()
      if not st then return end
      local now = rq.time_ms()
      st.moves = st.moves + 1
      st.hold_until = now + HOLD_MS
      st.bar_until = now + BAR_MS
    end }),
    -- the area map's button the game's key cursor is on
    hook("T_Map@setSelect", { before = function(h)
      if not st then return end
      local id = h.args[1]
      if id == AREA_SHOW or id == AREA_HIDE then
        st.sel_area = yes(h.args[2])
      elseif yes(h.args[2]) then
        st.sel_area = false
      end
    end }),
    hook("T_MapParts@resetSelect", { after = function()
      if st then st.sel_area = false end
    end }),
    hook("マウス_位置設定", { before = function(h)
      if st and math.type(h.args[1]) == "integer" and math.type(h.args[2]) == "integer" then
        st.warp = { h.args[1], h.args[2] }
        st.mouse_moved = false
      end
    end }),
    hook("マップ_上矢印", { before = from_area }),
    hook("マップ_下矢印", { before = from_area }),
    hook("マップ_左矢印", { before = from_area }),
    hook("マップ_右矢印", { before = from_area }),
  }
  st.off_frame = rq.on_frame(frame)
  if mine() then
    game_pieces(false)
  end
end

function A.stop()
  if not st then
    return
  end
  for _, off in ipairs(st.offs) do
    off()
  end
  st.off_frame()
  agents_set(nil)
  each_sprite(function(s) s:remove() end)
  if mine() then
    local okb, made = pcall(ain.method, { "g_sMapParts", "m_spBase" }, "T_Sprite@isCreated")
    if okb and yes(made) then
      local ok, show = pcall(ain.method, PARTS, "T_MapParts@getShow")
      game_pieces(ok and yes(show))
    end
  end
  st = nil
end

-- ---- For the Test Lab ----

local function sprite_info(s)
  if not alive(s) then
    return nil
  end
  local g = s:get()
  local e = { x = g.x, y = g.y, w = g.w, h = g.h, shown = g.show, alpha = g.alpha, cg = g.cg }
  if g.src then
    e.src_x, e.src_w = g.src.x, g.src.w
  end
  return e
end

local function copy_game(g)
  if not g then
    return nil
  end
  local c = {}
  for k, v in pairs(g) do
    if type(v) == "table" then
      local t = {}
      for k2, v2 in pairs(v) do t[k2] = v2 end
      c[k] = t
    else
      c[k] = v
    end
  end
  return c
end

---What the map shows now, for the Test Lab.
function A.debug()
  if not st then
    return { on = false }
  end
  local now = rq.time_ms()
  local out = {
    on = true, hidden = HIDDEN, alpha = st.alpha, k = st.k, wheel = st.wheel, bar_a = st.bar_a, hot = st.hot,
    hot_cell = st.hot_cell, lit = st.lit, sel_area = st.sel_area, press = st.press,
    variant = st.variant, size = st.size, plate_look = st.plate_look, bar_look = st.bar_look,
    pending = st.pending ~= nil, tip = st.tip_shown, tip_k = st.tip_k, bar_only = st.bar_only,
    keys_on = st.keys_on, mouse_moved = st.mouse_moved, composed = st.composed, events = st.events,
    runs = st.runs, toggles = st.toggles, steps = st.steps, moves = st.moves, value = st.value,
    most = st.most, input_age = now - st.input_at, news_due = st.news_due == true,
    game = copy_game(st.game),
    ev = st.ev and { area = st.ev.area, ns = st.ev.ns, ew = st.ev.ew, floor = st.ev.floor, t = st.ev.t }
      or nil,
    rise = st.rise and { area = st.rise.area, floor = st.rise.floor } or nil,
    plate = st.plate and { w0 = st.plate.w0, full = st.plate.full, text_w = st.plate.text_w,
      name = st.plate.name } or nil,
    layout = st.L and { e = st.L.e, m = st.L.m, x = st.L.x, y = st.L.y,
      plate = st.L.plate and { table.unpack(st.L.plate) } or nil, bar = { table.unpack(st.L.bar) } } or nil,
    sprites = {}, agents = {}, sounds = {}, said = {},
    -- the layout's (0.11.0): its box and side at start, the opacity at rest, how whole it is now (0
    -- at rest, 1 whole), and the corner it grows from with its ways
    box = { x = BOX.x, y = BOX.y, w = BOX.w, h = BOX.h, s = BOX.s },
    side = { SIDE[1], SIDE[2], h = SIDE.h, v = SIDE.v },
    rest_alpha = REST_A, full = st.full,
    corner = { x = RX, y = TOP, gx = GX, gy = GY, tip = TIP_TO },
  }
  if st.s then
    for name, s in pairs(st.s) do
      out.sprites[name] = sprite_info(s)
    end
  end
  for fn, n in pairs(st.sounds) do
    out.sounds[fn] = n
  end
  for id, s in pairs(st.agents) do
    out.agents[id] = s
  end
  for k in pairs(said) do
    out.said[#out.said + 1] = k
  end
  -- the game's pieces
  local ok, b = pcall(ain.method, { "g_sMapParts", "m_sArea", "m_spBase" }, "T_Sprite@getShow")
  out.game_area = ok and yes(b)
  ok, b = pcall(ain.method, BUTTONS, "T_ButtonGroup@getButtonShow", AREA_SHOW)
  out.game_show = ok and yes(b)
  ok, b = pcall(ain.method, BUTTONS, "T_ButtonGroup@getButtonShow", AREA_HIDE)
  out.game_hide = ok and yes(b)
  ok, b = pcall(ain.global, "g_sMapParts", "m_sScroll", "m_bShow")
  out.game_scroll = ok and yes(b)
  ok, b = pcall(ain.method, LOCK, "T_Sprite@getShow")
  out.game_lock = ok and yes(b)
  return out
end

---Reads what the game has at the next update.
function A.refresh()
  if st then
    st.dirty = true
  end
end

---Whether the area map, as last laid out, is under a point while it shows: the Magnum bar beside it
---takes no mouse there.
function A.covers(mx, my)
  if not st or not st.L or not st.game or (st.alpha or 0) <= 0.5 then
    return false
  end
  return hit(st.L, mx, my, (st.bar_a or 0) > 0.5) ~= nil
end

---How far the area map is open, 0 shut to 1 open, as it grows and shrinks; 0 on a quest with no
---area map. Open, it covers the menu's button.
function A.open_k()
  if not st or not has_map(st.game) then
    return 0
  end
  return st.k
end

---Shuts the open area map, or the camera's bar shown alone on a quest with no area map, as a click
---on it does: the game's own AREA DISPLAY at the map's next input check. Whether it shut one.
function A.shut()
  if not st then
    return false
  end
  if has_map(st.game) then
    -- asked already, or the game's AREA DISPLAY run since the last look at the game, which may still
    -- say open: nothing more, as a second one would open it again
    if st.pending or st.toggled then
      return true
    end
    if st.game.open then
      st.pending = { at = rq.time_ms() }
      return true
    end
  elseif st.bar_only then
    st.bar_only = false
    st.toggles = st.toggles + 1
    return true
  end
  return false
end

---Composes the open map's picture again `n` times, for the Test Lab's cost: how many and the ms.
function A.recompose(n)
  if not st or not st.game or not has_map(st.game) then
    return 0, 0
  end
  local made, start = 0, rq.time_ms()
  for _ = 1, n or 1 do
    map_picture(st.game, OPEN, "normal", nil)
    made = made + 1
  end
  st.maps = {}
  renew("map")
  return made, rq.time_ms() - start
end

---For the Test Lab's cost: an update's work `n` times over (nothing changed) and the game's area
---map read `n // 10` times, each in microseconds.
function A.bench(n)
  if not st then
    return 0, 0
  end
  n = n or 1000
  local t0 = rq.time_ms()
  for _ = 1, n do
    frame()
  end
  local t1 = rq.time_ms()
  local reads = max(1, n // 10)
  for _ = 1, reads do
    read_game()
  end
  local t2 = rq.time_ms()
  return (t1 - t0) * 1000 / n, (t2 - t1) * 1000 / reads
end

-- RX and TOP the corner the map grows from, the default's until start sets the layout's (0.11.0);
-- the rest design sizes, at the layout's size 1 (debug's box.s).
A.RX, A.TOP, A.QUAD, A.OPEN, A.MAP, A.BAR_W, A.BAR_H = RX, TOP, QUAD, OPEN, MAP, BAR_W, BAR_H
A.GROOVE_X, A.FAR_X, A.THUMB_W, A.RUN, A.PLATE_H = GROOVE_X, FAR_X, THUMB_W, RUN, PLATE_H
A.EVENT_MS, A.BAR_MS, A.OPEN_MS, A.CLOSE_MS = EVENT_MS, BAR_MS, OPEN_MS, CLOSE_MS
A.area_xy = area_xy

return A
