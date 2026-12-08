-- Modern UI's encounter bar (0.6.0): the steps to the next random fight on a plate at the screen's
-- top left, in the place of the game's encounter bar.
--
-- How the game has it (its code, read for this):
-- * g_sEncountBar (T_EncountBar) is made by マップ部品_作成 on a quest's map only (its bActive),
--   with the area's steps (ランダムエンカウント_歩数, ◆ランダムエンカウント歩数, drawn by the game after
--   each fight and each change of area): the base 11381 cut to its length (618 pixels from 60 steps
--   up, shorter for fewer), the yellow bar 11382 and the red one 11383 (976 by 6, alike along their
--   length) and the lamp 11384, at 11, 9. setShow shows the base and one bar, the lamp hidden;
--   マップ部品_表示設定 shows it through エンカウントバー_表示設定, which keeps it hidden in an area
--   without random fights (ランダムエンカウント_あり: ◆ランダムエンカウント有無 above 0, which the
--   area's script sets with its groups, エンカウント中身登録, and which some quests' scripts set to 0
--   after it). setValue takes the party's walk (キャラ_歩き距離, g_sPlayerX's m_fWalkDist1, 4.0 a
--   step) up to the steps times 4, and makes the bar again when the steps change, as shown as its
--   base; full, the red bar shows and blink() turns the lamp every 250 ms, hidden first.
-- * T_Player::checkEncount adds the distance walked while random fights are on; once the bar is
--   full each 4.0 walked rolls 1 in 10 for a fight, and a fight sets the walk back to 0.
-- * RQ MOD's rq.encounters.hold makes ランダムエンカウント_あり false while a mod holds the fights:
--   the bar hides and the walk stops counting where it was.
--
-- Modern UI's plate (the mockup's R2): the card's marble in its gold line, "Encounter", the bar in
-- the EXP band's trough and the steps left in the game's number box, at the screen's top left. Full,
-- the label turns the lamp's red and blinks with it, the box shows "!" and the bar is the game's red
-- one. In an area without random fights the trough is empty and the box shows a dash. Each quest
-- starts with the plate hidden; the first area with random fights shows it, and from then to the
-- quest's end an area without them (or with a mod holding them) greys it and an area with them shows
-- it again. Whether the quest went through such an area is kept with the save (rq.savedata, so a
-- Resume keeps it) and forgotten when the quest ends. The mouse on it lights it and shows its legend
-- under it. The game's bar is hidden while the map's parts are the map's own, and given back when
-- Modern UI goes off. Agents find the plate as encounter.
--
-- Its place, width, size and opacity at rest come from the layout (0.11.0, layout.lua), read at
-- each start. At a size the pictures are composed at twice it, so HD mode still draws them one to
-- one, and every length on the screen is the design's times it; its shadow and glow, blurred rings,
-- stay composed at twice the design and are stretched. At rest it shows at the layout's opacity,
-- and whole under the mouse, with its legend, while the bar is full (the lamp's alarm) and for a
-- moment after its count changes. Its legend opens toward F's middle: under the plate in F's top
-- half and over it in the bottom half (its tail turned down), from the plate's left edge in F's left
-- half and up to its right edge in the right half, kept inside F.

local E = {}

local ain, sprite, image, hud, input, agent = rq.ain, rq.sprite, rq.image, rq.hud, rq.input, rq.agent
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local pic = require("canvas")
local modal = require("modal")
local trans = require("trans")
local layout = require("layout")

local NAME = "encounter"               -- its name in the layout

local function yes(v)
  return v == true or v == 1
end

local function r(v)
  return floor(v + 0.5)
end

-- A length on the screen in whole pixels of the pictures (at twice the screen's), so HD mode places
-- them one to one: a whole number stays an integer.
local function px(v)
  local h = r(v * 2)
  return h % 2 == 0 and h // 2 or h / 2
end

-- ---- Sizes, in design pixels (the screen's at 1024 by 768 at size 1); the pictures at twice that ----

-- The plate's place on the screen, its design width and its size are the layout's, set at each
-- start (0.11.0); these are the defaults, 0.10.0's. Every other length here is a design one, from
-- the plate's top left, times S on the screen.
local S = 1                            -- the layout's size
local K = 2                            -- the pictures' pixels a design pixel: 2 * S
local GK = 2                           -- the shadow's and the glow's, at any size: stretched
local Z = 300                          -- "cards"
local X, Y, W, H = 12, 6, 230, 34      -- the plate (the mockup's 4:3 one): X, Y on the screen
local BW, BH = W, H                    -- its width and height on the screen (W and H times S)
local FRAME = 10                       -- its gold line (the card's 12 pixels drawn in 10)
local LABEL_X, LABEL_Y, LABEL_W, LABEL_H = 14, 8, 70, 18
local TR_X, TR_Y, TR_H = 84, 13, 8     -- the trough
local TR_W, FILL_W                     -- the trough's width and the bar's inside its line, 6 high
local BOX_X, BOX_Y, BOX_W = nil, 8, 40
local NUM_X, NUM_Y, NUM_W, NUM_H = nil, 6, 40, 20   -- the count's picture over the box
local NUM_RIGHT                        -- the count's right edge
local SH_L, SH_T, SH_R, SH_B = 15, 12, 15, 18   -- room round the plate for its shadow
local GLOW_M = 3                       -- room round the plate for its glow under the mouse
local PAD = 3                          -- the mouse finds it this near
local TIP_W, TIP_GAP = 226, 13         -- the legend, this far under the plate (or over it)
local TIP_X, TIP_Y = 14, 53            -- its place on the screen: its left, and its top under the
                                       -- plate or its foot over it (before it is kept inside F)
local TAIL_X, TAIL_Y = 21, -12.5       -- the tail's place in the legend, before its turn
local TAIL_DX, TAIL_TURN = TAIL_X, 90  -- its place along the legend and its turn, by the side
local PIC_X, PIC_Y = -SH_L, -SH_T      -- the plate's picture from the plate's top left
local PIC_W, PIC_H                     -- its size
local SIDE_H, SIDE_V = "left", "top"   -- the half of F the plate is in (layout.side)
local REST = 1                         -- the opacity at rest (layout.alpha)
local HIDDEN = false               -- hidden by the layout: started, the game's own part kept hidden, nothing drawn
local COUNT_SLOTS = 24                 -- the counts' pictures kept, each under a key of its own
local TIP_SLOTS = 8

-- The lengths that follow the plate's width (230 by default, 180 to 400): the trough and the bar
-- grow with it, the box and the count keep to its right end. The bar's width is whole design
-- pixels, as it is a part of the game's bar of that many pixels.
local function widths(w)
  W = w
  TR_W = W - 84 - 58                   -- 88 at 230
  FILL_W = floor(TR_W - 2 + 1e-6)      -- 86
  BOX_X = W - 52
  NUM_X = W - 52
  NUM_RIGHT = W - 18
  PIC_W, PIC_H = W + SH_L + SH_R, H + SH_T + SH_B
end
widths(W)

-- A place on the screen: the plate's top left and a design offset times the size.
local function at_x(dx)
  return px(X + dx * S)
end

local function at_y(dy)
  return px(Y + dy * S)
end

-- A design length on the screen.
local function len(d)
  return px(d * S)
end

-- ---- Times, in ms ----

local FADE_MS = 200                    -- shown, hidden and greyed (the mockup's), and to the rest's
local TIP_WAIT, TIP_MS, TIP_SLIDE = 150, 120, 6
local LAMP_MS = 250                    -- the game's lamp
local LOOK_MS = 250                    -- the area's fights looked at again
local INPUT_MS = 250                   -- the map's loop took input this recently

-- ---- The pictures ----

local KEY = "modern-ui:enc-"
local SEEN = "encounter-seen"          -- rq.savedata: the quest that went through random fights
local EDGE = 0.6                       -- the text's black edge: a pixel of the picture at 2x
local GREEN = { r = 164, g = 240, b = 82 }
local RED = { r = 255, g = 59, b = 92 }        -- the lamp's red
local WHITE = { r = 255, g = 255, b = 255 }
local BLACK = { r = 0, g = 0, b = 0 }

-- The grey a colour shows in the grey look (the mockup's grayscale), its brightness 0.7 the grey
-- sprite's tint.
local function grey_of(c)
  local l = r(0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b)
  return { r = l, g = l, b = l }
end

local LABEL_ST = { size = 12.5, bold = true, outline = EDGE, color = GREEN }
local ALARM_ST = { size = 12.5, bold = true, outline = EDGE, color = RED }
local LABEL_GREY_ST = { size = 12.5, bold = true, outline = EDGE, color = grey_of(GREEN) }
local ALARM_GREY_ST = { size = 12.5, bold = true, outline = EDGE, color = grey_of(RED) }
local NUM_ST = { size = 14, bold = true, outline = EDGE, align = "end" }
local DASH_ST = { size = 14, bold = true, outline = EDGE, align = "center" }
local BANG_ST = { size = 14, bold = true, color = RED, align = "center" }
local BANG_GREY_ST = { size = 14, bold = true, color = grey_of(RED), align = "center" }
local TITLE_ST = { size = 13, bold = true }
local TEXT_ST = { size = 11.5, color = { r = 212, g = 226, b = 255 } }
local BOLD_ST = { size = 11.5, bold = true }

-- The game's font has no en dash ("–" shows as "?"): its full-width hyphen, as the quest drawer's.
local DASH = "－"

-- The grey look, made from the plate's own pictures: compose has no grayscale, so a grey veil over
-- the plate takes most of its colour, and the card's double line, which the veil dims, is drawn
-- again in grey over it; the bar is a grey one in its rows' shading. The Test Lab can try others
-- (E.tune).
local GREY = {
  veil = 70, inner = 0.78, border = 0.62,        -- the veil's grey and its alpha inside and on the line
  line = 150, line_a = 0.5, lines = { 3, 4, 8, 9 },   -- the line's grey, alpha and rows (composed)
  bar = { 120, 172, 212, 212, 172, 120 },              -- the grey bar's rows
  bar_full = { 64, 86, 110, 110, 86, 64 },             -- the grey red one's
  trough = 103,                                        -- the trough's line
  tint = 179,                                          -- brightness 0.7
}

local pics = nil

-- The game's number box: its rows' black box, its right end cut on a slant 5 pixels across (the
-- quest drawer's). Whole pixels at any size.
local function box_picture(w)
  local hh = r(17 * K)
  local black = { r = 0, g = 0, b = 0, a = 255 }
  local body = r((w - 5) * K)
  local layers = { { fill = black, x = 0, y = 0, w = body, h = hh } }
  for j = 0, hh - 1 do
    local right = (w - 5 * (j + 0.5) / hh) * K
    local full = floor(right)
    if full > body then
      layers[#layers + 1] = { fill = black, x = body, y = j, w = full - body, h = 1 }
    end
    local a = r((right - full) * 255)
    if a > 0 then
      layers[#layers + 1] = { fill = black, x = full, y = j, w = 1, h = 1, alpha = a }
    end
  end
  return image.compose(KEY .. "box" .. w, layers, { w = r(w * K), h = hh })
end

-- The plate's shadow (the mockup's box-shadow 0 3px 10px rgba(0,0,0,.6)), round its place in the
-- picture. Composed at GK at any size and stretched in the plate's pictures: a blur, whose rings at
-- a larger K would pass compose's layers.
local function shadow_picture()
  local layers = {}
  pic.glow_rings(layers, SH_L * GK, (SH_T + 3) * GK, r(W * GK), H * GK,
    { { color = BLACK, a = 0.6, sigma = 5 * GK } }, 1)
  return image.compose(KEY .. "shadow", layers, { w = r(PIC_W * GK), h = PIC_H * GK })
end

-- The shadow on a canvas of the plate's picture: as it is at size 1, else stretched to it.
local function shadow_layer(cv)
  if K == GK then
    cv:pic(pics.shadow, PIC_X, PIC_Y)
  else
    cv:part(pics.shadow, nil, PIC_X, PIC_Y, PIC_W, PIC_H)
  end
end

-- The plate's frame, trough and box, on a canvas of the plate's picture (the plate's top left at
-- 0, 0).
local function plate(cv, veil)
  cv:card_frame(0, 0, W, H, nil, FRAME)
  if veil then
    local v = GREY.veil
    local bx, by, bw, bh = cv:box(0, 0, W, H)
    local f = r(FRAME * K)
    local function col(a)
      return { r = v, g = v, b = v, a = r(a * 255) }
    end
    -- the line's band and the marble inside it
    cv:add({ fill = col(GREY.border), x = bx, y = by, w = bw, h = f })
    cv:add({ fill = col(GREY.border), x = bx, y = by + bh - f, w = bw, h = f })
    cv:add({ fill = col(GREY.border), x = bx, y = by + f, w = f, h = bh - 2 * f })
    cv:add({ fill = col(GREY.border), x = bx + bw - f, y = by + f, w = f, h = bh - 2 * f })
    cv:add({ fill = col(GREY.inner), x = bx + f, y = by + f, w = bw - 2 * f, h = bh - 2 * f })
    if GREY.lines and GREY.line_a > 0 then
      local c = { r = GREY.line, g = GREY.line, b = GREY.line, a = r(GREY.line_a * 255) }
      for _, o in ipairs(GREY.lines) do
        local q = r(o * K / 2)   -- the rows are the pictures' pixels at size 1
        pic.ring(cv.layers, c, bx + q, by + q, bw - 2 * q, bh - 2 * q)
      end
    end
  end
  cv:nine(10301, { 15, 40, 305, 11 }, { 1, 1, 1, 1 }, TR_X, TR_Y, TR_W, TR_H, 1, true)
  if veil then
    -- the trough's line in grey over its own
    local c = { r = GREY.trough, g = GREY.trough, b = GREY.trough, a = 200 }
    local tx0, ty0, tw0, th0 = cv:box(TR_X, TR_Y, TR_W, TR_H)
    for o = 0, r(K) - 1 do
      pic.ring(cv.layers, c, tx0 + o, ty0 + o, tw0 - 2 * o, th0 - 2 * o)
    end
  end
  cv:pic(pics.box, BOX_X, BOX_Y)
end

-- The plate as the mouse finds it on the map: its shadow, frame, trough and box.
local function base_picture()
  local cv = pic.new(PIC_X, PIC_Y, K)
  shadow_layer(cv)
  plate(cv, false)
  return cv:make(KEY .. "base", PIC_W, PIC_H)
end

local function label_picture(key, st)
  local cv = pic.new(LABEL_X, LABEL_Y, K)
  cv:text("Encounter", LABEL_X, LABEL_Y, LABEL_W, LABEL_H, st)
  return cv:make(KEY .. key, LABEL_W, LABEL_H)
end

-- The count in its box: the steps left, a dash (no random fights) or "!" (full).
local function count_layers(cv, text, grey)
  if text == DASH then
    cv:text(DASH, BOX_X, NUM_Y + 1, 35, 18, DASH_ST)
  elseif text == "!" then
    cv:text("!", BOX_X, NUM_Y + 1, 35, 18, grey and BANG_GREY_ST or BANG_ST)
  else
    cv:text(text, BOX_X, NUM_Y + 1, NUM_RIGHT - BOX_X, 18, NUM_ST)
  end
end

local function count_picture(slot, text)
  local cv = pic.new(NUM_X, NUM_Y, K)
  count_layers(cv, text, false)
  return cv:make(KEY .. "num-" .. slot, NUM_W, NUM_H)
end

-- Under the mouse: the mockup's drop-shadow(0 0 2px rgba(255,255,255,.45)) round the plate. At GK
-- at any size, stretched by its sprite, as the shadow.
local function glow_picture()
  local layers = {}
  pic.glow_rings(layers, GLOW_M * GK, GLOW_M * GK, r(W * GK), H * GK,
    { { color = WHITE, a = 0.45, sigma = 1 * GK } }, 1)
  return image.compose(KEY .. "glow", layers, { w = r((W + 2 * GLOW_M) * GK),
    h = (H + 2 * GLOW_M) * GK })
end

-- The legend's tail: the navy balloon's (10297), turned up toward the plate by its sprite (down
-- when the legend opens over it).
local function tail_picture()
  local cv = pic.new(0, 0, K)
  cv:part(10297, { 0, 43, 14, 19 }, 0, 0, 14, 19)
  return cv:make(KEY .. "tail", 14, 19)
end

-- The pictures, made again when the size or the width changed since they were made (0.11.0): each
-- is composed again under its own key.
local function make_pics()
  local sig = K .. "," .. W
  if not pics or pics.sig ~= sig then
    pics = { sig = sig, box = box_picture(BOX_W), shadow = shadow_picture() }
    pics.base = base_picture()
    pics.label = label_picture("label", LABEL_ST)
    pics.alarm = label_picture("alarm", ALARM_ST)
    pics.glow = glow_picture()
    pics.tail = tail_picture()
  end
  return pics
end

-- The grey look's one picture: the plate under its veil, the grey bar, the label and the count in
-- grey. What it shows stays while it is grey (no fights, or held: the walk stops counting), so it is
-- made again only when that changes.
local function grey_picture(v)
  local cv = pic.new(PIC_X, PIC_Y, K)
  shadow_layer(cv)
  plate(cv, true)
  if v.fw > 0 then
    -- a row a design pixel, its edges rounded so the rows meet at any size
    local rows = v.full and GREY.bar_full or GREY.bar
    for i, l in ipairs(rows) do
      local bx, by, bw, bh = cv:box(TR_X + 1, TR_Y + i, v.fw, 1)
      cv:add({ fill = { r = l, g = l, b = l, a = 255 }, x = bx, y = by, w = bw, h = bh })
    end
  end
  cv:text("Encounter", LABEL_X, LABEL_Y, LABEL_W, LABEL_H,
    v.full and ALARM_GREY_ST or LABEL_GREY_ST)
  count_layers(cv, v.text, true)
  return cv:make(KEY .. "grey", PIC_W, PIC_H)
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

-- The legend in the navy balloon, its title and its text (bold where the text says) cut into lines
-- between words, as the mockup's: 226 wide, its text in 205 from 11, the title on the first line.
local function tip_picture(slot, title, text)
  local cv = pic.new(0, 0, K)
  local tx, tw = 11, 205
  local space = {}
  local function sp(bold)
    local k = bold and "b" or "n"
    if not space[k] then
      local st = bold and BOLD_ST or TEXT_ST
      local w2 = cv:text_width("a a", st)
      local w1 = cv:text_width("aa", st)
      space[k] = (w2 and w1) and (w2 - w1) or 3
    end
    return space[k]
  end
  -- words, each with its style, laid in lines: a space between two words of a run, and between
  -- runs where either side has one
  local lines, line, lw = {}, {}, 0
  local spaced = false   -- the last run ended with a space
  for _, run in ipairs(runs_of(text)) do
    local lead = run[1]:match("^%s") ~= nil
    local first = true
    for word in run[1]:gmatch("%S+") do
      local st = run[2] and BOLD_ST or TEXT_ST
      local ww = cv:text_width(word, st) or #word * 6
      local gap = (#line > 0 and (not first or lead or spaced)) and sp(run[2]) or 0
      if #line > 0 and lw + gap + ww > tw then
        lines[#lines + 1] = line
        line, lw, gap = {}, 0, 0
      end
      line[#line + 1] = { word = word, st = st, bold = run[2], x = lw + gap, w = ww }
      lw = lw + gap + ww
      first = false
    end
    spaced = run[1]:match("%s$") ~= nil
  end
  if #line > 0 then
    lines[#lines + 1] = line
  end
  local h = 35 + 14 * #lines
  cv:nine(pic.navy(), { 0, 0, 260, 80 }, { 14, 14, 14, 14 }, 0, 0, TIP_W, h, 1)
  local ttw = cv:text_width(title, TITLE_ST) or #title * 8
  cv:text(title, tx, 8, ttw + 2, 16, TITLE_ST)
  -- each line's words of one style drawn as one text, from its first word's place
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
      cv:text(table.concat(words, " "), tx + a.x, 27 + 14 * (i - 1), b.x + b.w - a.x + 2, 14, a.st)
      j = k + 1
    end
  end
  return cv:make(KEY .. "tip-" .. slot, TIP_W, h), h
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

local BAR = { "g_sEncountBar" }

-- The game's bar hidden, or given back as マップ部品_表示設定 has it.
local function game_bar(show)
  local ok, err
  if show then
    ok, err = pcall(ain.call, "エンカウントバー_表示設定", show)
  else
    ok, err = pcall(ain.method, BAR, "T_EncountBar@setShow", false)
  end
  if not ok then
    say_once("bar" .. tostring(show), "the game's encounter bar: %s", tostring(err))
  end
end

-- What the game has: the quest, the area's random fights and the steps that fill the bar, whether a
-- mod holds them, and the quest that went through random fights (rq.savedata). The walk is read at
-- each update while the plate shows.
local function read_game()
  local g = {}
  g.quest = call_int("クエスト_攻略番号") or 0
  g.steps = global_int("◆ランダムエンカウント歩数") or 0
  g.fights = (global_int("◆ランダムエンカウント有無") or 0) > 0 and g.steps > 0
  g.held = false
  if g.fights then
    local ok, v = pcall(ain.call, "ランダムエンカウント_あり")
    g.held = ok and not yes(v)
  end
  local ok, v = pcall(rq.savedata.get, SEEN)
  g.seen = ok and math.type(v) == "integer" and v or 0
  return g
end

local function read_now()
  st.dirty = false
  st.look_at = rq.time_ms() + LOOK_MS
  st.game = read_game()
  st.reads = st.reads + 1
end

-- The quest went through an area whose random fights are on: kept with the save, so a Resume keeps
-- it, until the quest ends.
local function mark_seen(g)
  local ok, err = pcall(rq.savedata.set, SEEN, g.quest)
  if not ok then
    say_once("seen", "the quest's mark: %s", tostring(err))
  end
  g.seen = g.quest
  st.marks = st.marks + 1
end

-- ---- Sprites ----

local function new_sprite(cg, z, extra)
  local t = { cg = cg, x = 0, y = 0, z = z, alpha = 0, show = false }
  for k, v in pairs(extra or {}) do
    t[k] = v
  end
  return sprite.new(t)
end

-- Each sprite at its design place times the size from the plate's top left, each picture shown at
-- its own pixels' half (the glow's stretched).
local function make_sprites()
  st.s = {
    grey = new_sprite(pics.base, Z, { x = at_x(PIC_X), y = at_y(PIC_Y), w = len(PIC_W),
      h = len(PIC_H), tint = { r = GREY.tint, g = GREY.tint, b = GREY.tint } }),
    base = new_sprite(pics.base, Z + 1, { x = at_x(PIC_X), y = at_y(PIC_Y), w = len(PIC_W),
      h = len(PIC_H) }),
    fill = new_sprite(11382, Z + 2, { x = at_x(TR_X + 1), y = at_y(TR_Y + 1), w = 1, h = len(6),
      src = { x = 0, y = 0, w = 1, h = 6 } }),
    label = new_sprite(pics.label, Z + 2, { x = at_x(LABEL_X), y = at_y(LABEL_Y), w = len(LABEL_W),
      h = len(LABEL_H) }),
    count = new_sprite(pics.label, Z + 2, { x = at_x(NUM_X), y = at_y(NUM_Y), w = len(NUM_W),
      h = len(NUM_H) }),
    glow = new_sprite(pics.glow, Z + 3, { x = at_x(-GLOW_M), y = at_y(-GLOW_M),
      w = len(W + 2 * GLOW_M), h = len(H + 2 * GLOW_M) }),
    tip = new_sprite(pics.glow, Z + 40, { x = TIP_X, y = TIP_Y }),
    tail = new_sprite(pics.tail, Z + 41, { w = len(14), h = len(19), rotate = TAIL_TURN,
      origin = "center" }),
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

local function count_cg(text)
  return cached(st.counts, text, COUNT_SLOTS, function(slot)
    return { cg = count_picture(slot, text) }
  end, "count").cg
end

local function tip_text(v, g)
  if v.none then
    return "No random fights in this area."
  end
  if g.held then
    return "Random fights are on hold."
  end
  if v.full then
    return "The bar is full: each step has a <b>1 in 10</b> chance of a fight."
  end
  local left = tonumber(v.text) or 0
  return ("<b>%d</b> %s to go. When the bar is full, any step may start a fight."):format(left,
    left == 1 and "step" or "steps")
end

local function tip_cg(text)
  return cached(st.tips, text, TIP_SLOTS, function(slot)
    local cg, h = tip_picture(slot, "Encounter", text)
    return { cg = cg, h = h }
  end, "tip")
end

local function grey_cg(v)
  local sig = ("%d,%s,%s"):format(v.fw, v.full and 1 or 0, v.text)
  if sig ~= st.grey_sig then
    st.grey_sig = sig
    st.grey = grey_picture(v)
    st.composed = st.composed + 1
    renew("grey")
  end
  return st.grey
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

local AGENT = nil                            -- the agents' plate, its box on the screen (at start)
local NO_ADD = { r = 0, g = 0, b = 0 }
local HOT_ADD = { r = 16, g = 16, b = 16 }   -- the mockup's brightness 1.18, on the marble
local FILL_SRC = {}                          -- the bar's part for each width, made once a start

-- The legend's place at rest for a legend `th` design pixels high (0.11.0): under the plate in
-- F's top half, over it in the bottom half, its left at TIP_X; then moved inside F.
local function tip_place(th)
  local tw, hh = TIP_W * S, th * S
  local y = SIDE_V == "bottom" and TIP_Y - hh or TIP_Y
  local x
  x, y = layout.clamp(TIP_X, y, tw, hh)
  return px(x), y
end

local function fill_src(fw)
  local s = FILL_SRC[fw]
  if not s then
    s = { x = 0, y = 0, w = fw, h = 6 }
    FILL_SRC[fw] = s
  end
  return s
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
    st.show_k, st.tip_k, st.tip_held, st.hot = 0, 0, 0, nil
    st.wake_k = 0
    st.dirty = true
    return
  end
  if st.dirty or now >= st.look_at then
    read_now()
  end
  local g = st.game
  if not st.s then
    make_sprites()
  end
  -- the quest's rule: hidden until an area with random fights on, then shown in one and grey in
  -- one without (a mod's hold is none). The quest is marked once the plate shows in such an area,
  -- as the map takes input: an area's own setup (a mod's quest) may still take its fights away
  -- while it loads.
  local cut = trans.since(st.input_at)   -- after a transition of the game's, none at once (cards.lua)
  local hud_on = not cut and not modal.held() and rq.dungeon.exploring()   -- modal.lua
    and now - st.input_at <= INPUT_MS
  local on = g.fights and not g.held
  if on and hud_on and g.quest > 0 and g.seen ~= g.quest then
    mark_seen(g)
  end
  local look = on and "on" or ((g.quest > 0 and g.seen == g.quest) and "grey" or "off")
  st.look = look
  -- shown while the map takes input (the HUD's fade) and the rule shows it; greyed by the rule,
  -- already so when it comes back after a change of area
  local sk = (look ~= "off" and hud_on) and 1 or 0
  if cut then
    st.show_k = 0
  elseif st.show_k ~= sk then
    st.show_k = sk > st.show_k and min(1, st.show_k + dt / FADE_MS) or max(0, st.show_k - dt / FADE_MS)
  end
  local dk = look == "grey" and 1 or 0
  if st.show_k <= 0 then
    st.d = dk
  elseif st.d ~= dk then
    st.d = dk > st.d and min(1, st.d + dt / FADE_MS) or max(0, st.d - dt / FADE_MS)
  end
  if st.show_k <= 0 then
    if st.shown_on then
      hide_all()
      st.shown_on = false
    end
    st.tip_k, st.tip_held, st.hot = 0, 0, nil
    st.wake_k = 0
    return
  end
  st.shown_on = true
  -- the walk, read at each update while it shows
  local steps = g.steps
  local none = not g.fights
  local dist = 0
  if not none then
    local ok, v = pcall(ain.global, "g_sPlayerX", "m_fWalkDist1")
    dist = ok and type(v) == "number" and v or 0
  end
  local walked = none and 0 or min(steps, max(0, dist / 4))
  local full = not none and dist >= steps * 4 - 1e-3
  if full and not st.was_full then
    st.full_at = now
  end
  st.was_full = full
  local lit = true
  if full and on then
    lit = ((now - st.full_at) // LAMP_MS) % 2 == 1
  end
  local fw = none and 0 or (full and FILL_W or r(FILL_W * walked / steps))
  local text = none and DASH or (full and "!" or tostring(steps - floor(walked + 1e-6)))
  local v = { none = none, full = full, fw = fw, text = text }
  st.v, st.lit, st.walked = v, lit, walked
  -- the mouse: it counts in the keys' mode only once the player moves it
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
  local target = counts and st.show_k > 0.5 and mx >= X - PAD * S and mx < X + BW + PAD * S
    and my >= Y - PAD * S and my < Y + BH + PAD * S
  if target then
    hud.block_game_input()
  end
  local hot = target and st.d < 0.5
  st.hot = target and true or nil
  -- the legend: after a moment on the plate
  if target then
    st.tip_held = st.tip_held + dt
  else
    st.tip_held = 0
  end
  st.tip_k = target and max(0, min(1, (st.tip_held - TIP_WAIT) / TIP_MS)) or 0
  -- the opacity at rest (0.11.0): whole under the mouse, with the legend and while the lamp blinks
  -- (full, the game rolling for a fight at each step); else the layout's, blended in the plate's
  -- fade time. Not at each step, so that it stays faint while the party walks. The plate is never on
  -- the keys' path.
  local wk = (target or st.tip_k > 0 or (full and on)) and 1 or 0
  if st.wake_k ~= wk then
    st.wake_k = wk > st.wake_k and min(1, st.wake_k + dt / FADE_MS) or max(0, st.wake_k - dt / FADE_MS)
  end
  local rest_k = REST + (1 - REST) * st.wake_k
  st.rest_k = rest_k
  -- ---- the sprites: the grey plate under the plate, so the two looks blend as one ----
  local A = st.show_k * rest_k * (1 - 0.4 * st.d)
  local n = A * (1 - st.d)
  local gk = A * st.d / max(1e-6, 1 - A * (1 - st.d))
  local na, ga = r(n * 255), r(gk * 255)
  -- the agents' plate, given again only when it comes or goes
  local agent_on = st.show_k > 0.5
  if agent_on ~= st.agent_on then
    agents_set(agent_on and AGENT or nil)
    st.agent_on = agent_on
  end
  -- nothing to set when nothing it shows changed (most updates: the party stands, or walks less
  -- than a pixel of the bar)
  local ta = st.tip_k > 0 and r(255 * st.tip_k * st.show_k * rest_k) or 0
  local l = st.last
  if l and l.na == na and l.ga == ga and l.hot == hot and l.full == full and l.lit == lit
      and l.fw == fw and l.text == text and l.tip_k == st.tip_k and l.ta == ta and l.held == g.held then
    return
  end
  if not l then
    l = {}
    st.last = l
  end
  l.na, l.ga, l.hot, l.full, l.lit, l.fw, l.text = na, ga, hot, full, lit, fw, text
  l.tip_k, l.ta, l.held = st.tip_k, ta, g.held
  if ga > 0 then
    put("grey", { cg = grey_cg(v), alpha = ga, show = true })
  else
    hide("grey")
  end
  if na > 0 then
    local add = hot and HOT_ADD or NO_ADD
    put("base", { cg = pics.base, alpha = na, add = add, show = true })
    put("label", { cg = full and pics.alarm or pics.label, alpha = r(na * ((full and not lit) and 0.45 or 1)),
      add = add, show = true })
    if fw > 0 then
      put("fill", { cg = full and 11383 or 11382, src = fill_src(fw), w = len(fw), alpha = na,
        add = add, show = true })
    else
      hide("fill")
    end
    put("count", { cg = count_cg(text), alpha = r(na * ((full and not lit) and 0.45 or 1)), add = add,
      show = true })
    if hot then
      put("glow", { alpha = na, show = true })
    else
      hide("glow")
    end
  else
    hide("base")
    hide("label")
    hide("fill")
    hide("count")
    hide("glow")
  end
  -- the legend, under the plate, its tail up toward it, sliding down into its place; over the
  -- plate in F's bottom half, its tail down toward it, sliding up (0.11.0)
  if st.tip_k > 0 then
    local said_now = tip_text(v, g)
    local tp = tip_cg(said_now)
    local tx, ty = tip_place(tp.h)
    local y, tail_y
    if SIDE_V == "bottom" then
      y = px(ty + (1 - st.tip_k) * TIP_SLIDE * S)
      tail_y = y + (tp.h - TAIL_Y - 19) * S
    else
      y = px(ty - (1 - st.tip_k) * TIP_SLIDE * S)
      tail_y = y + TAIL_Y * S
    end
    put("tip", { cg = tp.cg, x = tx, y = y, w = len(TIP_W), h = len(tp.h), alpha = ta, show = ta > 0 })
    put("tail", { x = px(tx + TAIL_DX * S), y = px(tail_y), alpha = ta, show = ta > 0 })
    st.tip_shown = said_now
  else
    hide("tip")
    hide("tail")
    st.tip_shown = nil
  end
end

-- ---- On and off ----

local ends_hooked = false   -- rq.quests.on_end has no remover: one callback, for good

-- Its place, width, size, side and opacity from the layout (0.11.0). The plate's top left is kept
-- on a half pixel, as its pictures' pixels are; the legend's left is from the plate's left edge, or
-- up to its right edge in F's right half (the same place at the default width), its tail mirrored
-- along it (the tail's picture keeps its lean: compose cannot mirror it, and the sprite only turns).
local function measure()
  local x, y, w, h, s = layout.box(NAME)
  local hs, vs = layout.side(NAME)
  S, K = s, 2 * s
  widths(layout.get(NAME).w or W)
  X, Y, BW, BH = px(x), px(y), w, h
  SIDE_H, SIDE_V = hs, vs
  REST = layout.alpha(NAME)
  HIDDEN = not layout.shown(NAME)
  TIP_X = hs == "right" and X + BW - (2 + TIP_W) * S or X + 2 * S
  TIP_Y = vs == "bottom" and Y - TIP_GAP * S or Y + BH + TIP_GAP * S
  TAIL_DX = hs == "right" and TIP_W - TAIL_X - 14 or TAIL_X
  TAIL_TURN = vs == "bottom" and 270 or 90
  AGENT = { { id = "encounter", label = "Encounter", rc = { X, Y, BW, BH } } }
  FILL_SRC = {}
  E.X, E.Y, E.W, E.H, E.FILL_W, E.TIP_X, E.TIP_Y = X, Y, BW, BH, FILL_W, TIP_X, TIP_Y
  return { x = x, y = y, w = w, h = h, s = s }
end

---Starts the encounter bar.
function E.start()
  if st then
    return
  end
  local box = measure()
  make_pics()
  st = {
    show_k = 0, d = 0, tip_k = 0, tip_held = 0, input_at = -1e9, look_at = 0, dirty = true,
    agents = {}, composed = 0, reads = 0, marks = 0, ends = 0, full_at = 0, was_full = false,
    counts = { by = {}, n = 0, use = 0 }, tips = { by = {}, n = 0, use = 0 },
    box = box, wake_k = 0, rest_k = REST,
  }
  if not ends_hooked then
    ends_hooked = true
    rq.quests.on_end(function()
      pcall(rq.savedata.delete, SEEN)
      if st then
        st.ends = st.ends + 1
        st.dirty = true
      end
    end)
  end
  local hook = ain.hook
  st.offs = {
    -- the game's bar kept hidden while the map's parts are the map's own; what the game asked kept
    hook("T_EncountBar@setShow", { before = function(h)
      if not st then return end
      if ain.stack(2)[2] == "エンカウントバー_表示設定" then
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
          game_bar(false)
        end
      end
    end }),
    -- the map waits for input: the HUD shows, and what the area has is read again when it comes
    -- back after a fight, an event or a change of area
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
    game_bar(false)
  end
end

function E.stop()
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
    game_bar(ok and yes(show))
  end
  st = nil
end

-- ---- For the Test Lab ----

local function sprite_info(s)
  if not alive(s) then
    return nil
  end
  local g = s:get()
  local e = { x = g.x, y = g.y, w = g.w, h = g.h, shown = g.show, alpha = g.alpha, cg = g.cg,
    rotate = g.rotate }
  if g.src then
    e.src_x, e.src_w = g.src.x, g.src.w
  end
  if g.add then
    e.add = g.add.r
  end
  return e
end

---What the bar shows now, for the Test Lab.
function E.debug()
  if not st then
    return { on = false }
  end
  local now = rq.time_ms()
  local out = {
    on = true, hidden = HIDDEN, look = st.look, show_k = st.show_k, d = st.d, hot = st.hot == true, tip = st.tip_shown,
    tip_k = st.tip_k, lit = st.lit, walked = st.walked, composed = st.composed, reads = st.reads,
    marks = st.marks, ends = st.ends, asked = st.asked, input_age = now - st.input_at,
    keys_on = st.keys_on, mouse_moved = st.mouse_moved,
    box = { x = st.box.x, y = st.box.y, w = st.box.w, h = st.box.h, s = st.box.s },
    side = { SIDE_H, SIDE_V }, rest_alpha = REST, rest_k = st.rest_k, wake_k = st.wake_k,
    game = st.game and { quest = st.game.quest, steps = st.game.steps, fights = st.game.fights,
      held = st.game.held, seen = st.game.seen } or nil,
    v = st.v and { none = st.v.none, full = st.v.full, fw = st.v.fw, text = st.v.text } or nil,
    sprites = {}, agents = {}, said = {},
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
  -- the game's bar
  local ok, b = pcall(ain.method, BAR, "T_EncountBar@getShow")
  out.game_show = ok and yes(b)
  ok, b = pcall(ain.method, { "g_sEncountBar", "m_spBase" }, "T_Sprite@getShow")
  out.game_base = ok and yes(b)
  ok, b = pcall(ain.method, BAR, "T_EncountBar@isCreated")
  out.game_made = ok and yes(b)
  ok, b = pcall(ain.method, BAR, "T_EncountBar@getWalkCount")
  out.game_steps = ok and b or nil
  local okd, dist = pcall(ain.global, "g_sPlayerX", "m_fWalkDist1")
  out.dist = okd and dist or nil
  local oks, seen = pcall(rq.savedata.get, SEEN)
  out.saved = oks and seen or nil
  return out
end

---Reads what the game has at the next update.
function E.refresh()
  if st then
    st.dirty = true
  end
end

---Changes the grey look's numbers (GREY's keys), and makes its picture again at the next update.
function E.tune(t)
  for k, v in pairs(t or {}) do
    GREY[k] = v
  end
  if st then
    st.grey_sig = nil
    st.last = nil
    local s = st.s and st.s.grey
    if alive(s) then
      s:set({ tint = { r = GREY.tint, g = GREY.tint, b = GREY.tint } })
    end
  end
  return GREY
end

---For the Test Lab's cost: an update's work `n` times over (nothing changed) and the game's data
---read `n // 10` times, each in microseconds; then the grey picture and a count's composed
---`m` times, each in ms.
function E.bench(n, m)
  if not st then
    return 0, 0, 0, 0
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
  local v = st.v or { fw = 40, full = false, text = "12" }
  for _ = 1, m do
    grey_picture(v)
  end
  local t3 = rq.time_ms()
  for i = 1, m do
    count_picture(COUNT_SLOTS + 1, tostring(i))
  end
  local t4 = rq.time_ms()
  st.grey_sig = nil
  st.last = nil
  renew("grey")
  return (t1 - t0) * 1000 / n, (t2 - t1) * 1000 / reads, (t3 - t2) / m, (t4 - t3) / m
end

-- The plate's box (X, Y, W, H) and the legend's place (TIP_X, TIP_Y) on the screen, and the bar's
-- full width in design pixels (FILL_W), as the last start had them (0.11.0: from the layout); the
-- others are design lengths.
E.X, E.Y, E.W, E.H, E.TR_X, E.TR_Y, E.FILL_W = X, Y, W, H, TR_X, TR_Y, FILL_W
E.TIP_X, E.TIP_Y, E.TIP_W, E.FADE_MS, E.LAMP_MS, E.SEEN = TIP_X, TIP_Y, TIP_W, FADE_MS, LAMP_MS, SEEN
E.GREY = GREY

return E
