-- Modern UI's Magnum (0.7.0): the fights won toward the quest's Magnum treasure, on a thin bar at the
-- screen's right edge, in the place of the game's Magnum gauge.
--
-- How the game has it (its code, read for this):
-- * A quest's setup zeroes ◆マグナム, ◆マグナム最大 and ◆マグナムの宝物, then sets the max by quest
--   (7 to 20; 0, none, on most quests) and rolls the treasure; with one it adds the quest's clear
--   count to the max (30 at most) and keeps the treasure in ◆マグナムの宝物, held at place 9. Each
--   fight won with an enemy downed adds 1 to ◆マグナム, with no cap. At the clear, with ◆マグナム at
--   the max or over, the treasure goes into the quest storage unless Ｉクエスト倉庫は満杯ですか？()
--   (15 items there, or no free item instance): then it is lost.
-- * g_sMagnumGauge (T_MagnumGauge) is made by マップ部品_作成 on a quest's map only, none without a
--   max: the base 11315 (its MAX letters at its top) at 778, 349 and the bar 11316 (18 by 230, drawn
--   upright from the bottom, yellow low and red high) at 784, 362. マップ部品_状態更新 sets its value;
--   full, blink turns the bar every 500 ms, only while m_bShow. マップ部品_表示設定 shows it through
--   マグナムゲージ_表示設定 (setShow keeps m_bShow, which setValue gives it again).
--
-- Modern UI's bar (the mockup's R2, with Moru's answers): a plate 12 pixels wide on the screen's right
-- edge, right of the area map, the card's marble in the card's double line cut thin, the EXP band's
-- trough holding the game's own bar, and at its foot the quest drawer's number box with "3/8", or
-- full the game's MAX. A won fight grows the bar once the HUD shows again, the count jumps and a
-- glint lights the bar's new top. Full, a gold glow and a light rising up the bar. Full with the
-- quest storage full (the treasure would be lost), the plate's line, a veil over the bar and the MAX
-- turn the encounter bar's full crimson and the glow pulses; back to gold when the storage has room.
-- The mouse on it lights it and shows its legend left of it, at the mouse's height: the fights won and
-- left, the warning, and the treasure when a mod rolls the chests' items in advance (rq.loot.list's
-- magnum row, as Loot Preview has it). Shown while the quest has a Magnum and the map takes input.
-- The game's gauge is hidden while the map's parts are the map's own, and given back when Modern UI
-- goes off. Agents find the bar as magnum.
--
-- Where it stands (0.11.0): the layout's box for it (layout.lua), read at each start: the plate's top
-- left and a size from 0.75 to 1.5. It stays on the frame's right edge, as its line is drawn for that
-- side, so only its height moves, and its legend always opens to its left, toward the frame's middle,
-- kept inside the frame. Each length is the design's times the size, and the pictures are composed at
-- twice the size, so HD mode still draws them one to one; the glows are composed at twice the design
-- and stretched, as the crimson one is 184 layers there and a picture takes 256 at most. At rest the
-- bar is drawn at the layout's opacity, and whole while the mouse is on it or its legend shows, while
-- the warning pulses and while a won fight grows it.

local G = {}

local ain, sprite, image, hud, input, agent = rq.ain, rq.sprite, rq.image, rq.hud, rq.input, rq.agent
local floor, max, min, abs, cos, pi = math.floor, math.max, math.min, math.abs, math.cos, math.pi

local pic = require("canvas")
local layout = require("layout")
local map = require("map")
local modal = require("modal")
local trans = require("trans")

local function yes(v)
  return v == true or v == 1
end

local function r(v)
  return floor(v + 0.5)
end

-- A place on the screen in whole pixels of the pictures (two to a pixel of the screen at any size),
-- so HD mode places them one to one.
local function px(v)
  return r(v * 2) / 2
end

local function clamp01(v)
  return v < 0 and 0 or (v > 1 and 1 or v)
end

-- The mockup's ease in and out (cubic).
local function ease(k)
  if k < 0.5 then
    return 4 * k * k * k
  end
  local u = -2 * k + 2
  return 1 - u * u * u / 2
end

-- ---- Sizes, in design pixels (the screen's at 1024 by 768, the bar at its default place); the
-- pictures at twice that times the size ----

local K = 2                              -- the pictures' pixels a design pixel: twice the size, at start()
local GK = 2                             -- the glows' (0.11.0): at any size, stretched by their sprites
local Z = 300                            -- "cards"
local SW = 1024                          -- the screen's width (the 4:3 prototype)
local BX, BY, BW, BH = SW - 12, 100, 12, 198   -- the plate, right of the area map (its right edge 1012)
local FX, FY, FW, FH = SW - 38, 297, 38, 22    -- its foot, over the plate's bottom line
local LINE = 2                           -- the card's double line, its 6 pixels drawn in 2
local TR_X, TR_Y, TR_W, TR_H = BX + 3, BY + 3, 7, 192   -- the trough
local BAR_X, BAR_Y, BAR_W, BAR_H = TR_X + 1, TR_Y + 1, 5, 190
local BOX_X, BOX_Y, BOX_W, BOX_H = FX + 3, FY + 3, 34, 16  -- the number box
local NUM_R = FX + 2 + 36 - 3            -- the count's right edge
local MAX_X, MAX_Y, MAX_W, MAX_H = FX + 6, FY + 5, 30, 11  -- the game's MAX
local SWEEP_H = 34                       -- the rising light
local PX0, PY0 = FX, BY                  -- the plate's pictures
local PW, PH = SW - FX, FY + FH - BY
local GM = 14                            -- room round the plate for its glows
local GX, GY = FX - GM, BY - GM
local GW, GH = SW + GM - GX, FY + FH + GM - GY
-- what the mouse can rest on (on the screen, set again at start())
local HITS = { { BX - 4, 96, 16, 206 }, { FX, FY, FW, FH } }
local TIP_W, TIP_TAIL = 212, 10          -- the legend, and its tail's reach right of it
local TIP_TX, TIP_TW = 11, 191           -- its text
local TIP_TOP = 29.5                     -- the tail's tip under the legend's top
local AY_MIN, AY_MAX = 112, 286          -- the tail's tip follows the mouse's height between these
local TILE = 34                          -- the treasure's tile
local COUNT_SLOTS = 16                   -- the counts' pictures kept, each under a key of its own
local TIP_SLOTS = 8

-- Where the bar stands on the screen (0.11.0), set at start() from the layout: the plate's top left,
-- the size, the opacity at rest, and the tail's tip's reach on the screen. The places above are the
-- design's with the plate at 1012, 100; a place on the screen is the plate's corner plus the design's
-- offset from it, times the size, so the default layout puts everything where 0.10.0 had it.
local OX, OY, S, REST = BX, BY, 1, 1
local HIDDEN = false               -- hidden by the layout: started, the game's own part kept hidden, nothing drawn
local AY_LO, AY_HI = AY_MIN, AY_MAX

local function sx(v)
  return OX + (v - BX) * S
end

local function sy(v)
  return OY + (v - BY) * S
end

-- ---- Times, in ms ----

local FADE_MS = 200                      -- shown and hidden
local TIP_WAIT, TIP_MS, TIP_SLIDE = 150, 120, 6
local GROW_MS, GLINT_MS, BUMP_MS = 450, 350, 250
local SWEEP_EVERY, SWEEP_MS = 1600, 650
local WARN_MS, PULSE_MS = 300, 1000
local WON_MS = GROW_MS + GLINT_MS + 1000  -- a won fight keeps the bar whole this long (0.11.0)
local LOOK_MS = 250                      -- the Magnum read again; while full, the storage's count
local ASK_MS = 1000                      -- while full, the game asked whether the storage is full
local INPUT_MS = 250                     -- the map's loop took input this recently

-- ---- The pictures ----

local KEY = "modern-ui:mag-"
local EDGE = 0.6                         -- the text's black edge: a pixel of the picture at 2x
local WHITE = { r = 255, g = 255, b = 255 }
local GOLD = { r = 255, g = 214, b = 80 }      -- the full bar's glow (the mockup's)
local CRIMSON = { r = 255, g = 20, b = 86 }    -- the warning's glow, the encounter bar's full red
local RED_TINT = { r = 255, g = 20, b = 255 }  -- the MAX's yellow made red (compose has no hue)

local COUNT_ST = { size = 13, bold = true, outline = EDGE, align = "end" }
local TITLE_ST = { size = 13, bold = true }
local TEXT_ST = { size = 11.5, color = { r = 212, g = 226, b = 255 } }
local BOLD_ST = { size = 11.5, bold = true }
local WARN_ST = { size = 11.5, color = { r = 255, g = 154, b = 154 } }
local SMALL_ST = { size = 10.5, color = { r = 159, g = 180, b = 230 } }
local NAME_ST = { size = 12, bold = true }
local NAME_UN_ST = { size = 12, bold = true, color = { r = 195, g = 202, b = 216 } }
local RULE = { r = 150, g = 180, b = 255, a = 71 }   -- the treasure's line, rgba(150, 180, 255, .28)

local pics = {}
local pics_k = K                         -- the K they were composed at (0.11.0)

-- The card's double line (10110) cut thin, round a box on its left, its top and its bottom (none on
-- the screen's edge): the card's own left side, its top, the clean stretch of its bottom and its
-- left corners, each its outer 6 pixels.
local function line_parts(cv, x, y, w, h)
  cv:part(10110, { 0, 12, 6, 146 }, x, y + LINE, LINE, h - 2 * LINE)
  cv:part(10110, { 0, 0, 6, 6 }, x, y, LINE, LINE)
  cv:part(10110, { 0, 164, 6, 6 }, x, y + h - LINE, LINE, LINE)
  cv:part(10110, { 12, 0, 310, 6 }, x + LINE, y, w - LINE, LINE)
  cv:part(10110, { 190, 164, 132, 6 }, x + LINE, y + h - LINE, w - LINE, LINE)
end

-- The same line in the encounter bar's full crimson (11383, its rows 1 to 4 across a line), its
-- black outer edge kept. At another size (0.11.0) the line's pixels inside its edge are shared
-- among the three rows; at size 1 a pixel each.
local function crimson_parts(cv, x, y, w, h)
  local bx, by, bw, bh = cv:box(x, y, w, h)
  local lw = r(LINE * K)
  for i, row in ipairs({ 1, 2, 4 }) do
    local a, b = r((i - 1) * (lw - 1) / 3), r(i * (lw - 1) / 3)
    if b > a then
      cv:add({ cg = 11383, src = { 100, row, 1, 1 }, x = bx + 1 + a, y = by + 1, w = b - a, h = bh - 2 })
    end
  end
  cv:add({ cg = 11383, src = { 100, 1, 1, 4 }, x = bx + 1, y = by + 1, w = bw - 1, h = lw - 1 })
  cv:add({ cg = 11383, src = { 100, 1, 1, 4 }, x = bx + 1, y = by + bh - lw, w = bw - 1, h = lw - 1 })
end

local function line_picture(red)
  local cv = pic.new(PX0, PY0, K)
  line_parts(cv, BX, BY, BW, BH)
  if red then
    crimson_parts(cv, BX, BY, BW, BH)
  end
  line_parts(cv, FX, FY, FW, FH)
  if red then
    crimson_parts(cv, FX, FY, FW, FH)
  end
  return cv:make(KEY .. (red and "line-red" or "line"), PW, PH)
end

-- The number box, black, its left end cut on a slant 5 pixels across (the mockup's clip-path).
local function box_layers(cv, x, y, w, h)
  local bx, by, bw, bh = cv:box(x, y, w, h)
  local black = { r = 0, g = 0, b = 0, a = 255 }
  local s = r(5 * K)
  cv:add({ fill = black, x = bx + s, y = by, w = bw - s, h = bh })
  for j = 0, bh - 1 do
    local left = s * (1 - (j + 0.5) / bh)
    local full = math.ceil(left)
    if full < s then
      cv:add({ fill = black, x = bx + full, y = by + j, w = s - full, h = 1 })
    end
    local a = r((full - left) * 255)
    if a > 0 and full > 0 then
      cv:add({ fill = black, x = bx + full - 1, y = by + j, w = 1, h = 1, alpha = a })
    end
  end
end

-- The plate and its foot without their line: the card's marble (the plate a sliver of its middle
-- stretched down, the foot its middle, as the mockup's cover), the EXP band's trough (10301, a column
-- shorter than the encounter bar's) and the number box.
local function base_picture()
  local cv = pic.new(PX0, PY0, K)
  cv:part(10110, { 233, 12, 6, 124 }, BX + LINE, BY + LINE, BW - LINE, BH - 2 * LINE)
  cv:nine(10301, { 15, 40, 304, 11 }, { 1, 1, 1, 1 }, TR_X, TR_Y, TR_W, TR_H, 1, true)
  cv:part(10110, { 150, 31, 172, 86 }, FX + LINE, FY + LINE, FW - LINE, FH - 2 * LINE)
  box_layers(cv, BOX_X, BOX_Y, BOX_W, BOX_H)
  return cv:make(KEY .. "base", PW, PH)
end

-- The game's bar (11316) at the trough's size, shown by a sprite cut from the bottom. A picture's
-- sizes are whole pixels (0.11.0: K is not whole at every size).
local function bar_picture()
  local w, h = r(BAR_W * K), r(BAR_H * K)
  return image.compose(KEY .. "bar", { { cg = 11316, x = 0, y = 0, w = w, h = h } }, { w = w, h = h })
end

-- The warning's veil over the bar: 11383's rows laid across the bar's five columns (the mockup's
-- mg-red), stretched down by the sprite.
local function red_picture()
  local layers, k = {}, r(K)
  for i, row in ipairs({ 0, 1, 2, 4, 5 }) do
    local x0, x1 = r((i - 1) * K), r(i * K)
    layers[#layers + 1] = { cg = 11383, src = { 100, row, 1, 1 }, x = x0, y = 0, w = x1 - x0, h = k }
  end
  return image.compose(KEY .. "red", layers, { w = r(BAR_W * K), h = k })
end

-- The light rising up the full bar: rgba(255, 255, 230) from clear to 0.7 and back, 34 high.
local function sweep_picture()
  local layers, hh, w = {}, r(SWEEP_H * K), r(BAR_W * K)
  for j = 0, hh - 1 do
    local a = r(0.7 * 255 * (1 - abs(j + 0.5 - hh / 2) / (hh / 2)))
    if a > 0 then
      layers[#layers + 1] = { fill = { r = 255, g = 255, b = 230, a = a }, x = 0, y = j, w = w, h = 1 }
    end
  end
  return image.compose(KEY .. "sweep", layers, { w = w, h = hh })
end

local function white_picture()
  local w, h = r(BAR_W * K), r(3 * K)
  return image.compose(KEY .. "white", { { fill = { r = 255, g = 255, b = 255, a = 255 }, x = 0, y = 0,
    w = w, h = h } }, { w = w, h = h })
end

-- The game's MAX (11315's top letters, the frame's line under them left out).
local function max_picture()
  local w, h = r(MAX_W * K), r(MAX_H * K)
  return image.compose(KEY .. "max", { { cg = 11315, src = { 0, 0, MAX_W, MAX_H }, x = 0, y = 0,
    w = w, h = h } }, { w = w, h = h })
end

-- A glow round the plate and its foot (the mockup's box-shadows), `spread` pixels out. Composed at
-- GK at any size and stretched by its sprite (0.11.0): its rings are four layers a composed pixel
-- of reach, so the crimson one's 184 layers at GK would pass a picture's 256 at the larger sizes' K.
local function glow_picture(key, color, a, sigma, spread)
  local layers = {}
  local o = spread * GK
  for _, b in ipairs({ { BX, BY, BW, BH }, { FX, FY, FW, FH } }) do
    pic.glow_rings(layers, (b[1] - GX) * GK - o, (b[2] - GY) * GK - o, b[3] * GK + 2 * o,
      b[4] * GK + 2 * o, { { color = color, a = a, sigma = sigma * GK } }, 1)
  end
  return image.compose(KEY .. key, layers, { w = GW * GK, h = GH * GK })
end

local MAKE = {
  base = base_picture,
  line = function() return line_picture(false) end,
  line_red = function() return line_picture(true) end,
  bar = bar_picture,
  red = red_picture,
  sweep = sweep_picture,
  white = white_picture,
  max = max_picture,
  -- full: 0 0 5px rgba(255, 214, 80, .8); the warning's crimson from 5px at .5 to 8px spread 1 at .95,
  -- the two crossed by the pulse; under the mouse 0 0 2px rgba(255, 255, 255, .5)
  glow_gold = function() return glow_picture("glow-gold", GOLD, 0.8, 2.5, 0) end,
  glow_red_lo = function() return glow_picture("glow-red-lo", CRIMSON, 0.5, 2.5, 0) end,
  glow_red_hi = function() return glow_picture("glow-red-hi", CRIMSON, 0.95, 4, 1) end,
  glow_hot = function() return glow_picture("glow-hot", WHITE, 0.5, 1, 0) end,
}

local composed = 0

-- A picture, composed at its first use.
local function P(name)
  local cg = pics[name]
  if not cg then
    cg = MAKE[name]()
    pics[name] = cg
    composed = composed + 1
  end
  return cg
end

local function count_picture(slot, text)
  local cv = pic.new(FX + LINE, FY + LINE, K)
  cv:text(text, BOX_X, BOX_Y, NUM_R - BOX_X, BOX_H, COUNT_ST)
  return cv:make(KEY .. "num-" .. slot, FW - LINE, FH - 2 * LINE), cv:text_width(text, COUNT_ST)
end

-- ---- The legend ----

-- A text's runs, bold between <b> and </b>.
local function runs_of(text)
  local out, i = {}, 1
  while i <= #text do
    local a, b, inner = text:find("<b>(.-)</b>", i)
    if not a then
      out[#out + 1] = { text:sub(i), false }
      break
    end
    if a > i then
      out[#out + 1] = { text:sub(i, a - 1), false }
    end
    out[#out + 1] = { inner, true }
    i = b + 1
  end
  return out
end

-- A text cut into lines of `tw` between words, each word with its style (`st`, or `bold` between
-- <b> and </b>): a space between two words of a run, and between runs where either side has one.
local function lay_lines(cv, text, tw, st, bold)
  local space = {}
  local function sp(b)
    local k = b and "b" or "n"
    if not space[k] then
      local s = b and bold or st
      local w2 = cv:text_width("a a", s)
      local w1 = cv:text_width("aa", s)
      space[k] = (w2 and w1) and (w2 - w1) or 3
    end
    return space[k]
  end
  local lines, line, lw = {}, {}, 0
  local spaced = false   -- the last run ended with a space
  for _, run in ipairs(runs_of(text)) do
    local lead = run[1]:match("^%s") ~= nil
    local first = true
    for word in run[1]:gmatch("%S+") do
      local s = run[2] and bold or st
      local ww = cv:text_width(word, s) or #word * 6
      local gap = (#line > 0 and (not first or lead or spaced)) and sp(run[2]) or 0
      if #line > 0 and lw + gap + ww > tw then
        lines[#lines + 1] = line
        line, lw, gap = {}, 0, 0
      end
      line[#line + 1] = { word = word, st = s, bold = run[2], x = lw + gap, w = ww }
      lw = lw + gap + ww
      first = false
    end
    spaced = run[1]:match("%s$") ~= nil
  end
  if #line > 0 then
    lines[#lines + 1] = line
  end
  return lines
end

-- Each line's words of one style drawn as one text, from its first word's place.
local function draw_lines(cv, lines, x, y, lh)
  for i, ln in ipairs(lines) do
    local j = 1
    while j <= #ln do
      local a, k = ln[j], j
      local words = { a.word }
      while k < #ln and ln[k + 1].bold == a.bold do
        k = k + 1
        words[#words + 1] = ln[k].word
      end
      local b = ln[k]
      cv:text(table.concat(words, " "), x + a.x, y + lh * (i - 1), b.x + b.w - a.x + 2, lh, a.st)
      j = k + 1
    end
  end
end

local function badge_size(cg)
  local ok, w, h = pcall(hud.cg_size, cg)
  if ok and math.type(w) == "integer" and math.type(h) == "integer" then
    return w, h
  end
  return 32, 32
end

-- The legend in the navy balloon (the mockup's: 212 wide, its text in 191 from 11) and its tail
-- (10297's) turned toward the bar at its right: the title, the text with its bold runs, the treasure
-- (its tile and name) and the warning.
local function tip_picture(slot, v)
  local cv = pic.new(0, 0, K)
  local lines = lay_lines(cv, v.text, TIP_TW, TEXT_ST, BOLD_ST)
  local y = 27 + 14 * #lines
  local loot, warn
  if v.loot then
    local name_lines = lay_lines(cv, v.loot.name, TIP_TW - TILE - 7, v.loot.seen and NAME_ST or NAME_UN_ST,
      NAME_ST)
    local nh = 13 + 14 * #name_lines
    local rh = max(TILE, nh)
    loot = { rule = y + 6, top = y + 13, rh = rh, nh = nh, lines = name_lines }
    y = y + 13 + rh
  end
  if v.warn then
    warn = { top = y + 4, lines = lay_lines(cv, v.warn, TIP_TW, WARN_ST, WARN_ST) }
    y = y + 4 + 14 * #warn.lines
  end
  local h = y + 8
  cv:nine(pic.navy(), { 0, 0, 260, 80 }, { 14, 14, 14, 14 }, 0, 0, TIP_W, h, 1)
  local tw = cv:text_width(v.title, TITLE_ST) or #v.title * 8
  cv:text(v.title, TIP_TX, 8, tw + 2, 16, TITLE_ST)
  draw_lines(cv, lines, TIP_TX, 27, 14)
  if loot then
    cv:fill(TIP_TX, loot.rule, TIP_TW, 1, RULE)
    local ty = loot.top + (loot.rh - TILE) / 2
    if v.loot.cg and v.loot.cg > 0 then
      cv:part(v.loot.cg, nil, TIP_TX, ty, TILE, TILE)
    end
    if v.loot.rank and v.loot.rank > 0 then
      local bcg = 11420 + v.loot.rank
      local bw, bh = badge_size(bcg)
      local s = TILE / 100
      local sw, sh = max(1, r(bw * s)), max(1, r(bh * s))
      cv:part(bcg, nil, TIP_TX, ty + TILE - sh, sw, sh)
    end
    local nx = TIP_TX + TILE + 7
    local ny = loot.top + (loot.rh - loot.nh) / 2
    cv:text("Treasure", nx, ny, TIP_TW - TILE - 7, 13, SMALL_ST)
    draw_lines(cv, loot.lines, nx, ny + 13, 14)
  end
  if warn then
    draw_lines(cv, warn.lines, TIP_TX, warn.top, 14)
  end
  -- the tail, its tip at the balloon's right 10 pixels out, at 29.5 under its top (the mockup's
  -- p-navy-tail turned with scaleX(-1)): the game's tail's columns in the other order
  for j = 0, 13 do
    cv:part(10297, { 13 - j, 43, 1, 19 }, TIP_W + TIP_TAIL - 14 + j, 16, 1, 19)
  end
  return cv:make(KEY .. "tip-" .. slot, TIP_W + TIP_TAIL, h), h
end

-- ---- What the bar shows ----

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

local function global_int(...)
  local ok, v = pcall(ain.global, ...)
  return ok and math.type(v) == "integer" and v or nil
end

local GAUGE = { "g_sMagnumGauge" }

-- The game's gauge hidden, or given back as マップ部品_表示設定 has it.
local function game_gauge(show)
  local ok, err
  if show then
    ok, err = pcall(ain.call, "マグナムゲージ_表示設定", show)
  else
    ok, err = pcall(ain.method, GAUGE, "T_MagnumGauge@setShow", false)
  end
  if not ok then
    say_once("gauge" .. tostring(show), "the game's Magnum gauge: %s", tostring(err))
  end
end

-- What the game has: the quest, the fights its treasure needs, the fights won and the treasure.
local function read_game()
  return {
    quest = call_int("クエスト_攻略番号") or 0,
    n = global_int("◆マグナム最大") or 0,
    v = global_int("◆マグナム") or 0,
    treasure = global_int("◆マグナムの宝物") or 0,
  }
end

local function read_now(now)
  st.dirty = false
  st.look_at = now + LOOK_MS
  st.game = read_game()
  st.reads = st.reads + 1
end

-- The quest storage, while the bar is full: the game's count of its items (a global the game sets
-- at each update of the map's parts) every 250 ms, and the game's own question when that count
-- changes and every second (it walks the items: 15 in the storage, or no free item instance).
local function look_storage(now)
  if now < st.store_look then
    return
  end
  st.store_look = now + LOOK_MS
  local count = global_int("g_sMapParts", "m_sMark", "m_nCount")
  if count == st.store_n and now < st.store_ask then
    return
  end
  st.store_n, st.store_ask = count, now + ASK_MS
  local full = call_int("Ｉクエスト倉庫は満杯ですか？") == 1
  st.asks = st.asks + 1
  if st.store_full == nil then
    st.store_full = full                 -- the first answer since the bar filled
  elseif full ~= st.store_full then
    st.store_full, st.store_at = full, now
  end
end

local function forget_storage()
  st.store_full, st.store_n, st.store_at, st.store_look, st.store_ask = nil, nil, -1e9, 0, 0
end

-- The treasure as a mod that rolls the chests' items in advance knows it (rq.loot.list's magnum row;
-- the list is empty without rq.loot.install): its tile and name, or for one not seen the game's grey
-- picture of its kind (11337 to 11340) and "Unidentified item".
local function read_loot(g)
  if g.treasure <= 0 then
    return nil
  end
  local ok, list = pcall(rq.loot.list)
  st.loot_reads = st.loot_reads + 1
  if not ok or type(list) ~= "table" then
    say_once("loot", "the treasure's row: %s", tostring(list))
    return nil
  end
  for _, it in ipairs(list) do
    if it.source == "magnum" then
      local rank = 0
      if it.seen then
        rank = call_int("アイテム_レアランク", it.id) or 0
      end
      return { id = it.id, cg = it.cg, name = it.name, seen = it.seen == true, rank = rank }
    end
  end
  return nil
end

-- ---- Sprites ----

local function new_sprite(cg, z, extra)
  local t = { cg = cg, x = 0, y = 0, z = z, alpha = 0, show = false }
  for k, v in pairs(extra or {}) do
    t[k] = v
  end
  return sprite.new(t)
end

-- Made with the plate's picture, each given its own at its first showing (its picture composed then);
-- each at its design place and size taken to the screen (0.11.0).
local function make_sprites()
  local base = P("base")
  local function at(z, x, y, w, h)
    return new_sprite(base, z, { x = sx(x), y = sy(y), w = w * S, h = h * S })
  end
  st.s = {
    glow = at(Z, GX, GY, GW, GH),
    red_lo = at(Z, GX, GY, GW, GH),
    red_hi = at(Z, GX, GY, GW, GH),
    hot = at(Z, GX, GY, GW, GH),
    base = at(Z + 1, PX0, PY0, PW, PH),
    fill = at(Z + 2, BAR_X, BAR_Y, BAR_W, 1),
    veil = at(Z + 3, BAR_X, BAR_Y, BAR_W, 1),
    sweep = at(Z + 4, BAR_X, BAR_Y, BAR_W, SWEEP_H),
    glint = at(Z + 4, BAR_X, BAR_Y, BAR_W, 3),
    line = at(Z + 5, PX0, PY0, PW, PH),
    line_red = at(Z + 6, PX0, PY0, PW, PH),
    count = at(Z + 7, FX + LINE, FY + LINE, FW - LINE, FH - 2 * LINE),
    max = at(Z + 7, MAX_X, MAX_Y, MAX_W, MAX_H),
    max_red = at(Z + 8, MAX_X, MAX_Y, MAX_W, MAX_H),
    tip = new_sprite(base, Z + 40, { x = 0, y = 0, w = (TIP_W + TIP_TAIL) * S, h = 40 }),
  }
  st.set = {}
end

-- A value as the last one set: a table (a part, `src`, a colour) by its fields.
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

-- ---- The pictures as the bar shows them now ----

-- A picture kept by what it shows in one of `n` keys: a new one takes a free key, else the one
-- shown longest ago.
local function cached(c, text, n, make, sprite_name)
  local e = c.by[text]
  if not e then
    local slot
    if c.n < n then
      c.n = c.n + 1
      slot = c.n
    else
      local old_text, old = nil, nil
      for tx, o in pairs(c.by) do
        if not old or o.used < old.used then
          old_text, old = tx, o
        end
      end
      slot = old.slot
      c.by[old_text] = nil
    end
    e = make(slot)
    e.slot = slot
    c.by[text] = e
    st.composed = st.composed + 1
    renew(sprite_name)
  end
  c.use = c.use + 1
  e.used = c.use
  return e
end

local function count_of(text)
  return cached(st.counts, text, COUNT_SLOTS, function(slot)
    local cg, w = count_picture(slot, text)
    return { cg = cg, w = w or 20 }
  end, "count")
end

local WARNING = "Your quest storage is full: make room, or the treasure is lost."

local function tip_of(t)
  local loot = t.loot
  local sig = table.concat({ t.text, t.warn and "w" or "", loot and loot.cg or "", loot and loot.rank or "",
    loot and loot.name or "", loot and (loot.seen and "s" or "u") or "" }, "|")
  return cached(st.tips, sig, TIP_SLOTS, function(slot)
    local cg, h = tip_picture(slot, { title = "Magnum Bonus", text = t.text, loot = loot,
      warn = t.warn and WARNING or nil })
    return { cg = cg, h = h }
  end, "tip")
end

local function tip_text(v, n)
  if v >= n then
    return ("<b>%d</b> of <b>%d</b> fights won. Clear the quest to get its treasure."):format(n, n)
  end
  return ("<b>%d</b> of <b>%d</b> fights won. Win <b>%d</b> more, then clear the quest to get its treasure.")
    :format(v, n, n - v)
end

-- ---- Each update ----

local function hide_all()
  if st.s then
    for name in pairs(st.s) do
      hide(name)
    end
  end
  agents_set(nil)
  st.agent_on = false
  st.last = nil
end

local AGENT = { { id = "magnum", label = "Magnum", rc = { BX, BY, BW, BH } } }   -- the plate, at start()
local NO_ADD = { r = 0, g = 0, b = 0 }
local HOT_ADD = { r = 16, g = 16, b = 16 }   -- the mockup's brightness 1.18, on the marble
local NO_TINT = { r = 255, g = 255, b = 255 }
local FILL_SRC = {}                          -- the bar's part for each height, made once a size

-- The bar's part `f` design pixels high, in the picture's whole pixels.
local function fill_src(f)
  local s = FILL_SRC[f]
  if not s then
    local y, h = r((BAR_H - f) * K), r(BAR_H * K)
    s = { x = 0, y = y, w = r(BAR_W * K), h = h - y }
    FILL_SRC[f] = s
  end
  return s
end

local function inside(rc, x, y)
  return x >= rc[1] and x < rc[1] + rc[3] and y >= rc[2] and y < rc[2] + rc[4]
end

-- The value the bar shows now: grown from `was` to the value read.
local function shown_value(now)
  return st.was + (st.vt - st.was) * ease(clamp01((now - st.at) / GROW_MS))
end

-- The value read: a new quest, another max or a lower value set at once; a higher one (a won
-- fight) grown once the HUD shows whole again, so it is seen.
local function track(g, now)
  local v = min(g.v, g.n)
  if st.quest ~= g.quest or st.n ~= g.n or st.vt == nil or v < st.vt then
    st.quest, st.n = g.quest, g.n
    st.vt, st.was, st.at = v, v, -1e9
    st.full_at = now
    st.loot = nil
    forget_storage()
  elseif v > st.vt and st.show_k >= 1 then
    st.was = shown_value(now)
    st.vt, st.at = v, now
    st.grows = st.grows + 1
    if v >= g.n then
      st.full_at = now + GROW_MS
    end
  end
end

-- The warning, 0 to 1: full with the storage full, faded in and out from whichever came last.
local function warn_k(now)
  local since = max(st.full_at, st.store_at)
  if st.store_full then
    return clamp01((now - since) / WARN_MS)
  end
  if st.store_at > st.full_at then
    return 1 - clamp01((now - st.store_at) / WARN_MS)
  end
  return 0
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
    st.show_k, st.tip_k, st.tip_held, st.hot, st.rest_k = 0, 0, 0, nil, 0
    st.dirty = true
    return
  end
  if st.dirty or now >= st.look_at then
    read_now(now)
  end
  local g = st.game
  if not st.s then
    make_sprites()
  end
  -- shown while the quest has a Magnum and the map takes input (the HUD's fade)
  local cut = trans.since(st.input_at)   -- after a transition of the game's, none at once (cards.lua)
  local hud_on = not cut and not modal.held() and rq.dungeon.exploring()   -- modal.lua
    and now - st.input_at <= INPUT_MS
  local sk = (g.n > 0 and hud_on) and 1 or 0
  if cut then
    st.show_k = 0
  elseif st.show_k ~= sk then
    st.show_k = sk > st.show_k and min(1, st.show_k + dt / FADE_MS) or max(0, st.show_k - dt / FADE_MS)
  end
  track(g, now)
  if st.show_k <= 0 or g.n <= 0 then
    if st.shown_on then
      hide_all()
      st.shown_on = false
    end
    st.tip_k, st.tip_held, st.hot = 0, 0, nil
    return
  end
  st.shown_on = true
  local n = st.n
  local sv = shown_value(now)
  local f = r(BAR_H * min(1, sv / n))
  local filled = st.vt >= n
  local full = filled and now >= st.full_at
  if filled then
    look_storage(now)
  elseif st.store_full ~= nil then
    forget_storage()
  end
  local wk = full and warn_k(now) or 0
  local pulse = 0
  if wk > 0 then
    pulse = 0.5 - 0.5 * cos(2 * pi * (now - max(st.full_at, st.store_at)) / PULSE_MS)
  end
  -- the rising light, full, until the warning takes its place
  local sweep_y = nil
  if full and wk < 1 then
    local p = ((now - st.full_at) % SWEEP_EVERY) / SWEEP_MS
    if p < 1 then
      sweep_y = px(sy(BAR_Y) + (BAR_H - SWEEP_H) * S * (1 - ease(p)))
    end
  end
  -- a won fight's glint at the bar's new top, after it grew; the count's jump as it starts
  local glint = 0
  local since = now - st.at - GROW_MS
  if st.vt > st.was and since >= 0 and since < GLINT_MS then
    glint = 1 - since / GLINT_MS
  end
  local sc = 1
  if st.vt ~= st.was then
    sc = 1 + 0.3 * (1 - clamp01((now - st.at) / BUMP_MS))
  end
  local text = full and "MAX" or (floor(st.vt) .. "/" .. n)
  st.view = { f = f, full = full, wk = wk, text = text, sv = sv }
  -- the mouse: it counts in the keys' mode only once the player moves it; never where the area map is
  local mx, my = input.mouse()
  local keys = key_mode()
  if keys then
    if not st.keys_on then
      st.keys_on, st.mouse_moved = true, false
    elseif st.mx and (mx ~= st.mx or my ~= st.my) and not (st.warp and abs(mx - st.warp[1]) <= 3
        and abs(my - st.warp[2]) <= 3) then
      st.mouse_moved = true
    end
  else
    st.keys_on = false
  end
  st.mx, st.my = mx, my
  -- not while a piece holds the mouse for itself (the menu's open card); st.last below sees it, as
  -- it compares the light and the legend
  local counts = (not keys or st.mouse_moved) and not modal.busy()
  local target = counts and st.show_k > 0.5 and (inside(HITS[1], mx, my) or inside(HITS[2], mx, my))
  if target and map.covers(mx, my) then
    target = false
  end
  if target then
    hud.block_game_input()
  end
  local hot = target == true
  if hot and not st.hot then
    st.loot = read_loot(g)               -- the treasure, as the legend opens
  end
  st.hot = hot or nil
  if target then
    st.tip_held = st.tip_held + dt
  else
    st.tip_held = 0
  end
  st.tip_k = target and clamp01((st.tip_held - TIP_WAIT) / TIP_MS) or 0
  -- (0.11.0) whole while the mouse is on it or its legend shows, while the warning pulses, and from a
  -- won fight's end (the bar fading in with the value it had) through its growth and a while after;
  -- else at the layout's opacity at rest, blended over the fade's time
  local won = min(g.v, n) > st.vt or (st.vt > st.was and now - st.at < WON_MS)
  if hot or st.tip_k > 0 or wk > 0 or won then
    st.rest_k = min(1, st.rest_k + dt / FADE_MS)
  else
    st.rest_k = max(0, st.rest_k - dt / FADE_MS)
  end
  local seen = REST + (1 - REST) * st.rest_k
  -- the agents' bar, given again only when it comes or goes
  local agent_on = st.show_k > 0.5
  if agent_on ~= st.agent_on then
    agents_set(agent_on and AGENT or nil)
    st.agent_on = agent_on
  end
  -- ---- the sprites; nothing to set when nothing they show changed ----
  local na = r(255 * st.show_k * seen)
  local wa = r(255 * wk)
  local pa = wa > 0 and r(255 * pulse) or 0
  local ga = r(255 * glint)
  local ta = st.tip_k > 0 and r(255 * st.tip_k * st.show_k * seen) or 0
  local ay = max(AY_LO, min(AY_HI, my))
  local l = st.last
  if l and l.na == na and l.hot == hot and l.f == f and l.full == full and l.wa == wa and l.pa == pa
      and l.sweep_y == sweep_y and l.ga == ga and l.sc == sc and l.text == text and l.tip_k == st.tip_k
      and l.ta == ta and (ta == 0 or l.ay == ay) and l.warn == st.store_full and l.loot == st.loot then
    return
  end
  if not l then
    l = {}
    st.last = l
  end
  l.na, l.hot, l.f, l.full, l.wa, l.pa, l.sweep_y, l.ga, l.sc, l.text = na, hot, f, full, wa, pa, sweep_y,
    ga, sc, text
  l.tip_k, l.ta, l.ay, l.warn, l.loot = st.tip_k, ta, ay, st.store_full, st.loot
  local add = hot and HOT_ADD or NO_ADD
  -- the glows: gold when full, the warning's crimson crossed by its pulse, white under the mouse
  if full and wa < 255 then
    put("glow", { cg = P("glow_gold"), alpha = r(na * (1 - wk)), show = true })
  else
    hide("glow")
  end
  if wa > 0 then
    put("red_lo", { cg = P("glow_red_lo"), alpha = r(na * wk * (1 - pulse)), show = true })
    put("red_hi", { cg = P("glow_red_hi"), alpha = r(na * wk * pulse), show = true })
  else
    hide("red_lo")
    hide("red_hi")
  end
  if hot then
    put("hot", { cg = P("glow_hot"), alpha = na, show = true })
  else
    hide("hot")
  end
  put("base", { cg = P("base"), alpha = na, add = add, show = true })
  put("line", { cg = P("line"), alpha = na, add = add, show = true })
  if wa > 0 then
    put("line_red", { cg = P("line_red"), alpha = r(na * wk), add = add, show = true })
  else
    hide("line_red")
  end
  if f > 0 then
    local y, h = sy(BAR_Y + BAR_H - f), f * S
    put("fill", { cg = P("bar"), src = fill_src(f), y = y, h = h, alpha = na, add = add, show = true })
    if wa > 0 then
      put("veil", { cg = P("red"), y = y, h = h, alpha = r(na * wk * (0.8 + 0.2 * pulse)), add = add,
        show = true })
    else
      hide("veil")
    end
  else
    hide("fill")
    hide("veil")
  end
  if sweep_y then
    put("sweep", { cg = P("sweep"), y = sweep_y, alpha = r(na * (1 - wk)), show = true })
  else
    hide("sweep")
  end
  if ga > 0 then
    local y0 = max(0, BAR_H - f - 1)
    local y1 = min(BAR_H, BAR_H - f + 2)
    put("glint", { cg = P("white"), y = sy(BAR_Y + y0), h = (y1 - y0) * S, alpha = r(na * glint),
      show = y1 > y0 })
  else
    hide("glint")
  end
  if full then
    hide("count")
    put("max", { cg = P("max"), alpha = na, add = add, show = true })
    if wa > 0 then
      put("max_red", { cg = P("max"), alpha = r(na * wk), tint = RED_TINT, add = add, show = true })
    else
      hide("max_red")
    end
  else
    hide("max")
    hide("max_red")
    local c = count_of(text)
    -- the jump, about a point at 80% of the count (the mockup's transform-origin)
    local x0, y0, w0, h0 = sx(FX + LINE), sy(FY + LINE), (FW - LINE) * S, (FH - 2 * LINE) * S
    local ox, oy = sx(NUM_R) - 0.2 * c.w * S, sy(BOX_Y) + BOX_H / 2 * S
    put("count", { cg = c.cg, x = ox + (x0 - ox) * sc, y = oy + (y0 - oy) * sc, w = w0 * sc, h = h0 * sc,
      alpha = na, add = add, show = true })
  end
  -- the legend, left of the bar (toward the frame's middle, as the bar stays on its right edge), its
  -- tail's tip at the mouse's height; (0.11.0) that height held where the balloon fits in the frame,
  -- and the balloon kept inside it
  if ta > 0 then
    local said_now = tip_text(st.vt, n)
    local tp = tip_of({ text = said_now, warn = filled and st.store_full == true, loot = st.loot })
    local x = OX - (2 + TIP_TAIL + TIP_W) * S + (1 - st.tip_k) * TIP_SLIDE * S
    local _, fy, _, fh = layout.frame()
    local top, th = TIP_TOP * S, tp.h * S
    local y = max(fy + top, min(fy + fh - th + top, ay)) - top
    x, y = layout.clamp(px(x), px(y), (TIP_W + TIP_TAIL) * S, th)
    put("tip", { cg = tp.cg, x = x, y = y, h = th, alpha = ta, show = true })
    st.tip_shown = said_now
  else
    hide("tip")
    st.tip_shown = nil
  end
end

-- ---- On and off ----

-- The places and sizes the Test Lab reads, on the screen as the bar stands now (0.11.0): the
-- design's at size 1 in the default place.
local function export()
  G.BX, G.BY, G.BW, G.BH = sx(BX), sy(BY), BW * S, BH * S
  G.FX, G.FY, G.FW, G.FH = sx(FX), sy(FY), FW * S, FH * S
  G.BAR_X, G.BAR_Y, G.BAR_W, G.BAR_H = sx(BAR_X), sy(BAR_Y), BAR_W * S, BAR_H * S
  G.MAX_X, G.MAX_Y = sx(MAX_X), sy(MAX_Y)
  G.TIP_W, G.TIP_TAIL, G.TIP_TOP, G.AY_MIN, G.AY_MAX = TIP_W * S, TIP_TAIL * S, TIP_TOP * S, AY_LO, AY_HI
end

-- Where the bar stands (0.11.0): the layout's box for it, read at each start (the layout changed, the
-- piece is stopped and started again), its opacity at rest, and its side. Only the plate's top moves:
-- its right edge is the frame's. The pictures of another size are composed again.
local function place()
  local x, y, w, h, s = layout.box("magnum")
  OX, OY, S = x, y, s
  K = 2 * s
  REST = layout.alpha("magnum")
  HIDDEN = not layout.shown("magnum")
  if K ~= pics_k then
    pics, FILL_SRC, pics_k = {}, {}, K
  end
  HITS = { { sx(BX - 4), sy(BY - 4), 16 * S, 206 * S }, { sx(FX), sy(FY), FW * S, FH * S } }
  AGENT = { { id = "magnum", label = "Magnum", rc = { x, y, w, h } } }
  AY_LO, AY_HI = sy(AY_MIN), sy(AY_MAX)
  export()
  local hs, vs = layout.side("magnum")
  return { x = x, y = y, w = w, h = h, s = s }, { hs, vs }
end

---Starts the Magnum bar, where the layout has it.
function G.start()
  if st then
    return
  end
  local box, side = place()
  st = {
    show_k = 0, tip_k = 0, tip_held = 0, input_at = -1e9, look_at = 0, dirty = true, agents = {},
    composed = 0, reads = 0, asks = 0, loot_reads = 0, grows = 0, full_at = 0, at = -1e9, was = 0,
    store_at = -1e9, store_look = 0, store_ask = 0,
    counts = { by = {}, n = 0, use = 0 }, tips = { by = {}, n = 0, use = 0 },
    box = box, side = side, rest_k = 0,
  }
  local hook = ain.hook
  st.offs = {
    -- the game's gauge kept hidden while the map's parts are the map's own; what the game asked kept
    hook("T_MagnumGauge@setShow", { before = function(h)
      if not st then return end
      if ain.stack(2)[2] == "マグナムゲージ_表示設定" then
        st.asked = yes(h.args[1])
      end
      if yes(h.args[1]) and parts_active() then
        h.args[1] = false
      end
    end }),
    hook("T_MapParts@setShow", { after = function()
      if st then st.dirty = true end
    end }),
    hook("マップ部品_作成", { after = function()
      if st then
        st.dirty = true
        if parts_active() then
          game_gauge(false)
        end
      end
    end }),
    -- the map waits for input: the HUD shows, and the Magnum is read again when it comes back after
    -- a fight, an event or a change of area
    hook("T_Map@checkInput", { before = function()
      if not st then return end
      local now = rq.time_ms()
      if now - st.input_at > INPUT_MS or trans.since(st.input_at) then
        st.dirty = true
      end
      st.input_at = now
    end }),
    hook("マウス_位置設定", { before = function(h)
      if st and math.type(h.args[1]) == "integer" and math.type(h.args[2]) == "integer" then
        st.warp = { h.args[1], h.args[2] }
        st.mouse_moved = false
      end
    end }),
  }
  st.off_frame = rq.on_frame(frame)
  if parts_active() then
    game_gauge(false)
  end
end

function G.stop()
  if not st then
    return
  end
  for _, off in ipairs(st.offs) do
    off()
  end
  st.off_frame()
  agents_set(nil)
  st.agent_on = false
  each_sprite(function(s) s:remove() end)
  if mine() then
    local ok, show = pcall(ain.method, { "g_sMapParts" }, "T_MapParts@getShow")
    game_gauge(ok and yes(show))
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
    e.src_y, e.src_h = g.src.y, g.src.h
  end
  if g.add then
    e.add = g.add.r
  end
  if g.tint then
    e.tint_g = g.tint.g
  end
  return e
end

---What the bar shows now, for the Test Lab.
function G.debug()
  if not st then
    return { on = false }
  end
  local now = rq.time_ms()
  local out = {
    on = true, hidden = HIDDEN, show_k = st.show_k, hot = st.hot == true, tip = st.tip_shown, tip_k = st.tip_k,
    composed = st.composed + composed, reads = st.reads, asks = st.asks, loot_reads = st.loot_reads,
    grows = st.grows, asked = st.asked, input_age = now - st.input_at, keys_on = st.keys_on,
    mouse_moved = st.mouse_moved, vt = st.vt, was = st.was, n = st.n, store_full = st.store_full,
    store_n = st.store_n, grow_age = now - st.at, full_age = now - st.full_at,
    store_age = now - st.store_at,
    game = st.game and { quest = st.game.quest, n = st.game.n, v = st.game.v, treasure = st.game.treasure }
      or nil,
    view = st.view and { f = st.view.f, full = st.view.full, wk = st.view.wk, text = st.view.text,
      sv = st.view.sv } or nil,
    loot = st.loot and { id = st.loot.id, cg = st.loot.cg, name = st.loot.name, seen = st.loot.seen,
      rank = st.loot.rank } or nil,
    sprites = {}, agents = {}, said = {},
    -- (0.11.0) the layout's box the bar was started in, its side and its opacity at rest
    box = { x = st.box.x, y = st.box.y, w = st.box.w, h = st.box.h, s = st.box.s },
    side = { st.side[1], st.side[2] }, rest_alpha = REST, rest_k = st.rest_k,
  }
  if st.s then
    for name, s in pairs(st.s) do
      out.sprites[name] = sprite_info(s)
    end
  end
  for id, s in pairs(st.agents) do
    out.agents[id] = s
  end
  for k in pairs(said) do
    out.said[#out.said + 1] = k
  end
  -- the game's gauge
  local ok, b = pcall(ain.method, GAUGE, "T_MagnumGauge@getShow")
  out.game_show = ok and yes(b)
  ok, b = pcall(ain.method, { "g_sMagnumGauge", "m_spBase" }, "T_Sprite@getShow")
  out.game_base = ok and yes(b)
  ok, b = pcall(ain.method, GAUGE, "T_MagnumGauge@isCreated")
  out.game_made = ok and yes(b)
  ok, b = pcall(ain.method, GAUGE, "T_MagnumGauge@getValue")
  out.game_value = ok and b or nil
  ok, b = pcall(ain.method, GAUGE, "T_MagnumGauge@getMax")
  out.game_max = ok and b or nil
  ok, b = pcall(ain.method, GAUGE, "T_MagnumGauge@getBlink")
  out.game_blink = ok and yes(b)
  return out
end

---Reads what the game has at the next update.
function G.refresh()
  if st then
    st.dirty = true
  end
end

---For the Test Lab's cost: an update's work `n` times over (nothing changed) and the game's data read
---`n // 10` times, each in microseconds; then the game asked whether the quest storage is full and
---the treasure's row read `m` times each, and a legend composed `m` times, each in ms.
function G.bench(n, m)
  if not st then
    return 0, 0, 0, 0, 0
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
  m = m or 10
  for _ = 1, m do
    call_int("Ｉクエスト倉庫は満杯ですか？")
  end
  local t3 = rq.time_ms()
  local g = st.game or read_game()
  for _ = 1, m do
    read_loot(g)
  end
  local t4 = rq.time_ms()
  for i = 1, m do
    tip_picture(TIP_SLOTS + 1, { title = "Magnum Bonus", text = tip_text(i % 8, 8), warn = WARNING,
      loot = st.loot })
  end
  local t5 = rq.time_ms()
  st.last = nil
  return (t1 - t0) * 1000 / n, (t2 - t1) * 1000 / reads, (t3 - t2) / m, (t4 - t3) / m, (t5 - t4) / m
end

export()
G.FADE_MS, G.GROW_MS, G.WARN_MS, G.SWEEP_EVERY, G.SWEEP_MS = FADE_MS, GROW_MS, WARN_MS, SWEEP_EVERY,
  SWEEP_MS
G.WARNING = WARNING

return G
