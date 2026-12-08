-- Modern UI's cards (0.2.0): the party's five cards on a quest's map, in the place of the game's.
--
-- How the game makes its cards (its code, read for this):
-- * g_sMiniStatus (T_MiniStatusManager) is made by the system bar in its modes 10, 11, 12, 14, 18
--   and 20, the map's being 20, which then always shows or hides it through setShow. Hidden, its
--   buttons take no mouse and no key, and its cards' updates keep their sprites hidden. remake calls
--   setShow with its base's show. The result screen at a quest's end makes the map's parts again,
--   inactive, before the bar: its cards stay the game's.
-- * A card's index is its rank less 1; execStatus(921001 + index) opens that character's status
--   page (Ｒ８ステータス画面) and makes the cards again.
-- * A card's tiles are the character's equipped skills (キャラスキル_実装一覧, the hotbar's places),
--   as many as キャラ_スキル枠最大 up to 6, each coloured by its panel colour; the uses only for a
--   skill that acts (スキル_行動). SPENT when no tile but Standby (384) has a use left.
-- * The marks are the fight's Flash files in Data/Flash/System: 毒マーク poison, ぴよりマーク stun,
--   瀕死マーク near death.
--   The game's low HP (体力ピンチ) is under a third of the most.
--
-- Modern UI's cards are mod sprites at the "cards" depth (300): over the dungeon view, under the
-- game's windows, its status page and Config. Each is one picture composed from the game's own CGs
-- (no picture of the game is in the mod), at twice its size on the screen, so HD mode draws it one
-- to one; it is composed again only when what it shows changes. The HP bar and the status mark are
-- sprites on it, the hover's panel one more.

local C = {}

local ain, sprite, image, hud, input = rq.ain, rq.sprite, rq.image, rq.hud, rq.input
local floor, max, min = math.floor, math.max, math.min

local function yes(v)
  return v == true or v == 1
end

local function r(v)
  return floor(v + 0.5)
end

-- ---- Sizes ----

-- The card is laid out as the mockup lays it, 240 by 80 "design" pixels with its frame and leaves a
-- little past them, shown at 0.82 on the 1024 by 768 screen. Its pictures are composed at twice
-- that, K composed pixels a design pixel.
local S = 0.82
local K = 2 * S
local OX, OY = -8, -8           -- the picture's top left, in design pixels
local DW, DH = 252, 100         -- the picture, in design pixels
local CW, CH = r(DW * K), r(DH * K)
local Z = 300                   -- "cards"

-- The five places, left to right: the ranks 1, 4, 2, 5, 3 (the game's keys' order), the front 32
-- pixels over the back; each a card's design origin on the screen. They stand at the mockup's place
-- since the menu (0.8.0) took the place of the game's footer.
local ORDER = { 1, 4, 2, 5, 3 }
local PLACE = {}
for i, rank in ipairs(ORDER) do
  PLACE[rank] = { i = i, x = 8 + (i - 1) * 202.8, y = rank <= 3 and 664.4 or 696.4 }
end

local LIFT = 6 * S              -- the hovered card rises
local LIFT_MS = 180
local FADE_MS = 150
local READ_MS = 250             -- what a card shows, read again: one card every 50 ms
local INPUT_MS = 250            -- the map's loop took input this recently

-- Data/Flash/System/<name>.swf, named bare as rq.sprite names them
local MARK = { [1] = "毒マーク", [2] = "ぴよりマーク", [3] = "瀕死マーク" }
local MARK_NAME = { [1] = "Poison", [2] = "Stun", [3] = "Near death" }
local MARK_W, MARK_H = 35, 26   -- their stage

local GOLD = { r = 216, g = 210, b = 96 }
local BLACK = { r = 0, g = 0, b = 0 }

local KEY = "modern-ui:"

-- ---- A picture in design pixels ----

local pic = require("canvas")
local modal = require("modal")
local trans = require("trans")
local digits_width = pic.digits_width

local function canvas(ox, oy)
  return pic.new(ox, oy, K)
end

-- ---- The pictures every card shares ----

local pics = nil

local function tile_picture(name, cg, middle, fill, alpha)
  local t = canvas(0, 0)
  t:nine(cg, { 0, 0, 142, 24 }, { 3, 3, 3, 3 }, 0, 0, 22, 15, 1, middle or false, alpha)
  if fill then
    t:fill(3, 3, 16, 9, fill)
  end
  return t:make(KEY .. "tile-" .. name, 22, 15)
end

local function make_pics()
  if pics then
    return pics
  end
  local p = { tile = {} }
  -- The panel: the party card's marble in its double gold line (10110). Its left side lies under the
  -- portrait, so only the other three are drawn.
  local cv = canvas(34, 8)
  cv:part(10110, { 150, 32, 172, 68 }, 34, 8, 206, 72)
  cv:part(10110, { 12, 0, 310, 12 }, 46, 8, 182, 12)
  cv:part(10110, { 322, 0, 12, 12 }, 228, 8, 12, 12)
  cv:part(10110, { 322, 12, 12, 146 }, 228, 20, 12, 48)
  cv:part(10110, { 322, 158, 12, 12 }, 228, 68, 12, 12)
  cv:part(10110, { 190, 158, 132, 12 }, 46, 68, 182, 12)
  p.panel = cv:make(KEY .. "panel", 206, 72)
  -- The portrait's frame: the card's thin gold line (10110's outer 6 pixels) and the message
  -- window's leaves round it (50006, a nine-slice of 70 and 95 at 0.36, no middle).
  cv = canvas(-8, -8)
  cv:part(10110, { 0, 0, 6, 6 }, -3, -3, 6, 6)
  cv:part(10110, { 6, 0, 322, 6 }, 3, -3, 72, 6)
  cv:part(10110, { 328, 0, 6, 6 }, 75, -3, 6, 6)
  cv:part(10110, { 328, 6, 6, 158 }, 75, 3, 6, 72)
  cv:part(10110, { 328, 164, 6, 6 }, 75, 75, 6, 6)
  cv:part(10110, { 190, 164, 132, 6 }, 3, 75, 72, 6)
  cv:part(10110, { 0, 164, 6, 6 }, -3, 75, 6, 6)
  cv:part(10110, { 0, 6, 6, 158 }, -3, 3, 6, 72)
  cv:nine(50006, { 0, 0, 222, 257 }, { 70, 95, 70, 95 }, -7, -7, 93, 92.3, 0.36, false)
  p.frame = cv:make(KEY .. "frame", 96, 96)
  -- "HP." and its trough (10110), its middle stretched.
  cv = canvas(82, 27)
  cv:part(10110, { 8, 143, 30, 21 }, 82, 27, 30, 21)
  cv:part(10110, { 38, 143, 137, 21 }, 112, 27, 116, 21)
  cv:part(10110, { 175, 143, 6, 21 }, 228, 27, 6, 21)
  p.hp = cv:make(KEY .. "hp", 152, 21)
  -- The EXP band's trough (10301), a grey line round black.
  cv = canvas(84, 68)
  cv:nine(10301, { 15, 40, 305, 11 }, { 1, 1, 1, 1 }, 84, 68, 150, 8, 1, true)
  p.trough = cv:make(KEY .. "trough", 150, 8)
  -- A tile with no uses left (the attack row's bevel round black), an empty place (faded).
  p.zero = tile_picture("zero", 10112, nil, { r = 4, g = 4, b = 4, a = 255 })
  p.empty = tile_picture("empty", 10112, nil, { r = 0, g = 0, b = 0, a = 40 }, 115)
  -- SPENT lying over the skills: the letters of the game card's own stamp (10132, standing), each
  -- with its own rows of the stamp's check, side by side.
  cv = canvas(0, 0)
  local rows = { { 9, 21 }, { 29, 20 }, { 48, 20 }, { 67, 21 }, { 86, 21 } }
  local cell = 156 / 5
  local s = cell / 29
  for i, rw in ipairs(rows) do
    local h = rw[2] * s
    cv:part(10132, { 24, rw[1], 29, rw[2] }, (i - 1) * cell, (24 - h) / 2, cell, h)
  end
  p.spent = cv:make(KEY .. "spent", 156, 24)
  pics = p
  return p
end

-- A skill's tile in its panel colour: the fight row's bevel round the colour's bright end.
local function tile_for(cg)
  local p = pics
  if not cg or cg <= 0 then
    return p.empty
  end
  local t = p.tile[cg]
  if not t then
    t = tile_picture(tostring(cg), cg, { 3, 3, 43, 18 })
    p.tile[cg] = t
  end
  return t
end

-- ---- What a card shows ----

local skills = {}   -- skill number -> { cg, acts, name, row }
local faces = {}    -- face CG -> its square's part, or false
local classes = {}  -- class -> { icon, name }

local function skill_of(no)
  local s = skills[no]
  if s then
    return s
  end
  local okc, cg = pcall(ain.call, "スキルボタン_ＣＧ番号", no)
  local oka, acts = pcall(ain.call, "スキル_行動", no)
  local okn, info = pcall(rq.skill.get, no)
  s = {
    cg = okc and math.type(cg) == "integer" and cg or 0,
    acts = oka and yes(acts),
    name = okn and info and info.name or ("Skill " .. no),
  }
  -- The fight's row for the hover (10212 attack, 10213 support, 10217 an item's): the colour's
  -- number + 100 when that is a row of 334 (its two states side by side).
  if s.cg > 0 then
    local ok, inf = pcall(image.info, s.cg + 100)
    if ok and inf and inf.exists and inf.w == 334 and inf.h == 24 then
      s.row = s.cg + 100
    end
  end
  skills[no] = s
  return s
end

-- The face's square, as the card shows it: 180 of a face's 196 pixels, from 8, 6.
local function face_of(face)
  local f = faces[face]
  if f == nil then
    f = false
    local ok, inf = pcall(image.info, face)
    if face > 0 and ok and inf and inf.exists and inf.w and inf.w > 0 and inf.h and inf.h > 0 then
      local k = inf.w / 196
      local side = min(r(180 * k), inf.w, inf.h)
      f = { min(r(8 * k), inf.w - side), min(r(6 * k), inf.h - side), side, side }
    end
    faces[face] = f
  end
  return f or nil
end

local function class_of(class)
  local c = classes[class]
  if not c then
    c = {}
    local ok, icon = pcall(ain.call, "職業_アイコン", class)
    if ok and math.type(icon) == "integer" and icon > 0 then
      local oki, inf = pcall(image.info, icon)
      if oki and inf and inf.exists then
        c.icon = icon
      end
    end
    local okn, name = pcall(ain.call, "職業_名前", class)
    c.name = okn and type(name) == "string" and name or ""
    classes[class] = c
  end
  return c
end

local function pad2(n)
  return string.format("%02d", max(0, n))
end

-- Everything a card shows, and a signature of it to compare.
local function read_card(rank, iic)
  local c = rq.chara.get(iic)
  if not c then
    return nil
  end
  local cl = class_of(c.class)
  local d = {
    rank = rank, iic = iic, face = c.face, face_src = face_of(c.face), class = c.class,
    class_icon = cl.icon, class_name = cl.name, level = c.level, hp = c.hp, hp_max = c.hp_max,
    status = c.status, full_name = c.name,
  }
  d.name = (utf8.len(c.name) or #c.name) > 15 and c.short or c.name
  d.capped = not c.uncapped and c.level_max > 0 and c.level >= c.level_max
  d.level_max = c.uncapped and 0 or c.level_max
  d.exp_frac = c.exp_max > 0 and max(0, min(1, c.exp / c.exp_max)) or 0
  local okf, frames = pcall(ain.call, "キャラ_スキル枠最大", iic)
  frames = okf and math.type(frames) == "integer" and min(max(frames, 0), 6) or 6
  local by_bar = {}
  for _, s in ipairs(rq.chara.slots(iic)) do
    if s.skill > 0 and s.bar >= 1 and s.bar <= 6 then
      by_bar[s.bar] = s
    end
  end
  local tiles, active = {}, 0
  local sig = { iic, d.name, d.face, d.class, d.level, d.level_max, d.capped and 1 or 0, d.hp,
    d.hp_max, d.status, r(d.exp_frac * 1000), frames }
  for i = 1, frames do
    local s = by_bar[i]
    if s then
      local k = skill_of(s.skill)
      tiles[i] = { skill = s.skill, cg = k.cg, row = k.row, acts = k.acts, name = k.name,
        uses = s.uses, max = s.max }
      if k.acts and s.skill ~= 384 and s.uses > 0 then
        active = active + 1
      end
      sig[#sig + 1] = s.skill .. ":" .. s.uses .. ":" .. s.max
    else
      tiles[i] = false
      sig[#sig + 1] = "-"
    end
  end
  d.tiles = tiles
  d.spent = active == 0
  d.sig = table.concat(sig, ",")
  return d
end

-- ---- The card's picture ----

-- The bold text's black edge: 1 pixel of the picture at 2x. The mockup's is a design pixel (2 at
-- 2x), but the game's font drawn bold with an edge of 2 or more loses parts of its thin strokes
-- (the i of "Lia", the l of "Fleur"); the names take the mockup's soft shadow under it.
local EDGE = 0.6

local NAME = { size = 12.5, bold = true, outline = EDGE, shadow = 1.2, fit = true }
local LV = { size = 9, bold = true, outline = EDGE, color = GOLD, align = "end" }

local function card_picture(d)
  local p = pics
  local cv = canvas(OX, OY)
  -- a soft shadow under the panel
  cv:fill(36, 80, 204, 2, { r = 0, g = 0, b = 0, a = 70 })
  cv:fill(39, 82, 198, 2, { r = 0, g = 0, b = 0, a = 35 })
  cv:fill(240, 11, 2, 69, { r = 0, g = 0, b = 0, a = 45 })
  cv:pic(p.panel, 34, 8)
  -- the portrait: the card's marble darkened, the face, its frame and leaves
  cv:part(10110, { 159, 20, 83, 83 }, 3, 3, 72, 72)
  cv:fill(3, 3, 72, 72, { r = 0, g = 0, b = 0, a = 115 })
  if d.face_src then
    cv:part(d.face, d.face_src, 3, 3, 72, 72)
  end
  cv:pic(p.frame, -8, -8)
  -- the class in the party card's icon slot, on the portrait's corner
  if d.class_icon then
    cv:part(10110, { 111, 25, 32, 28 }, 0, 56, 25, 22)
    cv:part(d.class_icon, nil, 3, 58.5, 19, 17)
  end
  -- the name and the level on one line
  local lv = tostring(d.level)
  local lw = digits_width(lv)
  cv:digits(lv, 231 - lw, 13)
  cv:text("LV", 200, 10, 231 - lw - 3 - 200, 16, LV)
  cv:text(d.name, 84, 10, 231 - lw - 3 - 14 - 2 - 84, 16, NAME)
  -- HP, its number on the line of "HP." (the bar is a sprite on the card)
  cv:pic(p.hp, 82, 27)
  local hp = d.hp .. "/" .. d.hp_max
  cv:digits(hp, 225 - digits_width(hp), 29)
  -- the skills
  for i, t in ipairs(d.tiles) do
    local x = 84 + (i - 1) * 25.2
    if not t then
      cv:pic(p.empty, x, 50)
    else
      local zero = t.acts and t.uses <= 0
      cv:pic(zero and p.zero or tile_for(t.cg), x, 50)
      if t.acts then
        cv:digits(pad2(t.uses), x + 2, 52, zero and 128 or nil)
      end
    end
  end
  -- EXP, or LV LIMIT at the level cap; SPENT over the skills, the ribbon over it
  if not d.capped then
    cv:pic(p.trough, 84, 68)
    local w = 150 * d.exp_frac - 2
    if w > 0 then
      cv:part(10302, nil, 85, 69, w, 6)
    end
  end
  if d.spent then
    cv:pic(p.spent, 81, 46)
  end
  if d.capped then
    local w = 12 * 154 / 19
    cv:part(10308, nil, 84 + (150 - w) / 2, 66.5, w, 12)
  end
  return image.compose(KEY .. "card" .. d.rank, cv.layers, { w = CW, h = CH })
end

-- ---- The hover's panel: the fight's skill rows with their uses, in the card's own frame ----

local HW = 298
local H_NAME = { size = 13.5, bold = true, outline = EDGE, shadow = 1.2, fit = true }
local META = { size = 10, bold = true, outline = EDGE }
local KEYW = { size = 9, bold = true, outline = EDGE, color = GOLD, align = "end" }
-- A skill's name as large as its row has room for, from 11 down to 7.5, then its letters closer
-- (the mockup's 11.5 at its rows' 0.8 was 9.2, and a long name went down to 6). C.ROW_LEAST: the
-- floor as the composed pixels round it, for the Lab.
local ROW_NAME = { size = 11, least = 7.5, tight = 0.5, bold = true, outline = EDGE, fit = true }
C.ROW_LEAST = floor(7.5 * K * pic.GAME_EM + 0.5) / (K * pic.GAME_EM)

local function hover_rows(d)
  local rows = {}
  for _, t in ipairs(d.tiles) do
    if t then
      rows[#rows + 1] = t
    end
  end
  local n = (#rows + 1) // 2
  local rows_h = n > 0 and (n * 19.2 + (n - 1) * 3) or 0
  local marks_y = 54 + rows_h + 6
  local h = 54 + rows_h + (MARK[d.status] and (6 + 18) or 0) + 1 + 12
  return rows, h, marks_y
end

local function hover_row(cv, t, x, y)
  local z = 0.8
  local zero = t.acts and t.uses <= 0
  if t.row then
    cv:part(t.row, { 0, 0, 167, 24 }, x, y, 167 * z, 24 * z)
  elseif t.cg and t.cg > 0 then
    cv:part(t.cg, { 0, 0, 142, 24 }, x, y, 167 * z, 24 * z)
  end
  if zero then
    cv:fill(x + 2 * z, y + 2 * z, 160 * z, 17 * z, { r = 0, g = 0, b = 0, a = 153 })
  end
  local a = zero and 140 or nil
  -- the name's room: up to the uses, or to the row's end when it shows none
  local right
  if not t.acts then
    right = x + 160 * z - 3
  elseif t.row then
    right = x + (137 - 18) * z - 3
  else
    right = x + 160 * z - digits_width(pad2(t.uses) .. "/" .. pad2(t.max), z) - 3
  end
  cv:text(t.name, x + 9 * z, y + 4 * z, right - x - 9 * z, 15 * z, ROW_NAME, a)
  -- what the name was drawn at, in design pixels, for `debug()`
  local L = cv.layers[#cv.layers]
  local okw, tw = pcall(rq.hud.text_width, t.name, L)
  local drawn = { name = t.name, size = L.size / (K * pic.GAME_EM), spacing = L.spacing or 1,
    room = L.w / K, width = okw and type(tw) == "number" and tw / K or nil, uses = t.acts == true }
  if t.acts then
    if t.row then
      cv:digits(pad2(t.uses), x + (137 - 18) * z, y + 6 * z, a, z)
      cv:digits(pad2(t.max), x + 144 * z, y + 6 * z, a, z)
    else
      local u = pad2(t.uses) .. "/" .. pad2(t.max)
      cv:digits(u, x + 160 * z - digits_width(u, z), y + 6 * z, a, z)
    end
  end
  return drawn
end

local function hover_picture(d)
  local rows, H, marks_y = hover_rows(d)
  local cv = canvas(0, 0)
  -- the marble, then the card's double gold line round it
  cv:card_frame(0, 0, HW, H)
  -- the name, and the level with its limit
  local lv = d.level .. "/" .. (d.level_max > 0 and tostring(d.level_max) or "∞")
  local lw = digits_width(lv)
  cv:digits(lv, 285 - lw, 16)
  cv:text("LV", 230, 12, 285 - lw - 3 - 230, 18, KEYW)
  cv:text(d.full_name, 13, 12, 285 - lw - 3 - 16 - 13, 18, H_NAME)
  -- the class at the left; EXP at the right, HP before it
  local y = 31
  if d.class_icon then
    cv:part(d.class_icon, nil, 13, y + 1, 19, 17)
  end
  cv:text(d.class_name, 35, y, 90, 19, META)
  local right = 285
  if d.capped then
    local w = 11 * 154 / 19
    cv:part(10308, nil, right - w, y + 4, w, 11)
    right = right - w - 3
  else
    local e = r(d.exp_frac * 100) .. "%"
    local ew = digits_width(e)
    cv:digits(e, right - ew, y + 4.5)
    right = right - ew - 3
  end
  cv:text("EXP", right - 22, y, 22, 19, KEYW)
  right = right - 22 - 9
  local hp = d.hp .. "/" .. d.hp_max
  local hw = digits_width(hp)
  cv:digits(hp, right - hw, y + 4.5)
  right = right - hw - 3
  cv:text("HP", right - 16, y, 16, 19, KEYW)
  -- the skill rows, two a line
  local names = {}
  for k, t in ipairs(rows) do
    names[k] = hover_row(cv, t, 13 + ((k - 1) % 2) * 138, 54 + ((k - 1) // 2) * 22.2)
  end
  -- the mark's name (the mark itself is a sprite)
  if MARK[d.status] then
    cv:text(MARK_NAME[d.status], 13 + MARK_W * 18 / MARK_H + 3, marks_y, 150, 18, META)
  end
  local cg = image.compose(KEY .. "hover", cv.layers, { w = r(HW * K), h = r(H * K) })
  return cg, H, marks_y, names
end

-- ---- The running cards ----

local st = nil   -- while on

local function log(fmt, ...)
  rq.log("modern-ui: " .. fmt:format(...))
end

local function alive(s)
  return s ~= nil and s:alive()
end

-- A status's mark as a sprite, or nil; a file the game lacks is logged once and not asked again.
local mark_bad = {}

local function new_mark(status, spec)
  local name = MARK[status]
  if not name or mark_bad[name] then
    return nil
  end
  spec.flash, spec.sound = name, false
  local ok, s = pcall(sprite.new, spec)
  if ok then
    return s
  end
  mark_bad[name] = true
  log("the mark %s: %s", name, tostring(s))
  return nil
end

local function on_map()
  local ok, active = pcall(rq.dungeon.active)
  return ok and active == true
end

local function parts_active()
  local ok, v = pcall(ain.global, "g_sMapParts", "m_bActive")
  return ok and yes(v)
end

local function key_mode()
  local ok, v = pcall(ain.global, "g_sMapParts", "m_bInputKey")
  return ok and yes(v)
end

-- The game's cards are Modern UI's to hide: the map's system bar (mode 20) with the map's own parts.
local function ours()
  if not parts_active() then
    return false
  end
  local ok, mode = pcall(ain.call, "システムバー_モード")
  return ok and mode == 20
end

local function game_cards_made()
  local ok, v = pcall(ain.method, { "g_sMiniStatus", "m_spBase" }, "T_Sprite@isCreated")
  return ok and yes(v)
end

local function game_cards_shown()
  local ok, v = pcall(ain.global, "g_sMiniStatus", "m_bButtonShow")
  return ok and yes(v)
end

-- setShow from here, past the hook's record of what the game asked.
local function game_cards_show(b)
  if not game_cards_made() then
    return
  end
  st.self_call = true
  local ok, err = pcall(ain.method, { "g_sMiniStatus" }, "T_MiniStatusManager@setShow", b)
  st.self_call = false
  if not ok then
    log("the game's cards: %s", tostring(err))
  end
end

local function card_origin(rank)
  local p = PLACE[rank]
  return p.x, p.y
end

-- A card's sprite's place: its picture's top left.
local function card_xy(rank)
  local x, y = card_origin(rank)
  return x + OX * S, y + OY * S
end

local function each_sprite(fn)
  for _, c in pairs(st.cards) do
    if alive(c.spr) then fn(c.spr, c, "card") end
    if alive(c.hp) then fn(c.hp, c, "hp") end
    if alive(c.mark) then fn(c.mark, c, "mark") end
  end
  if alive(st.hover) then fn(st.hover, nil, "hover") end
  if alive(st.hover_mark) then fn(st.hover_mark, nil, "hover") end
end

local function remove_hover()
  if alive(st.hover_mark) then st.hover_mark:remove() end
  if alive(st.hover) then st.hover:remove() end
  st.hover, st.hover_mark, st.hover_rank, st.hover_sig = nil, nil, nil, nil
end

local function remove_card(c)
  if alive(c.mark) then c.mark:remove() end
  if alive(c.hp) then c.hp:remove() end
  if alive(c.spr) then c.spr:remove() end
  c.spr, c.hp, c.mark, c.mark_status, c.lifted = nil, nil, nil, nil, false
end

local function remove_all()
  remove_hover()
  for rank, c in pairs(st.cards) do
    remove_card(c)
    st.cards[rank] = nil
  end
  st.hovered = nil
end

-- The HP bar on the card: the map card's cyan bar (10098), the game's crimson (11383) while the HP
-- is low, pulsing.
local HPX, HPY = (83 - OX) * S, (39 - OY) * S

local function hp_alpha(c)
  local a = st.alpha * 255
  if c.low then
    a = a * (0.775 + 0.225 * math.cos(rq.time_ms() * 2 * math.pi / 1100))
  end
  return r(a)
end

local function update_hp(c)
  local d = c.data
  local frac = d.hp_max > 0 and max(0, min(1, d.hp / d.hp_max)) or 0
  local w = 149 * frac * S
  c.low = d.hp > 0 and d.hp * 3 < d.hp_max
  if w <= 0 then
    if alive(c.hp) then c.hp:remove() end
    c.hp = nil
    return
  end
  local cg = c.low and 11383 or 10098
  if alive(c.hp) then
    c.hp:set({ cg = cg, w = w })
  else
    c.hp = sprite.new({ cg = cg, x = HPX, y = HPY, w = w, h = 6 * S, attach = { sprite = c.spr },
      z = 1, alpha = hp_alpha(c) })
  end
end

-- The status mark: the fight's own animation, on the panel's top edge.
local MX, MY = (82 - OX) * S, (-11 - OY) * S

local function update_mark(c)
  local status = c.data.status
  if c.mark_status == status and (not MARK[status] or alive(c.mark)) then
    return
  end
  if alive(c.mark) then c.mark:remove() end
  c.mark, c.mark_status = nil, status
  c.mark = new_mark(status, { x = MX, y = MY, scale = 21 * S / MARK_H, attach = { sprite = c.spr },
    z = 3, alpha = r(st.alpha * 255) })
end

-- A card made or made again for what it shows.
local function show_card(rank, d)
  local c = st.cards[rank]
  if not c then
    c = { rank = rank }
    st.cards[rank] = c
  end
  local changed = not c.data or c.data.sig ~= d.sig
  c.data = d
  if changed or not c.cg then
    c.cg = card_picture(d)
    st.composed = st.composed + 1
  end
  if not alive(c.spr) then
    local x, y = card_xy(rank)
    c.spr = sprite.new({ cg = c.cg, x = x, y = y, w = CW / 2, h = CH / 2, z = Z,
      alpha = r(st.alpha * 255), show = st.alpha > 0 })
    c.hp, c.mark, c.mark_status, c.lifted = nil, nil, nil, false
  elseif changed then
    c.spr:set({ cg = c.cg })
  end
  update_hp(c)
  update_mark(c)
end

-- The ranks first to last read again; a card made again only when what it shows changed.
local function read_ranks(first, last)
  local ranks = rq.party.get()
  for rank = first, last do
    local iic = ranks[rank] or 0
    local d = iic > 0 and read_card(rank, iic) or nil
    if d then
      show_card(rank, d)
    elseif st.cards[rank] then
      if st.hovered == rank then
        st.hovered = nil
        remove_hover()
      end
      remove_card(st.cards[rank])
      st.cards[rank] = nil
    end
  end
  -- the game's cards, hidden also where they were made before the map's parts
  if ours() and game_cards_shown() then
    game_cards_show(false)
  end
end

local function read_all()
  read_ranks(1, 5)
end

-- ---- The hover ----

local function lift(c, up)
  if not alive(c.spr) or c.lifted == up then
    return
  end
  c.lifted = up
  local _, y = card_xy(c.rank)
  c.spr:to({ y = up and y - LIFT or y, ms = LIFT_MS, ease = "out" })
end

-- The hover's panel over a card, centred on it and kept on the screen.
local function show_hover(rank)
  local c = st.cards[rank]
  if not c or not c.data or not alive(c.spr) then
    remove_hover()
    return
  end
  if st.hover_rank == rank and st.hover_sig == c.data.sig and alive(st.hover) then
    return
  end
  remove_hover()
  local cg, H, marks_y, names = hover_picture(c.data)
  st.hover_names = names
  st.composed = st.composed + 1
  local cx = card_origin(rank)
  local hx = cx + (120 - HW / 2) * S
  hx = min(max(hx, 4), 1020 - HW * S)
  local ox, oy = hx - (cx + OX * S), (-12 - H - OY) * S
  st.hover = sprite.new({ cg = cg, x = ox, y = oy, w = r(HW * K) / 2, h = r(H * K) / 2,
    attach = { sprite = c.spr }, z = 10, alpha = r(st.alpha * 255) })
  st.hover_rank, st.hover_sig = rank, c.data.sig
  st.hover_box = { x = hx, h = H }
  st.hover_mark = new_mark(c.data.status, { x = 13 * S, y = marks_y * S, scale = 18 * S / MARK_H,
    attach = { sprite = st.hover }, z = 1, alpha = r(st.alpha * 255) })
end

local function set_hover(rank)
  if st.hovered == rank then
    if rank then show_hover(rank) end
    return
  end
  if st.hovered and st.cards[st.hovered] then
    lift(st.cards[st.hovered], false)
  end
  st.hovered = rank
  if rank and st.cards[rank] then
    lift(st.cards[rank], true)
    show_hover(rank)
  else
    remove_hover()
  end
end

-- The card under the mouse: its body, and the room its lift takes.
local function card_at(mx, my)
  for rank, c in pairs(st.cards) do
    if c.data and alive(c.spr) then
      local x, y = card_origin(rank)
      if mx >= x - 3 * S and mx < x + 240 * S and my >= y - 3 * S - LIFT and my < y + 81 * S then
        return rank
      end
    end
  end
  return nil
end

-- ---- Each update ----

local KEYS = { enter = 13, s = 83 }

-- The mouse where the game put it last (マウス_位置設定, the hook in C.start).
local function near_warp(mx, my)
  local w = st.warp
  return w ~= nil and math.abs(mx - w[1]) <= 3 and math.abs(my - w[2]) <= 3
end

-- A card's rank from one of the game's ids for it (its card 922001 + index, its STATUS 921001 +
-- index), or nil.
local function card_rank(id)
  if math.type(id) ~= "integer" then
    return nil
  end
  if id > 922000 and id <= 922005 then
    return id - 922000
  end
  if id > 921000 and id <= 921005 then
    return id - 921000
  end
  return nil
end

local function pressed_key(vk)
  local down = input.key(vk)
  local was = st.keys[vk]
  st.keys[vk] = down
  return down and not was
end

local function set_alpha()
  local a = r(st.alpha * 255)
  each_sprite(function(s, c, kind)
    if kind == "hp" then
      s:set({ alpha = hp_alpha(c) })
    else
      s:set({ alpha = a })
    end
  end)
end

local function frame()
  local now = rq.time_ms()
  local dt = now - (st.frame_at or now)
  st.frame_at = now
  if not on_map() or not parts_active() then
    if next(st.cards) then
      remove_all()
    end
    st.alpha, st.read_at, st.sel, st.game_sel = 0, 0, nil, nil
    return
  end
  if now >= st.read_at then
    if st.read_at == 0 then
      -- every card at once: the map's first update, or a refresh
      read_all()
      st.read_next = 0
    else
      st.read_next = (st.read_next or 0) % 5 + 1
      read_ranks(st.read_next, st.read_next)
    end
    st.read_at = now + READ_MS // 5
  end
  -- after a transition of the game's (a screen opened from the map), none at once: its crossfade
  -- took the cards out, and the map's last input still counts as recent (trans.lua)
  local cut = trans.since(st.input_at)
  -- under another mod's page, out as under a dialog (modal.lua)
  local want = not cut and not modal.held() and rq.dungeon.exploring()
    and now - st.input_at <= INPUT_MS and next(st.cards) ~= nil
  -- the fade
  local target = want and 1 or 0
  if st.alpha ~= target then
    local was = st.alpha
    local step = (cut or FADE_MS <= 0) and 1 or dt / FADE_MS
    st.alpha = target > was and min(1, was + step) or max(0, was - step)
    if was == 0 and st.alpha > 0 then
      for _, c in pairs(st.cards) do
        if alive(c.spr) then c.spr:set({ show = true }) end
      end
    end
    set_alpha()
    if st.alpha == 0 then
      for _, c in pairs(st.cards) do
        if alive(c.spr) then c.spr:set({ show = false }) end
      end
    end
  elseif st.alpha > 0 then
    for _, c in pairs(st.cards) do
      if c.low and alive(c.hp) then c.hp:set({ alpha = hp_alpha(c) }) end
    end
  end
  -- the mouse and the keys' mode, only while they show and no piece holds them for itself (the
  -- menu's open card, modal.lua); else a press is let go and the keys followed, so a key held
  -- meanwhile is no press after
  local over, sel = nil, nil
  if want and st.alpha > 0 and not modal.busy() then
    local mx, my, left, _, pressed, released = input.mouse()
    over = card_at(mx, my)
    if over then
      hud.block_game_input()
      -- not under another mod's page: its mouse is hidden from the game, not from the cards
      -- (modal.lua)
      if pressed and not modal.other_page() then
        st.press = over
      end
    end
    if st.press then
      hud.block_game_input()
      if released then
        if st.press == over then
          st.pending = st.press
        end
        st.press = nil
      elseif not left then
        st.press = nil
      end
    end
    -- the keys' mode: the game's own key cursor, which its arrows move over its hidden cards as over
    -- its other buttons (the hooks in C.start); Enter and S on a card open its status page. The game
    -- puts the mouse on its hidden card's place and leaves it there, so the mouse hovers a card only
    -- once the player moves it.
    local enter, s = pressed_key(KEYS.enter), pressed_key(KEYS.s)
    if key_mode() then
      if not st.keys_on then
        st.keys_on, st.mouse_moved = true, false
      elseif st.mx and (mx ~= st.mx or my ~= st.my) and not near_warp(mx, my) then
        st.mouse_moved = true
      end
      sel = st.game_sel
      if sel and not st.cards[sel] then
        sel = nil
      end
      if sel and (enter or s) and not modal.other_page() then
        st.pending, st.pending_key = sel, enter and KEYS.enter or KEYS.s
      end
      if not st.mouse_moved then
        over = nil
      end
    else
      st.game_sel, st.keys_on = nil, false
    end
    st.mx, st.my = mx, my
  else
    st.press, st.mx, st.my = nil, nil, nil
    for _, vk in pairs(KEYS) do st.keys[vk] = input.key(vk) end
    if st.game_sel and not key_mode() then
      st.game_sel, st.keys_on = nil, false
    end
  end
  st.sel = sel
  set_hover(over or sel)
end

-- ---- On and off ----

function C.start()
  if st then
    return
  end
  make_pics()
  st = {
    cards = {}, alpha = 0, read_at = 0, input_at = -1e9, keys = {}, composed = 0,
    asked = nil, self_call = false,
  }
  local hook = ain.hook
  st.offs = {
    -- the game's cards hidden on the map; what the game asked is kept for when Modern UI goes off
    hook("T_MiniStatusManager@setShow", { before = function(h)
      if not st or st.self_call then
        return
      end
      if ain.stack(2)[2] ~= "T_MiniStatusManager@remake" then
        st.asked = yes(h.args[1])
      end
      if yes(h.args[1]) and ours() then
        h.args[1] = false
      end
    end }),
    -- the map's loop takes input: the cards show; a card's status page opens here, where the game's
    -- own STATUS button runs
    hook("T_Map@checkInput", { before = function()
      if not st then
        return
      end
      st.input_at = rq.time_ms()
      local rank = st.pending
      if rank then
        st.pending = nil
        local vk = st.pending_key
        st.pending_key = nil
        if vk then
          pcall(ain.call, "キー_離し待ち", vk, true)
        end
        set_hover(nil)
        local ok, err = pcall(ain.method, { "g_sMiniStatus" }, "T_MiniStatusManager@execStatus",
          921000 + rank)
        if not ok then
          log("status of rank %d: %s", rank, tostring(err))
        end
        st.read_at = 0
      end
    end }),
    -- the keys' mode: where the game's key cursor is. Space puts it on the first card
    -- (ミニステータス_カーソル設定), the arrows move it (T_InputKeyboard selecting through T_Map::setSelect).
    hook("T_MiniStatusManager@setCursor", { before = function(h)
      if st then
        st.game_sel = card_rank(h.args[1])
      end
    end }),
    hook("T_Map@setSelect", { before = function(h)
      if st and yes(h.args[2]) then
        st.game_sel = card_rank(h.args[1])
      end
    end }),
    -- the game moving the mouse (onto a button, for its key cursor): not the player's move
    hook("マウス_位置設定", { before = function(h)
      if st and math.type(h.args[1]) == "integer" and math.type(h.args[2]) == "integer" then
        st.warp = { h.args[1], h.args[2] }
        st.mouse_moved = false
      end
    end }),
  }
  -- The arrows move from the id under the mouse, which a hidden card never is: from the card the
  -- cursor is on instead, so they go on through the cards in the game's order (the ranks 1, 4, 2,
  -- 5, 3) and out of them to the footer and the map's buttons, as with the game's own cards.
  local function from_card(h)
    if st and st.game_sel and (h.args[1] or 0) <= 0 and key_mode() then
      h.args[1] = 922000 + st.game_sel
    end
  end
  for _, name in ipairs({ "T_Map@moveUp", "T_Map@moveDown", "T_Map@moveLeft", "T_Map@moveRight" }) do
    st.offs[#st.offs + 1] = hook(name, { before = from_card })
  end
  st.off_frame = rq.on_frame(frame)
  if on_map() and ours() then
    st.asked = game_cards_shown()
    if st.asked then
      game_cards_show(false)
    end
  end
end

function C.stop()
  if not st then
    return
  end
  for _, off in ipairs(st.offs) do
    off()
  end
  st.off_frame()
  remove_all()
  if on_map() and ours() and st.asked then
    game_cards_show(true)
  end
  st = nil
end

-- ---- For the Test Lab ----

---What the cards show now, for the Test Lab.
function C.debug()
  if not st then
    return { on = false }
  end
  local out = {
    on = true, alpha = st.alpha, hovered = st.hovered, sel = st.sel, composed = st.composed,
    game_cards_shown = game_cards_shown(), asked = st.asked, cards = {},
    input_age = rq.time_ms() - st.input_at,
  }
  for rank, c in pairs(st.cards) do
    local d = c.data
    local e = { rank = rank, iic = d.iic, name = d.name, hp = d.hp, hp_max = d.hp_max,
      level = d.level, capped = d.capped, status = d.status, spent = d.spent, low = c.low,
      tiles = {}, cg = c.cg, lifted = c.lifted, mark = alive(c.mark) and MARK[d.status] or nil }
    for i, t in ipairs(d.tiles) do
      e.tiles[i] = t and { skill = t.skill, uses = t.uses, max = t.max, acts = t.acts, cg = t.cg } or false
    end
    if alive(c.spr) then
      local g = c.spr:get()
      e.x, e.y, e.w, e.h, e.shown, e.alpha = g.x, g.y, g.w, g.h, g.show, g.alpha
    end
    if alive(c.hp) then
      local g = c.hp:get()
      e.hp_w, e.hp_cg = g.w, g.cg
    end
    out.cards[rank] = e
  end
  if alive(st.hover) then
    local g = st.hover:get()
    out.hover = { rank = st.hover_rank, x = g.x, y = g.y, w = g.w, h = g.h, names = st.hover_names }
  end
  return out
end

---Reads what the cards show at the next update.
function C.refresh()
  if st then
    st.read_at = 0
  end
end

---Composes every card again now, `n` times, for the Test Lab's cost: the cards made and the ms.
function C.recompose(n)
  if not st then
    return 0, 0
  end
  local made, start = 0, rq.time_ms()
  for _ = 1, n or 1 do
    for _, c in pairs(st.cards) do
      if c.data then
        c.cg = card_picture(c.data)
        made = made + 1
      end
    end
  end
  return made, rq.time_ms() - start
end

---For the Test Lab's cost: an update's work `n` times over (with nothing changed) and the five cards
---read `n // 10` times, each in microseconds.
function C.bench(n)
  if not st then
    return 0, 0, 0
  end
  n = n or 1000
  local t0 = rq.time_ms()
  for _ = 1, n do
    frame()
  end
  local t1 = rq.time_ms()
  local reads = math.max(1, n // 10)
  for _ = 1, reads do
    read_all()
  end
  local t2 = rq.time_ms()
  for i = 1, reads * 5 do
    local rank = (i - 1) % 5 + 1
    read_ranks(rank, rank)
  end
  local t3 = rq.time_ms()
  return (t1 - t0) * 1000 / n, (t2 - t1) * 1000 / reads, (t3 - t2) * 1000 / (reads * 5)
end

C.PLACE, C.ORDER, C.S = PLACE, ORDER, S

return C
