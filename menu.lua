-- Modern UI's menu (0.8.0): a button at the screen's top right in the place of the game's footer,
-- opening a card with SYSTEM's rows, the Vault and Trivia, the money, charisma, donations and the
-- world.
--
-- How the game has it (its code, read for this):
-- * The footer is g_sSystemBar (T_SystemBar: the base 10009 at 0, 736 and the buttons SYSTEM 900001
--   (10010), VAULT 900002 (10011) and TRIVIA 900003 (10012), their keys Z, X and C), g_sSystemInfo
--   (T_SystemInfo: the money, the charisma's rank and points with its bar 10013, the donations and
--   Trivia's NEW mark 20000) and the party's mini status. システムバー_作成(mode, map, show) makes them
--   again, and T_SystemBar::create shows the bar before it sets its mode; on a quest's map the mode
--   is 20, the bar shown by Ｒ８マップ表示 and hidden by Ｒ８マップ非表示. The vault and the status page
--   from the map keep the bar through setMode(18 or 19), which shows its buttons as its base shows.
--   T_Map::checkKey asks the bar's keys only in the keys' mode, and a hidden button takes none.
-- * SYSTEM runs システムバー_実行 → システムバー_メニュー → システムメニュー_実行, which opens
--   g_sSystemMenu (T_SystemMenu, the rows of 10051), waits in select() for a row and runs it in
--   システムメニュー_処理 (a Load's 910002 handed back to T_Map::exec). Each row's state comes from
--   システムメニュー_有効確認(mode, id); RQ MOD adds the MODS row, 910050.
-- * A pickup's gold: 金拾い処理 calls お金増えた(gold, "") and plays the Flash file お金GET over the
--   party through 効果_フラッシュ, which waits for nothing: coins (its bitmap 1) at the party and
--   sparkles that fall to the footer's money in 30 frames; T_SystemInfo::blinkStart makes the
--   footer's numbers blink.
--
-- Modern UI's menu (the mockup's R2, with Moru's answers): a button of the card's marble in its gold
-- line with SYSTEM's gear at the top right, and under it a card 288 wide: SYSTEM (its rows open
-- under it: Suspend Save, Load, Config, Backlog, Network, Mods, Title Screen and Exit Game, in that
-- order; CG Mode and Music Mode left out on a quest's map), the Vault and Trivia, each with the
-- game's own button, a line on what it is and its key, then the money, the charisma (its rank, its
-- points and the game's bar) and the donations, and the world's plate. Load is greyed with "no
-- autosave" when there is none. The game's footer is hidden while the map's parts are the map's own
-- and given back when Modern UI goes off; the vault and the status page from the map keep theirs.
-- Esc opens and closes the menu, and shuts the area map first; in the keys' mode Z opens SYSTEM's
-- rows, X the vault and C Trivia, as the footer's keys did. The gold picked up flies into the
-- button: the game's flight moved off the screen and played again by two sprites, its coins at the
-- party and its sparkles along a path turned into the button, then "+N" beside it. While the card is
-- open it takes the mouse and the keys, and Modern UI's other pieces take none. Agents find the
-- button as menu, and while the card is open its entries: system, vault, trivia, and SYSTEM's rows
-- suspend-save, load, config, backlog, web, mods, title-screen and quit.
--
-- Since 0.11.0 the button stands where the layout puts it (layout.lua), at its size and its opacity
-- at rest: the card opens under it in the frame's top half and over it in the bottom half, on its
-- outer edge, and the legend and the "+N" stand on the side toward the frame's middle.

local N = {}

local ain, sprite, image, hud, input, agent = rq.ain, rq.sprite, rq.image, rq.hud, rq.input, rq.agent
local floor, max, min, abs, sqrt, atan, pi = math.floor, math.max, math.min, math.abs, math.sqrt, math.atan,
  math.pi

local pic = require("canvas")
local map = require("map")
local drawer = require("drawer")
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

-- ---- Sizes, in design pixels (the screen's at 1024 by 768 at size 1); the pictures at twice that ----
--
-- Since 0.11.0 the layout gives the button's box and a size: every design length is that many times
-- on the screen, and the pictures are composed at K = 2 times the size, so they stay one to one in
-- HD mode. The places below are the default layout's until start() reads the layout.

local K = 2                                     -- composed pixels a design pixel: twice the size
local GK = 2                                    -- the glows' and the shadow's at every size (0.11.0)
local SC = 1                                    -- the layout's size (0.11.0)
local REST = 1                                  -- the opacity at rest (0.11.0)
local HIDDEN = false   -- hidden by the layout: no button, the card still opened by Esc
local BOX, SIDE = nil, nil                      -- the layout's box and side at start, for the Lab
local Z = 300                                   -- "cards"
local BTN_X, BTN_Y, BTN_W, BTN_H = 917, 12, 34, 34   -- the button (0.11.0: the layout's box)
local BTN_CX, BTN_CY = BTN_X + BTN_W / 2, BTN_Y + BTN_H / 2
local LEFT, LOW = false, false                  -- the button in the frame's left half, its bottom half
local LINE = 2                                  -- the card's double line, its 6 pixels drawn in 2
local GM = 12                                   -- room round the button for its glows
local CW, IW = 288, 264                         -- the card and its inside, 12 in
-- the card's left and its top, or its foot when it stands over the button and grows up (0.11.0):
-- its right edge under the button's and its top at 50 by default
local CARD_X, CARD_A, CARD_UP = 663, 50, false
local ROW_H = 34                                -- SYSTEM, the Vault and Trivia
local SUB_X, SUB_W, SUB_ROW = 10, 248, 22       -- SYSTEM's rows
local SLIDE = 8                                 -- the card comes down this far as it opens
local SH_R, SH_DY = 21, 4                       -- its shadow: its reach (3 sigma of 7) and its drop
local SH_W = CW + 2 * SH_R
local LOW_H = 122                               -- the numbers, from the Trivia row's foot
local TIP_W, TIP_TAIL, TIP_TX, TIP_TW, TIP_TOP = 212, 10, 11, 191, 29.5
local TIP_X = BTN_X - 2 - TIP_TAIL - TIP_W      -- the legend, its tail's tip 2 pixels left of the button
local TIP_SLIDE = 6
local PLUS_R, PLUS_Y, PLUS_RISE = BTN_X - 6, 19, 6   -- the "+N": its right edge, its top, its rise
local PLUS_L = BTN_X + BTN_W + 6                -- its left edge right of the button (0.11.0)
local NEW_W, NEW_H = 28, 17                     -- the game's NEW (20000)
local NEW_X, NEW_Y = BTN_X + 3, BTN_Y + 27
local GLINT_R = 18
local PLUS_SLOTS = 4

-- ---- Times, in ms ----

local FADE_MS = 200                             -- the button shown and hidden with the HUD
local OPEN_MS, SHUT_MS = 160, 120               -- the card
local SYS_OPEN_MS, SYS_SHUT_MS = 170, 130       -- SYSTEM's rows
local TIP_WAIT, TIP_MS = 150, 120
local NEW_MS = 220
local LOOK_MS = 250                             -- the numbers read again while the card is open
local INPUT_MS = 250                            -- the map's loop took input this recently
local PICK_MS = 500                             -- a pick waits this long for the map's loop
local SYS_PICK_MS = 2000                        -- and SYSTEM's row for the game's menu
local GAIN_MS = 500                             -- お金増えた this long before お金GET is its gold
local FLY, PLUS = 1000, 2600                    -- the gold lands, and its "+N" stays
local PLUS_RISE_MS = 200

-- ---- The entries ----

local MAIN = {
  { id = "system", button = 900001, cg = 10010, w = 80, key = "Z", label = "System",
    tip = "Save, load, settings and the mods." },
  { id = "vault", button = 900002, cg = 10011, w = 98, key = "X", label = "Vault",
    tip = "Your items and gear." },
  { id = "trivia", button = 900003, cg = 10012, w = 98, key = "C", label = "Trivia",
    tip = "What you have learned." },
}
local MAIN_BY = {}
for _, m in ipairs(MAIN) do
  MAIN_BY[m.id] = m
end

-- SYSTEM's rows in the mockup's order (Moru's answer), each with its row of 10051 for the icon
local SUB = {
  { id = "suspend-save", menu = 910009, icon = 8, name = "Suspend Save", hint = "closes the game",
    danger = true },
  { id = "load", menu = 910002, icon = 0, name = "Load", off_hint = "no autosave" },
  { id = "config", menu = 910011, icon = 6, name = "Config" },
  { id = "backlog", menu = 910015, icon = 7, name = "Backlog" },
  { id = "web", menu = 910014, icon = 5, name = "Network" },
  { id = "mods", menu = 910050, name = "Mods", mods = true },
  { id = "title-screen", menu = 910091, icon = 3, name = "Title Screen", after_sep = true },
  { id = "quit", menu = 910092, icon = 4, name = "Exit Game" },
}
local SUB_BY = {}
for _, e in ipairs(SUB) do
  SUB_BY[e.id] = e
end

-- The rows SYSTEM opens, from 4 down, 22 each, a line before Title Screen; with the MODS row or not.
local function sub_layout(mods)
  local list, y, sep = {}, 4, nil
  for _, e in ipairs(SUB) do
    if not e.mods or mods then
      if e.after_sep then
        sep = y + 2
        y = y + 6
      end
      list[#list + 1] = { e = e, y = y }
      y = y + SUB_ROW
    end
  end
  return list, sep, y + 3
end

-- The card's rows at SYSTEM's opening `sk` (eased): every place under the inside's top.
local function lay(sk, sub_h)
  local L = { system = 0, sub = ROW_H }
  L.subH = r(sub_h * sk)
  L.vault = ROW_H + L.subH
  L.trivia = L.vault + ROW_H
  L.layout = L.trivia + ROW_H                   -- Edit layout (0.13.0)
  local e = L.layout + ROW_H
  L.low = e
  L.sep1 = e + 3
  L.money = e + 8
  L.charisma = L.money + 26
  L.donations = L.charisma + 26
  local d = L.donations + 26
  L.sep2 = d + 2
  L.world = d + 7
  L.h = L.world + 29
  return L
end

-- ---- The pictures ----

local OFF_A = 115                               -- an entry that does nothing now: .45
local pics = {}
local composed = 0
local P, sub_picture, low_picture, plus_picture, drop_pictures

do
  local KEY = "modern-ui:menu-"
  local BTN_SIZE = 34                             -- the button, square, in design pixels
  local EDGE = 0.6                                -- the text's black edge: a pixel of the picture at 2x
  local GREEN = { r = 164, g = 240, b = 82 }      -- #a4f052
  local LIME = { r = 108, g = 224, b = 12 }       -- #6ce00c
  local MINT = { r = 82, g = 255, b = 155 }
  local GOLD = { r = 255, g = 214, b = 80 }
  local BLACK = { r = 0, g = 0, b = 0, a = 255 }

  local LG_ST = { size = 10.5, color = { r = 214, g = 220, b = 200 }, shadow = 1, shadow_a = 200 }
  local KEY_ST = { size = 10.5, bold = true, color = MINT, align = "center" }
  local NAME_ST = { size = 12, bold = true, outline = EDGE }
  local HINT_ST = { size = 10.5, color = { r = 201, g = 207, b = 187 }, shadow = 1, shadow_a = 200,
    align = "end" }
  local DANGER_ST = { size = 10.5, color = { r = 255, g = 143, b = 134 }, shadow = 1, shadow_a = 200,
    align = "end" }
  local LABEL_ST = { size = 12.5, bold = true, outline = EDGE, color = GREEN }
  local NUM_ST = { size = 14, bold = true, outline = EDGE, align = "end" }
  local PTS_ST = { size = 13, bold = true, outline = EDGE }
  local SLASH_ST = { size = 13, bold = true, outline = EDGE, color = LIME }
  local RANK_ST = { size = 13, bold = true, align = "center" }
  local TITLE_ST = { size = 13, bold = true }
  local TEXT_ST = { size = 11.5, color = { r = 212, g = 226, b = 255 } }
  local PLUS_ST = { size = 17, bold = true, outline = EDGE, color = { r = 255, g = 224, b = 102 } }
  local SEP_C = { r = 216, g = 210, b = 96, a = 140 }   -- rgba(216, 210, 96, .55)
  local SEP_D = { r = 0, g = 0, b = 0, a = 140 }
  local TROUGH = { r = 28, g = 42, b = 16, a = 255 }    -- #1c2a10

  local LEGEND = "System, Vault and Trivia, your money and charisma."


  -- A text cut into lines of `tw` between words.
  local function wrap(cv, text, tw, st_)
    local lines, line = {}, nil
    for word in text:gmatch("%S+") do
      local try = line and (line .. " " .. word) or word
      local w = cv:text_width(try, st_) or #try * 6
      if line and w > tw then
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

  -- A key's cap, as the PARTY tab's: see-through black in a mint line, its letters mint.
  local function key_cap(cv, x, y, text)
    local kw = max(15, (cv:text_width(text, KEY_ST) or #text * 6) + 8)
    local mint = { r = MINT.r, g = MINT.g, b = MINT.b, a = 255 }
    cv:fill(x, y, kw, 14, { r = 0, g = 0, b = 0, a = 128 })
    cv:fill(x, y, kw, 1, mint)
    cv:fill(x, y + 13, kw, 1, mint)
    cv:fill(x, y + 1, 1, 12, mint)
    cv:fill(x + kw - 1, y + 1, 1, 12, mint)
    cv:text(text, x, y, kw, 14, KEY_ST)
    return kw
  end

  -- The card's double line (10110) round a box, each side its outer 6 pixels drawn in 2.
  local function thin_line(cv, x, y, w, h)
    cv:part(10110, { 0, 0, 6, 6 }, x, y, LINE, LINE)
    cv:part(10110, { 328, 0, 6, 6 }, x + w - LINE, y, LINE, LINE)
    cv:part(10110, { 328, 164, 6, 6 }, x + w - LINE, y + h - LINE, LINE, LINE)
    cv:part(10110, { 0, 164, 6, 6 }, x, y + h - LINE, LINE, LINE)
    cv:part(10110, { 12, 0, 310, 6 }, x + LINE, y, w - 2 * LINE, LINE)
    cv:part(10110, { 190, 164, 132, 6 }, x + LINE, y + h - LINE, w - 2 * LINE, LINE)
    cv:part(10110, { 0, 12, 6, 146 }, x, y + LINE, LINE, h - 2 * LINE)
    cv:part(10110, { 328, 12, 6, 146 }, x + w - LINE, y + LINE, LINE, h - 2 * LINE)
  end

  -- The button: the card's marble in its line, SYSTEM's gear (10010's) in its middle.
  local function button_picture()
    local b = BTN_SIZE
    local cv = pic.new(0, 0, K)
    cv:part(10110, { 174, 12, 124, 124 }, LINE, LINE, b - 2 * LINE, b - 2 * LINE)
    thin_line(cv, 0, 0, b, b)
    cv:part(10010, { 4, 3, 21, 20 }, 6.5, 7, 21, 20)
    return cv:make(KEY .. "button", b, b)
  end

  -- A glow round the button; with `ring`, a line a pixel wide just outside it and the glow past that.
  -- At K 2 at every size, stretched (0.11.0): a glow is many rings, and a larger K passes the 256
  -- layers a picture takes.
  local function button_glow(key, glows, ring)
    local layers = {}
    local b = BTN_SIZE
    local bx, by, bw, bh = GM * GK, GM * GK, b * GK, b * GK
    if ring then
      pic.glow_rings(layers, bx - GK, by - GK, bw + 2 * GK, bh + 2 * GK, glows, 1)
      for d = 1, GK do
        pic.ring(layers, ring, bx - d, by - d, bw + 2 * d, bh + 2 * d)
      end
    else
      pic.glow_rings(layers, bx, by, bw, bh, glows, 1)
    end
    return image.compose(KEY .. key, layers, { w = (b + 2 * GM) * GK, h = (b + 2 * GM) * GK })
  end

  -- The landing's glint: the mockup's radial gradient (rgba(255, 250, 210, .95) in the middle,
  -- rgba(255, 226, 110, .35) at 13.2 pixels, clear at 18) as discs laid smaller over larger, each
  -- band's alpha what the larger ones leave, at the screen's own size.
  local function glint_picture()
    local function at(rr)
      if rr <= 13.2 then
        local u = rr / 13.2
        return 0.95 + (0.35 - 0.95) * u, 250 + (226 - 250) * u, 210 + (110 - 210) * u
      end
      local u = min(1, (rr - 13.2) / (GLINT_R - 13.2))
      return 0.35 * (1 - u), 226, 110
    end
    local layers, below = {}, 0
    for rho = GLINT_R, 2, -2 do
      local a_t, cg, cb = at(rho - 1)
      local a = below >= 1 and 0 or (a_t - below) / (1 - below)
      if a > 0 then
        local col = { r = 255, g = r(cg), b = r(cb), a = r(a * 255) }
        for j = 0, 2 * rho - 1 do
          local yy = j + 0.5 - rho
          local half = sqrt(max(0, rho * rho - yy * yy))
          local x0, x1 = r(GLINT_R - half), r(GLINT_R + half)
          if x1 > x0 then
            layers[#layers + 1] = { fill = col, x = x0, y = GLINT_R - rho + j, w = x1 - x0, h = 1 }
          end
        end
      end
      below = a_t
    end
    return image.compose(KEY .. "glint", layers, { w = 2 * GLINT_R, h = 2 * GLINT_R })
  end

  -- SYSTEM's chevron: a triangle 6 by 9 pointing right, turned down as the rows open.
  local function chevron_picture()
    local w, h = r(6 * K), r(9 * K)
    local layers = {}
    for j = 0, h - 1 do
      local wj = w * (1 - abs(j + 0.5 - h / 2) / (h / 2))
      local full = floor(wj)
      if full > 0 then
        layers[#layers + 1] = { fill = { r = GREEN.r, g = GREEN.g, b = GREEN.b, a = 255 }, x = 0, y = j,
          w = full, h = 1 }
      end
      local a = r((wj - full) * 255)
      if a > 0 then
        layers[#layers + 1] = { fill = { r = GREEN.r, g = GREEN.g, b = GREEN.b, a = a }, x = full, y = j, w = 1,
          h = 1 }
      end
    end
    return image.compose(KEY .. "chevron", layers, { w = w, h = h })
  end

  -- The entry under the mouse or the keys: the PARTY tab's light, from 20% at its left to 5% at its
  -- right, in a line at 35%.
  local function hot_picture(key, wd, ht)
    local w, h = r(wd * K), r(ht * K)
    local layers = {}
    local n = 27
    for i = 0, n - 1 do
      local x0, x1 = r(i * w / n), r((i + 1) * w / n)
      local a = 0.2 - 0.15 * (i + 0.5) / n
      layers[#layers + 1] = { fill = { r = 255, g = 245, b = 100, a = r(a * 255) }, x = x0, y = 0,
        w = x1 - x0, h = h }
    end
    -- the line a design pixel wide at any size
    for d = 0, max(1, r(K)) - 1 do
      pic.ring(layers, { r = 255, g = 245, b = 100, a = 89 }, d, d, w - 2 * d, h - 2 * d)
    end
    return image.compose(KEY .. key, layers, { w = w, h = h })
  end

  -- The numbers' box, black, its right end cut on a slant 5 pixels across (the mockup's clip-path).
  local function box_picture(key, w, h)
    local bw, bh = r(w * K), r(h * K)
    local s = r(5 * K)
    local layers = { { fill = BLACK, x = 0, y = 0, w = bw - s, h = bh } }
    for j = 0, bh - 1 do
      local right = bw - s * (j + 0.5) / bh
      local full = floor(right)
      if full > bw - s then
        layers[#layers + 1] = { fill = BLACK, x = bw - s, y = j, w = full - (bw - s), h = 1 }
      end
      local a = r((right - full) * 255)
      if a > 0 and full < bw then
        layers[#layers + 1] = { fill = { r = 0, g = 0, b = 0, a = a }, x = full, y = j, w = 1, h = 1 }
      end
    end
    return image.compose(KEY .. key, layers, { w = bw, h = bh })
  end

  -- A main row's line on what it is and its key (its button a sprite of the game's own).
  local function row_picture(m)
    local cv = pic.new(0, 0, K)
    local tx, tw = m.w + 18, IW - 68 - m.w
    local lines = wrap(cv, m.tip, tw, LG_ST)
    local top = 4 + (26 - 13 * #lines) / 2
    for i, ln in ipairs(lines) do
      cv:text(ln, tx, top + 13 * (i - 1), tw, 13, LG_ST)
    end
    key_cap(cv, 222, 10, m.key)
    return cv:make(KEY .. "row-" .. m.id, IW, ROW_H)
  end

  -- Edit layout's row (0.13.0): four boxes for the HUD's pieces, its name and its line.
  local function layout_row_picture()
    local cv = pic.new(0, 0, K)
    local line = { r = GOLD.r, g = GOLD.g, b = GOLD.b, a = 255 }
    local inner = { r = GOLD.r, g = GOLD.g, b = GOLD.b, a = 64 }
    for _, b in ipairs({ { 0, 0, 9, 6 }, { 12, 0, 9, 6 }, { 0, 9, 5, 12 }, { 8, 15, 13, 6 } }) do
      local x, y, w, h = 8 + b[1], 6.5 + b[2], b[3], b[4]
      cv:fill(x, y, w, h, line)
      cv:fill(x + 1.5, y + 1.5, w - 3, h - 3, inner)
    end
    cv:text("Edit layout", 36, 9, 74, 16, NAME_ST)
    local tx, tw = 114, IW - 114 - 6
    local lines = wrap(cv, "Move and size the HUD.", tw, LG_ST)
    local top = 4 + (26 - 13 * #lines) / 2
    for i, ln in ipairs(lines) do
      cv:text(ln, tx, top + 13 * (i - 1), tw, 13, LG_ST)
    end
    return cv:make(KEY .. "row-layout", IW, ROW_H)
  end

  -- The card's shadow (0 4px 14px rgba(0, 0, 0, .6)) round a box 2 pixels high: its top rows, one
  -- row of its sides stretched down the card, and its bottom rows. At K 2 at every size, stretched
  -- (0.11.0): at a larger K its rings pass the 256 layers a picture takes.
  local function shadow_picture()
    local layers = {}
    local R = SH_R * GK
    pic.glow_rings(layers, R, R, CW * GK, 2 * GK, { { color = { r = 0, g = 0, b = 0 }, a = 0.6,
      sigma = 7 * GK } }, 1)
    return image.compose(KEY .. "shadow", layers, { w = SH_W * GK, h = (2 * SH_R + 2) * GK })
  end

  -- The button's legend in the navy balloon, its tail toward the button: at the balloon's right, or,
  -- with the button in the frame's left half, at its left (0.11.0).
  local function legend_picture()
    local cv = pic.new(0, 0, K)
    local lines = wrap(cv, LEGEND, TIP_TW, TEXT_ST)
    local h = 27 + 14 * #lines + 8
    local bx = LEFT and TIP_TAIL or 0               -- the balloon's left
    cv:nine(pic.navy(), { 0, 0, 260, 80 }, { 14, 14, 14, 14 }, bx, 0, TIP_W, h, 1)
    local tw = cv:text_width("Menu", TITLE_ST) or 32
    cv:text("Menu", bx + TIP_TX, 8, tw + 2, 16, TITLE_ST)
    key_cap(cv, bx + TIP_TX + tw + 6, 9, "Esc")
    for i, ln in ipairs(lines) do
      cv:text(ln, bx + TIP_TX, 27 + 14 * (i - 1), TIP_TW, 14, TEXT_ST)
    end
    -- the tail, its tip 10 pixels out of the balloon, 29.5 under its top: at the right the game's
    -- tail's columns in the other order, at the left in their own (the game's tail points left)
    for j = 0, 13 do
      if LEFT then
        cv:part(10297, { j, 43, 1, 19 }, j, 16, 1, 19)
      else
        cv:part(10297, { 13 - j, 43, 1, 19 }, TIP_W + TIP_TAIL - 14 + j, 16, 1, 19)
      end
    end
    pics.legend_h = h
    return cv:make(KEY .. "legend", TIP_W + TIP_TAIL, h)
  end

  local MAKE = {
    button = button_picture,
    -- under the mouse 0 0 3px rgba(255, 214, 80, .9); open a line of #a4f052 and 0 0 7px at .75
    glow_hot = function() return button_glow("glow-hot", { { color = GOLD, a = 0.9, sigma = 1.5 * GK } }) end,
    glow_open = function()
      return button_glow("glow-open", { { color = GREEN, a = 0.75, sigma = 3.5 * GK } },
        { r = GREEN.r, g = GREEN.g, b = GREEN.b, a = 255 })
    end,
    glint = glint_picture,
    chevron = chevron_picture,
    hot_main = function() return hot_picture("hot-main", IW, ROW_H) end,
    hot_sub = function() return hot_picture("hot-sub", SUB_W, SUB_ROW) end,
    box18 = function() return box_picture("box18", 118, 18) end,
    box22 = function() return box_picture("box22", 118, 22) end,
    row_system = function() return row_picture(MAIN_BY.system) end,
    row_vault = function() return row_picture(MAIN_BY.vault) end,
    row_trivia = function() return row_picture(MAIN_BY.trivia) end,
    row_layout = layout_row_picture,
    shadow = shadow_picture,
    legend = legend_picture,
  }

  -- A picture, composed at its first use.
  function P(name)
    local cg = pics[name]
    if not cg then
      cg = MAKE[name]()
      pics[name] = cg
      composed = composed + 1
    end
    return cg
  end

  -- The glows, the glint and the shadow are the same at every size.
  local SAME = { glow_hot = true, glow_open = true, glint = true, shadow = true }

  -- The pictures of another size or side composed again at their next use (0.11.0), each under its
  -- own key, so a sprite showing one keeps its number.
  function drop_pictures()
    for name in pairs(MAKE) do
      if not SAME[name] then
        pics[name] = nil
      end
    end
  end

  -- SYSTEM's rows: each one's icon (10051's, its green box kept; MODS on its green with RQ MOD's
  -- 10086), its name, and its note at the right; one that does nothing now at .45.
  function sub_picture(rows)
    local list, sep, h = sub_layout(rows.mods)
    local cv = pic.new(0, 0, K)
    for _, it in ipairs(list) do
      local e, y = it.e, it.y
      local on = rows.on[e.id] == true
      local a = (not on) and OFF_A or nil
      if e.mods then
        cv:part(10051, { 6, 6, 1, 1 }, 14, y, 21, 21, a)
        cv:part(10086, { 3, 3, 26, 22 }, 15, y + 2, 19, 17, a)
      else
        cv:part(10051, { 5, 30 * e.icon + 5, 21, 21 }, 14, y, 21, 21, a)
      end
      cv:text(e.name, 42, y + 3, 150, 16, NAME_ST, a)
      local hint = e.hint or ((not on) and e.off_hint) or nil
      if hint then
        cv:text(hint, 110, y + 5, 141, 13, e.danger and DANGER_ST or HINT_ST, a)
      end
    end
    if sep then
      cv:fill(16, sep, 232, 1, SEP_C)
      cv:fill(16, sep + 1, 232, 1, SEP_D)
    end
    return cv:make(KEY .. "sub", IW, h)
  end

  local function cg_size(cg)
    local ok, w, h = pcall(hud.cg_size, cg)
    if ok and math.type(w) == "integer" and math.type(h) == "integer" and w > 0 and h > 0 then
      return w, h
    end
    return nil
  end

  -- The numbers under the rows, from the Trivia row's foot: a line, the money with the game's coin,
  -- the charisma (its rank, its points over the game's bar), the donations, a line, the world's plate.
  function low_picture(v)
    local cv = pic.new(0, 0, K)
    cv:fill(6, 3, 252, 1, SEP_C)
    cv:fill(6, 4, 252, 1, SEP_D)
    -- the money
    cv:part(10304, nil, 8, 10, 22, 22)
    cv:text("Money", 38, 13, 100, 16, LABEL_ST)
    cv:pic(P("box18"), 140, 12)
    cv:text(tostring(v.money), 140, 12, 112, 18, NUM_ST)
    -- the charisma: its rank in a small box, its points of the most in the box, the game's bar under
    cv:text("Charisma", 38, 39, 66, 16, LABEL_ST)
    local rt = tostring(v.rank)
    local rw = max(24, (cv:text_width(rt, RANK_ST) or #rt * 8) + 10)
    cv:fill(106, 39, rw, 15, BLACK)
    cv:fill(107, 38, rw - 2, 17, BLACK)
    cv:text(rt, 106, 38, rw, 17, RANK_ST)
    cv:pic(P("box22"), 140, 36)
    local pt, mt = tostring(v.pts), tostring(v.pmax)
    local w1 = cv:text_width(pt, PTS_ST) or #pt * 8
    local ws = cv:text_width("/", SLASH_ST) or 5
    local w2 = cv:text_width(mt, PTS_ST) or #mt * 8
    local x0 = 140 + (112 - (w1 + ws + w2)) / 2
    cv:text(pt, x0, 36, w1 + 2, 18, PTS_ST)
    cv:text("/", x0 + w1, 36, ws + 2, 18, SLASH_ST)
    cv:text(mt, x0 + w1 + ws, 36, w2 + 2, 18, PTS_ST)
    cv:fill(144, 54, 106, 2, TROUGH)
    local pw = v.pmax > 0 and r(106 * min(1, max(0, v.pts / v.pmax))) or 0
    if pw > 0 then
      cv:part(10013, { 0, 0, max(1, r(123 * pw / 106)), 2 }, 144, 54, pw, 2)
    end
    -- the donations
    cv:text("Donations", 38, 65, 100, 16, LABEL_ST)
    cv:pic(P("box18"), 140, 64)
    cv:text(tostring(v.donations), 140, 64, 112, 18, NUM_ST)
    -- the world: the first world's plate is the footer's own, the others the game's 10032 to 10039
    cv:fill(6, 88, 252, 1, SEP_C)
    cv:fill(6, 89, 252, 1, SEP_D)
    if v.world >= 2 then
      local cg = 10030 + min(v.world, 9)
      local w, h = cg_size(cg)
      if w then
        cv:part(cg, nil, 64.5 + (135 - w) / 2, 93, w, h)
      end
    else
      cv:part(10009, { 888, 4, 135, 27 }, 64.5, 93, 135, 27)
    end
    return cv:make(KEY .. "low", IW, LOW_H)
  end

  -- The "+N" by the button: the game's coin and the gold picked up.
  function plus_picture(slot, n)
    local text = "+" .. n
    local cv = pic.new(0, 0, K)
    local tw = cv:text_width(text, PLUS_ST) or #text * 9
    local w = 16 + 3 + tw + 2
    cv:part(10304, nil, 0, 2, 16, 16)
    cv:text(text, 19, 0, tw + 2, 20, PLUS_ST)
    return cv:make(KEY .. "plus-" .. slot, w, 20), w
  end
end

-- ---- What the menu shows ----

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

local function call_bool(fn, ...)
  local ok, v = pcall(ain.call, fn, ...)
  if not ok then
    say_once(fn, "%s: %s", fn, tostring(v))
    return false
  end
  return yes(v)
end

local function global_int(...)
  local ok, v = pcall(ain.global, ...)
  return ok and math.type(v) == "integer" and v or nil
end

local CLICK, CANCEL, SELECT, ERROR = "効果音_クリック", "効果音_キャンセル", "効果音_選択", "効果音_エラー"

local function sound(fn)
  if st then
    st.sounds[fn] = (st.sounds[fn] or 0) + 1
  end
  local ok, err = pcall(ain.call, fn)
  if not ok then
    say_once(fn, "the sound %s: %s", fn, tostring(err))
  end
end

-- ---- The game's footer ----

local BAR, INFO = { "g_sSystemBar" }, { "g_sSystemInfo" }

-- The footer's mode, also while システムバー_作成 makes it (it shows the bar before it sets the mode).
local function bar_mode()
  return (st and st.creating) or call_int("システムバー_モード")
end

-- The footer is ours to hide: a quest's map with the map's own parts, but for Trivia run from it
-- (the game shows it over the map with the footer, which its keys reach).
local function ours()
  return not (st and st.trivia) and bar_mode() == 20 and parts_active()
end

-- The bar and the money's line shown or hidden by Modern UI itself (its hooks let these through).
local function game_footer(show)
  st.self_call = true
  local ok, err = pcall(ain.method, BAR, "T_SystemBar@setShow", show)
  local ok2, err2 = pcall(ain.method, INFO, "T_SystemInfo@setShow", show)
  st.self_call = false
  if not ok or not ok2 then
    say_once("footer" .. tostring(show), "the game's footer: %s %s", tostring(err), tostring(err2))
  end
end

-- ---- Reads ----

-- What SYSTEM's rows, the Vault and Trivia can do now: as the game's menu and footer ask.
local function read_rows(now)
  st.dirty = false
  local rows = { on = {}, mods = false }
  local ok, groups = pcall(rq.gamebutton.groups)
  if ok and type(groups) == "table" then
    for _, g in ipairs(groups) do
      if g.name == "system-menu" then
        rows.mods = g.row == true
      end
    end
  end
  for _, e in ipairs(SUB) do
    if not e.mods or rows.mods then
      rows.on[e.id] = call_bool("システムメニュー_有効確認", 20, e.menu)
    end
  end
  rows.vault = call_bool("システムバー_ボタン有効", 900002)
  rows.trivia = call_bool("システムバー_ボタン有効", 900003)
  rows.new = rows.trivia and call_bool("まめ知識_新規あり")
  st.row_reads = st.row_reads + 1
  if rows.new and not (st.rows and st.rows.new) then
    st.new_at = now
  end
  local sig = {}
  for _, e in ipairs(SUB) do
    sig[#sig + 1] = rows.on[e.id] == nil and "-" or (rows.on[e.id] and "1" or "0")
  end
  sig = table.concat(sig)
  if sig ~= st.sub_sig then
    st.sub_sig = sig
    st.sub_stale = true
    local list, _, h = sub_layout(rows.mods)
    st.sub_list, st.sub_h, st.sub_at = list, h, {}
    for _, it in ipairs(list) do
      st.sub_at[it.e.id] = it
    end
  end
  st.rows = rows
end

local function read_numbers()
  st.num = {
    money = call_int("所持金") or 0,
    rank = call_int("名声_ランク") or 0,
    pts = call_int("名声_ポイント") or 0,
    pmax = call_int("名声_ポイント最大") or 0,
    donations = call_int("寄付") or 0,
    world = global_int("◆ワールド") or 1,
  }
  st.num_reads = st.num_reads + 1
end

-- The money the card shows: while picked-up gold flies, the money before it.
local function shown_numbers()
  local v = st.num
  local a = st.act
  if a and a.before and st.gclock - a.g0 < FLY then
    local c = {}
    for k, x in pairs(v) do
      c[k] = x
    end
    c.money = a.before
    return c
  end
  return v
end

-- ---- Sprites ----

local function new_sprite(cg, z, extra)
  local t = { cg = cg, x = 0, y = 0, z = z, alpha = 0, show = false }
  for k, v in pairs(extra or {}) do
    t[k] = v
  end
  return sprite.new(t)
end

local CARD = { "sh_top", "sh_mid", "sh_bot", "marble", "f_tl", "f_top", "f_tr", "f_right", "f_br",
  "f_bottom", "f_bl1", "f_bl2", "f_left", "hot", "t_system", "t_vault", "t_trivia", "t_layout", "sub", "low",
  "b_system", "b_vault", "b_trivia", "chevron", "new_row" }

-- Made with the button's picture, each given its own at its first showing.
local function make_sprites()
  local b = P("button")
  local function at(z)
    return new_sprite(b, z)
  end
  st.s = {
    sh_top = at(Z + 10), sh_mid = at(Z + 10), sh_bot = at(Z + 10),
    marble = at(Z + 11),
    hot = at(Z + 12),
    t_system = at(Z + 13), t_vault = at(Z + 13), t_trivia = at(Z + 13), t_layout = at(Z + 13), sub = at(Z + 13),
    low = at(Z + 13),
    b_system = at(Z + 14), b_vault = at(Z + 14), b_trivia = at(Z + 14),
    chevron = at(Z + 15), new_row = at(Z + 15),
    f_tl = at(Z + 16), f_top = at(Z + 16), f_tr = at(Z + 16), f_right = at(Z + 16), f_br = at(Z + 16),
    f_bottom = at(Z + 16), f_bl1 = at(Z + 16), f_bl2 = at(Z + 16), f_left = at(Z + 16),
    glow_hot = at(Z + 20), glow_open = at(Z + 20), btn = at(Z + 21), btn_new = at(Z + 22),
    glint = at(Z + 23),
    plus = at(Z + 42),
    tip = at(Z + 44),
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

-- ---- The pictures as the menu shows them now ----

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

local function plus_of(n)
  return cached(st.pluses, tostring(n), PLUS_SLOTS, function(slot)
    local cg, w = plus_picture(slot, n)
    return { cg = cg, w = w }
  end, "plus")
end

-- SYSTEM's rows composed again when what they can do changed, only once the card shows.
local function sub_cg()
  if st.sub_stale or not st.sub_cg then
    st.sub_cg = sub_picture(st.rows)
    st.sub_stale = false
    st.composed = st.composed + 1
    renew("sub")
  end
  return st.sub_cg
end

-- The numbers composed again when one of them changed, only once the card shows.
local function low_cg()
  local v = shown_numbers()
  local sig = ("%d,%d,%d,%d,%d,%d"):format(v.money, v.rank, v.pts, v.pmax, v.donations, v.world)
  if sig ~= st.low_sig then
    st.low_sig = sig
    st.low_cg = low_picture(v)
    st.composed = st.composed + 1
    renew("low")
  end
  return st.low_cg
end

-- ---- The entries ----

local function active(id)
  if id == "system" or id == "layout" then
    return true
  end
  local rw = st.rows
  if not rw then
    return false
  end
  if id == "vault" then
    return rw.vault == true
  end
  if id == "trivia" then
    return rw.trivia == true
  end
  return rw.on[id] == true
end

-- What the keys walk through, top to bottom: SYSTEM's rows only while it is open.
local function entries()
  local out = { "system" }
  if st.sys and st.sub_list then
    for _, it in ipairs(st.sub_list) do
      out[#out + 1] = it.e.id
    end
  end
  out[#out + 1] = "vault"
  out[#out + 1] = "trivia"
  out[#out + 1] = "layout"
  return out
end

-- The next entry that does something, `dir` 1 down and -1 up, round the ends.
local function step_cursor(dir)
  local list = entries()
  local n = #list
  local i = 0
  for j, id in ipairs(list) do
    if id == st.cur then
      i = j
    end
  end
  if i == 0 then
    i = dir > 0 and 0 or n + 1
  end
  for _ = 1, n do
    i = (i + dir - 1) % n + 1
    if active(list[i]) then
      return list[i]
    end
  end
  return st.cur
end

local function first_sub()
  for _, it in ipairs(st.sub_list or {}) do
    if active(it.e.id) then
      return it.e.id
    end
  end
  return "system"
end

-- The card's top left on the screen for the rows' layout L, its slide `ty` in: its top stays, or
-- its foot when it stands over the button and grows up (0.11.0).
local function card_xy(L, ty)
  if CARD_UP then
    return CARD_X, CARD_A - (L.h + 24) * SC + ty
  end
  return CARD_X, CARD_A + ty
end

-- A box of the card's design pixels (from its top left at cx, cy) on the screen at the size, its
-- edges on whole pixels of the pictures so that the card's parts meet at any size (0.11.0).
local function on_card(cx, cy, dx, dy, dw, dh)
  local x0, y0 = px(cx + dx * SC), px(cy + dy * SC)
  return x0, y0, px(cx + (dx + dw) * SC) - x0, px(cy + (dy + dh) * SC) - y0
end

-- A sprite of the card on a box of its design pixels.
local function card_part(name, cg, src, cx, cy, a, dx, dy, dw, dh)
  local x, y, w, h = on_card(cx, cy, dx, dy, dw, dh)
  put(name, { cg = cg, src = src, x = x, y = y, w = w, h = h, alpha = a, show = true })
end

-- An entry's place on the screen now (SYSTEM's rows only while shown whole), and whether it is a
-- main row.
local function entry_rect(id, L, ty)
  local m = MAIN_BY[id]
  local cx, cy = card_xy(L, ty)
  if m or id == "layout" then
    local x, y, w, h = on_card(cx, cy, 12, 12 + L[id], IW, ROW_H)
    return x, y, w, h, true
  end
  local it = st.sub_at and st.sub_at[id]
  if it and it.y + SUB_ROW <= L.subH then
    local x, y, w, h = on_card(cx, cy, 12 + SUB_X, 12 + L.sub + it.y, SUB_W, SUB_ROW)
    return x, y, w, h, false
  end
  return nil
end

local function inside(x, y, rx, ry, rw, rh)
  return x >= rx and x < rx + rw and y >= ry and y < ry + rh
end

-- What the mouse is on: the button, an entry, the card, or nothing.
local function hit(mx, my, L, ty, btn_live, card)
  if btn_live and inside(mx, my, BTN_X, BTN_Y, BTN_W, BTN_H) then
    return "btn"
  end
  if not card then
    return nil
  end
  local cx, cy = card_xy(L, ty)
  if not inside(mx, my, cx, cy, CW * SC, (L.h + 24) * SC) then
    return nil
  end
  for _, m in ipairs(MAIN) do
    local x, y, w, h = entry_rect(m.id, L, ty)
    if inside(mx, my, x, y, w, h) then
      return m.id
    end
  end
  do
    local x, y, w, h = entry_rect("layout", L, ty)
    if inside(mx, my, x, y, w, h) then
      return "layout"
    end
  end
  for _, it in ipairs(st.sub_list or {}) do
    local x, y, w, h = entry_rect(it.e.id, L, ty)
    if x and inside(mx, my, x, y, w, h) then
      return it.e.id
    end
  end
  return "frame"
end

-- Another mod's page or the game's choice menu holds the screen: it has Esc and the clicks
-- (modal.lua).
local function other_page()
  st.page_asks = st.page_asks + 1
  return modal.other_page()
end

-- ---- Open, shut and picked ----

local KEYS = { 27, 13, 32, 37, 38, 39, 40, 90, 88, 67 }

-- Keys still down when the card shuts stay hidden from the game until they come up.
local function hold_down()
  for _, vk in ipairs(KEYS) do
    if input.key(vk) then
      st.held[vk] = true
    end
  end
end

local function open_menu(now, cur, sys)
  st.open = true
  st.cur = cur
  st.mouse_owns = cur == nil
  st.press, st.key_act = nil, nil
  if sys then
    st.sys = true
  end
  read_rows(now)
  read_numbers()
  st.look_at = now + LOOK_MS
  st.opens = st.opens + 1
  sound(CLICK)
  modal.set("menu")
  hud.capture_mouse()
  hud.block_keys()
end

local function close_menu(now, silent)
  if not st.open then
    return
  end
  st.open = false
  st.press, st.key_act = nil, nil
  if not silent then
    sound(CANCEL)
  end
  -- the other pieces may run after the menu in this update and would take its key or click as
  -- theirs: busy until the next one
  st.unmodal = st.frames + 1
  hold_down()
  hud.block_game_input()
  st.closes = st.closes + 1
  st.closed_at = now
end

local function set_sys(b)
  st.sys = b
  if not b and st.cur and SUB_BY[st.cur] then
    st.cur = "system"
  end
end

-- An entry picked: the card shuts and the map's next look at its keys runs the footer's button,
-- SYSTEM's with its row for the game's menu, which never shows.
local function pick(id, now)
  if id == "vault" or id == "trivia" then
    st.pick = { button = MAIN_BY[id].button, id = id, at = now }
  else
    st.pick = { button = 900001, row = SUB_BY[id].menu, id = id, at = now }
  end
  st.picks = st.picks + 1
  close_menu(now, true)
end

local function act(id, now)
  if id == "system" then
    set_sys(not st.sys)
  elseif id == "layout" then
    -- the edit mode (edit.lua) in the card's place; it takes the input from here
    close_menu(now, true)
    st.edits = st.edits + 1
    require("edit").open()
  else
    pick(id, now)
  end
end

-- ---- The gold's flight ----

local GOLD_FLASH = "お金GET"
local COIN_BITMAP = 1
local GS_X, GS_Y = 400, 215                     -- the game's flight: its sparkles from over the party
local GE_X, GE_Y = 401.9, 738                   -- to the footer's money

local function frames_of(s)
  local ok, g = pcall(s.get, s)
  return ok and g.frames or 30
end

-- The flight's two sprites, made once: the coins where the party is, the sparkles along the game's
-- path turned and scaled into the button.
local function make_flight()
  local iso = drawer.isolated
  if type(iso) ~= "function" then
    say_once("iso", "the gold's flight: the drawer has no isolated()")
    st.flight_bad = true
    return
  end
  if not alive(st.coins) then
    local made = iso(GOLD_FLASH, function(id) return id ~= COIN_BITMAP end,
      { { x = st.s2x - GS_X, y = st.s2y - GS_Y, z = Z + 41, show = false } })
    st.coins = made[1]
    if st.coins then
      st.coins:frame(1)
    end
  end
  if not alive(st.sparks) then
    local made = iso(GOLD_FLASH, function(id) return id == COIN_BITMAP end,
      { { origin = { x = GS_X, y = GS_Y }, x = st.s2x - GS_X, y = st.s2y - GS_Y, rotate = st.th * 180 / pi,
        scale = st.kk, z = Z + 40, show = false } })
    st.sparks = made[1]
    if st.sparks then
      st.sparks:frame(1)
      st.fly_frames = frames_of(st.sparks)
    end
  end
  st.flights_made = st.flights_made + 1
  st.fly_on = false
end

local function flight_show(b)
  if st.fly_on ~= b then
    st.fly_on = b
    if alive(st.coins) then st.coins:set({ show = b }) end
    if alive(st.sparks) then st.sparks:set({ show = b }) end
  end
end

-- A pickup's gold: a flight still in the air takes it too and lands once with both.
local function start_act(now)
  local g = st.gain
  local fresh = g and now - g.at <= GAIN_MS
  local n = fresh and g.n or 0
  st.gain = nil
  local a = st.act
  if a and st.gclock - a.g0 < FLY then
    a.n = a.n + n
    a.g0 = st.gclock
    a.shown_n = nil
  else
    local before = fresh and g.before or ((call_int("所持金") or 0) - n)
    st.act = { g0 = st.gclock, n = n, before = before }
  end
  st.acts = st.acts + 1
end

-- The flight's frame now; the act's time, or nil once its "+N" has gone.
local function step_act()
  local a = st.act
  if not a then
    return nil
  end
  local t = st.gclock - a.g0
  if t >= FLY + PLUS then
    st.act = nil
    flight_show(false)
    return nil
  end
  if not st.flight_bad and (not alive(st.coins) or not alive(st.sparks)) then
    make_flight()
  end
  local frames = st.fly_frames or 30
  local n = min(frames, floor(t * 30 / 1000) + 1)
  if a.shown_n ~= n then
    a.shown_n = n
    if alive(st.coins) then st.coins:frame(n) end
    if alive(st.sparks) then st.sparks:frame(n) end
  end
  flight_show(t < frames * 1000 / 30)
  return t
end

-- ---- Each update ----

local function hide_all()
  if st.s then
    for name in pairs(st.s) do
      hide(name)
    end
  end
  flight_show(false)
  agents_set(nil)
  st.last = nil
end

local GREY = { r = 153, g = 153, b = 153 }
local NO_TINT = { r = 255, g = 255, b = 255 }
-- The parts of the card's shadow picture, and of its marble and frame (10110's), by sprite (one
-- table since 0.11.0, for the main chunk's locals).
local SRC = {
  sh_top = { x = 0, y = 0, w = SH_W * GK, h = SH_R * GK },
  sh_mid = { x = 0, y = SH_R * GK, w = SH_W * GK, h = 1 },
  sh_bot = { x = 0, y = (SH_R + 2) * GK, w = SH_W * GK, h = SH_R * GK },
  marble = { x = 150, y = 12, w = 172, h = 124 },
  f_tl = { x = 0, y = 0, w = 12, h = 12 },
  f_top = { x = 12, y = 0, w = 310, h = 12 },
  f_tr = { x = 322, y = 0, w = 12, h = 12 },
  f_right = { x = 322, y = 12, w = 12, h = 146 },
  f_br = { x = 322, y = 158, w = 12, h = 12 },
  f_bottom = { x = 190, y = 158, w = 132, h = 12 },
  f_bl1 = { x = 0, y = 158, w = 7, h = 12 },
  f_bl2 = { x = 195, y = 158, w = 5, h = 12 },
  f_left = { x = 0, y = 12, w = 7, h = 146 },
}
local FACE = {}                                 -- a game button's face, made once each

local function face_src(m, hot)
  local key = m.id .. (hot and "+" or "-")
  local s = FACE[key]
  if not s then
    s = { x = hot and m.w or 0, y = 0, w = m.w, h = 26 }
    FACE[key] = s
  end
  return s
end

local SUB_SRC = {}                              -- by height, at the size in use (start() empties it)

local function sub_src(h)
  local s = SUB_SRC[h]
  if not s then
    s = { x = 0, y = 0, w = r(IW * K), h = r(h * K) }
    SUB_SRC[h] = s
  end
  return s
end

local function key_states()
  local down, press = {}, {}
  for _, vk in ipairs(KEYS) do
    local d = input.key(vk) == true
    down[vk] = d
    press[vk] = d and not st.kd[vk]
    st.kd[vk] = d
  end
  return down, press
end

-- The keys taken: hidden from the game while they stay down.
local function block_held(down)
  local list = nil
  for vk in pairs(st.held) do
    if down[vk] then
      list = list or {}
      list[#list + 1] = vk
    else
      st.held[vk] = nil
    end
  end
  if list then
    hud.block_keys(list)
  end
end

-- The card open: it takes the mouse and every key. Arrows walk its entries (Right opens SYSTEM's
-- rows, Left shuts them), Enter picks one when let go, Z shuts SYSTEM's rows and then the card, X
-- and C pick the Vault and Trivia, Esc, Space, the right button or a click off the card shut it.
local function open_input(now, down, press, m, L, ty)
  hud.capture_mouse()
  hud.block_keys()
  modal.set("menu")
  if press[27] or press[32] then
    close_menu(now)
    return
  end
  if press[90] then
    if st.sys then
      close_menu(now)
    else
      set_sys(true)
      st.cur, st.mouse_owns = first_sub(), false
      sound(SELECT)
    end
    return
  end
  for _, kv in ipairs({ { 88, "vault" }, { 67, "trivia" } }) do
    if press[kv[1]] then
      st.key_act = { vk = kv[1], id = kv[2] }
      sound(active(kv[2]) and CLICK or ERROR)
    end
  end
  if press[38] or press[40] then
    st.cur = step_cursor(press[38] and -1 or 1)
    st.mouse_owns = false
    sound(SELECT)
  elseif press[39] then
    if not st.sys then
      set_sys(true)
    end
    if not st.cur or st.cur == "system" then
      st.cur = first_sub()
    end
    st.mouse_owns = false
    sound(SELECT)
  elseif press[37] and st.sys then
    set_sys(false)
    st.cur, st.mouse_owns = "system", false
    sound(SELECT)
  end
  -- Enter with the left button down is an agent's press, which the mouse's way takes
  if press[13] and not m.left and st.cur then
    st.key_act = { vk = 13, id = st.cur }
    sound(active(st.cur) and CLICK or ERROR)
  end
  if st.key_act and not down[st.key_act.vk] then
    local id = st.key_act.id
    st.key_act = nil
    if active(id) then
      act(id, now)
      if not st.open then
        return
      end
    end
  end
  -- the mouse
  local over = m.counts and hit(m.x, m.y, L, ty, true, true) or nil
  st.hover = over
  if m.moved and m.counts then
    st.mouse_owns = true
  end
  if st.mouse_owns and m.counts then
    local e = (over ~= "btn" and over ~= "frame") and over or nil
    if e ~= st.cur then
      st.cur = e
      if e then
        sound(SELECT)
      end
    end
  end
  if m.rpress then
    close_menu(now)
    return
  end
  if m.lpress then
    if over == "btn" or over == nil then
      close_menu(now)
      return
    elseif over ~= "frame" then
      st.press = over
      sound(active(over) and CLICK or ERROR)
    end
  end
  if st.press then
    if m.lrelease then
      local id = st.press
      st.press = nil
      if over == id and active(id) then
        act(id, now)
      end
    elseif not m.left then
      st.press = nil
    end
  end
end

-- The card shut: Esc shuts the area map, else opens the card; the button opens it.
local function closed_input(now, down, press, m, btn_live, hud_on)
  st.hover = nil
  if press[27] and hud_on and not other_page() then
    st.held[27] = true
    -- the area map asked only while the layout shows it (0.11.0): hidden, it is not started
    if layout.shown("map") and map.shut() then
      st.map_shuts = st.map_shuts + 1
    else
      open_menu(now, key_mode() and "system" or nil)
      return
    end
  end
  local over = btn_live and m.counts and inside(m.x, m.y, BTN_X, BTN_Y, BTN_W, BTN_H)
  st.btn_hot = over == true
  if over then
    hud.block_game_input()
    st.hover = "btn"
    if m.lpress and not other_page() then
      if down[13] then
        st.held[13] = true
      end
      st.enter_block = true
      open_menu(now, nil)
    end
  end
end

local function frame()
  st.frames = st.frames + 1
  local now = rq.time_ms()
  local dt = now - (st.frame_at or now)
  st.frame_at = now
  local okc, f = pcall(rq.speed.get)
  st.gclock = st.gclock + dt * ((okc and type(f) == "number") and f or 1)
  local down, press = key_states()
  if not mine() then
    if st.open then
      close_menu(now, true)
    end
    if modal.owner == "menu" then
      modal.set(nil)
    end
    if st.act then
      st.act = nil
    end
    if st.shown_on or next(st.agents) or st.fly_on then
      hide_all()
      st.shown_on = false
    end
    st.show_k, st.open_k, st.sys_k, st.tip_k, st.tip_held, st.rest_k = 0, 0, 0, 0, 0, 0
    st.sys, st.cur, st.press, st.btn_hot, st.pick = false, nil, nil, false, nil
    st.dirty = true
    block_held(down)
    return
  end
  if not st.s then
    make_sprites()
  end
  if st.dirty then
    read_rows(now)
  end
  if now >= st.look_at then
    st.look_at = now + LOOK_MS
    -- the footer kept hidden, and the numbers while the card shows
    if ours() and yes(call_bool("システムバー_表示中")) then
      game_footer(false)
      st.rehid = st.rehid + 1
    end
    if st.open_k > 0 then
      read_numbers()
    end
  end
  local cut = trans.since(st.input_at)   -- after a transition of the game's, none at once (cards.lua)
  local hud_on = not cut and not modal.held() and rq.dungeon.exploring()   -- modal.lua
    and now - st.input_at <= INPUT_MS
  if st.open and not hud_on then
    close_menu(now, true)
  end
  local t = step_act()
  -- shown while the map takes input, or while picked-up gold flies
  local want = (hud_on or (t ~= nil and not cut)) and 1 or 0
  if cut then
    st.show_k = 0
  elseif st.show_k ~= want then
    st.show_k = want > st.show_k and min(1, st.show_k + dt / FADE_MS) or max(0, st.show_k - dt / FADE_MS)
  end
  local mk = clamp01(map.open_k() * 3)          -- the open area map hides the button
  local btn_live = not HIDDEN and hud_on and st.show_k > 0.5 and mk < 0.9
  -- the mouse: it counts in the keys' mode only once the player moves it
  local mx, my, left, right, lpress, lrelease = input.mouse()
  local keys = key_mode()
  local moved = st.mx ~= nil and (mx ~= st.mx or my ~= st.my) and not (st.warp
    and abs(mx - st.warp[1]) <= 3 and abs(my - st.warp[2]) <= 3)
  if keys then
    if not st.keys_on then
      st.keys_on, st.mouse_moved = true, false
    elseif moved then
      st.mouse_moved = true
    end
  else
    st.keys_on = false
  end
  st.mx, st.my = mx, my
  local m = { x = mx, y = my, left = left, lpress = lpress, lrelease = lrelease, moved = moved,
    rpress = right and not st.right_was, counts = not keys or st.mouse_moved }
  st.right_was = right
  -- an agent's press on the button holds Enter with it: hidden from the game until let go
  if st.enter_block then
    if down[13] then
      st.held[13] = true
    end
    if not left and not down[13] then
      st.enter_block = false
    end
  end
  local ek0 = ease(st.open_k)
  local L0 = lay(ease(st.sys_k), st.sub_h or 0)
  local ty0 = px((CARD_UP and SLIDE or -SLIDE) * SC * (1 - ek0))
  if st.open then
    if hud_on then
      open_input(now, down, press, m, L0, ty0)
    end
  else
    st.press, st.key_act = nil, nil
    -- the cards moving a member (0.10.0) own the mouse and Esc, which cancels their keys' move
    if modal.owner == nil or modal.owner == "menu" then
      closed_input(now, down, press, m, btn_live, hud_on)
    else
      st.hover, st.btn_hot = nil, false
      for _, vk in ipairs(KEYS) do
        if down[vk] then st.held[vk] = true end
      end
    end
  end
  if not st.open then
    if modal.owner == "menu" and st.frames >= (st.unmodal or 0) then
      modal.set(nil)
    end
    st.btn_hot = st.btn_hot and btn_live
  else
    st.btn_hot = st.hover == "btn"
  end
  block_held(down)
  -- the card and SYSTEM's rows
  local ot = st.open and 1 or 0
  if st.open_k ~= ot then
    st.open_k = st.open and min(1, st.open_k + dt / OPEN_MS) or max(0, st.open_k - dt / SHUT_MS)
  end
  if st.open_k <= 0 then
    st.sys, st.sys_k, st.cur = false, 0, nil
  end
  local sg = st.sys and 1 or 0
  if st.sys_k ~= sg then
    st.sys_k = st.sys and min(1, st.sys_k + dt / SYS_OPEN_MS) or max(0, st.sys_k - dt / SYS_SHUT_MS)
  end
  if st.btn_hot and not st.open then
    st.tip_held = st.tip_held + dt
  else
    st.tip_held = 0
  end
  st.tip_k = clamp01((st.tip_held - TIP_WAIT) / TIP_MS)
  -- the opacity at rest (0.11.0): full while the card is open or shutting, the button is under the
  -- mouse, or picked-up gold flies to it and its "+N" shows; blended over the button's fade
  local full = st.open or st.open_k > 0 or st.btn_hot or (t ~= nil and st.act ~= nil and st.act.n > 0)
  local rt = full and 1 or 0
  if st.rest_k ~= rt then
    st.rest_k = full and min(1, st.rest_k + dt / FADE_MS) or max(0, st.rest_k - dt / FADE_MS)
  end
  local ra = REST + (1 - REST) * st.rest_k
  -- ---- the sprites; nothing to set when nothing they show changed ----
  local ek = ease(st.open_k)
  local sk = ease(st.sys_k)
  local L = lay(sk, st.sub_h or 0)
  -- the card comes down this far as it opens, or up over the button
  local ty = px((CARD_UP and SLIDE or -SLIDE) * SC * (1 - ek))
  local ca = r(255 * ek * st.show_k * ra)
  local bk = HIDDEN and 0 or 1
  local ba0 = r(255 * st.show_k * (1 - mk) * bk) -- the agents find the button at any opacity at rest
  local ba = r(255 * st.show_k * (1 - mk) * ra * bk)
  local rows = st.rows
  local new_k = (rows and rows.new) and clamp01((now - (st.new_at or 0)) / NEW_MS) or -1
  local front = st.open_k < 0.5                 -- the legend, the "+N" and the glint only then
  local gl, pa, pr = 0, 0, 0
  if t and front then
    if t >= FLY - 120 then
      gl = t < FLY + 80 and (t - FLY + 120) / 200 or clamp01(1 - (t - FLY - 80) / 380)
    end
    local p = t - FLY
    if p >= 0 and st.act and st.act.n > 0 then
      pa = p < 150 and p / 150 or (p < PLUS - 400 and 1 or clamp01(1 - (p - PLUS + 400) / 400))
      pr = 1 - ease(clamp01(p / PLUS_RISE_MS))
    end
  end
  local ga, plus_a = r(ba * gl), r(255 * pa * st.show_k * ra * bk)
  local ta = front and r(255 * st.tip_k * st.show_k * (1 - mk) * ra) or 0
  local cur = (ca > 0) and st.cur or nil
  local l = st.last
  if l and l.ca == ca and l.ba == ba and l.sk == sk and l.ty == ty and l.cur == cur and l.hot == st.btn_hot
      and l.ek == ek and l.new_k == new_k and l.ga == ga and l.plus_a == plus_a and l.pr == pr and l.ta == ta
      and l.rows == rows and l.sub_sig == st.sub_sig and l.num == st.num and l.act_n == (st.act and st.act.n)
      and l.sys == st.sys and l.ba0 == ba0 then
    return
  end
  if not l then
    l = {}
    st.last = l
  end
  l.ca, l.ba, l.sk, l.ty, l.cur, l.hot, l.ek, l.new_k, l.ga, l.plus_a, l.pr, l.ta = ca, ba, sk, ty, cur,
    st.btn_hot, ek, new_k, ga, plus_a, pr, ta
  l.rows, l.sub_sig, l.num, l.act_n, l.sys, l.ba0 = rows, st.sub_sig, st.num, st.act and st.act.n, st.sys, ba0
  st.shown_on = true
  -- the button
  if ba > 0 then
    put("btn", { cg = P("button"), x = BTN_X, y = BTN_Y, w = BTN_W, h = BTN_H, alpha = ba, show = true })
    local gm = GM * SC
    if st.btn_hot then
      put("glow_hot", { cg = P("glow_hot"), x = BTN_X - gm, y = BTN_Y - gm, w = BTN_W + 2 * gm,
        h = BTN_H + 2 * gm, alpha = ba, show = true })
    else
      hide("glow_hot")
    end
    if ek > 0 then
      put("glow_open", { cg = P("glow_open"), x = BTN_X - gm, y = BTN_Y - gm, w = BTN_W + 2 * gm,
        h = BTN_H + 2 * gm, alpha = r(ba * ek), show = true })
    else
      hide("glow_open")
    end
    if new_k >= 0 then
      local s = 1 + 0.5 * (1 - new_k)
      local nw, nh = NEW_W * SC, NEW_H * SC
      local cx, cy = NEW_X + nw / 2, NEW_Y + nh / 2
      put("btn_new", { cg = 20000, x = px(cx - nw / 2 * s), y = px(cy - nh / 2 * s), w = nw * s,
        h = nh * s, alpha = ba, show = true })
    else
      hide("btn_new")
    end
    if ga > 0 then
      local gr = GLINT_R * SC
      put("glint", { cg = P("glint"), x = BTN_CX - gr, y = BTN_CY - gr, w = 2 * gr, h = 2 * gr, alpha = ga,
        show = true })
    else
      hide("glint")
    end
  else
    hide("btn")
    hide("glow_hot")
    hide("glow_open")
    hide("btn_new")
    hide("glint")
  end
  -- the "+N", on the side toward the frame's middle
  if plus_a > 0 then
    local p = plus_of(st.act.n)
    local w, h = p.w * SC, 20 * SC
    local x, y = layout.clamp(LEFT and PLUS_L or PLUS_R - w, PLUS_Y + PLUS_RISE * SC * pr, w, h)
    put("plus", { cg = p.cg, x = px(x), y = px(y), w = w, h = h, alpha = plus_a, show = true })
  else
    hide("plus")
  end
  -- the legend, on that side too: inside the frame but for half a pixel, as its top at the default
  -- place stands half a pixel over the screen's
  if ta > 0 then
    local cg = P("legend")
    local w, h = (TIP_W + TIP_TAIL) * SC, pics.legend_h * SC
    local slide = (1 - st.tip_k) * TIP_SLIDE * SC
    local x, y = layout.clamp(TIP_X, BTN_CY - TIP_TOP * SC + 0.5, w, h - 1)
    put("tip", { cg = cg, x = px(LEFT and x - slide or x + slide), y = y - 0.5, w = w, h = h, alpha = ta,
      show = true })
  else
    hide("tip")
  end
  -- the card
  if ca <= 0 or not rows then
    for _, name in ipairs(CARD) do
      hide(name)
    end
  else
    local cx, cy = card_xy(L, ty)
    local ch = L.h + 24
    local shadow = P("shadow")
    local sr, sw = SH_R * SC, SH_W * SC
    put("sh_top", { cg = shadow, src = SRC.sh_top, x = cx - sr, y = cy + SH_DY * SC - sr, w = sw, h = sr,
      alpha = ca, show = true })
    put("sh_mid", { cg = shadow, src = SRC.sh_mid, x = cx - sr, y = cy + SH_DY * SC, w = sw, h = ch * SC,
      alpha = ca, show = true })
    put("sh_bot", { cg = shadow, src = SRC.sh_bot, x = cx - sr, y = cy + SH_DY * SC + ch * SC, w = sw,
      h = sr, alpha = ca, show = true })
    card_part("marble", 10110, SRC.marble, cx, cy, ca, 0, 0, CW, ch)
    card_part("f_tl", 10110, SRC.f_tl, cx, cy, ca, 0, 0, 12, 12)
    card_part("f_top", 10110, SRC.f_top, cx, cy, ca, 12, 0, CW - 24, 12)
    card_part("f_tr", 10110, SRC.f_tr, cx, cy, ca, CW - 12, 0, 12, 12)
    card_part("f_right", 10110, SRC.f_right, cx, cy, ca, CW - 12, 12, 12, ch - 24)
    card_part("f_br", 10110, SRC.f_br, cx, cy, ca, CW - 12, ch - 12, 12, 12)
    card_part("f_bottom", 10110, SRC.f_bottom, cx, cy, ca, 12, ch - 12, CW - 24, 12)
    card_part("f_bl1", 10110, SRC.f_bl1, cx, cy, ca, 0, ch - 12, 7, 12)
    card_part("f_bl2", 10110, SRC.f_bl2, cx, cy, ca, 7, ch - 12, 5, 12)
    card_part("f_left", 10110, SRC.f_left, cx, cy, ca, 0, 12, 7, ch - 24)
    -- the entry under the mouse or the keys
    local hx, hy, hw, hh, main = nil, nil, nil, nil, nil
    if cur then
      hx, hy, hw, hh, main = entry_rect(cur, L, ty)
    end
    if hx then
      put("hot", { cg = P(main and "hot_main" or "hot_sub"), x = hx, y = hy, w = hw, h = hh, alpha = ca,
        show = true })
    else
      hide("hot")
    end
    -- the rows, from the card's inside 12 in
    for _, mm in ipairs(MAIN) do
      local on = active(mm.id)
      local a = on and ca or r(ca * OFF_A / 255)
      card_part("t_" .. mm.id, P("row_" .. mm.id), nil, cx, cy, a, 12, 12 + L[mm.id], IW, ROW_H)
      local hot = on and (cur == mm.id or (mm.id == "system" and st.sys))
      local x, y, w, h = on_card(cx, cy, 16, 16 + L[mm.id], mm.w, 26)
      put("b_" .. mm.id, { cg = mm.cg, src = face_src(mm, hot), x = x, y = y, w = w, h = h,
        alpha = a, tint = on and NO_TINT or GREY, show = true })
    end
    card_part("t_layout", P("row_layout"), nil, cx, cy, ca, 12, 12 + L.layout, IW, ROW_H)
    local x, y, w, h = on_card(cx, cy, 12 + 249, 12 + L.system + 13, 6, 9)
    put("chevron", { cg = P("chevron"), x = x, y = y, w = w, h = h, origin = "center", rotate = 90 * sk,
      alpha = ca, show = true })
    if rows.new and rows.trivia then
      card_part("new_row", 20000, nil, cx, cy, ca, 12 + 82, 12 + L.trivia + 15, NEW_W, NEW_H)
    else
      hide("new_row")
    end
    if L.subH > 0 then
      card_part("sub", sub_cg(), sub_src(L.subH), cx, cy, ca, 12, 12 + L.sub, IW, L.subH)
    else
      hide("sub")
    end
    if st.num then
      card_part("low", low_cg(), nil, cx, cy, ca, 12, 12 + L.low, IW, LOW_H)
    else
      hide("low")
    end
  end
  -- the agents' entries
  local list = {}
  if ba0 >= 128 and btn_live then
    list[#list + 1] = { id = "menu", label = "Menu", rc = { BTN_X, BTN_Y, BTN_W, BTN_H } }
  end
  if st.open and ek >= 0.5 then
    for _, mm in ipairs(MAIN) do
      local x, y, w, h = entry_rect(mm.id, L, ty)
      list[#list + 1] = { id = mm.id, label = mm.label, rc = { x, y, w, h } }
    end
    do
      local x, y, w, h = entry_rect("layout", L, ty)
      list[#list + 1] = { id = "edit-layout", label = "Edit layout", rc = { x, y, w, h } }
    end
    for _, it in ipairs(st.sub_list or {}) do
      local x, y, w, h = entry_rect(it.e.id, L, ty)
      if x then
        list[#list + 1] = { id = it.e.id, label = it.e.name, rc = { x, y, w, h } }
      end
    end
  end
  agents_set(list)
end

-- ---- On and off ----

local SCREEN0 = { x = 0, y = 0, w = 1024, h = 768 }

-- The menu's places from the layout (0.11.0): the button's box, its size and its opacity at rest,
-- and from them the card, the legend and the "+N". The card opens toward the frame's middle: under
-- the button in the frame's top half (its top at least CLEAR under the frame's, clear of the
-- drawer's bar) and over it in the bottom half, on the button's outer edge (its right edge in the
-- right half, as by default, its left in the left half); on the other side when it fits only there
-- at its tallest, and beside the button toward the middle when it fits neither way; then inside the
-- frame. The legend and the "+N" stand on the side toward the middle. With the default layout every
-- place is 0.10.0's.
local function place()
  local NAME = "menu"
  local GAP = 4                                 -- between the button and the card
  local CLEAR = 50                              -- the card's top at least this far under the frame's
  -- the card's height with SYSTEM's rows shut, and at its tallest (open, with the MODS row): where
  -- it opens is chosen by the tallest, so it never moves with the rows
  local CH_SHUT = lay(0, 0).h + 24
  local CH_MAX = lay(1, select(3, sub_layout(true))).h + 24
  local x, y, w, h, s = layout.box(NAME)
  local hs, vs = layout.side(NAME)
  local fx, fy, fw, fh = layout.frame()
  BOX = { x = x, y = y, w = w, h = h, s = s }
  SIDE = { hs, vs }
  REST = layout.alpha(NAME)
  HIDDEN = not layout.shown(NAME)
  local left = hs == "left"
  if 2 * s ~= K or left ~= LEFT then
    drop_pictures()
    for k in pairs(SUB_SRC) do
      SUB_SRC[k] = nil
    end
  end
  SC, K, LEFT, LOW = s, 2 * s, left, vs == "bottom"
  BTN_X, BTN_Y, BTN_W, BTN_H = x, y, w, h
  BTN_CX, BTN_CY = BTN_X + BTN_W / 2, BTN_Y + BTN_H / 2
  -- the card, at its tallest
  local cw, hm, gap = CW * SC, CH_MAX * SC, GAP * SC
  local under = max(BTN_Y + BTN_H + gap, fy + CLEAR)    -- its top under the button
  local over = BTN_Y - gap                              -- its foot over it
  local fits_under = under + hm <= fy + fh
  local fits_over = over - hm >= fy + CLEAR
  local mode
  if LOW then
    mode = fits_over and "over" or (fits_under and "under" or "beside")
  else
    mode = fits_under and "under" or (fits_over and "over" or "beside")
  end
  local cx, a
  if mode == "beside" then
    cx = LEFT and BTN_X + BTN_W + gap or BTN_X - gap - cw
    CARD_UP = LOW
    a = LOW and BTN_Y + BTN_H or max(BTN_Y, fy + CLEAR)
  else
    cx = LEFT and BTN_X or BTN_X + BTN_W - cw
    CARD_UP = mode == "over"
    a = CARD_UP and over or under
  end
  CARD_X = max(fx, min(cx, fx + fw - cw))
  if CARD_UP then
    CARD_A = min(fy + fh, max(a, fy + CLEAR + hm))
  else
    CARD_A = max(fy + CLEAR, min(a, fy + fh - hm))
  end
  -- the legend's tail 2 pixels from the button, the "+N" 6 from it, 7 under its top
  TIP_X = LEFT and BTN_X + BTN_W + 2 * SC or BTN_X - (2 + TIP_TAIL + TIP_W) * SC
  PLUS_R, PLUS_L, PLUS_Y = BTN_X - 6 * SC, BTN_X + BTN_W + 6 * SC, BTN_Y + 7 * SC
  NEW_X, NEW_Y = BTN_X + 3 * SC, BTN_Y + 27 * SC
  -- for the Test Lab: the places in use (the card's with SYSTEM's rows shut)
  N.BTN_X, N.BTN_Y, N.BTN_W, N.BTN_H = BTN_X, BTN_Y, BTN_W, BTN_H
  N.CX, N.CY = CARD_X, CARD_UP and CARD_A - CH_SHUT * SC or CARD_A
  N.IX, N.IY, N.CARD_UP = N.CX + 12 * SC, N.CY + 12 * SC, CARD_UP
  N.TIP_X, N.PLUS_R, N.PLUS_L, N.PLUS_Y = TIP_X, PLUS_R, PLUS_L, PLUS_Y
end

---Starts the menu. `opts.screen` and `opts.game` say where the game's 3D view is drawn and where the
---game draws it, for the gold's flight. Its place, size and opacity at rest are the layout's
---(0.11.0).
function N.start(opts)
  if st then
    return
  end
  opts = opts or {}
  place()
  local s, g = opts.screen or SCREEN0, opts.game or opts.screen or SCREEN0
  st = {
    show_k = 0, open_k = 0, sys_k = 0, tip_k = 0, tip_held = 0, input_at = -1e9, look_at = 0, dirty = true,
    open = false, sys = false, agents = {}, held = {}, kd = {}, sounds = {}, gclock = 0, frames = 0,
    composed = 0, row_reads = 0, num_reads = 0, opens = 0, closes = 0, picks = 0, sys_runs = 0, acts = 0,
    gains = 0, rehid = 0, map_shuts = 0, page_asks = 0, flights_made = 0, key_picks = 0, trivias = 0, edits = 0,
    pluses = { by = {}, n = 0, use = 0 }, rest_k = 0,
  }
  -- where the gold's flight starts on the screen (the game's point over the party, moved as the 3D
  -- view is) and the turn and scale of its path into the button
  st.s2x = s.x + (GS_X - g.x) * s.w / g.w
  st.s2y = s.y + (GS_Y - g.y) * s.h / g.h
  local vx, vy = GE_X - GS_X, GE_Y - GS_Y
  local wx, wy = BTN_CX - st.s2x, BTN_CY - st.s2y
  st.kk = sqrt(wx * wx + wy * wy) / sqrt(vx * vx + vy * vy)
  st.th = atan(wy, wx) - atan(vy, vx)
  local hook = ain.hook
  -- The keys' cursor passes the hidden footer by: from a card Up goes to the map's last button and
  -- Down to its first, as from the cards the footer does not take; and from any card the way
  -- straight back gives the card it came from (the game's own way gives the last card, or another
  -- of the map's buttons).
  local function off_footer(up)
    return function(h)
      if not st then return end
      local from = h.args[1]
      local back = st.cursor_back
      st.cursor_back = nil
      if back and from == back.to and back.up ~= up then
        h.result = back.card
        return
      end
      if math.type(h.result) ~= "integer" or not ours() then
        return
      end
      if h.result >= 900001 and h.result <= 900003 then
        local v = call_int(up and "マップ部品_最終ＩＤ" or "マップ部品_先頭ＩＤ")
        if not v then
          return
        end
        h.result = v
      end
      if math.type(from) == "integer" and from > 920000 and h.result > 0 and h.result < 900000 then
        st.cursor_back = { to = h.result, card = from, up = up }
      end
    end
  end
  st.offs = {
    -- the footer hidden while it is ours; what the game asked for kept, to give it back
    hook("システムバー_作成", {
      before = function(h)
        if st then st.creating = h.args[1] end
      end,
      after = function()
        if st then st.creating = nil end
      end,
    }),
    hook("T_SystemBar@setShow", { before = function(h)
      if not st or st.self_call then return end
      st.asked = yes(h.args[1])
      if st.asked and ours() then
        h.args[1] = false
        st.hid = true
      end
    end }),
    hook("T_SystemInfo@setShow", { before = function(h)
      if st and not st.self_call and yes(h.args[1]) and ours() then
        h.args[1] = false
      end
    end }),
    hook("T_SystemInfo@setMarkShow", { before = function(h)
      if st and not st.self_call and yes(h.args[1]) and ours() then
        h.args[1] = false
      end
    end }),
    hook("T_SystemInfo@blinkStart", { before = function(h)
      if st and ours() then
        h.skip = true
        h.result = false
      end
    end }),
    -- the vault and the status page from the map keep the bar as its base shows: given back there
    hook("T_SystemBar@setMode", { after = function(h)
      if st and st.hid and (h.args[1] == 18 or h.args[1] == 19) then
        game_footer(st.asked ~= false)
      end
    end }),
    -- the keys' cursor never goes to the hidden footer
    hook("T_Map@moveUp", { after = off_footer(true) }),
    hook("T_Map@moveDown", { after = off_footer(false) }),
    -- Trivia from the map keeps the map's parts and the footer's mode 20, and shows the footer over
    -- it, which Trivia's keys reach: the game's own there, hidden again when Trivia returns
    hook("Ｒ８まめ知識", {
      before = function()
        if st and ours() then
          st.trivia = true
          st.trivias = st.trivias + 1
          if st.hid then
            game_footer(st.asked ~= false)
          end
        end
      end,
      after = function()
        if st and st.trivia then
          st.trivia = false
          if ours() then
            game_footer(false)
          end
        end
      end,
    }),
    -- a pick run by the map's own loop; in the keys' mode the footer's keys
    hook("T_Map@checkKey", { after = function(h)
      if not st then return end
      local now = rq.time_ms()
      local p = st.pick
      if p then
        if now - p.at > PICK_MS then
          st.pick = nil
          log("menu: %s picked, but the map's loop took no input for %d ms", p.id, now - p.at)
        elseif not (math.type(h.result) == "integer" and h.result > 0) then
          h.result = p.button
          if p.row then
            st.sys_pick = { row = p.row, at = now }
          end
          st.pick = nil
          st.picked = p.id
        end
        return
      end
      if st.open or (math.type(h.result) == "integer" and h.result > 0) or not mine() or not key_mode() then
        return
      end
      for _, kv in ipairs({ { 88, "vault" }, { 67, "trivia" }, { 90, "system" } }) do
        local vk, id = kv[1], kv[2]
        if input.key(vk) and call_bool("キー_押下", vk) then
          local on = active(id)
          if id ~= "system" then
            sound(on and CLICK or ERROR) -- SYSTEM's: open_menu plays it
          end
          pcall(ain.call, "キー_離し待ち", vk, true)
          st.key_picks = st.key_picks + 1
          if id == "system" then
            open_menu(now, first_sub(), true)
          elseif on then
            h.result = MAIN_BY[id].button
            st.picked = id
          end
          return
        end
      end
    end }),
    -- SYSTEM's row picked: the game's menu never shows, its select gives the row
    hook("T_SystemMenu@open", { before = function(h)
      if st and st.sys_pick and rq.time_ms() - st.sys_pick.at <= SYS_PICK_MS then
        h.skip = true
      end
    end }),
    hook("T_SystemMenu@select", { before = function(h)
      local sp = st and st.sys_pick
      if sp and rq.time_ms() - sp.at <= SYS_PICK_MS then
        h.skip = true
        h.result = sp.row
        st.sys_pick = nil
        st.sys_runs = st.sys_runs + 1
        st.last_row = sp.row
      end
    end }),
    -- a pickup's gold, and its flight off the screen
    hook("お金増えた", { before = function(h)
      if st and h.args[2] ~= "フラグのみ" and math.type(h.args[1]) == "integer" and mine() then
        st.gain = { n = h.args[1], before = call_int("所持金") or 0, at = rq.time_ms() }
        st.gains = st.gains + 1
      end
    end }),
    hook("効果_フラッシュ", { before = function(h)
      if st and h.args[1] == GOLD_FLASH and mine() then
        h.args[2] = -4096
        start_act(rq.time_ms())
      end
    end }),
    -- the map waits for input: the button shows, and the rows are read again when it comes back
    -- after a fight, an event or a change of area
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
  if ours() then
    st.asked = call_bool("システムバー_表示中")
    if st.asked then
      game_footer(false)
      st.hid = true
    end
  end
end

function N.stop()
  if not st then
    return
  end
  for _, off in ipairs(st.offs) do
    off()
  end
  st.off_frame()
  agents_set(nil)
  each_sprite(function(s) s:remove() end)
  if alive(st.coins) then st.coins:remove() end
  if alive(st.sparks) then st.sparks:remove() end
  if modal.owner == "menu" then
    modal.set(nil)
  end
  if st.hid and ours() then
    local ok, err = pcall(ain.call, "システムバー_表示設定", st.asked ~= false)
    if not ok then
      log("the game's footer given back: %s", tostring(err))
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
  local e = { x = g.x, y = g.y, w = g.w, h = g.h, shown = g.show, alpha = g.alpha, cg = g.cg, z = g.z }
  if g.src then
    e.src_x, e.src_y, e.src_w, e.src_h = g.src.x, g.src.y, g.src.w, g.src.h
  end
  if g.tint then
    e.tint_g = g.tint.g
  end
  if g.rotate then
    e.rotate = g.rotate
  end
  return e
end

local function copy(t)
  if type(t) ~= "table" then
    return t
  end
  local c = {}
  for k, v in pairs(t) do
    c[k] = copy(v)
  end
  return c
end

---What the menu shows now, for the Test Lab.
function N.debug()
  if not st then
    return { on = false }
  end
  local now = rq.time_ms()
  local L = lay(ease(st.sys_k), st.sub_h or 0)
  local out = {
    on = true, hidden = HIDDEN, show_k = st.show_k, open = st.open, open_k = st.open_k, sys = st.sys, sys_k = st.sys_k,
    cur = st.cur, press = st.press, hover = st.hover, btn_hot = st.btn_hot, tip_k = st.tip_k,
    mouse_owns = st.mouse_owns, keys_on = st.keys_on, mouse_moved = st.mouse_moved,
    input_age = now - st.input_at, modal = modal.owner,
    rows = copy(st.rows), num = copy(st.num), shown = st.num and copy(shown_numbers()) or nil,
    sub_h = st.sub_h, layout = L, card_h = L.h + 24,
    asked = st.asked, hid = st.hid, rehid = st.rehid, creating = st.creating, trivia = st.trivia,
    trivias = st.trivias, edits = st.edits, cursor_back = st.cursor_back and copy(st.cursor_back) or nil,
    pick = st.pick and { id = st.pick.id, button = st.pick.button, row = st.pick.row } or nil,
    picked = st.picked, picks = st.picks, key_picks = st.key_picks, sys_runs = st.sys_runs,
    last_row = st.last_row, opens = st.opens, closes = st.closes, map_shuts = st.map_shuts,
    page_asks = st.page_asks, row_reads = st.row_reads, num_reads = st.num_reads,
    composed = st.composed + composed, acts = st.acts, gains = st.gains, flights_made = st.flights_made,
    act = st.act and { t = st.gclock - st.act.g0, n = st.act.n, before = st.act.before,
      frame = st.act.shown_n } or nil,
    fly_on = st.fly_on, fly_frames = st.fly_frames, s2x = st.s2x, s2y = st.s2y, kk = st.kk,
    th = st.th and st.th * 180 / pi or nil,
    sounds = copy(st.sounds), held = {}, sprites = {}, agents = {}, said = {},
    -- the layout's (0.11.0): its box at start, its side, the opacity at rest and that opacity's share
    -- now (0 at rest, 1 full), and the card's top left now and whether it grows up over the button
    box = copy(BOX), side = copy(SIDE), rest_alpha = REST, rest_k = st.rest_k,
  }
  local cx, cy = card_xy(L, 0)
  out.card = { x = cx, y = cy, w = CW * SC, h = (L.h + 24) * SC, up = CARD_UP }
  for vk in pairs(st.held) do
    out.held[#out.held + 1] = vk
  end
  if st.s then
    for name, s in pairs(st.s) do
      out.sprites[name] = sprite_info(s)
    end
  end
  out.sprites.coins = sprite_info(st.coins)
  out.sprites.sparks = sprite_info(st.sparks)
  for id, s in pairs(st.agents) do
    out.agents[id] = s
  end
  for k in pairs(said) do
    out.said[#out.said + 1] = k
  end
  -- the game's footer
  out.game = {
    mode = call_int("システムバー_モード"),
    shown = call_bool("システムバー_表示中"),
  }
  local ok, b = pcall(ain.method, { "g_sSystemBar", "m_spBase" }, "T_Sprite@getShow")
  out.game.base = ok and yes(b)
  ok, b = pcall(ain.method, { "g_sSystemInfo", "m_spMark" }, "T_Sprite@getShow")
  out.game.mark = ok and yes(b)
  return out
end

---Reads the rows again at the next update.
function N.refresh()
  if st then
    st.dirty = true
  end
end

---For the Test Lab's cost: an update's work `n` times over (nothing changed), then the rows and the
---numbers read `m` times each, each in microseconds, and the numbers' picture composed `m` times, in ms.
function N.bench(n, m)
  if not st then
    return 0, 0, 0, 0
  end
  n = n or 1000
  m = m or 10
  local t0 = rq.time_ms()
  for _ = 1, n do
    frame()
  end
  local t1 = rq.time_ms()
  local now = rq.time_ms()
  for _ = 1, m do
    read_rows(now)
  end
  local t2 = rq.time_ms()
  for _ = 1, m do
    read_numbers()
  end
  local t3 = rq.time_ms()
  local v = st.num
  for i = 1, m do
    low_picture({ money = v.money + i, rank = v.rank, pts = v.pts, pmax = v.pmax, donations = v.donations,
      world = v.world })
  end
  local t4 = rq.time_ms()
  st.low_sig = nil
  st.last = nil
  return (t1 - t0) * 1000 / n, (t2 - t1) * 1000 / m, (t3 - t2) * 1000 / m, (t4 - t3) / m
end

-- The places on the screen, the default layout's until start() sets the layout's (0.11.0); the
-- sizes (CW, IW, ROW_H and the others) are design pixels, the layout's size times that on the screen.
N.BTN_X, N.BTN_Y, N.BTN_W, N.BTN_H = BTN_X, BTN_Y, BTN_W, BTN_H
N.CX, N.CY, N.CW, N.IX, N.IY, N.IW = CARD_X, CARD_A, CW, CARD_X + 12, CARD_A + 12, IW
N.CARD_UP = CARD_UP
N.ROW_H, N.SUB_X, N.SUB_W, N.SUB_ROW, N.LOW_H, N.SLIDE = ROW_H, SUB_X, SUB_W, SUB_ROW, LOW_H, SLIDE
N.TIP_X, N.TIP_W, N.TIP_TAIL, N.PLUS_R, N.PLUS_Y = TIP_X, TIP_W, TIP_TAIL, PLUS_R, PLUS_Y
N.PLUS_L = PLUS_L
N.FADE_MS, N.OPEN_MS, N.SHUT_MS, N.SYS_OPEN_MS, N.SYS_SHUT_MS = FADE_MS, OPEN_MS, SHUT_MS, SYS_OPEN_MS,
  SYS_SHUT_MS
N.FLY, N.PLUS, N.GS_X, N.GS_Y, N.GE_X, N.GE_Y = FLY, PLUS, GS_X, GS_Y, GE_X, GE_Y
N.MAIN, N.SUB = MAIN, SUB
N.lay, N.sub_layout = lay, sub_layout

return N
