-- Modern UI's PARTY tab (0.4.0): the quest panel's buttons made into one column at the screen's
-- left edge, in the place of the game's ABANDON, FAST MOVE, QUEST STORAGE and PARTY, the
-- reinforcements' count and the quest storage's mark.
--
-- How the game has them (its code, read for this):
-- * T_MapParts::create makes 700003 ABANDON (Delete), 700004 QUEST STORAGE (Q), 700005 PARTY (P),
--   700011 FAST MOVE [OFF] and 700012 [ON] (both W, one shown by 移動速度()), m_sCount (the
--   reinforcements left over the most, パーティ入れ替え残り回数(0) and パーティ入れ替え回数最大(): 99
--   over 99 with no limit) and m_sMark (a mark for each item of the quest storage, アイテム倉庫_数(8,
--   0, 0), up to 15). setShow shows all of them; setWalkSpeed, setAreaShow and setLockCamera call
--   it again. updateButton makes PARTY active while クエスト_パーティ編成可能().
-- * A hidden button takes no mouse and no key. T_Map::checkSelect asks checkInput, then checkKey
--   (only in the keys' mode, Space, does it ask the map's parts for their keys); an id over 0 goes to
--   exec, T_MapParts::exec: 700003 execGiveUp (the storage to give up from, or "Abandon this
--   quest?"), 700004 execStore, 700005 execParty, 700011 and 700012 setWalkSpeed. A shown button
--   plays the select sound under the mouse, the click sound as it goes down, and on an inactive one
--   only the error sound.
-- * The arrows in the keys' mode (T_Map::moveUp and the others) go from the id the input check gave,
--   0 for a hidden button, then from the one they selected (T_Map::setSelect); each check of the
--   map's loop starts with no button selected (T_Map::resetSelect).
--
-- Modern UI's tab is a column in the cards' frame, 68 pixels wide shut (the icons) and 348 open: a
-- row for each button with its icon, its name and key, a short legend and its value in the game's
-- number box. The mouse on it opens it; a click on a row runs the game's own button (an after hook on
-- T_Map@checkKey gives the map's loop its id), with the game's sounds, so everything after is the
-- game's. In the keys' mode the keys and the arrows reach it as the game's buttons, and Enter on the
-- selected row runs it. An item into the quest storage blinks its new cells for 3 s. The game's
-- pieces are hidden while the map's parts are the map's own, and given back when Modern UI goes off.
-- Agents find the rows under the game's ids (party, storage, walk-fast or walk-slow, abandon).
--
-- Since 0.11.0 the layout (layout.lua) gives the frame's top, its size and its opacity at rest. The
-- tab stays on the screen's left edge, its left off the screen as before, and opens to the right
-- whatever its height, as its frame is drawn for that side; nothing of it opens up or down, and "+N"
-- is kept inside the frame F. Its pictures are composed at twice the size, so HD mode still draws
-- them one to one, and every place inside it is its design place times the size.

local P = {}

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

-- ---- Sizes ----

-- Laid out as the mockup lays it, in design pixels that are the screen's at 1024 by 768 at size 1;
-- the pictures are composed at twice that, so HD mode draws them one to one. The frame's place, the
-- size and the opacity at rest are the layout's, taken at start() (0.11.0): the module is loaded
-- before the layout is read.
local K = 2                        -- composed pixels a design pixel: twice the size
local SIZE = 1                     -- the layout's size: every place in the tab is times it
local REST = 1                     -- the layout's opacity at rest
local HIDDEN = false               -- hidden by the layout: started, the game's own part kept hidden, nothing drawn
local FX, TOP, H = -12, 428, 184   -- the frame's left (its left side off the screen), top and height
local W0, W1 = 68, 348             -- its width shut and open
local CLIP_W, CLIP_H = W1 - 24, 160
local Z = 300                      -- "cards"
local ORDER = { "abandon", "fast", "store", "party" }
local ROW_Y = { abandon = 0, fast = 44, store = 84, party = 124 }
local ROW_H = 36
local FAST_OFF, FAST_ON = 700011, 700012
local IDS = { abandon = 700003, store = 700004, party = 700005 }
local ROW_OF = { [700003] = "abandon", [700004] = "store", [700005] = "party", [FAST_OFF] = "fast",
  [FAST_ON] = "fast" }
local GAME_IDS = { 700003, 700004, 700005, FAST_OFF, FAST_ON }
local KEYS = { abandon = 46, fast = 87, store = 81, party = 80 }   -- Delete, W, Q, P
local KEY_TEXT = { abandon = "Del", fast = "W", store = "Q", party = "P" }
local NAME = { abandon = "Abandon", fast = "Fast Move", store = "Quest Storage", party = "Party" }
local LEGEND = {
  abandon = "Quest Storage is lost",
  fast = "Walk faster on the map",
  store = "Kept at the end, lost if you abandon",
  party = "Each change uses one reinforcement",
}
local LOCKED = "Party cannot be changed."
local LEGEND_W = { abandon = 272, fast = 212, store = 202, party = 202 }
local STORE_MAX = 15
local FRESH_MAX = 6                -- new cells that glow at once
local PLUS_W, PLUS_H = 48, 24      -- "+N" right of the tab, by the storage's row

-- The motion, in ms: open in 200 while the mouse is on it, shut in 160 once it has been away 250;
-- at 55% while the mouse is away from the screen's left edge, whole near it: from the screen's left
-- to 102 past the frame's left, from 48 over its top to 212 under it, times the size (start()).
-- The layout's opacity at rest multiplies the tab's while it rests, and goes whole with it.
local OPEN_MS, CLOSE_MS, GRACE_MS = 200, 160, 250
local NEAR_MS, NEAR_A = 150, 0.55
local NEAR_DX, NEAR_DY0, NEAR_DY1 = 102, -48, 212
local NEAR_X, NEAR_Y0, NEAR_Y1 = 90, 380, 640
local PEEK_MS = 1500               -- open after a key, to show what changed
local EVENT_MS, BLINK_MS = 3000, 500
local READ_MS = 250                -- what the tab shows, read again
local COUNT_MS = 1000              -- the quest storage counted by the tab itself
local FADE_MS = 150
local INPUT_MS = 250               -- the map's loop took input this recently
local PENDING_MS = 500             -- a click waits this long for the map's loop

-- ---- The pictures ----

local KEY = "modern-ui:party-"
local EDGE = 0.6                   -- the text's black edge: a pixel of the picture at 2x
local GREEN = { r = 164, g = 240, b = 82 }
local LIME = { r = 108, g = 224, b = 12 }
local MINT = { r = 82, g = 255, b = 155 }
local DANGER = { r = 255, g = 143, b = 134 }

-- The mockup's sizes, the bold ones a step larger as the drawer's (the browser drew them heavier).
local LABEL_ST = { size = 13.5, bold = true, outline = EDGE, color = GREEN }
local LABEL_DANGER_ST = { size = 13.5, bold = true, outline = EDGE, color = DANGER }
local KEY_ST = { size = 10.5, bold = true, color = MINT, align = "center" }
local LEGEND_ST = { size = 10.5, shadow = 1, shadow_a = 200, fit = true,
  color = { r = 214, g = 220, b = 200 } }
local LEGEND_DANGER_ST = { size = 10.5, shadow = 1, shadow_a = 200, fit = true,
  color = { r = 236, g = 198, b = 194 } }
local NUM_ST = { size = 15.5, bold = true, outline = EDGE, align = "end" }
local MAX_ST = { size = 15.5, bold = true, outline = EDGE }
local SLASH_ST = { size = 14, bold = true, color = LIME }
local PLUS_ST = { size = 22, bold = true, outline = EDGE, shadow = 1 }

local pics = nil

-- A row of a picture from xa to xb (composed pixels), its ends as much of their pixel as it covers.
local function add_fill(layers, col, x, y, w, a)
  a = r(a)
  if a > 0 and w > 0 then
    layers[#layers + 1] = { fill = { r = col.r, g = col.g, b = col.b, a = min(255, a) }, x = x, y = y,
      w = w, h = 1 }
  end
end

local function span(layers, xa, xb, j, col, a)
  if xb <= xa then
    return
  end
  local ia, ib = ceil(xa), floor(xb)
  if ib < ia then
    add_fill(layers, col, floor(xa), j, 1, a * (xb - xa))
    return
  end
  if ia > xa then
    add_fill(layers, col, ia - 1, j, 1, a * (ia - xa))
  end
  if ib > ia then
    add_fill(layers, col, ia, j, ib - ia, a)
  end
  if xb > ib then
    add_fill(layers, col, ib, j, 1, a * (xb - ib))
  end
end

-- The frame open with its shadow (the mockup's 0 4px 14px, in strips) at its right and under it;
-- the sprites show its left part and its right edge as wide as the tab is.
local function frame_picture()
  local cv = pic.new(0, 0, K)
  for i, a in ipairs({ 64, 40, 22, 10 }) do
    local d = (i - 1) * 2
    local c = { r = 0, g = 0, b = 0, a = a }
    cv:fill(W1 + d, 4, 2, H - 4 + d, c)
    cv:fill(0, H + d, W1 + d, 2, c)
  end
  cv:card_frame(0, 0, W1, H)
  return cv:make(KEY .. "frame", W1 + 8, H + 8)
end

-- The row under the mouse: the mockup's light, from 20% at its left to 5% at its right, in a line
-- at 35% a design pixel wide (whole composed pixels at any size).
local function hot_picture()
  local w, h = r(CLIP_W * K), r(ROW_H * K)
  local t = max(1, r(K))
  local layers = {}
  local n = 27
  for i = 0, n - 1 do
    local x0, x1 = r(i * w / n), r((i + 1) * w / n)
    local a = 0.2 - 0.15 * (i + 0.5) / n
    layers[#layers + 1] = { fill = { r = 255, g = 245, b = 100, a = r(a * 255) }, x = x0, y = 0,
      w = x1 - x0, h = h }
  end
  local c = { r = 255, g = 245, b = 100, a = 89 }
  layers[#layers + 1] = { fill = c, x = 0, y = 0, w = w, h = t }
  layers[#layers + 1] = { fill = c, x = 0, y = h - t, w = w, h = t }
  layers[#layers + 1] = { fill = c, x = 0, y = t, w = t, h = h - 2 * t }
  layers[#layers + 1] = { fill = c, x = w - t, y = t, w = t, h = h - 2 * t }
  return image.compose(KEY .. "hot", layers, { w = w, h = h })
end

-- The game's number box: its rows' black box, its right end cut on a slant 5 pixels across.
local function box_picture(w)
  local hh = r(17 * K)
  local wb = r((w - 5) * K)          -- the straight part, in whole composed pixels
  local black = { r = 0, g = 0, b = 0, a = 255 }
  local layers = { { fill = black, x = 0, y = 0, w = wb, h = hh } }
  for j = 0, hh - 1 do
    local right = (w - 5 * (j + 0.5) / hh) * K
    local full = floor(right)
    if full > wb then
      layers[#layers + 1] = { fill = black, x = wb, y = j, w = full - wb, h = 1 }
    end
    local a = r((right - full) * 255)
    if a > 0 then
      layers[#layers + 1] = { fill = black, x = full, y = j, w = 1, h = 1, alpha = a }
    end
  end
  return image.compose(KEY .. "box" .. w, layers, { w = r(w * K), h = hh })
end

-- FAST MOVE's arrows (12287's two triangles, measured): in a box of 34 by 20, each triangle's base
-- upright at x 1.5 and 16.5 from y 1 to 19, its tip 15 to the right at y 10; drawn at 24 by 14, row
-- by row. Green on, grey and a little clear off (the mockup's grayscale and brightness 1.2 at 85%).
local function ffw_picture(on)
  local w, h = r(24 * K), r(14 * K)
  local sx, sy = w / 34, h / 20
  local col = on and { r = 70, g = 204, b = 130 } or { r = 204, g = 204, b = 204 }
  local base = on and 255 or 217
  local layers = {}
  for j = 0, h - 1 do
    local y0, y1 = j / sy, (j + 1) / sy
    local top, bottom = max(y0, 1), min(y1, 19)
    if bottom > top then
      local cov = (bottom - top) / (y1 - y0)
      local f = 1 - abs((top + bottom) / 2 - 10) / 9
      for _, x0 in ipairs({ 1.5, 16.5 }) do
        span(layers, x0 * sx, (x0 + 15 * f) * sx, j, col, base * cov)
      end
    end
  end
  return image.compose(KEY .. (on and "ffw-on" or "ffw-off"), layers, { w = w, h = h })
end

-- ABANDON's X (the storage's X, 11336, measured on its 100 by 100 picture): at 17 by 17 its bars
-- cross at 8.5, 8.16, each reaching 9.31 from there along its diagonal and 1.235 to each side, its
-- ends square; drawn row by row. A light one (the button's letters) and a dark one for its shadow.
local function x_picture(light)
  local S = r(17 * K)
  local cx, cy = 8.5 * K, 8.16 * K
  local LR, TR = 9.31 * K * math.sqrt(2), 1.235 * K * math.sqrt(2)
  local col = light and { r = 237, g = 237, b = 237 } or { r = 0, g = 0, b = 0 }
  local layers = {}
  for j = 0, S - 1 do
    local v = j + 0.5 - cy
    local spans = {}
    local a0, a1 = max(-LR - v, v - TR), min(LR - v, v + TR)   -- "\"
    local b0, b1 = max(v - LR, -TR - v), min(v + LR, TR - v)   -- "/"
    if a1 > a0 then spans[#spans + 1] = { a0, a1 } end
    if b1 > b0 then spans[#spans + 1] = { b0, b1 } end
    if #spans == 2 then
      if spans[2][1] < spans[1][1] then
        spans[1], spans[2] = spans[2], spans[1]
      end
      if spans[2][1] <= spans[1][2] + 1 then
        spans = { { spans[1][1], max(spans[1][2], spans[2][2]) } }
      end
    end
    for _, s in ipairs(spans) do
      span(layers, cx + s[1], cx + s[2], j, col, 255)
    end
  end
  return image.compose(KEY .. (light and "x-light" or "x-dark"), layers, { w = S, h = S })
end

-- A cell that just came in: the mockup's ring and glow round the game's mark (0 0 0 1px #fff7a0
-- and 0 0 5px 2px rgba(255,236,80,.95)), the glow as square rings a pixel wide, each the blurred
-- shadow's alpha at the middle of its side, then the ring and the mark. Composed at 2 composed
-- pixels a design pixel whatever the size (its rings are its alphas at that scale), and stretched
-- into the rows at another size with the mark laid over it at theirs (0.11.0).
local GLOW_K = 2
local GLOW_R = 14                  -- composed pixels round the cell, at GLOW_K
local GLOW_A = { [3] = 139, [4] = 121, [5] = 103, [6] = 86, [7] = 69, [8] = 54, [9] = 41, [10] = 31,
  [11] = 22, [12] = 15, [13] = 10, [14] = 6 }

local function ring(layers, col, o, size)
  layers[#layers + 1] = { fill = col, x = o, y = o, w = size, h = 1 }
  layers[#layers + 1] = { fill = col, x = o, y = o + size - 1, w = size, h = 1 }
  layers[#layers + 1] = { fill = col, x = o, y = o + 1, w = 1, h = size - 2 }
  layers[#layers + 1] = { fill = col, x = o + size - 1, y = o + 1, w = 1, h = size - 2 }
end

-- `mark` false: the rings alone, for a size other than 1.
local function glow_picture(mark)
  local C = 5 * GLOW_K
  local S = C + 2 * GLOW_R
  local layers = {}
  for d = GLOW_R, 3, -1 do
    ring(layers, { r = 255, g = 236, b = 80, a = GLOW_A[d] }, GLOW_R - d, C + 2 * d)
  end
  for d = 2, 1, -1 do
    ring(layers, { r = 255, g = 247, b = 160, a = 255 }, GLOW_R - d, C + 2 * d)
  end
  if mark then
    layers[#layers + 1] = { cg = 11332, x = GLOW_R, y = GLOW_R, w = C, h = C }
  end
  return image.compose(KEY .. (mark and "glow" or "glow-rings"), layers, { w = S, h = S })
end

-- The pictures at the size in use; made again when the size changes (a start after the layout's
-- change), as their keys are the same at every size. Their sizes in composed pixels with them.
local function make_pics()
  if pics and pics.k ~= K then
    pics = nil
  end
  if not pics then
    pics = {
      frame = frame_picture(), hot = hot_picture(), box62 = box_picture(62), box52 = box_picture(52),
      ffw_on = ffw_picture(true), ffw_off = ffw_picture(false), x_light = x_picture(true),
      x_dark = x_picture(false), glow = glow_picture(true),
      k = K, frame_w = r((W1 + 8) * K), frame_h = r((H + 8) * K), edge_x = r((W1 - 12) * K),
      rows_h = r(CLIP_H * K), hot_h = r(ROW_H * K), plus_w = r(PLUS_W * K), plus_h = r(PLUS_H * K),
    }
    if K ~= GLOW_K then
      pics.glow_rings = glow_picture(false)
    end
  end
  return pics
end

-- A row's box of 32 for its icon (the mockup's rgba(0,0,0,.28) in a line of rgba(216,210,96,.35)).
local function icon_box(cv, y)
  cv:fill(6, y + 2, 32, 32, { r = 0, g = 0, b = 0, a = 71 })
  local c = { r = 216, g = 210, b = 96, a = 89 }
  cv:fill(6, y + 2, 32, 1, c)
  cv:fill(6, y + 33, 32, 1, c)
  cv:fill(6, y + 3, 1, 30, c)
  cv:fill(37, y + 3, 1, 30, c)
end

-- The class filter's person (11079) over the reinforcements left, in the card's digits.
local function party_icon(cv, y, g, alpha)
  cv:part(11079, { 6, 3, 24, 24 }, 13, y + 3, 18, 18, alpha)
  local s = tostring(g.left)
  cv:digits(s, 22 - pic.digits_width(s) / 2, y + 23, alpha)
end

-- The storage's 15 cells, the game's mark (11332) for each item. `ev` blinks the new ones: "fresh"
-- lights them with their glow, "blank" leaves them out.
local function store_icon(cv, y, n, ev, variant)
  local p = pics
  local from, to = nil, nil
  if ev and variant ~= "normal" then
    to = min(ev.to, STORE_MAX)
    from = max(ev.from, to - FRESH_MAX, 0)
  end
  local dark = { r = 21, g = 21, b = 15, a = 255 }
  local mid = { r = 44, g = 44, b = 38, a = 255 }
  for i = 0, STORE_MAX - 1 do
    local x, yy = 7.5 + (i % 5) * 6, y + 9.5 + (i // 5) * 6
    local new = from ~= nil and i >= from and i < to
    if i < n and not (new and variant == "blank") then
      if not (new and variant == "fresh") then
        cv:part(11332, nil, x, yy, 5, 5)
      end
    else
      cv:fill(x, yy, 5, 5, dark)
      cv:fill(x + 1, yy + 1, 3, 3, mid)
    end
  end
  if from and variant == "fresh" then
    local o = GLOW_R / GLOW_K       -- the glow's reach in design pixels
    for i = from, to - 1 do
      local x, yy = 7.5 + (i % 5) * 6, y + 9.5 + (i // 5) * 6
      if K == GLOW_K then
        cv:pic(p.glow, x - o, yy - o)
      else
        cv:part(p.glow_rings, nil, x - o, yy - o, 5 + 2 * o, 5 + 2 * o)
        cv:part(11332, nil, x, yy, 5, 5)
      end
    end
  end
end

-- The game's number box with a count over its most.
local function count_value(cv, y, n, m)
  cv:pic(pics.box62, 252, y + 9)
  cv:text(tostring(n), 230, y + 8, 52, 18, NUM_ST)
  cv:text("/", 283, y + 8, 9, 18, SLASH_ST)
  cv:text(tostring(m), 292, y + 8, 30, 18, MAX_ST)
end

-- A row: its icon, its name with its key in the game's mint, its legend and its value.
local function draw_row(cv, key, y, g, ev, variant)
  local p = pics
  local danger = key == "abandon"
  local locked = key == "party" and not g.active.party
  icon_box(cv, y)
  if key == "party" then
    party_icon(cv, y, g, locked and 153 or nil)
  elseif key == "store" then
    store_icon(cv, y, g.store, ev, variant)
  elseif key == "fast" then
    cv:pic(g.fast and p.ffw_on or p.ffw_off, 10, y + 11)
  else
    cv:pic(p.x_dark, 13.5, y + 10.5, 122)
    cv:pic(p.x_light, 13.5, y + 9.5, 153)
  end
  local lst = danger and LABEL_DANGER_ST or LABEL_ST
  local lw = cv:text_width(NAME[key], lst) or #NAME[key] * 8
  cv:text(NAME[key], 46, y + 3, lw + 4, 16, lst)
  local kt = KEY_TEXT[key]
  local kw = max(15, (cv:text_width(kt, KEY_ST) or #kt * 6) + 8)
  local kx = 46 + lw + 6
  cv:fill(kx, y + 4, kw, 14, { r = 0, g = 0, b = 0, a = 128 })
  local mint = { r = MINT.r, g = MINT.g, b = MINT.b, a = 255 }
  cv:fill(kx, y + 4, kw, 1, mint)
  cv:fill(kx, y + 17, kw, 1, mint)
  cv:fill(kx, y + 5, 1, 12, mint)
  cv:fill(kx + kw - 1, y + 5, 1, 12, mint)
  cv:text(kt, kx, y + 4, kw, 14, KEY_ST)
  cv:text(locked and LOCKED or LEGEND[key], 46, y + 20, LEGEND_W[key], 13,
    danger and LEGEND_DANGER_ST or LEGEND_ST)
  if key == "party" then
    count_value(cv, y, g.left, g.most)
  elseif key == "store" then
    count_value(cv, y, g.store, STORE_MAX)
  elseif key == "fast" then
    cv:pic(p.box52, 262, y + 9)
    cv:part(g.fast and 10137 or 10138, nil, 266, y + 11, 42, 13)
  end
end

-- The four rows in one picture, `variant` "normal", "fresh" or "blank" while an item comes in.
-- PARTY locked is its own picture laid at half its alpha.
local function rows_picture(g, ev, variant)
  local cv = pic.new(0, 0, K)
  for _, key in ipairs(ORDER) do
    local y = ROW_Y[key]
    if key == "party" and not g.active.party then
      local sub = pic.new(0, y, K)
      draw_row(sub, key, y, g, ev, variant)
      cv:pic(sub:make(KEY .. "party-row", CLIP_W, ROW_H), 0, y, 128)
    else
      draw_row(cv, key, y, g, ev, variant)
    end
  end
  cv:fill(6, 39, 310, 1, { r = 216, g = 210, b = 96, a = 140 })
  cv:fill(6, 40, 310, 1, { r = 0, g = 0, b = 0, a = 140 })
  return cv:make(KEY .. "rows-" .. variant, CLIP_W, CLIP_H)
end

-- "+N" right of the tab, by the storage's row.
local function plus_picture(n)
  local cv = pic.new(0, 0, K)
  cv:text("+" .. n, 0, 0, PLUS_W, 20, PLUS_ST)
  return cv:make(KEY .. "plus", PLUS_W, PLUS_H)
end

-- ---- What the tab shows ----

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

local BUTTONS = { "g_sMapParts", "m_sButton" }

local function button_active(id)
  local ok, v = pcall(ain.method, BUTTONS, "T_ButtonGroup@getButtonActive", id)
  if not ok then
    say_once("active", "a button's state: %s", tostring(v))
    return true
  end
  return yes(v)
end

local function fast_id(fast)
  return fast and FAST_ON or FAST_OFF
end

local function row_id(key, fast)
  return IDS[key] or fast_id(fast)
end

-- The quest storage's items. アイテム倉庫_数 walks every item the save holds (0.6 ms on the Lab's),
-- so the tab calls it once a second (count true); the game counts them into m_sMark.m_nCount at each
-- update of the map's parts (a pickup, an event's end, the storage closed), a count taken whenever
-- it changes, at every look. A mod's rq.item.give writes the item's place itself, which only the
-- tab's own count sees.
local function store_count(count)
  local ok, n = pcall(ain.global, "g_sMapParts", "m_sMark", "m_nCount")
  if ok and math.type(n) == "integer" and n >= 0 and n ~= st.mark_n then
    st.mark_n, st.store_n = n, n
  end
  if count then
    local c = call_int("アイテム倉庫_数", 8, 0, 0)
    if c and c >= 0 then
      st.store_n = c
    end
  end
  return st.store_n or 0
end

local function read_game(count)
  local g = {
    quest = call_int("クエスト_攻略番号") or 0,
    left = call_int("パーティ入れ替え残り回数", 0) or 0,
    most = call_int("パーティ入れ替え回数最大") or 0,
    store = store_count(count),
    fast = call_int("移動速度") == 1,
    active = {},
  }
  for _, key in ipairs(ORDER) do
    g.active[key] = button_active(row_id(key, g.fast))
  end
  return g
end

local function copy(g)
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

local function same(a, b)
  if a.left ~= b.left or a.most ~= b.most or a.store ~= b.store or a.fast ~= b.fast then
    return false
  end
  for _, key in ipairs(ORDER) do
    if a.active[key] ~= b.active[key] then
      return false
    end
  end
  return true
end

local function sound(fn)
  if st then
    st.sounds[fn] = (st.sounds[fn] or 0) + 1
  end
  local ok, err = pcall(ain.call, fn)
  if not ok then
    say_once(fn, "the sound %s: %s", fn, tostring(err))
  end
end

-- The game's buttons, the count and the mark hidden (or given back as the game has them).
local function game_pieces(show)
  local fast = call_int("移動速度") == 1
  for _, id in ipairs(GAME_IDS) do
    local b = show
    if show and id == FAST_OFF then b = not fast end
    if show and id == FAST_ON then b = fast end
    local ok, err = pcall(ain.method, BUTTONS, "T_ButtonGroup@setButtonShow", id, b)
    if not ok then
      say_once("show" .. id, "the game's button %d: %s", id, tostring(err))
    end
  end
  local ok, err = pcall(ain.method, { "g_sMapParts", "m_sCount" }, "T_SystemDrawNumber@setShow", show)
  if not ok then
    say_once("count", "the game's count: %s", tostring(err))
  end
  ok, err = pcall(ain.method, { "g_sMapParts", "m_sMark" }, "T_MapStoreMark@setShow", show)
  if not ok then
    say_once("mark", "the game's storage mark: %s", tostring(err))
  end
end

-- ---- Sprites ----

-- The tab's opacity now: its fade, at 55% away from the edge, and the layout's opacity at rest
-- (0.11.0), both whole as the tab wakes (near the edge, under the mouse or the keys' cursor, open,
-- peeking or blinking).
local function alpha_now()
  local a = st.alpha * (NEAR_A + (1 - NEAR_A) * st.near)
  if REST < 1 then
    a = a * (REST + (1 - REST) * st.near)
  end
  return r(a * 255)
end

local function each_sprite(fn)
  for _, s in ipairs({ st.bg, st.rows, st.edge, st.hot, st.plus }) do
    if alive(s) then fn(s) end
  end
end

-- Composed pixels of the pictures as game units on the screen: two a unit at any size.
local function units(px)
  return px / K * SIZE
end

-- The tab's width now: the frame's left part in whole pixels of its picture.
local function width_px()
  return r((st.W - 12) * K)
end

-- The rows' part shown in a width: the frame's left part less its left side.
local function inner_px(wp)
  return max(1, wp - r(12 * K))
end

-- "+N" right of the frame `wl` design pixels wide, by the storage's row, kept inside F (0.11.0);
-- its place on the frame's sprite.
local function plus_place(wl)
  local x, y = (wl + 18) * SIZE, 104 * SIZE
  local cx, cy = layout.clamp(FX + x, TOP + y, units(pics.plus_w), units(pics.plus_h))
  if cx ~= FX + x then
    x = cx - FX
  end
  if cy ~= TOP + y then
    y = cy - TOP
  end
  return x, y
end

local function place(wp)
  local p = pics
  local wl = wp / K
  local inner = inner_px(wp)
  st.bg:set({ src = { x = 0, y = 0, w = wp, h = p.frame_h }, w = wl * SIZE })
  st.rows:set({ src = { x = 0, y = 0, w = inner, h = p.rows_h }, w = units(inner) })
  st.hot:set({ src = { x = 0, y = 0, w = inner, h = p.hot_h }, w = units(inner) })
  st.edge:set({ x = wl * SIZE })
  if alive(st.plus) then
    local px, py = plus_place(wl)
    st.plus:set({ x = px, y = py })
  end
end

local function make_sprites()
  local p = pics
  local wp = width_px()
  local wl = wp / K
  local inner = inner_px(wp)
  local a = alpha_now()
  local pad = 12 * SIZE              -- the rows inside the frame's line
  st.bg = sprite.new({ cg = p.frame, src = { x = 0, y = 0, w = wp, h = p.frame_h }, x = FX, y = TOP,
    w = wl * SIZE, h = units(p.frame_h), z = Z, alpha = a, show = st.alpha > 0 })
  st.bg_shown = st.alpha > 0
  st.hot = sprite.new({ cg = p.hot, src = { x = 0, y = 0, w = inner, h = p.hot_h }, x = pad, y = pad,
    w = units(inner), h = units(p.hot_h), attach = { sprite = st.bg }, z = 1, alpha = a, show = false })
  st.rows = sprite.new({ cg = st.rows_cg, src = { x = 0, y = 0, w = inner, h = p.rows_h }, x = pad,
    y = pad, w = units(inner), h = units(p.rows_h), attach = { sprite = st.bg }, z = 2, alpha = a })
  st.edge = sprite.new({ cg = p.frame, src = { x = p.edge_x, y = 0, w = p.frame_w - p.edge_x,
    h = p.frame_h }, x = wl * SIZE, y = 0, w = units(p.frame_w - p.edge_x), h = units(p.frame_h),
    attach = { sprite = st.bg }, z = 3, alpha = a })
  st.w_set, st.a_set, st.hot_set, st.rows_set = wp, a, nil, st.rows_cg
end

-- The rows' pictures as the tab shows them now, composed again.
local function compose(g)
  st.rows_cg = rows_picture(g, nil, "normal")
  st.composed = st.composed + 1
  if st.ev then
    st.ev.fresh = rows_picture(g, st.ev, "fresh")
    st.ev.blank = rows_picture(g, st.ev, "blank")
    st.composed = st.composed + 2
  end
  if not alive(st.bg) then
    make_sprites()
  end
  st.rows_set = nil   -- set again at the next update
end

-- The cells that came in blink from now (its time runs while the tab shows).
local function start_event(rise)
  local n = rise.to - rise.from
  st.ev = { from = rise.from, to = rise.to, t = 0 }
  st.events = st.events + 1
  st.ev.fresh = rows_picture(st.shown, st.ev, "fresh")
  st.ev.blank = rows_picture(st.shown, st.ev, "blank")
  st.composed = st.composed + 2
  local cg = plus_picture(n)
  st.composed = st.composed + 1
  if alive(st.plus) then
    st.plus:set({ cg = cg, show = false })
  else
    local px, py = plus_place(st.w_set / K)
    st.plus = sprite.new({ cg = cg, x = px, y = py, w = units(pics.plus_w), h = units(pics.plus_h),
      attach = { sprite = st.bg }, z = 4, alpha = alpha_now(), show = false })
  end
  st.plus_on = false
  st.rows_set = nil
end

local function end_event()
  st.ev = nil
  if alive(st.plus) then
    st.plus:set({ show = false })
  end
  st.plus_on = false
  st.rows_set = nil
end

-- What the game has now, taken in: a new value composed at once, an item's rise kept for its blink.
local function take(g)
  st.game = g
  local s = st.shown
  if not s or s.quest ~= g.quest or not alive(st.bg) then
    st.shown = copy(g)
    st.ev, st.rise = nil, nil
    compose(g)
    return
  end
  if g.store > s.store then
    local from = (st.ev and st.ev.from) or (st.rise and st.rise.from) or s.store
    st.rise = { from = from, to = g.store }
    if st.ev then
      end_event()
    end
  elseif g.store < s.store then
    st.rise = nil
    if st.ev then
      end_event()
    end
  end
  if not same(s, g) then
    st.shown = copy(g)
    compose(g)
  end
end

-- ---- Agents ----

local function agent_name(key, fast)
  if key == "fast" then
    if fast then
      return "walk-slow", "Walk"
    end
    return "walk-fast", "Run"
  end
  if key == "store" then
    return "storage", "Quest Storage"
  end
  return key, NAME[key]
end

-- Each row as shown, under the game's id for its button: registered while the tab shows.
local function agents_set(show)
  local want = {}
  if show then
    local w = max(1, floor((st.w_set / K - 12) * SIZE))
    local x, h = r(FX + 12 * SIZE), r(ROW_H * SIZE)
    for _, key in ipairs(ORDER) do
      local id, label = agent_name(key, st.shown.fast)
      local rc = { label = label, x = x, y = r(TOP + (12 + ROW_Y[key]) * SIZE), w = w, h = h }
      want[id] = rc
      local sig = ("%d,%d,%d,%d,%s"):format(rc.x, rc.y, rc.w, rc.h, label)
      if st.agents[id] ~= sig then
        local ok, err = pcall(agent.control, id, rc)
        if ok then
          st.agents[id] = sig
        else
          say_once("agent" .. id, "the agents' %s: %s", id, tostring(err))
        end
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

-- ---- Each update ----

local function ease_in_out(k)
  return k < 0.5 and 4 * k * k * k or 1 - (-2 * k + 2) ^ 3 / 2
end

local function hide_all()
  if alive(st.bg) and st.bg_shown then
    st.bg:set({ show = false })
  end
  st.bg_shown = false
  agents_set(false)
end

-- The mouse where the game put it last (マウス_位置設定): not the player's move.
local function near_warp(mx, my)
  local w = st.warp
  return w ~= nil and abs(mx - w[1]) <= 3 and abs(my - w[2]) <= 3
end

local function row_at(my)
  for _, key in ipairs(ORDER) do
    local ry = TOP + (12 + ROW_Y[key]) * SIZE
    if my >= ry - 2 * SIZE and my < ry + (ROW_H + 2) * SIZE then
      return key
    end
  end
  return nil
end

local function active(key)
  return st.shown ~= nil and st.shown.active[key] == true
end

local function frame()
  local now = rq.time_ms()
  local dt = now - (st.frame_at or now)
  st.frame_at = now
  if not mine() or HIDDEN then
    if st.bg_shown or next(st.agents) then
      hide_all()
    end
    st.alpha, st.read_at, st.count_at, st.k, st.away, st.near = 0, 0, 0, 0, 0, 0
    st.press, st.pending, st.mouse_row, st.peek, st.enter_row = nil, nil, nil, nil, nil
    return
  end
  if now >= st.read_at then
    st.read_at = now + READ_MS
    local count = now >= st.count_at
    if count then
      st.count_at = now + COUNT_MS
    end
    take(read_game(count))
  end
  if not alive(st.bg) then
    return
  end
  local live = rq.dungeon.exploring()
  local cut = trans.since(st.input_at)   -- after a transition of the game's, none at once (cards.lua)
  local want = not cut and not modal.held() and live and now - st.input_at <= INPUT_MS   -- modal.lua
  -- the HUD's fade, as the cards'
  local target = want and 1 or 0
  if st.alpha ~= target then
    local step = cut and 1 or dt / FADE_MS
    st.alpha = target > st.alpha and min(1, st.alpha + step) or max(0, st.alpha - step)
  end
  local shown = st.alpha > 0
  -- an item into the storage: its blink while the tab shows
  if st.rise and shown then
    start_event(st.rise)
    st.rise = nil
  end
  local ev = st.ev
  if ev and shown then
    ev.t = ev.t + dt
    if ev.t >= EVENT_MS then
      end_event()
      ev = nil
    end
  end
  -- the mouse: it counts in the keys' mode only once the player moves it
  local mx, my, left, _, pressed, released = input.mouse()
  local keys = key_mode()
  if keys then
    if not st.keys_on then
      st.keys_on, st.mouse_moved = true, false
    elseif st.mx and (mx ~= st.mx or my ~= st.my) and not near_warp(mx, my) then
      st.mouse_moved = true
    end
  else
    st.keys_on, st.sel = false, nil
  end
  st.mx, st.my = mx, my
  -- none of it while a piece holds the mouse and the keys for itself (the menu's open card)
  local busy = modal.busy()
  local counts = shown and (not keys or st.mouse_moved) and not busy
  local over = counts and mx < FX + st.W * SIZE + 6 * SIZE and my >= TOP - 3 * SIZE
    and my < TOP + H * SIZE + 3 * SIZE
  local row = over and row_at(my) or nil
  if over or st.press then
    hud.block_game_input()
  end
  if shown and not busy then
    if pressed and row and not modal.other_page() then   -- not under another mod's page (modal.lua)
      st.press = row
      sound(active(row) and "効果音_クリック" or "効果音_エラー")
    end
    if st.press then
      if released then
        if st.press == row and active(row) then
          st.pending = { row = row, at = now }
        end
        st.press = nil
      elseif not left then
        st.press = nil
      end
    end
  else
    st.press = nil
  end
  if row ~= st.mouse_row then
    st.mouse_row = row
    if row then
      sound("効果音_選択")
    end
  end
  -- Enter on the row the game's key cursor is on (the game's own hidden button takes none); the
  -- left button held with it is an agent's press, which the mouse's path takes
  local enter = input.key(13)
  if keys and shown and not busy then
    if enter and not st.enter_was and not left and st.sel and not modal.other_page() then
      st.enter_row = st.sel
      sound(active(st.sel) and "効果音_クリック" or "効果音_エラー")
    end
    if st.enter_row and not enter then
      if active(st.enter_row) then
        st.pending = { row = st.enter_row, at = now }
      end
      st.enter_row = nil
    end
  else
    st.enter_row = nil
  end
  st.enter_was = enter
  if st.peek and now >= st.peek.till then
    st.peek = nil
  end
  -- open while wanted, shut once the mouse has been away a moment
  local open = shown and (over or st.press ~= nil or (keys and st.sel ~= nil) or st.peek ~= nil)
  if open then
    st.away = 0
    st.k = min(1, st.k + dt / OPEN_MS)
  else
    st.away = st.away + dt
    if st.away > GRACE_MS then
      st.k = max(0, st.k - dt / CLOSE_MS)
    end
  end
  if not shown then
    st.k, st.away = 0, 0
  end
  local e = ease_in_out(st.k)
  st.W = W0 + (W1 - W0) * e
  -- whole near the left edge, open, or while an item comes in
  local near = counts and mx < NEAR_X and my >= NEAR_Y0 and my < NEAR_Y1
  local near_to = (near or st.k > 0 or ev ~= nil or open) and 1 or 0
  if st.near ~= near_to then
    local step = dt / NEAR_MS
    st.near = near_to > st.near and min(1, st.near + step) or max(0, st.near - step)
  end
  -- the sprites, each set only when it changes
  local wp = width_px()
  if wp ~= st.w_set then
    st.w_set = wp
    place(wp)
  end
  local a = alpha_now()
  if a ~= st.a_set then
    st.a_set = a
    each_sprite(function(s) s:set({ alpha = a }) end)
  end
  if shown ~= st.bg_shown then
    st.bg_shown = shown
    st.bg:set({ show = shown })
  end
  local cg = st.rows_cg
  local plus_on = false
  if ev then
    local on = ev.t % 1000 < BLINK_MS
    cg = on and ev.fresh or ev.blank
    plus_on = on
  end
  if cg ~= st.rows_set then
    st.rows_set = cg
    st.rows:set({ cg = cg })
  end
  if plus_on ~= st.plus_on and alive(st.plus) then
    st.plus_on = plus_on
    st.plus:set({ show = plus_on })
  end
  local hot = st.press or (keys and st.sel) or row or (st.peek and st.peek.row) or nil
  if e <= 0.5 then
    hot = nil
  end
  if hot ~= st.hot_set then
    st.hot_set = hot
    if hot then
      st.hot:set({ y = (12 + ROW_Y[hot]) * SIZE, show = true })
    else
      st.hot:set({ show = false })
    end
  end
  st.hot_row = hot
  agents_set(shown)
end

-- ---- The map's loop ----

-- After T_Map::checkKey found nothing: a row clicked (or Enter on it) gives the map's loop the
-- game's button, so its exec and the loop's return codes are the game's; in the keys' mode the
-- buttons' keys as the game's T_ButtonGroup::checkKey takes them (the active button with the click
-- sound, else the error sound; the key's release waited for), the tab open a moment to show it.
local function check_key(h)
  if not st or (math.type(h.result) == "integer" and h.result > 0) or not mine() then
    return
  end
  local now = rq.time_ms()
  local p = st.pending
  if p then
    st.pending = nil
    if now - p.at <= PENDING_MS then
      local id = row_id(p.row, st.shown and st.shown.fast)
      if button_active(id) then
        st.press, st.mouse_row, st.runs = nil, nil, st.runs + 1
        st.last_run = p.row
        h.result = id
        return
      end
    end
  end
  if not key_mode() then
    return
  end
  for _, key in ipairs(ORDER) do
    local vk = KEYS[key]
    if input.key(vk) then
      local okd, down = pcall(ain.call, "キー_押下", vk)
      if okd and yes(down) then
        local id = row_id(key, call_int("移動速度") == 1)
        local ok = button_active(id)
        sound(ok and "効果音_クリック" or "効果音_エラー")
        st.peek = { row = key, till = now + PEEK_MS }
        pcall(ain.call, "キー_離し待ち", vk, true)
        if ok then
          st.runs = st.runs + 1
          st.last_run = key
          h.result = id
        end
        return
      end
    end
  end
end

-- The arrows go through the column as the tab lays it: the area map, Abandon, Fast Move, Quest
-- Storage, Party, the cards. A hidden button gives the arrows 0: the row the game's cursor is on
-- instead.
local function remap(dir)
  return function(h)
    if not st or not key_mode() or not mine() then
      return
    end
    local id = h.args[1]
    if math.type(id) ~= "integer" then
      return
    end
    if id <= 0 and st.sel then
      id = row_id(st.sel, call_int("移動速度") == 1)
      h.args[1] = id
    end
    local fast = id == FAST_OFF or id == FAST_ON
    if dir == "up" and fast then
      h.skip, h.result = true, 700003
    elseif dir == "down" and (id == 700001 or id == 700002) then
      h.skip, h.result = true, 700003
    elseif dir == "down" and id == 700003 then
      h.skip, h.result = true, fast_id(call_int("移動速度") == 1)
    elseif (dir == "left" or dir == "right") and (id == 700003 or fast) then
      h.args[1] = 700004
    end
  end
end

-- ---- On and off ----

---Starts the tab, where the layout has it (0.11.0): its frame's left stays where the layout gives it
---(off the screen's left edge), its top, size and opacity at rest are the layout's.
function P.start()
  if st then
    return
  end
  local bx, by, bw, bh, s = layout.box("party")
  FX, TOP, SIZE, K = bx, by, s, 2 * s
  REST = layout.alpha("party")
  HIDDEN = not layout.shown("party")
  NEAR_X, NEAR_Y0, NEAR_Y1 = FX + NEAR_DX * SIZE, TOP + NEAR_DY0 * SIZE, TOP + NEAR_DY1 * SIZE
  P.TOP, P.FX, P.NEAR_X, P.NEAR_Y0, P.NEAR_Y1 = TOP, FX, NEAR_X, NEAR_Y0, NEAR_Y1
  local hs, vs = layout.side("party")
  make_pics()
  st = {
    alpha = 0, near = 0, k = 0, away = 0, W = W0, read_at = 0, count_at = 0, input_at = -1e9,
    agents = {},
    composed = 0, events = 0, runs = 0, bg_shown = false, plus_on = false, sounds = {},
    box = { x = bx, y = by, w = bw, h = bh, s = s }, side = { hs, vs },
  }
  local hook = ain.hook
  local function hide()
    if st and parts_active() then
      game_pieces(false)
    end
  end
  st.offs = {
    -- the game's pieces hidden whenever the map's parts show them
    hook("T_MapParts@setShow", { after = function(h)
      if yes(h.args[1]) then hide() end
    end }),
    hook("T_MapParts@resume", { after = hide }),
    hook("マップ部品_作成", { after = function()
      hide()
      if st then st.read_at, st.count_at = 0, 0 end
    end }),
    hook("T_Map@checkInput", { before = function()
      if st then st.input_at = rq.time_ms() end
    end }),
    hook("T_Map@checkKey", { after = check_key }),
    -- the row the game's key cursor is on
    hook("T_Map@setSelect", { before = function(h)
      if not st then return end
      local key = ROW_OF[h.args[1]]
      if yes(h.args[2]) then
        st.sel = key
      elseif key and st.sel == key then
        st.sel = nil
      end
    end }),
    hook("T_MapParts@resetSelect", { after = function()
      if st then st.sel = nil end
    end }),
    hook("マウス_位置設定", { before = function(h)
      if st and math.type(h.args[1]) == "integer" and math.type(h.args[2]) == "integer" then
        st.warp = { h.args[1], h.args[2] }
        st.mouse_moved = false
      end
    end }),
    hook("T_Map@moveUp", { before = remap("up") }),
    hook("T_Map@moveDown", { before = remap("down") }),
    hook("T_Map@moveLeft", { before = remap("left") }),
    hook("T_Map@moveRight", { before = remap("right") }),
  }
  st.off_frame = rq.on_frame(frame)
  if mine() then
    game_pieces(false)
  end
end

function P.stop()
  if not st then
    return
  end
  for _, off in ipairs(st.offs) do
    off()
  end
  st.off_frame()
  agents_set(false)
  each_sprite(function(s) s:remove() end)
  if mine() then
    local okb, made = pcall(ain.method, { "g_sMapParts", "m_spBase" }, "T_Sprite@isCreated")
    if okb and yes(made) then
      local ok, show = pcall(ain.method, { "g_sMapParts" }, "T_MapParts@getShow")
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
    e.src_w = g.src.w
  end
  if g.drawn then
    e.drawn_x, e.drawn_y = g.drawn.x, g.drawn.y
  end
  return e
end

---What the tab shows now, for the Test Lab.
function P.debug()
  if not st then
    return { on = false }
  end
  local now = rq.time_ms()
  local out = {
    on = true, hidden = HIDDEN, alpha = st.alpha, near = st.near, k = st.k, W = st.W, hot = st.hot_row, sel = st.sel,
    mouse_row = st.mouse_row, press = st.press, pending = st.pending and st.pending.row or nil,
    peek = st.peek and st.peek.row or nil, keys_on = st.keys_on, mouse_moved = st.mouse_moved,
    shown_on = st.bg_shown, composed = st.composed, events = st.events, runs = st.runs,
    last_run = st.last_run, input_age = now - st.input_at,
    shown = st.shown and copy(st.shown), game = st.game and copy(st.game),
    rise = st.rise and { from = st.rise.from, to = st.rise.to } or nil,
    ev = st.ev and { from = st.ev.from, to = st.ev.to, t = st.ev.t } or nil,
    bg = sprite_info(st.bg), rows = sprite_info(st.rows), edge = sprite_info(st.edge),
    hot_sprite = sprite_info(st.hot), plus = sprite_info(st.plus), rows_cg = st.rows_cg,
    fresh_cg = st.ev and st.ev.fresh or nil, blank_cg = st.ev and st.ev.blank or nil, agents = {},
    game_buttons = {}, sounds = {},
    -- the layout's box, side and opacity at rest it started with (0.11.0)
    box = { x = st.box.x, y = st.box.y, w = st.box.w, h = st.box.h, s = st.box.s },
    side = { st.side[1], st.side[2] }, rest_alpha = REST,
  }
  for fn, n in pairs(st.sounds) do
    out.sounds[fn] = n
  end
  for id, sig in pairs(st.agents) do
    out.agents[id] = sig
  end
  for _, id in ipairs(GAME_IDS) do
    local ok, b = pcall(ain.method, BUTTONS, "T_ButtonGroup@getButtonShow", id)
    out.game_buttons[id] = ok and yes(b)
  end
  local ok, b = pcall(ain.method, { "g_sMapParts", "m_sCount", "m_spSlash" }, "T_Sprite@getShow")
  out.game_count = ok and yes(b)
  ok, b = pcall(ain.global, "g_sMapParts", "m_sMark", "m_bShow")
  out.game_mark = ok and yes(b)
  out.said = {}
  for k in pairs(said) do
    out.said[#out.said + 1] = k
  end
  return out
end

---Reads what the game has at the next update.
function P.refresh()
  if st then
    st.read_at, st.count_at = 0, 0
  end
end

---Composes the tab's rows again `n` times, for the Test Lab's cost: how many and the ms.
function P.recompose(n)
  if not st or not st.shown then
    return 0, 0
  end
  local made, start = 0, rq.time_ms()
  for _ = 1, n or 1 do
    rows_picture(st.shown, nil, "normal")
    made = made + 1
  end
  return made, rq.time_ms() - start
end

---For the Test Lab's cost: an update's work `n` times over (nothing changed), the game's values
---looked at `n // 10` times and the quest storage counted `n // 100` times, each in microseconds.
function P.bench(n)
  if not st then
    return 0, 0, 0
  end
  n = n or 1000
  local t0 = rq.time_ms()
  for _ = 1, n do
    frame()
  end
  local t1 = rq.time_ms()
  local looks = max(1, n // 10)
  for _ = 1, looks do
    read_game(false)
  end
  local t2 = rq.time_ms()
  local counts = max(1, n // 100)
  for _ = 1, counts do
    store_count(true)
  end
  local t3 = rq.time_ms()
  return (t1 - t0) * 1000 / n, (t2 - t1) * 1000 / looks, (t3 - t2) * 1000 / counts
end

-- The places (TOP, FX, NEAR_X, NEAR_Y0, NEAR_Y1) are the layout's at the last start (0.11.0); the
-- sizes are the design's, at size 1 (the debug's box.s gives the size).
P.TOP, P.FX, P.H, P.W0, P.W1, P.ROW_Y, P.ROW_H, P.ORDER = TOP, FX, H, W0, W1, ROW_Y, ROW_H, ORDER
P.KEYS, P.NEAR_X, P.NEAR_Y0, P.NEAR_Y1, P.NEAR_A = KEYS, NEAR_X, NEAR_Y0, NEAR_Y1, NEAR_A
P.EVENT_MS, P.PEEK_MS = EVENT_MS, PEEK_MS

return P
