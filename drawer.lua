-- Modern UI's quest drawer (0.3.0): the quest's name, its area, its progress and its bonuses, hung
-- from the top of the screen on a quest's map in the place of the game's panel on the right.
--
-- How the game shows them (its code, read for this):
-- * g_sMapParts.m_sQuest (T_MapQuestManager) is the panel's quest part: the quest's name, its
--   progress (◆クエスト進行率, a percent, CG 11303 its bar, blinking every 500 ms from 90), the EXP
--   bonus (◆クエストＥＸＰボーナス, a percent) and a row for each of the quest's three bonuses
--   (クエスト_ボーナス(n) and クエスト_ボーナス最大(n): 1 the achievements, 2 the count of level ups,
--   3 the placed enemies defeated; -1 for one the quest lacks, shown "－"), each with a +1 ball
--   (CG 11304) lit while the bonus is at its most, a most over 0. setShow shows or hides all of it.
-- * g_sMapParts.m_sName is the area's name: ◆ＭＡＰ名前 while m_nMapNo > 0, else none, set when
--   the map's parts are made. Malgrid's strata have a number and an empty name (quest 126's, 322).
-- * A pickup (T_Player::checkObject: 210 an achievement, 212 an EXP bonus) changes its value, then
--   plays its Flash file over the party through 効果_フラッシュ, which waits for nothing (冒険功績GET,
--   経験値GET). A fight changes the level ups and the enemies defeated (Ｒ８マップ情報更新), and back
--   on the map the quest's loop plays レベルアップ, 配置敵撃破 or both in one file (レベル配置敵),
--   each as "＋１" when it reached the most: that file lights the panel's ball itself, with its
--   sound. The panel blinks "+N" by each number that rose (blinkStart, the game's 数値点滅), and an
--   achievement at its most lights its ball with ＋１玉点灯 once the flight ends (Ｆｌａｓｈ_通知登録
--   calls startAnime(true) then).
--
-- Modern UI's drawer hangs from the top of the screen in the party card's frame; closed, it shows
-- its handle: the quest's name, the area's and the progress. The mouse on it brings it down whole.
-- A pickup brings it down to the bonus's row while the game's own flight plays from the party into
-- the row's number, its path turned and scaled to end there: the game's file as two mod sprites,
-- its icon alone moved frame by frame along the turned path, its sparkles alone turned and scaled
-- as a whole (the same file with the other bitmaps clear). As it lands the number changes, "+N"
-- blinks three times as the game's does, a bonus at its most lights its ball with the game's
-- ＋１玉点灯, and the drawer goes back up. The game's flight still plays, off the screen, for its
-- sound and for what waits on its end. The game's panel part and the area's name are hidden while
-- the map's parts are the map's own, and given back when Modern UI goes off.
--
-- Its place, size and opacity at rest come from the layout (0.11.0, layout.lua), read when it
-- starts. It moves along the top edge alone: its left is the layout's, its top as before times its
-- size (closed at -118, open at 0, from the layout's top). Its pictures are composed at twice its
-- size, so they stay sharp, and every sprite, offset, hit box and flight's landing is times it. At
-- rest it shows at the layout's opacity, and whole while it is down (by the mouse or by an act) or
-- under the mouse. It has no popup to turn toward the screen's middle.

local D = {}

local ain, sprite, image, hud, input = rq.ain, rq.sprite, rq.image, rq.hud, rq.input
local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt
local atan, cos, sin, pi = math.atan, math.cos, math.sin, math.pi

local pic = require("canvas")
local modal = require("modal")
local trans = require("trans")
local layout = require("layout")

local NAME = "drawer"   -- its name in the layout

local function yes(v)
  return v == true or v == 1
end

local function r(v)
  return floor(v + 0.5)
end

-- ---- Sizes ----

-- Laid out as the mockup lays it, in design pixels that are the screen's at 1024 by 768 at size 1;
-- the pictures are composed at twice that, so HD mode draws them one to one.
local K = 2                      -- composed pixels a design pixel: twice its size (start)
local W, H = 300, 183            -- the drawer
local X = (1024 - W) / 2         -- its left on the screen (the layout's, start)
local PX, PY = -8, 0             -- its picture's top left: room for its shadow
local PW, PH = W + 16, H + 8
local CLOSED, OPEN = -118, 0     -- its top: the handle alone, and all of it
local Z = 300                    -- "cards"
local Z_FLY = 340                -- the flights, over it

-- From the layout at start (0.11.0): its size, its top when open (the layout's top), its top closed
-- and open on the screen, its opacity at rest, the half of the screen it is in, and the box read.
local SIZE = 1
local Y0 = 0
local CLOSED_Y, OPEN_Y = CLOSED, OPEN
local REST = 1
local HIDDEN = false               -- hidden by the layout: started, the game's own part kept hidden, nothing drawn
local SIDE_H, SIDE_V = "right", "top"
local BOX = nil

local ROWS = { "ach", "lv", "def", "exp" }
local TOP = { ach = 14, lv = 40, def = 66, exp = 92 }
local REVEAL = { ach = 0, lv = -40, def = -66, exp = -92 }  -- the top that shows a row first
local BONUS = { ach = 1, lv = 2, def = 3 }                     -- クエスト_ボーナス's numbers
local LABEL = { ach = "Achievements", lv = "Count", def = "Defeated", exp = "EXP bonus" }
local HANDLE = 120                                             -- the handle's line

-- An act's timeline, in ms of the game's clock from the pickup: the drawer comes down while the
-- flight plays (30 frames at 30 a second), the numbers change as it lands, the EXP one rolling for
-- 250 ms as the game's does, "+N" shows three times for 500 ms, a ball lights for about a second,
-- and the drawer goes back up.
local T_DROP, T_LAND, T_ROLL, T_RISE_AT, T_RISE, T_END = 300, 1000, 250, 4400, 350, 4750
local BLINKS = { { 1000, 1500 }, { 2000, 2500 }, { 3000, 3500 } }
local HOVER_MS = 220
local FADE_MS = 150
local READ_MS = 250             -- what the drawer shows, read again
local INPUT_MS = 250            -- the map's loop took input this recently
local GRACE_MS = 1000           -- a rise with no flight waits this long for one
local BAR_BLINK_MS = 500

-- The game's flights by name: the rows each one plays, true where the file lights that row's ball
-- itself, with its sound.
local FLIGHTS = {
  ["経験値GET"] = { exp = false },
  ["冒険功績GET"] = { ach = false },
  ["レベルアップ"] = { lv = false },
  ["レベル＋１"] = { lv = true },
  ["配置敵撃破"] = { def = false },
  ["配置敵＋１"] = { def = true },
  ["レベル配置敵"] = { lv = false, def = false },
  ["レベル＋１配置敵＋１"] = { lv = true, def = true },
  ["レベル＋１配置敵"] = { lv = true, def = false },
  ["レベル配置敵＋１"] = { lv = false, def = true },
}

-- Each row's own flight, played from its file: its icon's bitmap, the icon's middle at frames 2 to
-- 30 as the file places it on its 1024 by 768 stage (frame 1 has none), and the frame and the size
-- the row's icon shows it at (the bitmap is 150 pixels across: 24 on the row, the LV up logo 46).
local FLY = {
  exp = { file = "経験値GET", icon = 1, frame = 10, scale = 24 / (150 * 0.2857), path = {
    415.9, 283.1, 410.0, 278.0, 401.9, 254.6, 405.8, 229.9, 417.2, 214.6, 434.7, 206.2, 454.0, 203.9,
    473.2, 206.3, 491.7, 212.2, 509.2, 220.9, 525.5, 231.6, 549.8, 250.7, 572.9, 271.1, 595.3, 292.3,
    617.4, 313.9, 640.0, 334.9, 664.2, 354.1, 691.2, 368.9, 721.2, 375.6, 742.9, 375.7, 764.5, 373.8,
    785.9, 370.0, 806.9, 364.5, 827.5, 357.6, 847.6, 349.5, 867.4, 340.6, 887.0, 331.2, 906.9, 322.6,
    928.0, 318.0 } },
  ach = { file = "冒険功績GET", icon = 1, frame = 10, scale = 24 / (150 * 0.2857), path = {
    415.9, 283.1, 410.0, 278.0, 456.6, 306.9, 491.8, 275.9, 493.0, 251.0, 491.2, 226.1, 485.3, 201.9,
    474.2, 179.6, 457.2, 161.5, 435.0, 150.3, 410.4, 146.6, 373.6, 151.8, 339.4, 166.4, 309.4, 188.4,
    285.0, 216.6, 268.2, 249.8, 261.6, 286.4, 267.0, 323.1, 283.2, 356.6, 332.0, 408.4, 395.1, 441.6,
    464.6, 457.1, 536.0, 459.8, 607.3, 453.6, 677.7, 441.4, 747.3, 424.9, 816.1, 405.5, 884.5, 384.4,
    953.0, 364.0 } },
  lv = { file = "レベルアップ", icon = 1, frame = 6, scale = 45.6 / (150 * 0.5333), path = {
    418.1, 287.9, 408.6, 286.1, 341.9, 279.0, 329.0, 257.9, 328.4, 233.0, 336.9, 209.4, 351.8, 189.2,
    365.0, 180.6, 380.4, 176.9, 396.3, 176.8, 411.9, 179.4, 426.9, 184.6, 440.4, 192.9, 472.9, 228.8,
    502.8, 266.8, 532.5, 305.0, 563.2, 342.4, 596.9, 377.1, 637.0, 403.9, 664.0, 413.8, 691.8, 421.9,
    720.0, 428.1, 748.5, 432.4, 777.4, 434.7, 806.2, 434.9, 835.1, 432.8, 863.6, 428.4, 891.8, 421.6,
    919.0, 411.9 } },
  def = { file = "配置敵撃破", icon = 1, frame = 10, scale = 24 / (150 * 0.2857), path = {
    415.9, 283.1, 410.0, 278.0, 425.6, 250.4, 405.8, 229.9, 385.4, 233.4, 368.8, 246.2, 356.2, 263.1,
    347.3, 282.1, 341.9, 302.5, 339.7, 323.5, 340.5, 344.6, 353.2, 385.0, 379.3, 418.6, 412.8, 444.9,
    450.1, 465.6, 489.5, 481.9, 530.2, 494.8, 571.9, 504.2, 614.2, 509.6, 652.1, 509.2, 689.9, 506.1,
    727.5, 501.4, 765.0, 495.7, 802.3, 489.2, 839.5, 482.1, 876.6, 474.4, 913.6, 466.2, 950.5, 457.4,
    987.0, 447.0 } },
}
local START, LAST = 3, 30         -- the path's start (the icon at its largest, over the party), its end
local ICON_X = { ach = 31, lv = 35, def = 31, exp = 31 }  -- the row's icon's middle
local HIT_X = { ach = 225, lv = 225, def = 225, exp = 219 } -- where a flight ends: the number's box
local BALL = "＋１玉点灯"         -- 80 by 80, the ball in its middle; the game's slot is 37 across
local SLOT_X, SLOT = 270, 24      -- the +1 ball's slot: its middle and its size
local CLEAR = "pics/clear.png"    -- one clear pixel, to hide a bitmap

local function path_at(f, n)
  n = min(max(n, 2), LAST)
  local i = (n - 2) * 2 + 1
  return f.path[i], f.path[i + 1]
end

-- ---- The pictures ----

local KEY = "modern-ui:drawer-"
local EDGE = 0.6                  -- the text's black edge: a pixel of the picture at 2x
local GREEN = { r = 164, g = 240, b = 82 }
local LIME = { r = 108, g = 224, b = 12 }

-- The mockup's sizes, the labels and the numbers a little larger: the browser drew them in a bold
-- it made itself, with an edge of a whole pixel, heavier than the game's font draws (measured
-- beside the mockup's shots at 1440 by 1080).
local LABEL_ST = { size = 13.5, bold = true, outline = EDGE, color = GREEN }
local NUM_ST = { size = 15.5, bold = true, outline = EDGE, align = "end" }
local MAX_ST = { size = 15.5, bold = true, outline = EDGE }
local SLASH_ST = { size = 14, bold = true, color = LIME }
local PCT_ST = { size = 14, bold = true, outline = EDGE, color = LIME }
local PLUS_ST = { size = 22, bold = true, outline = EDGE, shadow = 1, align = "end" }
local NAME_ST = { size = 16, bold = true, outline = EDGE, shadow = 1.2, align = "center", fit = true,
  color = { r = 255, g = 245, b = 100 } }
local AREA_ST = { size = 11.5, bold = true, outline = EDGE, align = "center", fit = true,
  color = { r = 214, g = 220, b = 200 } }

local pics = nil

-- The +1 ball's slot: the round socket of the game's panel (11301, its middle at 1000, 364, 37
-- pixels across), drawn row by row as a picture cannot be cut round, each row's two ends as much of
-- their pixel as the circle covers.
local function slot_picture()
  local S = r(SLOT * K)   -- whole pixels at any size (0.11.0)
  local R = S / 2
  local CX, CY, SR = 1000, 364, 18.5
  local f = SR / R
  local layers = {}
  for j = 0, S - 1 do
    local dy = j + 0.5 - R
    local hw = sqrt(max(0, R * R - dy * dy))
    if hw > 0.05 then
      local sy = floor(CY + dy * f)
      local x0, x1 = R - hw, R + hw
      local i0, i1 = math.ceil(x0), floor(x1)
      if i1 > i0 then
        local s0 = floor(CX + (i0 - R) * f)
        local s1 = floor(CX + (i1 - R) * f + 0.5)
        layers[#layers + 1] = { cg = 11301, src = { s0, sy, max(1, s1 - s0), 1 }, x = i0, y = j,
          w = i1 - i0, h = 1 }
      end
      local a0 = r((i0 - x0) * 255)
      if a0 > 0 and i0 >= 1 then
        layers[#layers + 1] = { cg = 11301, src = { floor(CX + (i0 - 0.5 - R) * f), sy, 1, 1 },
          x = i0 - 1, y = j, w = 1, h = 1, alpha = a0 }
      end
      local a1 = r((x1 - i1) * 255)
      if a1 > 0 and i1 < S then
        layers[#layers + 1] = { cg = 11301, src = { floor(CX + (i1 + 0.5 - R) * f), sy, 1, 1 },
          x = i1, y = j, w = 1, h = 1, alpha = a1 }
      end
    end
  end
  return image.compose(KEY .. "slot", layers, { w = S, h = S })
end

-- The game's number box: its rows' black box, its right end cut on a slant 5 pixels across. In
-- whole composed pixels, as a layer takes them, at any size (0.11.0).
local function box_picture(w)
  local hh = r(17 * K)
  local b0 = floor((w - 5) * K)   -- where the slant starts
  local black = { r = 0, g = 0, b = 0, a = 255 }
  local layers = { { fill = black, x = 0, y = 0, w = b0, h = hh } }
  for j = 0, hh - 1 do
    local right = (w - 5 * (j + 0.5) / hh) * K
    local full = floor(right)
    if full > b0 then
      layers[#layers + 1] = { fill = black, x = b0, y = j, w = full - b0, h = 1 }
    end
    local a = r((right - full) * 255)
    if a > 0 then
      layers[#layers + 1] = { fill = black, x = full, y = j, w = 1, h = 1, alpha = a }
    end
  end
  return image.compose(KEY .. "box" .. w, layers, { w = r(w * K), h = hh })
end

-- Composed again when the size changed (its keys are the same at every size).
local function make_pics()
  if not pics or pics.k ~= K then
    pics = { k = K, slot = slot_picture(), box62 = box_picture(62), box50 = box_picture(50) }
  end
  return pics
end

-- A soft shadow at the drawer's sides and under it (the mockup's 0 4px 14px), in strips.
local function shadow(cv)
  for i, a in ipairs({ 64, 40, 22, 10 }) do
    local d = (i - 1) * 2
    local c = { r = 0, g = 0, b = 0, a = a }
    cv:fill(-d - 2, 4, 2, H - 4 + d, c)
    cv:fill(W + d, 4, 2, H - 4 + d, c)
    cv:fill(-d, H + d, W + 2 * d, 2, c)
  end
end

-- The drawer's picture: its frame, the rows' labels, boxes and slots, and the handle with the
-- quest's name, the area's and the progress bar's trough. The numbers, the balls, the bar and the
-- icons are sprites on it.
local function base_picture(name, area)
  local p = pics
  local cv = pic.new(PX, PY, K)
  shadow(cv)
  -- the marble split at the handle's line, so the quest's name sits on the sharper part
  cv:card_frame(0, 0, W, H, HANDLE)
  for _, k in ipairs(ROWS) do
    local y = TOP[k]
    cv:text(LABEL[k], k == "lv" and 60 or 50, y + 5, 120, 16, LABEL_ST)
    cv:pic(k == "exp" and p.box50 or p.box62, 194, y + 4)
    if k ~= "exp" then
      cv:pic(p.slot, SLOT_X - SLOT / 2, y + 13 - SLOT / 2)
    end
  end
  cv:fill(14, HANDLE, 272, 1, { r = 216, g = 210, b = 96, a = 140 })
  cv:fill(14, HANDLE + 1, 272, 1, { r = 0, g = 0, b = 0, a = 140 })
  if area ~= "" then
    cv:text(name, 14, HANDLE + 4, 272, 20, NAME_ST)
    cv:text(area, 14, HANDLE + 24, 272, 14, AREA_ST)
  else
    cv:text(name, 14, HANDLE + 11, 272, 20, NAME_ST)
  end
  cv:nine(10301, { 15, 40, 305, 11 }, { 1, 1, 1, 1 }, 24, HANDLE + 41, 222, 8, 1, true)
  return cv:make(KEY .. "base", PW, PH)
end

local function num_text(v)
  return v < 0 and "－" or tostring(v)
end

-- A row's numbers: the bonus and its most, or the EXP bonus and its percent sign.
local NUM_X, NUM_W, NUM_H = 190, 74, 26

local function num_picture(k, v, m)
  local y = TOP[k]
  local cv = pic.new(NUM_X, y, K)
  if k == "exp" then
    cv:text(tostring(v), 190, y + 3, 48, 18, NUM_ST)
    cv:text("%", 247, y + 3, 14, 18, PCT_ST)
  else
    cv:text(num_text(v), 190, y + 3, 32, 18, NUM_ST)
    cv:text("/", 223, y + 3, 9, 18, SLASH_ST)
    cv:text(num_text(m), 232, y + 3, 26, 18, MAX_ST)
  end
  return cv:make(KEY .. "num-" .. k, NUM_W, NUM_H)
end

-- "+N" left of a row's box.
local PLUS_X, PLUS_W = 130, 60

local function plus_picture(k, n)
  local y = TOP[k]
  local cv = pic.new(PLUS_X, y, K)
  cv:text("+" .. n, PLUS_X, y + 3, PLUS_W, 20, PLUS_ST)
  return cv:make(KEY .. "plus-" .. k, PLUS_W, NUM_H)
end

-- The progress's percent in the card's digits, right of the bar.
local PCT_X, PCT_Y, PCT_W, PCT_H = 252, HANDLE + 38, 40, 14

local function pct_picture(p)
  local cv = pic.new(PCT_X, PCT_Y, K)
  cv:digits(p .. "%", PCT_X, HANDLE + 40)
  return cv:make(KEY .. "pct", PCT_W, PCT_H)
end

-- ---- What the drawer shows ----

local function call_int(fn, ...)
  local ok, v = pcall(ain.call, fn, ...)
  return ok and math.type(v) == "integer" and v or nil
end

local function global_int(...)
  local ok, v = pcall(ain.global, ...)
  return ok and math.type(v) == "integer" and v or nil
end

local function read_game()
  local q = call_int("クエスト_攻略番号") or 0
  local okn, name = pcall(ain.call, "クエスト_名前", q)
  local g = { quest = q, name = okn and type(name) == "string" and name or "", area = "" }
  if (global_int("g_sMapParts", "m_nMapNo") or 0) > 0 then
    local ok, a = pcall(ain.global, "◆ＭＡＰ名前")
    g.area = ok and type(a) == "string" and a or ""
  end
  g.prog = max(0, min(100, global_int("◆クエスト進行率") or 0))
  g.exp = global_int("◆クエストＥＸＰボーナス") or 0
  for k, n in pairs(BONUS) do
    g[k] = { call_int("クエスト_ボーナス", n) or -1, call_int("クエスト_ボーナス最大", n) or -1 }
  end
  return g
end

local function copy(g)
  local c = {}
  for k, v in pairs(g) do
    c[k] = type(v) == "table" and { v[1], v[2] } or v
  end
  return c
end

-- A bonus whose most is over 0 and reached: the game's rule for its ball.
local function lit_of(v)
  return v[2] > 0 and v[1] >= v[2]
end

-- How much a row rose in `g` over what the drawer shows (0 for none).
local function rise(s, g, k)
  if k == "exp" then
    return max(0, g.exp - s.exp)
  end
  return max(0, g[k][1] - s[k][1])
end

-- ---- The running drawer ----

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

-- The fade times the opacity at rest's share now (st.mix, 1 with the layout's opacity at 1).
local function alpha_now()
  return r(st.alpha * st.mix * 255)
end

local function each_sprite(fn)
  if alive(st.base) then fn(st.base) end
  for _, k in ipairs(ROWS) do
    local rw = st.rows[k]
    if alive(rw.icon) then fn(rw.icon) end
    if alive(rw.num) then fn(rw.num) end
    if alive(rw.plus) then fn(rw.plus) end
    if alive(rw.ball) then fn(rw.ball) end
    if alive(rw.anim) then fn(rw.anim) end
  end
  if alive(st.fill) then fn(st.fill) end
  if alive(st.pct) then fn(st.pct) end
  for _, k in ipairs(ROWS) do
    local fl = st.fly[k]
    if alive(fl.icon) then fn(fl.icon) end
    if alive(fl.spark) then fn(fl.spark) end
  end
end

-- The game's quest part and the area's name hidden (or given back).
local function game_show(b)
  st.self_call = true
  local ok, err = pcall(ain.method, { "g_sMapParts", "m_sQuest" }, "T_MapQuestManager@setShow", b)
  st.self_call = false
  if not ok then
    say_once("quest-show", "the game's quest panel: %s", tostring(err))
  end
  ok, err = pcall(ain.method, { "g_sMapParts", "m_sName" }, "T_DrawText@setShow", b)
  if not ok then
    say_once("name-show", "the game's area name: %s", tostring(err))
  end
end

-- ---- Sprites ----

-- Sprites of a game Flash file with some of its bitmaps clear: each made while the bitmaps
-- `clear(id)` names show a clear pixel (RQ MOD reads the file when it makes a sprite), then those
-- bitmaps are given back, so the game's own plays show them. A bitmap with another mod's picture on
-- it is left as it is, as taking it back would take theirs: the sprite then shows it too.
local function isolated(file, clear, specs)
  local ok, list = pcall(image.flash_bitmaps, file)
  if not ok then
    say_once(file, "the flight %s: %s", file, tostring(list))
    return {}
  end
  local blanked = {}
  for _, b in ipairs(list) do
    if clear(b.id) then
      if b.mod then
        say_once(file .. b.id, "the flight %s: bitmap %d has another mod's picture, left as it is",
          file, b.id)
      else
        local okb, err = pcall(image.flash_bitmap, file, b.id, CLEAR)
        if okb then
          blanked[#blanked + 1] = b.id
        else
          say_once(file .. b.id, "the flight %s, bitmap %d: %s", file, b.id, tostring(err))
        end
      end
    end
  end
  local out = {}
  for i, spec in ipairs(specs) do
    spec.flash = file
    if spec.sound == nil then
      spec.sound = false
    end
    local oks, s = pcall(sprite.new, spec)
    if oks then
      out[i] = s
    else
      say_once(file .. "new", "the flight %s: %s", file, tostring(s))
    end
  end
  for _, id in ipairs(blanked) do
    pcall(image.flash_bitmap, file, id, nil)
  end
  return out
end

local function frames_of(s)
  local ok, g = pcall(s.get, s)
  return ok and g.frames or LAST
end

-- A row's icon (its flight's icon held on one frame) and the flight's icon, from one blanking.
local function make_icons(k)
  local rw, fl, f = st.rows[k], st.fly[k], FLY[k]
  if alive(rw.icon) then rw.icon:remove() end
  if alive(fl.icon) then fl.icon:remove() end
  local px, py = path_at(f, f.frame)
  local made = isolated(f.file, function(id) return id ~= f.icon end, {
    { x = (ICON_X[k] - PX) * SIZE - px, y = (TOP[k] + 13 - PY) * SIZE - py, origin = { x = px, y = py },
      scale = f.scale * SIZE, attach = { sprite = st.base }, z = 1, alpha = alpha_now() },
    { x = 0, y = 0, z = Z_FLY + 1, show = false },
  })
  rw.icon, fl.icon = made[1], made[2]
  if rw.icon then
    rw.icon:frame(f.frame)
  else
    rw.icon_bad = true
  end
  if fl.icon then
    fl.icon:frame(1)
    fl.frames = frames_of(fl.icon)
  else
    fl.icon_bad = true
  end
end

local function make_spark(k)
  local fl, f = st.fly[k], FLY[k]
  local made = isolated(f.file, function(id) return id == f.icon end,
    { { x = 0, y = 0, z = Z_FLY, show = false } })
  fl.spark = made[1]
  if fl.spark then
    fl.spark:frame(1)
  else
    fl.spark_bad = true
  end
end

local function make_anim(k)
  local rw = st.rows[k]
  local ok, s = pcall(sprite.new, { flash = BALL, sound = false, origin = { x = 40, y = 40 },
    scale = SLOT / 37 * SIZE, x = (SLOT_X - PX) * SIZE - 40, y = (TOP[k] + 13 - PY) * SIZE - 40,
    attach = { sprite = st.base }, z = 5, show = false, alpha = alpha_now() })
  if ok then
    rw.anim = s
    s:frame(1)
  else
    rw.anim_bad = true
    say_once(BALL, "the ball %s: %s", BALL, tostring(s))
  end
end

-- One group of the Flash sprites an update, the rows' icons first: false once all are made.
local function make_next()
  local t0 = rq.time_ms()
  local made = true
  for _, k in ipairs(ROWS) do
    local rw, fl = st.rows[k], st.fly[k]
    if not (rw.icon_bad or fl.icon_bad) and not (alive(rw.icon) and alive(fl.icon)) then
      make_icons(k)
      goto done
    end
  end
  for _, k in ipairs(ROWS) do
    local fl = st.fly[k]
    if not fl.spark_bad and not alive(fl.spark) then
      make_spark(k)
      goto done
    end
  end
  for _, k in ipairs({ "ach", "lv", "def" }) do
    local rw = st.rows[k]
    if not rw.anim_bad and not alive(rw.anim) then
      make_anim(k)
      goto done
    end
  end
  made = false
  ::done::
  if made then
    st.made = st.made + 1
    st.made_ms = st.made_ms + (rq.time_ms() - t0)
  end
  return made
end

-- A row's numbers as the drawer shows them (`roll`, the EXP's while it rolls).
local function show_num(k, roll)
  if not alive(st.base) then
    return
  end
  local rw, s = st.rows[k], st.shown
  local cg
  if k == "exp" then
    cg = num_picture(k, roll or s.exp)
  else
    cg = num_picture(k, s[k][1], s[k][2])
  end
  st.composed = st.composed + 1
  if alive(rw.num) then
    rw.num:set({ cg = cg })
  else
    rw.num = sprite.new({ cg = cg, x = (NUM_X - PX) * SIZE, y = (TOP[k] - PY) * SIZE, w = NUM_W * SIZE,
      h = NUM_H * SIZE, attach = { sprite = st.base }, z = 2, alpha = alpha_now() })
  end
end

-- The +1 ball, lit while the bonus is at its most and its animation is not playing.
local function show_ball(k)
  if not alive(st.base) then
    return
  end
  local rw = st.rows[k]
  local want = lit_of(st.shown[k]) and not rw.anim_on
  if want and not alive(rw.ball) then
    local bs = r(SLOT * 32 / 37) * SIZE
    rw.ball = sprite.new({ cg = 11304, x = (SLOT_X - PX) * SIZE - bs / 2,
      y = (TOP[k] + 13 - PY) * SIZE - bs / 2, w = bs, h = bs, attach = { sprite = st.base }, z = 3,
      alpha = alpha_now() })
  elseif not want and alive(rw.ball) then
    rw.ball:remove()
    rw.ball = nil
  end
end

-- The progress bar (11303's left part, as the game's bar shows it) and its percent.
local function bar_shown(now)
  local s = st.shown
  if s.prog <= 0 then
    return false
  end
  if s.prog < 90 then
    return true
  end
  return floor((now - st.bar_blink_at) / BAR_BLINK_MS) % 2 == 0
end

local function show_bar(now)
  if not alive(st.base) then
    return
  end
  local s = st.shown
  local p = s.prog / 100
  if s.prog >= 90 and not st.bar_blink_at then
    st.bar_blink_at = now
  elseif s.prog < 90 then
    st.bar_blink_at = nil
  end
  local opts = { src = { x = 0, y = 0, w = max(1, r(189 * p)), h = 6 }, w = max(0.5, 220 * p) * SIZE,
    show = bar_shown(now) }
  if alive(st.fill) then
    st.fill:set(opts)
  else
    opts.cg, opts.x, opts.y, opts.h = 11303, (25 - PX) * SIZE, (HANDLE + 42 - PY) * SIZE, 6 * SIZE
    opts.attach, opts.z, opts.alpha = { sprite = st.base }, 2, alpha_now()
    st.fill = sprite.new(opts)
  end
  st.fill_shown = opts.show
  local cg = pct_picture(s.prog)
  st.composed = st.composed + 1
  if alive(st.pct) then
    st.pct:set({ cg = cg })
  else
    st.pct = sprite.new({ cg = cg, x = (PCT_X - PX) * SIZE, y = (PCT_Y - PY) * SIZE, w = PCT_W * SIZE,
      h = PCT_H * SIZE, attach = { sprite = st.base }, z = 2, alpha = alpha_now() })
  end
end

local function show_base()
  st.base_cg = base_picture(st.shown.name, st.shown.area)
  st.composed = st.composed + 1
  if alive(st.base) then
    st.base:set({ cg = st.base_cg })
    return
  end
  st.base = sprite.new({ cg = st.base_cg, x = X + PX * SIZE, y = st.y_now + PY * SIZE, w = PW * SIZE,
    h = PH * SIZE, z = Z, alpha = alpha_now(), show = st.alpha > 0 })
  st.y_set = st.y_now
  -- the sprites on it went with the one before
  for _, k in ipairs(ROWS) do
    local rw, fl = st.rows[k], st.fly[k]
    if alive(fl.icon) then fl.icon:remove() end
    st.rows[k] = { k = k }
    fl.icon = nil
  end
  st.fill, st.pct = nil, nil
end

-- Everything as the game has it now, with no act: a quest's first look, and after a load.
local finish

local function snapshot(g, now)
  st.shown = copy(g)
  if st.act then
    st.act.landed, st.act.roll = true, nil
    finish(st.act)
  end
  st.pend_at, st.rising = nil, false
  show_base()
  for _, k in ipairs(ROWS) do
    local rw = st.rows[k]
    if alive(rw.plus) then rw.plus:remove() end
    rw.plus, rw.anim_on = nil, false
    if alive(rw.anim) then
      rw.anim:stop()
      rw.anim:set({ show = false })
    end
    show_num(k)
    if k ~= "exp" then
      show_ball(k)
    end
  end
  show_bar(now)
  st.all_made = false
end

-- ---- Acts: a pickup or a fight's bonuses, from the drawer coming down to its going back up ----

local function ease_out(k)
  return 1 - (1 - k) ^ 3
end

local function ease_in_out(k)
  return k < 0.5 and 4 * k * k * k or 1 - (-2 * k + 2) ^ 3 / 2
end

local function hide_flights()
  for _, k in ipairs(ROWS) do
    local fl = st.fly[k]
    if alive(fl.icon) then fl.icon:set({ show = false }) end
    if alive(fl.spark) then fl.spark:set({ show = false }) end
    fl.shown_n = nil
  end
end

local function end_anim(k)
  local rw = st.rows[k]
  rw.anim_on = false
  if alive(rw.anim) then
    rw.anim:stop()
    rw.anim:set({ show = false })
  end
  show_ball(k)
end

-- The act lands: the numbers as the game has them now, "+N" for each that rose, a ball lit for
-- each bonus that reached its most (its animation silent where the game's file lit it with its
-- sound), the EXP's number rolling.
local function land(act, quick)
  act.landed = true
  hide_flights()
  local g = read_game()
  st.game = g
  local s = st.shown
  act.plus = {}
  for _, k in ipairs(ROWS) do
    local n = rise(s, g, k)
    if k == "exp" then
      if g.exp ~= s.exp then
        s.exp = g.exp
        if n > 0 and not quick then
          act.roll = true
        else
          show_num(k)
        end
      end
    else
      local was = lit_of(s[k])
      if g[k][1] ~= s[k][1] or g[k][2] ~= s[k][2] then
        s[k] = { g[k][1], g[k][2] }
        show_num(k)
      end
      if not was and lit_of(s[k]) and not quick then
        local rw = st.rows[k]
        if not alive(rw.anim) and not rw.anim_bad then
          make_anim(k)
        end
        if alive(rw.anim) then
          rw.anim_on = true
          local oks, err = pcall(rw.anim.set, rw.anim, { show = true, sound = not act.game_ball[k] })
          if not oks then
            say_once("ball-sound", "the ball's sound: %s", tostring(err))
            rw.anim:set({ show = true })
          end
          rw.anim:play({ from = 1, loop = false, on_end = function()
            if st then end_anim(k) end
          end })
        end
      end
      show_ball(k)
    end
    if n > 0 and not quick then
      act.plus[k] = n
      local rw = st.rows[k]
      local cg = plus_picture(k, n)
      st.composed = st.composed + 1
      if alive(rw.plus) then
        rw.plus:set({ cg = cg, show = false })
      else
        rw.plus = sprite.new({ cg = cg, x = (PLUS_X - PX) * SIZE, y = (TOP[k] - PY) * SIZE,
          w = PLUS_W * SIZE, h = NUM_H * SIZE, attach = { sprite = st.base }, z = 4,
          alpha = alpha_now(), show = false })
      end
    end
  end
end

-- The act ends: "+N" and the balls' animations put away, the numbers as shown.
function finish(act)
  if not act.landed then
    land(act, true)
  end
  if act.roll then
    show_num("exp")
    act.roll = nil
  end
  for _, k in ipairs(ROWS) do
    local rw = st.rows[k]
    if alive(rw.plus) then
      rw.plus:remove()
    end
    rw.plus = nil
    if rw.anim_on then
      end_anim(k)
    end
  end
  hide_flights()
  if st.act == act then
    st.act = nil
  end
end

-- The drawer's top on the screen for the act now, before the hover's.
local function act_top(act, t)
  local open = Y0 + REVEAL[act.top] * SIZE
  if t < T_DROP then
    return act.y0 + (open - act.y0) * ease_out(max(0, t) / T_DROP)
  elseif t < T_RISE_AT then
    return open
  end
  return open + (CLOSED_Y - open) * ease_in_out(min(1, (t - T_RISE_AT) / T_RISE))
end

-- A flight's path turned and scaled from its start over the party (the game's view's point on the
-- whole screen) to its row's number, on the drawer where it stands now and at its size.
local function mapper(k)
  local f = FLY[k]
  local sx, sy = path_at(f, START)
  local ex, ey = path_at(f, LAST)
  local s, g = st.screen, st.game_view
  local s2x = s.x + (sx - g.x) * s.w / g.w
  local s2y = s.y + (sy - g.y) * s.h / g.h
  local e2x, e2y = X + HIT_X[k] * SIZE, st.y_now + TOP[k] * SIZE + 12.5 * SIZE
  local vx, vy, wx, wy = ex - sx, ey - sy, e2x - s2x, e2y - s2y
  local kk = sqrt(wx * wx + wy * wy) / sqrt(vx * vx + vy * vy)
  local th = atan(wy, wx) - atan(vy, vx)
  return sx, sy, s2x, s2y, cos(th) * kk, sin(th) * kk, kk, th
end

local function step_flights(act, t, show)
  for _, k in ipairs(act.fly) do
    local fl, f = st.fly[k], FLY[k]
    local n = min(fl.frames or LAST, floor(t * 30 / 1000) + 1)
    local sx, sy, s2x, s2y, c, s, kk, th = mapper(k)
    if alive(fl.icon) then
      local px, py = path_at(f, n)
      local dx, dy = px - sx, py - sy
      local spec = { x = s2x + c * dx - s * dy - px, y = s2y + s * dx + c * dy - py, show = show,
        alpha = alpha_now() }
      -- at another size (0.11.0) the icon goes from the game's size over the party to the
      -- drawer's at its number, about its point on the path
      if SIZE ~= 1 then
        spec.origin = { x = px, y = py }
        spec.scale = 1 + (SIZE - 1) * min(1, max(0, (n - START) / (LAST - START)))
      end
      fl.icon:set(spec)
    end
    if alive(fl.spark) then
      fl.spark:set({ origin = { x = sx, y = sy }, x = s2x - sx, y = s2y - sy, rotate = th * 180 / pi,
        scale = kk, show = show, alpha = alpha_now() })
    end
    if fl.shown_n ~= n then
      fl.shown_n = n
      if alive(fl.icon) then fl.icon:frame(n) end
      if alive(fl.spark) then fl.spark:frame(n) end
    end
  end
end

-- An act starts: from the game's flight `name` (nil: a rise the game played no flight for).
local take

local function start_act(name)
  if not st.shown or not alive(st.base) then
    take(read_game(), rq.time_ms())
  end
  if st.act then
    finish(st.act)
  end
  local rows, fly, game_ball = {}, {}, {}
  if name then
    for _, k in ipairs(ROWS) do
      local b = FLIGHTS[name][k]
      if b ~= nil then
        rows[k], game_ball[k] = true, b
        fly[#fly + 1] = k
      end
    end
  end
  local g = read_game()
  st.game = g
  if st.shown and st.shown.quest == g.quest then
    for _, k in ipairs(ROWS) do
      if rise(st.shown, g, k) > 0 then
        rows[k] = true
      end
    end
  end
  local top
  for _, k in ipairs(ROWS) do
    if rows[k] then
      top = k
      break
    end
  end
  if not top then
    return
  end
  st.act = { name = name, g0 = st.gclock, rows = rows, fly = fly, top = top, game_ball = game_ball,
    y0 = st.y_base, landed = false }
  st.pend_at = nil
  st.acts = st.acts + 1
  -- the flights' sprites at once when the updates did not make them yet
  for _, k in ipairs(fly) do
    local rw, fl = st.rows[k], st.fly[k]
    if alive(st.base) and not (rw.icon_bad or fl.icon_bad) and not (alive(rw.icon) and alive(fl.icon)) then
      make_icons(k)
    end
    if not fl.spark_bad and not alive(fl.spark) then
      make_spark(k)
    end
  end
end

local function step_act(act, show)
  local t = st.gclock - act.g0
  if t >= T_END then
    finish(act)
    return
  end
  if not act.landed then
    if t < T_LAND then
      step_flights(act, t, show)
    else
      land(act)
    end
  end
  if act.landed then
    -- the EXP's number rolls as the game's slot does, then stops on the new one
    if act.roll then
      if t < T_LAND + T_ROLL then
        local v = (floor(t / 33) * 37 + 11) % 100
        if v ~= act.roll_v then
          act.roll_v = v
          show_num("exp", v)
        end
      else
        act.roll = nil
        show_num("exp")
      end
    end
    local on = false
    for _, b in ipairs(BLINKS) do
      if t >= b[1] and t < b[2] then
        on = true
      end
    end
    if on ~= act.plus_on then
      act.plus_on = on
      for k in pairs(act.plus) do
        local rw = st.rows[k]
        if alive(rw.plus) then rw.plus:set({ show = on }) end
      end
    end
    -- a ball whose animation never told its end
    if t >= T_LAND + 1500 then
      for _, k in ipairs({ "ach", "lv", "def" }) do
        if st.rows[k].anim_on then end_anim(k) end
      end
    end
  end
end

-- ---- Each update ----

local function set_alpha()
  local a = alpha_now()
  each_sprite(function(s) s:set({ alpha = a }) end)
end

local function hide_all()
  if st.act then
    finish(st.act)
  end
  if alive(st.base) and st.base_shown then
    st.base:set({ show = false })
  end
  st.base_shown = false
  hide_flights()
end

-- What the game has now, taken in: a fall or a new most at once, a rise kept for its act.
function take(g, now)
  st.game = g
  local s = st.shown
  if not s or s.quest ~= g.quest or not alive(st.base) then
    snapshot(g, now)
    return
  end
  if s.name ~= g.name or s.area ~= g.area then
    s.name, s.area = g.name, g.area
    show_base()
  end
  if s.prog ~= g.prog then
    s.prog = g.prog
    show_bar(now)
  end
  local act = st.act
  local rising = false
  for _, k in ipairs(ROWS) do
    if not (act and act.rows[k] and not act.landed) then
      if rise(s, g, k) > 0 then
        rising = true
      elseif k == "exp" then
        if g.exp ~= s.exp then
          s.exp = g.exp
          show_num(k)
        end
      elseif g[k][1] ~= s[k][1] or g[k][2] ~= s[k][2] then
        s[k] = { g[k][1], g[k][2] }
        show_num(k)
        show_ball(k)
      end
    end
  end
  st.rising = rising
end

local function frame()
  local now = rq.time_ms()
  local dt = now - (st.frame_at or now)
  st.frame_at = now
  local ok, f = pcall(rq.speed.get)
  st.gclock = st.gclock + dt * (ok and f or 1)
  if not mine() or HIDDEN then
    if st.base_shown or st.act then
      hide_all()
    end
    st.alpha, st.hv, st.read_at, st.pend_at = 0, 0, 0, nil
    st.full, st.mix = 0, REST
    return
  end
  if now >= st.read_at then
    st.read_at = now + READ_MS
    take(read_game(), now)
    if st.all_made then
      for _, k in ipairs(ROWS) do
        local rw, fl = st.rows[k], st.fly[k]
        if not (rw.icon_bad or alive(rw.icon)) or not (fl.icon_bad or alive(fl.icon))
          or not (fl.spark_bad or alive(fl.spark)) or (k ~= "exp" and not (rw.anim_bad or alive(rw.anim))) then
          st.all_made = false
        end
      end
    end
  end
  if not alive(st.base) then
    return
  end
  if not st.all_made then
    st.all_made = not make_next()
  end
  local live = rq.dungeon.exploring()
  -- a rise the game played no flight for: its own act once it waited a moment on the map
  if st.rising and not st.act then
    if live then
      st.pend_at = st.pend_at or now
      if now - st.pend_at >= GRACE_MS then
        start_act(nil)
      end
    else
      st.pend_at = nil
    end
  elseif not st.rising then
    st.pend_at = nil
  end
  local cut = trans.since(st.input_at)   -- after a transition of the game's, none at once (cards.lua)
  local want = not cut and not modal.held() and live   -- out under another mod's page (modal.lua)
    and (now - st.input_at <= INPUT_MS or st.act ~= nil)
  -- the fade
  local target = want and 1 or 0
  if st.alpha ~= target then
    local was = st.alpha
    local step = (cut or FADE_MS <= 0) and 1 or dt / FADE_MS
    st.alpha = target > was and min(1, was + step) or max(0, was - step)
    if was == 0 and st.alpha > 0 then
      st.base:set({ show = true })
      st.base_shown = true
    end
    set_alpha()
    if st.alpha == 0 then
      st.base:set({ show = false })
      st.base_shown = false
    end
  end
  -- the hover: the mouse on the drawer brings it down whole, and the game does not take that click;
  -- none while a piece holds the mouse for itself (the menu's open card)
  local over = false
  if want and st.alpha > 0 and not modal.busy() then
    local mx, my = input.mouse()
    over = mx >= X and mx < X + W * SIZE and my >= Y0 and my < st.y_now + H * SIZE
    if over then
      hud.block_game_input()
    end
  end
  local hv_to = over and 1 or 0
  if st.hv ~= hv_to then
    local step = dt / HOVER_MS
    st.hv = hv_to > st.hv and min(1, st.hv + step) or max(0, st.hv - step)
  end
  -- where it stands
  local act = st.act
  st.y_base = act and act_top(act, st.gclock - act.g0) or CLOSED_Y
  st.y_now = st.y_base + (OPEN_Y - st.y_base) * ease_out(st.hv)
  if st.y_now ~= st.y_set then
    st.y_set = st.y_now
    st.base:set({ y = st.y_now + PY * SIZE })
  end
  -- the opacity at rest (0.11.0): whole while it is down (by the mouse or an act) or under the
  -- mouse, else the layout's, blended over the fade's time
  local full_to = (over or act ~= nil or st.y_now > CLOSED_Y) and 1 or 0
  if st.full ~= full_to then
    local step = FADE_MS <= 0 and 1 or dt / FADE_MS
    st.full = full_to > st.full and min(1, st.full + step) or max(0, st.full - step)
  end
  local mix = REST + (1 - REST) * st.full
  if mix ~= st.mix then
    st.mix = mix
    set_alpha()
  end
  if act then
    step_act(act, want and st.alpha > 0)
  end
  -- the bar blinks from 90%
  if st.shown.prog >= 90 and alive(st.fill) then
    local b = bar_shown(now)
    if b ~= st.fill_shown then
      st.fill_shown = b
      st.fill:set({ show = b })
    end
  end
end

-- ---- On and off ----

---Starts the drawer. `opts.screen` is the 3D view's box on the screen and `opts.game` the game's
---own, for where the party stands. Its place, size and opacity at rest are the layout's now.
function D.start(opts)
  if st then
    return
  end
  -- the layout's box (0.11.0): its left, its top when open and its size; the rest from them
  local bx, by, bw, bh, bs = layout.box(NAME)
  X, Y0, SIZE = bx, by, bs
  K = 2 * bs
  CLOSED_Y, OPEN_Y = by + CLOSED * bs, by + OPEN * bs
  REST = layout.alpha(NAME)
  HIDDEN = not layout.shown(NAME)
  SIDE_H, SIDE_V = layout.side(NAME)
  BOX = { x = bx, y = by, w = bw, h = bh, s = bs }
  D.X = X
  make_pics()
  st = {
    screen = opts.screen, game_view = opts.game, rows = {}, fly = {}, alpha = 0, hv = 0, read_at = 0,
    input_at = -1e9, y_now = CLOSED_Y, y_base = CLOSED_Y, gclock = 0, composed = 0, made = 0,
    made_ms = 0, acts = 0, self_call = false, base_shown = false, full = 0, mix = REST,
  }
  for _, k in ipairs(ROWS) do
    st.rows[k] = { k = k }
    st.fly[k] = {}
  end
  local function hide_name()
    if st and parts_active() then
      pcall(ain.method, { "g_sMapParts", "m_sName" }, "T_DrawText@setShow", false)
    end
  end
  local hook = ain.hook
  st.offs = {
    -- the game's quest part hidden on the map
    hook("T_MapQuestManager@setShow", { before = function(h)
      if st and not st.self_call and yes(h.args[1]) and parts_active() then
        h.args[1] = false
      end
    end }),
    -- the area's name, shown by the map's parts as they show
    hook("T_MapParts@setShow", { after = hide_name }),
    hook("T_MapParts@resume", { after = function()
      if st and parts_active() then
        game_show(false)
      end
    end }),
    hook("マップ部品_作成", { after = function()
      if st and parts_active() then
        game_show(false)
      end
    end }),
    -- no "+N" blinks by the hidden numbers, no ball lit with its sound in the hidden slot
    hook("T_MapQuestManager@blinkStart", { before = function(h)
      if st and parts_active() then
        h.skip, h.result = true, false
      end
    end }),
    hook("T_MapQuestManager@startAnime", { before = function(h)
      if st and parts_active() then
        h.args[1] = false
      end
    end }),
    -- a pickup's or a fight's flight: off the screen, and the drawer's act
    hook("効果_フラッシュ", { before = function(h)
      if st and FLIGHTS[h.args[1]] and mine() then
        h.args[2] = -4096
        start_act(h.args[1])
      end
    end }),
    hook("T_Map@checkInput", { before = function()
      if st then
        st.input_at = rq.time_ms()
      end
    end }),
  }
  st.off_frame = rq.on_frame(frame)
  if mine() then
    game_show(false)
  end
end

function D.stop()
  if not st then
    return
  end
  for _, off in ipairs(st.offs) do
    off()
  end
  st.off_frame()
  if st.act then
    finish(st.act)
  end
  each_sprite(function(s) s:remove() end)
  if mine() then
    local okb, made = pcall(ain.method, { "g_sMapParts", "m_spBase" }, "T_Sprite@isCreated")
    if okb and yes(made) then
      local ok, show = pcall(ain.method, { "g_sMapParts" }, "T_MapParts@getShow")
      game_show(ok and yes(show))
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
  local e = { x = g.x, y = g.y, w = g.w, h = g.h, shown = g.show, alpha = g.alpha, frame = g.frame,
    rotate = g.rotate, scale = g.scale_x, playing = g.playing }
  if g.drawn then
    e.drawn_x, e.drawn_y = g.drawn.x, g.drawn.y
  end
  return e
end

---What the drawer shows now, for the Test Lab.
function D.debug()
  if not st then
    return { on = false }
  end
  local now = rq.time_ms()
  local out = {
    on = true, hidden = HIDDEN, alpha = st.alpha, hv = st.hv, y = st.y_now, y_base = st.y_base, shown_on = st.base_shown,
    composed = st.composed, made = st.made, made_ms = st.made_ms, all_made = st.all_made,
    acts = st.acts, input_age = now - st.input_at, pending = st.pend_at and now - st.pend_at or nil,
    rising = st.rising, shown = st.shown and copy(st.shown), game = st.game and copy(st.game),
    base = sprite_info(st.base), fill = sprite_info(st.fill), pct = sprite_info(st.pct), rows = {},
    fly = {},
    -- the layout's (0.11.0): the box read at start, its half of the screen, its opacity at rest and
    -- that opacity's share now (rest_alpha to 1)
    box = { x = BOX.x, y = BOX.y, w = BOX.w, h = BOX.h, s = BOX.s }, side = { SIDE_H, SIDE_V },
    rest_alpha = REST, mix = st.mix,
  }
  local act = st.act
  if act then
    out.act = { name = act.name, t = st.gclock - act.g0, top = act.top, landed = act.landed,
      rows = {}, fly = {}, plus = {} }
    for k in pairs(act.rows) do out.act.rows[#out.act.rows + 1] = k end
    for _, k in ipairs(act.fly) do out.act.fly[#out.act.fly + 1] = k end
    for k, n in pairs(act.plus or {}) do out.act.plus[k] = n end
  end
  for _, k in ipairs(ROWS) do
    local rw, fl = st.rows[k], st.fly[k]
    out.rows[k] = { icon = sprite_info(rw.icon), num = sprite_info(rw.num), plus = sprite_info(rw.plus),
      ball = sprite_info(rw.ball), anim = sprite_info(rw.anim), anim_on = rw.anim_on,
      icon_bad = rw.icon_bad, anim_bad = rw.anim_bad }
    out.fly[k] = { icon = sprite_info(fl.icon), spark = sprite_info(fl.spark), frames = fl.frames,
      icon_bad = fl.icon_bad, spark_bad = fl.spark_bad }
  end
  out.said = {}
  for k in pairs(said) do
    out.said[#out.said + 1] = k
  end
  local ok, b = pcall(ain.global, "g_sMapParts", "m_sQuest", "m_bShow")
  out.game_quest_shown = ok and yes(b)
  ok, b = pcall(ain.method, { "g_sMapParts", "m_sName" }, "T_DrawText@getShow")
  out.game_name_shown = ok and yes(b)
  return out
end

---Reads what the game has at the next update.
function D.refresh()
  if st then
    st.read_at = 0
  end
end

---Takes everything as the game has it now, with no act (the Test Lab's start).
function D.snapshot()
  if st and mine() then
    snapshot(read_game(), rq.time_ms())
  end
end

---Composes the drawer's pictures again `n` times, for the Test Lab's cost: how many and the ms.
function D.recompose(n)
  if not st or not st.shown then
    return 0, 0
  end
  local made, start = 0, rq.time_ms()
  for _ = 1, n or 1 do
    base_picture(st.shown.name, st.shown.area)
    for _, k in ipairs(ROWS) do
      if k == "exp" then
        num_picture(k, st.shown.exp)
      else
        num_picture(k, st.shown[k][1], st.shown[k][2])
      end
    end
    pct_picture(st.shown.prog)
    made = made + 6
  end
  return made, rq.time_ms() - start
end

---Makes every Flash sprite again `n` times, for the Test Lab's cost: how many and the ms.
function D.remake(n)
  if not st or not alive(st.base) then
    return 0, 0
  end
  local made, start = 0, rq.time_ms()
  for _ = 1, n or 1 do
    for _, k in ipairs(ROWS) do
      make_icons(k)
      if alive(st.fly[k].spark) then st.fly[k].spark:remove() end
      make_spark(k)
      made = made + 3
      if k ~= "exp" then
        if alive(st.rows[k].anim) then st.rows[k].anim:remove() end
        make_anim(k)
        made = made + 1
      end
    end
  end
  return made, rq.time_ms() - start
end

---For the Test Lab's cost: an update's work `n` times over (nothing changed) and the game's values
---read `n // 10` times, each in microseconds.
function D.bench(n)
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

-- The design's sizes and places, at size 1 from the drawer's top; X its left on the screen now (set
-- again at start from the layout).
D.X, D.W, D.H, D.TOP, D.CLOSED, D.OPEN, D.HANDLE = X, W, H, TOP, CLOSED, OPEN, HANDLE
D.FLIGHTS, D.FLY, D.REVEAL, D.HIT_X = FLIGHTS, FLY, REVEAL, HIT_X
D.isolated = isolated   -- also the menu's (menu.lua)

return D
