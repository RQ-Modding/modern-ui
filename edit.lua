-- Modern UI's edit mode (0.13.0): the HUD's pieces moved, sized, faded and hidden where they stand,
-- opened from the menu's card (its row Edit layout), for the window's shape at hand (4:3 or wide,
-- each with its own layout, layout.lua).
--
-- Moru's pick of the mockups (notes: edit.html): R1, in place, with R3's presets on the card.
-- * Every piece is outlined and named. The one picked is outlined in gold, with a bar beside it
--   toward the frame's middle (its size and opacity with - and +, Hide or Show, Reset, its anchor and
--   offset, and notes: its rule, a hidden piece's text, the pieces it lies over), a handle on the
--   corner away from its anchor, and the boxes where its popups open, in blue. A piece over another
--   is allowed and outlined in red as a warning. A hidden piece is a faint outline: a click picks it
--   and its bar shows it again.
-- * A drag moves a piece, snapping to the frame's edges, its margin of 12, its centre lines (in a
--   wide window also the 4:3 middle's edges) and the other pieces' edges and centres; Shift held
--   lets go of the snapping. The drawer moves along the top only, the PARTY tab and Magnum up and
--   down their edge, the five cards as one. The handle sizes it from its anchor (its outline follows
--   while the handle is held, the piece composed again at its release), the wheel too (over a piece,
--   else the one picked).
-- * The card, where the menu's was: the presets Default, Compact, Spread and Minimal with their
--   pictures, the one in use lit and Custom when it is none, the keys, and Reset all, Cancel and
--   Done. Its title drags it, and it fades while a piece is dragged outside it.
-- * Keys: Tab (Shift: back) or Page Up and Page Down (the pad's LB and RB) the next piece; the
--   arrows (the D-pad, the left stick) 1 unit, Shift 10; the numpad's + and - or the wheel (LT and
--   RT) the size; O (Y) the opacity, 10% less and from 30% back to 100%; H (X) hide or show; Enter
--   (A) done; Esc (B) cancel. RQ MOD reads no key past Scroll Lock, so the mockup's [ ] and the main
--   + and - are not used, and Alt (which can open the window's menu) is Shift here.
-- * Done keeps the layout (layout.save); Cancel puts the kept one back (layout.revert).
-- While it is open the map takes no mouse, key or wheel (modal.lua: "edit") and the other pieces take
-- nothing. Shut, it costs nothing.

local E = {}

local sprite, image, hud, input, agent = rq.sprite, rq.image, rq.hud, rq.input, rq.agent
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local pic = require("canvas")
local layout = require("layout")
local modal = require("modal")

local K = 2                                     -- composed pixels a design pixel
local Z = 8400                                  -- over the pieces and the game's map
local KEY = "modern-ui:edit-"

-- ---- The pieces, as the edit mode names them ----

local NAME = {
  encounter = "Encounter bar", drawer = "Quest drawer", menu = "Menu button", map = "Area map",
  magnum = "Magnum", cards = "Party cards", party = "PARTY tab", tabs = "Mod buttons",
}
-- Tab's order, round the screen from the top left
local ORDER = { "encounter", "drawer", "tabs", "menu", "map", "magnum", "cards", "party" }
local RULE = {
  drawer = "Moves along the top edge only.",
  party = "Moves up and down its edge only.",
  magnum = "Moves up and down its edge only.",
  cards = "The five cards move as one.",
}
local HIDDEN = {
  menu = "Hidden. Esc still opens the menu.",
  magnum = "Hidden. Its storage-full warning hides too.",
  tabs = "Hidden. The other mods' map buttons are gone too.",
}
local ZONE = {
  encounter = "Legend", drawer = "Drawer, open", menu = "Menu card", map = "Area map, open",
  magnum = "Legend", cards = "Card panel", party = "PARTY tab, open", tabs = "Legend",
}

-- ---- Colours and text ----

local GOLD = { r = 255, g = 214, b = 80 }
local RED = { r = 255, g = 90, b = 78 }
local MINT = { r = 82, g = 255, b = 155 }
local BLUE = { r = 120, g = 200, b = 255 }
local GREEN = { r = 164, g = 240, b = 82 }
local CREAM = { r = 232, g = 225, b = 200 }
local EDGE = 0.6

local TAG_ST = { size = 10.5, bold = true }
local TAG_PICK_ST = { size = 10.5, bold = true, color = { r = 29, g = 22, b = 0 } }
local TAG_EM_ST = { size = 10.5, color = { r = 220, g = 220, b = 220 } }
local ZONE_ST = { size = 10, color = { r = 180, g = 225, b = 255 }, shadow = 1, shadow_a = 220 }
local TITLE_ST = { size = 13, bold = true, outline = EDGE }
local NAME_ST = { size = 12, bold = true, outline = EDGE }
local LB_ST = { size = 11, bold = true, outline = EDGE, color = GREEN }
local NOTE_ST = { size = 10, color = { r = 207, g = 214, b = 192 }, shadow = 1, shadow_a = 200 }
local AMBER_ST = { size = 10, color = { r = 255, g = 199, b = 90 }, shadow = 1, shadow_a = 200 }
local WARN_ST = { size = 10, color = { r = 255, g = 143, b = 134 }, shadow = 1, shadow_a = 200 }
local VAL_ST = { size = 12, bold = true, align = "center" }
local BTN_ST = { size = 11.5, bold = true, outline = EDGE, align = "center" }
local OK_ST = { size = 11.5, bold = true, outline = EDGE, align = "center", color = GREEN }
local LG_ST = { size = 10.5, color = { r = 214, g = 220, b = 200 }, shadow = 1, shadow_a = 200 }
local KEY_ST = { size = 10, bold = true, color = MINT, align = "center" }
local KEYW_ST = { size = 10.5, color = { r = 240, g = 240, b = 240 }, shadow = 1, shadow_a = 200 }
local SIZE_ST = { size = 12, bold = true, color = { r = 29, g = 22, b = 0 }, align = "center" }
local CTAG_ST = { size = 10, bold = true, color = GOLD, align = "center" }
local TOAST_ST = { size = 13, bold = true, color = CREAM, align = "center" }

-- ---- Sizes, in design pixels (game units; the pictures at twice that) ----

local CW, IW = 288, 264                         -- the card and its inside, 12 in
local SNAP = 7                                  -- a piece snaps within this
local MARGIN = 12
local BW = 216                                  -- the picked piece's bar
local HANDLE = 11
local TAG_H = 15
local PRESET_Y, PRESET_H = 40, 52               -- the presets' rows in the card
local THUMB_H = 45

-- ---- Times, in ms ----

local OPEN_MS = 160                             -- the card and the marks come in
local REPEAT_WAIT, REPEAT_MS = 350, 50          -- an arrow held
local SIZE_TAG_MS = 900                         -- the size shown after a change
local TOAST_MS = 1800

local function r(v)
  return floor(v + 0.5)
end

local function clamp(v, lo, hi)
  return max(lo, min(hi, v))
end

local function inside(x, y, rx, ry, rw, rh)
  return x >= rx and x < rx + rw and y >= ry and y < ry + rh
end

local function boxes_meet(a, b)
  return a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5 and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5
end

local function pct(v)
  return ("%d%%"):format(r(v * 100))
end

local function signed(v)
  v = r(v)
  return v > 0 and ("+" .. v) or tostring(v)
end

local function rgba(c, a)
  return { r = c.r, g = c.g, b = c.b, a = a }
end

local function box(name)
  local x, y, w, h, s = layout.box(name)
  return { x = x, y = y, w = w, h = h, s = s }
end

local st = nil          -- while open
local after = nil       -- the keys and the toast after it shut
local pics = {}         -- the pictures that do not change: by key, { cg, w, h }
local said = {}

local function say_once(key, fmt, ...)
  if not said[key] then
    said[key] = true
    rq.log("modern-ui: edit: " .. fmt:format(...))
  end
end

-- ---- Sprites: each by name, made at its first use, hidden when an update does not use it ----

local function use(name, z, t)
  local e = st.spr[name]
  local kind = t.fill and "fill" or "cg"
  if e and (e.kind ~= kind or not e.s:alive()) then
    pcall(e.s.remove, e.s)
    e = nil
  end
  if not e then
    local o = { x = 0, y = 0, z = z, show = false }
    if kind == "fill" then
      o.fill, o.w, o.h = t.fill, 1, 1
    else
      o.cg = t.cg
    end
    local ok, s = pcall(sprite.new, o)
    if not ok then
      say_once("sprite", "a sprite: %s", tostring(s))
      return
    end
    e = { s = s, kind = kind, last = {} }
    st.spr[name] = e
  end
  t.show = true
  t.z = z
  local changed = nil
  for k, v in pairs(t) do
    local was = e.last[k]
    local same = was == v
    if not same and type(v) == "table" and type(was) == "table" then
      same = true
      for kk, vv in pairs(v) do
        if was[kk] ~= vv then
          same = false
        end
      end
    end
    if not same then
      changed = changed or {}
      changed[k] = v
      e.last[k] = v
    end
  end
  if changed then
    e.s:set(changed)
  end
  st.used[name] = true
end

local function sweep()
  for name, e in pairs(st.spr) do
    if not st.used[name] and e.last.show ~= false then
      e.s:set({ show = false })
      e.last.show = false
    end
  end
end

local function rect(name, z, x, y, w, h, color, a)
  use(name, z, { fill = rgba(color, a), x = x, y = y, w = max(1, w), h = max(1, h) })
end

-- An outline of `t` units round a box, its four sides.
local function outline(name, z, b, t, color, a)
  rect(name .. "-t", z, b.x - t, b.y - t, b.w + 2 * t, t, color, a)
  rect(name .. "-b", z, b.x - t, b.y + b.h, b.w + 2 * t, t, color, a)
  rect(name .. "-l", z, b.x - t, b.y, t, b.h, color, a)
  rect(name .. "-r", z, b.x + b.w, b.y, t, b.h, color, a)
end

-- ---- Pictures ----

-- A picture made once by `make(cv)` (which returns its width and height) under a key.
local function once(key, make)
  local p = pics[key]
  if not p then
    local cv = pic.new(0, 0, K)
    local w, h = make(cv)
    p = { cg = cv:make(KEY .. key, w, h), w = w, h = h }
    pics[key] = p
  end
  return p
end

-- A tag: a name on a dark plate (or a gold one), with words after it.
local function tag_pic(text, em, kind)
  return once("tag:" .. kind .. ":" .. text .. ":" .. (em or ""), function(cv)
    local st_ = kind == "pick" and TAG_PICK_ST or TAG_ST
    local tw = cv:text_width(text, st_) or #text * 6.4
    local ew = em and ((cv:text_width(em, TAG_EM_ST) or #em * 5.5) + 5) or 0
    local w = r(tw + ew + 10)
    local plate = kind == "pick" and rgba(GOLD, 255) or kind == "ghost" and { r = 0, g = 0, b = 0, a = 150 }
      or { r = 0, g = 0, b = 0, a = 205 }
    cv:fill(0, 0, w, TAG_H, plate)
    local a = kind == "ghost" and 190 or nil
    cv:text(text, 5, 0, tw + 2, TAG_H, st_, a)
    if em then
      cv:text(em, 5 + tw + 5, 0, ew, TAG_H, TAG_EM_ST, kind == "ghost" and 170 or 210)
    end
    return w, TAG_H
  end)
end

-- A line of plain text on nothing: a zone's or a guide's label.
local function label_pic(text, style, color)
  return once("label:" .. text .. ":" .. (color and (color.r .. "," .. color.g .. "," .. color.b) or ""),
    function(cv)
      local s = style
      if color then
        s = { size = style.size, bold = style.bold, color = color, shadow = 1, shadow_a = 220 }
      end
      local w = r((cv:text_width(text, s) or #text * 6) + 4)
      cv:text(text, 2, 0, w, 13, s)
      return w, 13
    end)
end

-- The game's choice box (10022) as a button: its 4-pixel bevel, its face's colour in the middle.
local function button(cv, x, y, w, h, text, style, hot, alpha)
  local x0 = hot and 340 or 0
  cv:nine(10022, { x0, 0, 340, 27 }, { 4, 4, 4, 4 }, x, y, w, h, 0.75, { x0 + 14, 9, 6, 6 }, alpha)
  cv:text(text, x, y, w, h, style, alpha)
end

-- A key's cap in the mint line, the mockup's.
local function key_cap(cv, x, y, text)
  local kw = max(15, (cv:text_width(text, KEY_ST) or #text * 6) + 8)
  local mint = rgba(MINT, 255)
  cv:fill(x, y, kw, 14, { r = 0, g = 0, b = 0, a = 128 })
  cv:fill(x, y, kw, 1, mint)
  cv:fill(x, y + 13, kw, 1, mint)
  cv:fill(x, y + 1, 1, 12, mint)
  cv:fill(x + kw - 1, y + 1, 1, 12, mint)
  cv:text(text, x, y, kw, 14, KEY_ST)
  return kw
end

-- A line of keys and words: { {"Tab"}, "next", {"O"}, "opacity", ... }.
local function key_line(cv, x, y, items)
  for _, it in ipairs(items) do
    if type(it) == "table" then
      for i, k in ipairs(it) do
        x = x + key_cap(cv, x, y + 1, k) + (i < #it and 3 or 4)
      end
    else
      local w = cv:text_width(it, KEYW_ST) or #it * 5.5
      cv:text(it, x, y, w + 2, 16, KEYW_ST)
      x = x + w + 10
    end
  end
end

-- A tick drawn in squares (the game's font may lack one).
local function tick(cv, x, y, color)
  local c = rgba(color, 255)
  for i = 0, 2 do
    cv:fill(x + i * 2, y + 6 + i * 2, 2.5, 2.5, c)
  end
  for i = 0, 5 do
    cv:fill(x + 4 + i * 2, y + 8 - i * 2, 2.5, 2.5, c)
  end
end

-- ---- The frame, the zones, snapping ----

local function frame_box()
  local x, y, w, h = layout.frame()
  return { x = x, y = y, w = w, h = h }
end

-- Where a piece's popups open, toward the frame's middle (as each piece places them, near enough).
local function zone_of(name)
  local b = box(name)
  local F = frame_box()
  local s = b.s
  local right = b.x + b.w / 2 > F.x + F.w / 2
  local low = b.y + b.h / 2 > F.y + F.h / 2
  local function at(w, h, x, y)
    x, y = layout.clamp(x, y, w, h)
    return { x = x, y = y, w = w, h = h }
  end
  if name == "cards" then
    return at(b.w, 150 * s, b.x, low and b.y - 150 * s - 4 or b.y + b.h + 4)
  elseif name == "drawer" then
    return { x = b.x, y = b.y, w = b.w, h = b.h }
  elseif name == "party" then
    return at(348 * s, 184 * s, F.x, b.y - 2 * s)
  elseif name == "map" then
    local w, h = 198 * s, 248 * s
    return at(w, h, right and b.x + b.w - w or b.x, low and b.y + b.h - h or b.y)
  elseif name == "encounter" then
    local w, h = 212 * s, 70 * s
    return at(w, h, right and b.x + b.w - w or b.x, low and b.y - h - 4 or b.y + b.h + 4)
  elseif name == "magnum" then
    local w, h = 212 * s, 86 * s
    return at(w, h, right and b.x - w - 4 or b.x + b.w + 4, b.y + b.h - h)
  elseif name == "tabs" then
    local w, h = 224 * s, 64 * s
    return at(w, h, right and b.x - w or b.x + b.w, b.y + b.h / 2 - 30 * s)
  else
    local w, h = 288 * s, 248 * s
    return at(w, h, right and b.x + b.w - w or b.x, low and b.y - h - 4 or b.y + b.h + 4)
  end
end

-- A dragged box's top left snapped: its edges to the frame's, its margin, its centre lines (wide:
-- the 4:3 middle's edges) and the other pieces' edges, its centre to theirs. Returns x, y and the
-- guides hit.
local function snap(name, x, y, w, h, free)
  if free then
    return x, y, {}
  end
  local F = frame_box()
  local xs = { { F.x, "Edge" }, { F.x + F.w, "Edge" }, { F.x + F.w / 2, "Centre", true },
    { F.x + MARGIN, "Margin" }, { F.x + F.w - MARGIN, "Margin" } }
  local ys = { { F.y, "Edge" }, { F.y + F.h, "Edge" }, { F.y + F.h / 2, "Centre", true },
    { F.y + MARGIN, "Margin" }, { F.y + F.h - MARGIN, "Margin" } }
  if layout.shape() == "wide" then
    xs[#xs + 1] = { 0, "4:3" }
    xs[#xs + 1] = { 1024, "4:3" }
  end
  for _, n in ipairs(ORDER) do
    if n ~= name and layout.shown(n) then
      local o = box(n)
      xs[#xs + 1] = { o.x, NAME[n], false, o }
      xs[#xs + 1] = { o.x + o.w, NAME[n], false, o }
      xs[#xs + 1] = { o.x + o.w / 2, NAME[n], true, o }
      ys[#ys + 1] = { o.y, NAME[n], false, o }
      ys[#ys + 1] = { o.y + o.h, NAME[n], false, o }
      ys[#ys + 1] = { o.y + o.h / 2, NAME[n], true, o }
    end
  end
  local function best(pos, size, list)
    local hit = nil
    for _, t in ipairs(list) do
      local fs = t[3] and { 0.5 } or { 0, 1 }
      for _, f in ipairs(fs) do
        local d = t[1] - (pos + f * size)
        if abs(d) <= SNAP and (not hit or abs(d) < abs(hit.d) - 0.01) then
          hit = { d = d, at = t[1], label = t[2], o = t[4] }
        end
      end
    end
    return hit
  end
  local moves = layout.MOVES[name]
  local guides = {}
  if moves ~= "left" and moves ~= "right" then
    local s = best(x, w, xs)
    if s then
      x = x + s.d
      s.axis = "x"
      guides[#guides + 1] = s
    end
  end
  if moves ~= "top" then
    local s = best(y, h, ys)
    if s then
      y = y + s.d
      s.axis = "y"
      guides[#guides + 1] = s
    end
  end
  return x, y, guides
end

-- ---- The card ----

local CARD_IN = 347                             -- its inside's height
local CH = CARD_IN + 24

local function keys_items(pad)
  if pad then
    return { { "LB", "RB" }, "piece", { "D-pad" }, "move" },
      { { "LT", "RT" }, "size", { "Y" }, "opacity", { "X" }, "hide" },
      { { "A" }, "done", { "B" }, "cancel" }
  end
  return { { "Tab" }, "next", { "Arrows" }, "move, Shift 10" },
    { { "Num +", "Num -" }, "size", { "O" }, "opacity", { "H" }, "hide" },
    { { "Shift" }, "free", { "Enter" }, "done", { "Esc" }, "cancel" }
end

local function thumb_w()
  return layout.shape() == "wide" and 80 or 60
end

-- A preset's picture: the frame small and dark, its pieces in gold.
local function thumb(cv, x, y, id)
  local tw, th = thumb_w(), THUMB_H
  local fx, fy, fw, fh = layout.frame()
  local sc = th / fh
  cv:fill(x - 1, y - 1, tw + 2, th + 2, { r = 216, g = 210, b = 96, a = 115 })
  cv:fill(x, y, tw, th, { r = 18, g = 22, b = 26, a = 255 })
  local lay = layout.preset(id)
  for _, n in ipairs(layout.PIECES) do
    if lay[n].shown then
      local bx, by, bw, bh = layout.box_in(lay, n)
      local px, py = x + (bx - fx) * sc, y + (by - fy) * sc
      local pw, ph = max(1, bw * sc), max(1, bh * sc)
      cv:fill(px, py, pw, ph, { r = 0, g = 0, b = 0, a = 255 })
      cv:fill(px + 0.5, py + 0.5, max(0.5, pw - 1), max(0.5, ph - 1),
        rgba(GOLD, r(255 * (0.35 + 0.65 * lay[n].alpha))))
    end
  end
end

local function card_pic(pad)
  local _, _, fw = layout.frame()
  local key = ("card:%s:%d:%s"):format(layout.shape(), r(fw), pad and "pad" or "keys")
  return once(key, function(cv)
    cv:card_frame(0, 0, CW, CH)
    local ox, oy = 12, 12
    cv:text("Edit layout", ox, oy, 160, 18, TITLE_ST)
    local sh, other = layout.shape() == "wide" and "16:9" or "4:3", layout.shape() == "wide" and "4:3" or "16:9"
    cv:text(("For %s windows. %s keeps its own."):format(sh, other), ox, oy + 18, IW, 14, NOTE_ST)
    cv:fill(ox, oy + 35, IW, 1, { r = 216, g = 210, b = 96, a = 140 })
    local tw = thumb_w()
    for i, p in ipairs(layout.PRESETS) do
      local ry = oy + PRESET_Y + (i - 1) * PRESET_H
      thumb(cv, ox + 5, ry + 2.5, p.id)
      cv:text(p.name, ox + tw + 14, ry + 4, IW - tw - 40, 16, NAME_ST)
      local words, line, lines = {}, "", {}
      for w in p.text:gmatch("%S+") do
        words[#words + 1] = w
      end
      for _, w in ipairs(words) do
        local try = line == "" and w or (line .. " " .. w)
        if (cv:text_width(try, LG_ST) or #try * 5.5) > IW - tw - 20 and line ~= "" then
          lines[#lines + 1] = line
          line = w
        else
          line = try
        end
      end
      lines[#lines + 1] = line
      for j = 1, min(2, #lines) do
        cv:text(lines[j], ox + tw + 14, ry + 20 + (j - 1) * 12, IW - tw - 16, 12, LG_ST)
      end
    end
    local y = oy + PRESET_Y + 4 * PRESET_H
    cv:fill(ox + 6, y + 1, IW - 12, 1, { r = 216, g = 210, b = 96, a = 140 })
    cv:text("Drag a piece to move it. The wheel sizes it.", ox + 4, y + 6, IW - 8, 13, LG_ST)
    local l1, l2, l3 = keys_items(pad)
    key_line(cv, ox + 4, y + 20, l1)
    key_line(cv, ox + 4, y + 37, l2)
    key_line(cv, ox + 4, y + 54, l3)
    cv:fill(ox + 6, y + 73, IW - 12, 1, { r = 216, g = 210, b = 96, a = 140 })
    return CW, CH
  end)
end

-- The card's buttons, from its top left: Reset all, Cancel, Done.
local BTN_Y = 12 + PRESET_Y + 4 * PRESET_H + 79
local CARD_BTNS = {
  { id = "resetall", x = 12, w = 84, text = "Reset all" },
  { id = "cancel", x = 12 + IW - 150, w = 70, text = "Cancel" },
  { id = "done", x = 12 + IW - 74, w = 74, text = "Done", ok = true },
}

local function card_button_pic(b, hot)
  return once(("cbtn:%s:%s"):format(b.id, hot and 1 or 0), function(cv)
    button(cv, 0, 0, b.w, 22, b.text, b.ok and OK_ST or BTN_ST, hot)
    return b.w, 22
  end)
end

-- ---- The picked piece's bar ----

local BAR_BTNS = {
  { id = "size-minus", x = 64, y = 22, w = 22, h = 19, text = "-" },
  { id = "size-plus", x = 144, y = 22, w = 22, h = 19, text = "+" },
  { id = "op-minus", x = 64, y = 45, w = 22, h = 19, text = "-" },
  { id = "op-plus", x = 144, y = 45, w = 22, h = 19, text = "+" },
  { id = "hide", x = 0, y = 70, w = 76, h = 20 },
  { id = "reset", x = 82, y = 70, w = 76, h = 20, text = "Reset" },
}

-- The notes under the bar's buttons, each { text, style }, cut into lines.
local function bar_notes(name, cv)
  local notes = {}
  if RULE[name] then
    notes[#notes + 1] = { RULE[name], NOTE_ST }
  end
  if name == "cards" then
    notes[#notes + 1] = { "They fill the width at 100%.", NOTE_ST }
  end
  if not layout.shown(name) then
    notes[#notes + 1] = { HIDDEN[name] or "Hidden.", AMBER_ST }
  end
  local ov = layout.overlaps(name)
  if #ov > 0 then
    local names = {}
    for _, n in ipairs(ov) do
      names[#names + 1] = "the " .. NAME[n]
    end
    notes[#notes + 1] = { "Over " .. table.concat(names, " and ") .. ".", WARN_ST }
  end
  local lines = {}
  local width = BW - 16
  for _, nt in ipairs(notes) do
    local line = ""
    for w in nt[1]:gmatch("%S+") do
      local try = line == "" and w or (line .. " " .. w)
      if cv and (cv:text_width(try, nt[2]) or #try * 5) > width and line ~= "" then
        lines[#lines + 1] = { line, nt[2] }
        line = w
      else
        line = try
      end
    end
    lines[#lines + 1] = { line, nt[2] }
  end
  return lines
end

-- What the bar shows, as a text to compare: composed again only when it changes.
local function bar_state(name)
  local e = layout.get(name)
  local rel, lo, hi = layout.rel_size(name)
  local ov = table.concat(layout.overlaps(name), ",")
  return ("%s|%s|%s|%s|%s|%s|%.2f|%.2f|%.2f|%s"):format(name, e.a, r(e.dx), r(e.dy), tostring(e.shown),
    ov, rel, lo, hi, pct(e.alpha))
end

local function bar_pic(name, slot)
  local cv = pic.new(0, 0, K)
  local lines = bar_notes(name, cv)
  local bh = 12 + 90 + #lines * 13 + (#lines > 0 and 2 or 0)
  -- the card's thin double line (10110's outer 6 pixels, as the cards' portrait frame) round its
  -- marble
  cv:part(10110, { 150, 12, 172, 124 }, 0, 0, BW, bh)
  cv:part(10110, { 0, 0, 6, 6 }, 0, 0, 6, 6)
  cv:part(10110, { 6, 0, 322, 6 }, 6, 0, BW - 12, 6)
  cv:part(10110, { 328, 0, 6, 6 }, BW - 6, 0, 6, 6)
  cv:part(10110, { 328, 6, 6, 158 }, BW - 6, 6, 6, bh - 12)
  cv:part(10110, { 328, 164, 6, 6 }, BW - 6, bh - 6, 6, 6)
  cv:part(10110, { 190, 164, 132, 6 }, 6, bh - 6, BW - 12, 6)
  cv:part(10110, { 0, 164, 6, 6 }, 0, bh - 6, 6, 6)
  cv:part(10110, { 0, 6, 6, 158 }, 0, 6, 6, bh - 12)
  local e = layout.get(name)
  local shown = e.shown
  local ox, oy = 8, 6
  cv:text(NAME[name], ox, oy + 1, 120, 15, NAME_ST)
  local off = ("%s, %s"):format(signed(e.dx), signed(e.dy))
  local ow = cv:text_width(off, NOTE_ST) or #off * 5
  cv:text(off, ox + BW - 16 - 22 - ow, oy + 2, ow + 2, 13, NOTE_ST)
  -- the anchor among the frame's nine points
  local p = layout.ANCHOR[e.a]
  local gx, gy = ox + BW - 16 - 16, oy
  for j = 0, 2 do
    for i = 0, 2 do
      local on = abs(p[1] - i / 2) < 0.01 and abs(p[2] - j / 2) < 0.01
      cv:fill(gx + i * 6, gy + j * 6, 4, 4, on and rgba(MINT, 255) or { r = 255, g = 255, b = 255, a = 72 })
    end
  end
  local rel, lo, hi = layout.rel_size(name)
  -- nil (whole) when on, else faint
  local function faint(on, a)
    if on then
      return nil
    end
    return a
  end
  local function row(y, label, key, value, can_minus, can_plus)
    cv:text(label, ox, oy + y + 2, 60, 15, LB_ST, faint(shown, 102))
    button(cv, ox + 64, oy + y, 22, 19, "-", BTN_ST, false, faint(shown and can_minus, 97))
    cv:fill(ox + 90, oy + y, 50, 18, { r = 0, g = 0, b = 0, a = shown and 255 or 102 })
    cv:text(value, ox + 90, oy + y, 50, 18, VAL_ST, faint(shown, 102))
    button(cv, ox + 144, oy + y, 22, 19, "+", BTN_ST, false, faint(shown and can_plus, 97))
  end
  row(22, "Size", "size", pct(rel), rel > lo + 1e-3, rel < hi - 1e-3)
  row(45, "Opacity", "op", pct(e.alpha), e.alpha > layout.ALPHA_MIN + 1e-3, e.alpha < layout.ALPHA_MAX - 1e-3)
  button(cv, ox, oy + 70, 76, 20, shown and "Hide" or "Show", shown and BTN_ST or OK_ST, false)
  button(cv, ox + 82, oy + 70, 76, 20, "Reset", BTN_ST, false)
  key_cap(cv, ox + 164, oy + 73, "H")
  for i, ln in ipairs(lines) do
    cv:text(ln[1], ox, oy + 96 + (i - 1) * 13, BW - 16, 13, ln[2])
  end
  return cv:make(KEY .. "bar" .. slot, BW, bh), bh
end

-- ---- Where things stand ----

-- The card's box on the screen.
local function card_box()
  return { x = st.cx, y = st.cy, w = CW, h = CH }
end

-- A box beside another, toward the frame's middle, inside it: clear of the card and the pieces if
-- it can be, else clear of the card, else the first place; the nearest such place to the box.
local function beside(b, w, h, skip)
  local F = frame_box()
  local G = 8
  local right = b.x + b.w / 2 > F.x + F.w / 2
  local low = b.y + b.h / 2 > F.y + F.h / 2
  local mid = abs(b.x + b.w / 2 - (F.x + F.w / 2)) < F.w / 6
  local vy = low and b.y - G - h or b.y + b.h + G
  local cands = {
    { x = right and b.x - G - w or b.x + b.w + G, y = low and b.y + b.h - h or b.y },
    { x = right and b.x + b.w - w or b.x, y = vy },
    { x = b.x + b.w / 2 - w / 2, y = vy },
    { x = right and b.x - G - w or b.x + b.w + G, y = vy },
  }
  if mid then
    table.insert(cands, 1, table.remove(cands, 3))
  end
  -- round the card, when the piece's own places meet it
  local cb = card_box()
  cands[#cands + 1] = { x = cb.x - G - w, y = b.y }
  cands[#cands + 1] = { x = cb.x - G - w, y = cb.y }
  cands[#cands + 1] = { x = cb.x + cb.w - w, y = cb.y + cb.h + G }
  cands[#cands + 1] = { x = cb.x, y = cb.y + cb.h + G }
  cands[#cands + 1] = { x = cb.x + cb.w + G, y = b.y }
  cands[#cands + 1] = { x = cb.x - w, y = cb.y - G - h }
  local function fit(q)
    return { x = clamp(q.x, F.x + 4, F.x + F.w - 4 - w), y = clamp(q.y, F.y + 4, F.y + F.h - 4 - h), w = w, h = h }
  end
  local bx, by = b.x + b.w / 2, b.y + b.h / 2
  local best, best_score, best_d = nil, 3, 0
  for i, q in ipairs(cands) do
    local f = fit(q)
    local score = 0
    if boxes_meet(f, cb) then
      score = 2
    else
      for _, n in ipairs(ORDER) do
        if score == 0 and layout.shown(n) and boxes_meet(f, n == skip and b or box(n)) then
          score = 1
        end
      end
    end
    -- the piece's own places first, as they stand beside it
    local dx, dy = f.x + w / 2 - bx, f.y + h / 2 - by
    local d = (i <= 4 and 0 or 1e6) + dx * dx + dy * dy
    if score < best_score or (score == best_score and d < best_d) then
      best, best_score, best_d = f, score, d
    end
  end
  return best or fit(cands[1])
end

-- A tag's place by its piece's box: above it, below it, at its right end, inside it. The first not
-- over what is `taken` (the card and the bar first, then the tags placed before it), else the first
-- clear of the card and the bar, as they would hide it. Also how it met them: 2 the card or the bar
-- (the tag is then drawn over them), 1 another tag, 0 nothing.
local function tag_place(b, w, taken)
  local F = frame_box()
  local cands = {
    { b.x, b.y - 18 }, { b.x, b.y + b.h + 3 }, { b.x + b.w - w, b.y - 18 }, { b.x + b.w - w, b.y + b.h + 3 },
    { b.x + 3, b.y + 3 }, { b.x + b.w - w - 3, b.y + b.h - TAG_H - 3 },
  }
  local best, best_score = nil, 3
  for _, c in ipairs(cands) do
    if c[2] >= F.y + 1 and c[2] + TAG_H <= F.y + F.h - 1 then
      local q = { x = clamp(c[1], F.x + 2, F.x + F.w - 2 - w), y = c[2], w = w, h = TAG_H }
      local score = 0
      for i, o in ipairs(taken) do
        if boxes_meet(q, o) then
          score = max(score, i <= taken.over and 2 or 1)
        end
      end
      if score == 0 then
        return q, 0
      end
      if score < best_score then
        best, best_score = q, score
      end
    end
  end
  return best, best_score
end

-- The handle: the corner away from the piece's anchor.
local function handle_of(name)
  local b = box(name)
  local p = layout.ANCHOR[layout.get(name).a]
  local hx = p[1] > 0.99 and b.x or b.x + b.w
  local hy = p[2] > 0.99 and b.y or b.y + b.h
  return hx, hy
end

-- The anchor point of a piece's box, and the frame's.
local function anchor_points(name)
  local b = box(name)
  local p = layout.ANCHOR[layout.get(name).a]
  local F = frame_box()
  return b.x + p[1] * b.w, b.y + p[2] * b.h, F.x + p[1] * F.w, F.y + p[2] * F.h
end

-- ---- Changing the layout ----

local function changed_now()
  st.changes = st.changes + 1
end

local function move_to(name, x, y)
  local e = layout.entry_at(name, x, y)
  if layout.set(name, e) then
    changed_now()
  end
end

local function size_rel(name, rel)
  if layout.set(name, { size = layout.abs_size(name, rel) }) then
    st.size_at = rq.time_ms()
    changed_now()
  end
end

local function step_size(name, dir)
  local rel = layout.rel_size(name)
  size_rel(name, (r(rel * 20) + dir) / 20)
end

local function step_alpha(name, dir)
  local a = layout.alpha(name)
  local v = r(a * 10 + dir) / 10
  if layout.set(name, { alpha = clamp(v, layout.ALPHA_MIN, layout.ALPHA_MAX) }) then
    changed_now()
  end
end

-- The pad's Y and O: 10% less, and from 30% back to 100%.
local function cycle_alpha(name)
  local a = layout.alpha(name)
  local v = a <= layout.ALPHA_MIN + 1e-3 and 1 or max(layout.ALPHA_MIN, r(a * 10 - 1) / 10)
  if layout.set(name, { alpha = v }) then
    changed_now()
  end
end

local function toggle(name)
  if layout.set(name, { shown = not layout.shown(name) }) then
    changed_now()
  end
end

local function reset_piece(name)
  if layout.set(name, layout.default(name)) then
    changed_now()
  end
end

local function use_preset(id)
  if layout.use(layout.preset(id)) then
    changed_now()
  end
  st.preset_picks = st.preset_picks + 1
end

-- ---- Opening and shutting ----

local function stop_frame()
  if st and st.off then
    st.off()
    st.off = nil
  end
end

local function remove_all()
  for _, e in pairs(st.spr) do
    pcall(e.s.remove, e.s)
  end
  st.spr = {}
  for id in pairs(st.agents) do
    pcall(agent.control, id)
  end
  st.agents = {}
end

-- The keys still down when it shuts stay hidden from the game until they come up, and the other
-- pieces wait one update before they take input again.
local AFTER_KEYS = { 13, 27, 32, 9, 72, 79, 90, 33, 34, 37, 38, 39, 40, 107, 109, 16, 17 }

local function after_frame()
  if not after then
    return
  end
  local now = rq.time_ms()
  local list = nil
  for _, vk in ipairs(AFTER_KEYS) do
    if after.keys[vk] then
      if input.key(vk) then
        list = list or {}
        list[#list + 1] = vk
      else
        after.keys[vk] = nil
      end
    end
  end
  if list then
    hud.block_keys(list)
  end
  local _, _, left = input.mouse()
  if left and after.mouse then
    hud.block_game_input()
  else
    after.mouse = false
  end
  if after.frames > 0 then
    after.frames = after.frames - 1
    if after.frames == 0 and modal.owner == "edit" then
      modal.set(nil)
    end
  end
  -- the toast
  local t = now - after.at
  if after.toast and after.sprite and after.sprite:alive() then
    local k = t < 150 and t / 150 or (t > TOAST_MS - 300 and max(0, (TOAST_MS - t) / 300) or 1)
    after.sprite:set({ alpha = r(255 * k) })
  end
  local idle = not list and not after.mouse and after.frames == 0
  if t >= TOAST_MS and idle then
    if after.sprite and after.sprite:alive() then
      after.sprite:remove()
    end
    if after.off then
      after.off()
    end
    after = nil
  end
end

local function close(keep, toast)
  if not st then
    return
  end
  local shape = st.shape
  if keep then
    layout.save()
  else
    layout.revert(shape)
  end
  stop_frame()
  remove_all()
  local held = {}
  for _, vk in ipairs(AFTER_KEYS) do
    if input.key(vk) then
      held[vk] = true
    end
  end
  local _, _, left = input.mouse()
  if after and after.off then
    after.off()
  end
  if after and after.sprite and after.sprite:alive() then
    after.sprite:remove()
  end
  after = { keys = held, mouse = left == true, frames = 2, at = rq.time_ms(), toast = toast }
  hud.block_game_input()
  if toast then
    local p = once("toast:" .. toast, function(cv)
      local w = r((cv:text_width(toast, TOAST_ST) or #toast * 7) + 28)
      cv:fill(0, 0, w, 32, { r = 0, g = 0, b = 0, a = 200 })
      cv:text(toast, 0, 0, w, 32, TOAST_ST)
      return w, 32
    end)
    local F = frame_box()
    local ok, s = pcall(sprite.new, { cg = p.cg, x = r(F.x + F.w / 2 - p.w / 2), y = r(F.y + F.h - 236),
      w = p.w, h = p.h, z = Z + 30, alpha = 0 })
    if ok then
      after.sprite = s
    end
  end
  after.off = rq.on_frame(after_frame)
  local was = st
  st = nil
  E.closes = (E.closes or 0) + 1
  E.last = { keep = keep, changes = was.changes, shape = shape }
  rq.log(("modern-ui: edit mode shut, %s (%d changes, %s)"):format(keep and "kept" or "cancelled",
    was.changes, shape))
end

local frame -- the update, below

---Opens the edit mode. `opts.card` the card's top left (the menu's card's, where it was), else under
---the menu's button.
function E.open(opts)
  if st then
    return true
  end
  opts = opts or {}
  if after then
    if after.off then after.off() end
    if after.sprite and after.sprite:alive() then after.sprite:remove() end
    after = nil
  end
  local F = frame_box()
  local cx, cy
  if opts.card then
    cx, cy = opts.card.x, opts.card.y
  else
    local b = box("menu")
    local right = b.x + b.w / 2 > F.x + F.w / 2
    local low = b.y > F.y + F.h / 2
    cx = right and b.x + b.w - CW or b.x
    cy = low and b.y - 4 - CH or b.y + b.h + 4
  end
  cx = clamp(cx, F.x + 4, F.x + F.w - 4 - CW)
  cy = clamp(cy, F.y + 4, F.y + F.h - 4 - CH)
  local _, _, left = input.mouse()
  st = {
    shape = layout.shape(), cx = cx, cy = cy, spr = {}, used = {}, agents = {}, pick = nil, hover = nil,
    hot = nil, drag = nil, guides = {}, kd = {}, rep = {}, wait_up = { mouse = left == true, keys = {} },
    opened_at = rq.time_ms(), changes = 0, size_at = -1e9, preset_picks = 0, frames = 0, bar_slot = 1,
    bar_state = nil, bar_cg = nil, bar_h = 0, composed = 0, pad = false,
  }
  for _, vk in ipairs(AFTER_KEYS) do
    if input.key(vk) then
      st.wait_up.keys[vk] = true
    end
  end
  -- the pad's buttons read from the start, so one down now waits for its release
  for _, b in ipairs({ "b", "x", "y" }) do
    local ok, d = pcall(rq.pad.down, b)
    d = ok and d == true
    st.kd["pad:" .. b] = d
    if d then
      st.wait_up.keys["pad:" .. b] = true
    end
  end
  modal.set("edit")
  hud.capture_mouse()
  hud.block_keys()
  st.off = rq.on_frame(function()
    local ok, err = pcall(frame)
    if not ok then
      say_once("frame", "%s", tostring(err))
      close(false)
    end
  end)
  E.opens = (E.opens or 0) + 1
  rq.log(("modern-ui: edit mode open (%s)"):format(st.shape))
  return true
end

---Shuts the edit mode: `keep` true keeps the layout (Done), else the kept one comes back (Cancel).
function E.close(keep)
  close(keep, keep and ("Layout saved for %s windows."):format(layout.shape() == "wide" and "16:9" or "4:3")
    or "Cancelled. The layout is as it was.")
end

---Shuts it at once, the layout as it was kept, with no toast (Modern UI turned off, the map left).
function E.stop()
  close(false)
  if after then
    if after.off then after.off() end
    if after.sprite and after.sprite:alive() then after.sprite:remove() end
    after = nil
  end
  if modal.owner == "edit" then
    modal.set(nil)
  end
end

function E.is_open()
  return st ~= nil
end

-- ---- Input ----

local VK = { tab = 9, shift = 16, ctrl = 17, enter = 13, esc = 27, pgup = 33, pgdn = 34, left = 37, up = 38,
  right = 39, down = 40, h = 72, o = 79, add = 107, sub = 109 }

local function key_down(vk)
  return input.key(vk) == true
end

-- A key's press on this update (not one still down from before it opened).
local function pressed(vk)
  local d = key_down(vk)
  local was = st.kd[vk]
  st.kd[vk] = d
  if st.wait_up.keys[vk] then
    if not d then
      st.wait_up.keys[vk] = nil
    end
    return false
  end
  return d and not was
end

-- An arrow pressed, or held and repeating.
local function repeating(vk, now)
  local d = key_down(vk)
  if st.wait_up.keys[vk] then
    if not d then st.wait_up.keys[vk] = nil end
    st.rep[vk] = nil
    return false
  end
  if not d then
    st.rep[vk] = nil
    return false
  end
  local rp = st.rep[vk]
  if not rp then
    st.rep[vk] = { next = now + REPEAT_WAIT }
    return true
  end
  if now >= rp.next then
    rp.next = now + REPEAT_MS
    return true
  end
  return false
end

local function pad_pressed(button_name)
  local ok, d = pcall(rq.pad.down, button_name)
  d = ok and d == true
  local key = "pad:" .. button_name
  local was = st.kd[key]
  st.kd[key] = d
  if st.wait_up.keys[key] then
    if not d then st.wait_up.keys[key] = nil end
    return false
  end
  return d and not was
end

local function piece_at(x, y, hidden_too)
  local list = {}
  if st.pick then
    list[1] = st.pick
  end
  for _, n in ipairs(ORDER) do
    if n ~= st.pick then
      list[#list + 1] = n
    end
  end
  for _, n in ipairs(list) do
    if (layout.shown(n) or hidden_too) then
      local b = box(n)
      if inside(x, y, b.x, b.y, b.w, b.h) then
        return n
      end
    end
  end
  return nil
end

local function next_piece(dir)
  local i = 0
  for j, n in ipairs(ORDER) do
    if n == st.pick then
      i = j
    end
  end
  if i == 0 then
    i = dir > 0 and 0 or #ORDER + 1
  end
  i = (i + dir - 1) % #ORDER + 1
  st.pick = ORDER[i]
end

-- ---- The update ----

-- The controls on the screen now: { id, x, y, w, h, act }.
local function controls()
  local list = {}
  local cb = card_box()
  for i, p in ipairs(layout.PRESETS) do
    list[#list + 1] = { id = "preset-" .. p.id, label = p.name, x = cb.x + 12, y = cb.y + 12 + PRESET_Y + (i - 1) * PRESET_H,
      w = IW, h = PRESET_H - 2, act = function() use_preset(p.id) end }
  end
  for _, b in ipairs(CARD_BTNS) do
    list[#list + 1] = { id = b.id, label = b.text, x = cb.x + b.x, y = cb.y + BTN_Y, w = b.w, h = 22, act = function()
      if b.id == "resetall" then
        if layout.use(layout.preset("default")) then changed_now() end
      elseif b.id == "cancel" then
        E.close(false)
      else
        E.close(true)
      end
    end }
  end
  if st.pick and st.bar then
    local q, name = st.bar, st.pick
    for _, b in ipairs(BAR_BTNS) do
      local shown = layout.shown(name)
      if shown or b.id == "hide" or b.id == "reset" then
        list[#list + 1] = { id = b.id, label = b.text or (shown and "Hide" or "Show"), x = q.x + 8 + b.x,
          y = q.y + 6 + b.y, w = b.w, h = b.h, act = function()
            if b.id == "size-minus" then step_size(name, -1)
            elseif b.id == "size-plus" then step_size(name, 1)
            elseif b.id == "op-minus" then step_alpha(name, -1)
            elseif b.id == "op-plus" then step_alpha(name, 1)
            elseif b.id == "hide" then toggle(name)
            else reset_piece(name) end
          end }
      end
    end
  end
  return list
end

local function control_at(list, x, y)
  for i = #list, 1, -1 do
    local c = list[i]
    if inside(x, y, c.x, c.y, c.w, c.h) then
      return c
    end
  end
  return nil
end

local function on_card(x, y)
  local cb = card_box()
  return inside(x, y, cb.x, cb.y, cb.w, cb.h)
end

local function on_bar(x, y)
  local q = st.bar
  return q and inside(x, y, q.x, q.y, q.w, q.h)
end

local function input_step(now)
  local mx, my, left, _, lpress, lrelease = input.mouse()
  st.mx, st.my = mx, my
  if st.wait_up.mouse then
    if not left then st.wait_up.mouse = false end
    lpress, lrelease = false, false
  end
  local shift = key_down(VK.shift)
  local list = controls()
  st.list = list
  local d = st.drag
  -- the wheel: the piece under the mouse, else the one picked
  local steps = input.scroll(true)
  if steps ~= 0 and not d then
    local n = (not on_card(mx, my) and not on_bar(mx, my)) and piece_at(mx, my, false) or st.pick
    if n and layout.shown(n) then
      st.pick = n
      step_size(n, steps > 0 and 1 or -1)
      st.wheels = (st.wheels or 0) + 1
    end
  end
  if lpress and not d then
    local c = control_at(list, mx, my)
    if c then
      st.press = c.id
      st.clicks = (st.clicks or 0) + 1
      c.act()
      if not st then return end
    elseif inside(mx, my, st.cx, st.cy, CW, 28) then
      st.drag = { kind = "card", gx = mx - st.cx, gy = my - st.cy }
    elseif on_card(mx, my) or on_bar(mx, my) then
      -- nothing: the card's or the bar's plate
    else
      local hx, hy = nil, nil
      if st.pick and layout.shown(st.pick) then
        hx, hy = handle_of(st.pick)
      end
      if hx and abs(mx - hx) <= 8 and abs(my - hy) <= 8 then
        local ax, ay = anchor_points(st.pick)
        local rel = layout.rel_size(st.pick)
        st.drag = { kind = "size", name = st.pick, ax = ax, ay = ay, rel0 = rel, vx = hx - ax, vy = hy - ay, rel = rel }
      else
        local n = piece_at(mx, my, false)
        if n then
          local b = box(n)
          st.pick = n
          st.drag = { kind = "move", name = n, gx = mx - b.x, gy = my - b.y, sx = mx, sy = my, moved = false,
            w = b.w, h = b.h }
        else
          local g = piece_at(mx, my, true)
          st.pick = g
        end
      end
    end
  end
  d = st.drag
  if d and d.kind == "move" then
    if not d.moved and (abs(mx - d.sx) >= 3 or abs(my - d.sy) >= 3) then
      d.moved = true
    end
    if d.moved then
      local x, y, guides = snap(d.name, mx - d.gx, my - d.gy, d.w, d.h, shift)
      st.guides = guides
      if not d.at or abs(d.at[1] - x) > 0.01 or abs(d.at[2] - y) > 0.01 then
        d.at = { x, y }
        move_to(d.name, x, y)
        st.moves = (st.moves or 0) + 1
      end
    end
  elseif d and d.kind == "size" then
    local m = d.vx * d.vx + d.vy * d.vy
    local k = m > 0 and ((mx - d.ax) * d.vx + (my - d.ay) * d.vy) / m or 1
    local _, lo, hi = layout.rel_size(d.name)
    d.rel = clamp(r(d.rel0 * k * 20) / 20, lo, hi)
  elseif d and d.kind == "card" then
    local F = frame_box()
    st.cx = clamp(mx - d.gx, F.x + 4, F.x + F.w - 4 - CW)
    st.cy = clamp(my - d.gy, F.y + 4, F.y + F.h - 4 - CH)
  end
  if not left and st.drag then
    if st.drag.kind == "size" then
      size_rel(st.drag.name, st.drag.rel)
    end
    st.drag = nil
    st.guides = {}
  end
  -- what is under the mouse
  local c = not st.drag and control_at(list, mx, my) or nil
  st.hot = c and c.id or nil
  if st.drag and (st.drag.kind == "move" or st.drag.kind == "size") then
    st.hover = st.drag.name
  elseif c or on_card(mx, my) or on_bar(mx, my) then
    st.hover = nil
  else
    st.hover = piece_at(mx, my, true)
  end
  -- the keys (Enter with the left button down is an agent's press, which the mouse's way takes)
  if pressed(VK.enter) and not left then
    E.close(true)
    return
  end
  local esc, pad_b = pressed(VK.esc), pad_pressed("b")
  if esc or pad_b then
    E.close(false)
    return
  end
  if pressed(VK.tab) then
    next_piece(shift and -1 or 1)
  end
  if pressed(VK.pgup) then
    next_piece(-1)
  end
  if pressed(VK.pgdn) then
    next_piece(1)
  end
  -- read every update, so a press is seen on its own update whatever is picked
  local key_o, pad_y = pressed(VK.o), pad_pressed("y")
  local key_h, pad_x = pressed(VK.h), pad_pressed("x")
  local add, sub = pressed(VK.add), pressed(VK.sub)
  local n = st.pick
  if n then
    local stepn = shift and 10 or 1
    if layout.shown(n) then
      local dx, dy = 0, 0
      if repeating(VK.left, now) then dx = dx - stepn end
      if repeating(VK.right, now) then dx = dx + stepn end
      if repeating(VK.up, now) then dy = dy - stepn end
      if repeating(VK.down, now) then dy = dy + stepn end
      if dx ~= 0 or dy ~= 0 then
        local b = box(n)
        move_to(n, b.x + dx, b.y + dy)
        st.key_moves = (st.key_moves or 0) + 1
      end
      if add then step_size(n, 1) end
      if sub then step_size(n, -1) end
      if key_o or pad_y then cycle_alpha(n) end
    end
    if key_h or pad_x then toggle(n) end
  end
end

-- The bar's picture for the piece picked, composed again when what it shows changes.
local function bar_now(name)
  local s = bar_state(name)
  if s ~= st.bar_state then
    st.bar_slot = 3 - st.bar_slot
    local cg, h = bar_pic(name, st.bar_slot)
    st.bar_cg, st.bar_h, st.bar_state = cg, h, s
    st.composed = st.composed + 1
  end
  return st.bar_cg, st.bar_h
end

local function draw(now)
  local k = min(1, (now - st.opened_at) / OPEN_MS)
  local A = function(a) return r(a * k) end
  local F = frame_box()
  local d = st.drag
  local moving = d and ((d.kind == "move" and d.moved) or d.kind == "size")
  -- the 4:3 middle's edges in a wide window
  if layout.shape() == "wide" then
    for i, x in ipairs({ 0, 1024 }) do
      rect("mid" .. i, Z, x - 0.5, F.y, 1, F.h, CREAM, A(110))
      local lp = label_pic("4:3", ZONE_ST, CREAM)
      use("midl" .. i, Z + 1, { cg = lp.cg, x = x + 4, y = F.y + 240, w = lp.w, h = lp.h, alpha = A(190) })
    end
  end
  -- the picked piece's popups
  if st.pick and layout.shown(st.pick) and not moving then
    local z = zone_of(st.pick)
    rect("zone", Z, z.x, z.y, z.w, z.h, BLUE, A(18))
    outline("zone-o", Z, z, 1, BLUE, A(200))
    local lp = label_pic(ZONE[st.pick], ZONE_ST, nil)
    use("zone-l", Z + 1, { cg = lp.cg, x = z.x + 3, y = z.y + 2, w = lp.w, h = lp.h, alpha = A(255) })
  end
  -- the picked piece's bar, placed first so the tags keep off it
  st.bar = nil
  local bar_cg, bar_h = nil, 0
  if st.pick and not moving then
    bar_cg, bar_h = bar_now(st.pick)
    st.bar = beside(box(st.pick), BW, bar_h, st.pick)
  end
  -- each piece: its outline and name, the picked one's name placed first
  local taken = { card_box(), over = 1 }
  if st.bar then
    taken[2] = st.bar
    taken.over = 2
  end
  local order = {}
  if st.pick then
    order[1] = st.pick
  end
  for _, n in ipairs(ORDER) do
    if n ~= st.pick then
      order[#order + 1] = n
    end
  end
  for _, n in ipairs(order) do
    local b = box(n)
    local pick, hot = st.pick == n, st.hover == n
    local shown = layout.shown(n)
    local tag_kind, em = "plain", nil
    if not shown then
      rect("ghost-" .. n, Z, b.x, b.y, b.w, b.h, { r = 255, g = 255, b = 255 }, A(14))
      outline("o-" .. n, Z + 2, b, 1, { r = 255, g = 255, b = 255 }, A(hot and 190 or 92))
      tag_kind, em = pick and "pick" or "ghost", "hidden"
    else
      local bad = pick and #layout.overlaps(n) > 0
      if bad then
        outline("o-" .. n, Z + 2, b, 2, RED, A(255))
      elseif pick then
        outline("o-" .. n, Z + 2, b, 2, GOLD, A(255))
      else
        outline("o-" .. n, Z + 2, b, 1, { r = 255, g = 255, b = 255 }, A(hot and 235 or 160))
      end
      tag_kind = pick and "pick" or "plain"
    end
    local tp = tag_pic(NAME[n], em, tag_kind)
    local q, met = tag_place(b, tp.w, taken)
    taken[#taken + 1] = q
    use("tag-" .. n, met == 2 and Z + 34 or Z + 3, { cg = tp.cg, x = r(q.x), y = r(q.y), w = tp.w, h = tp.h,
      alpha = A(255) })
  end
  -- the picked piece: its anchor, its handle and the size while it changes
  local n = st.pick
  if n and layout.shown(n) then
    local px_, py_, fx, fy = anchor_points(n)
    rect("anc-f", Z + 4, fx - 3.5, fy - 3.5, 7, 7, MINT, A(255))
    rect("anc-p", Z + 4, px_ - 3.5, py_ - 3.5, 7, 7, MINT, A(255))
    rect("anc-p2", Z + 5, px_ - 1.5, py_ - 1.5, 3, 3, { r = 0, g = 0, b = 0 }, A(255))
    local hx, hy
    if d and d.kind == "size" then
      -- the outline at the size held, from the anchor
      local e = layout.get(n)
      e.size = layout.abs_size(n, d.rel)
      local bx, by, bw, bh = layout.box_in({ [n] = e }, n)
      outline("o-size", Z + 2, { x = bx, y = by, w = bw, h = bh }, 2, GOLD, A(200))
      local p = layout.ANCHOR[e.a]
      hx, hy = p[1] > 0.99 and bx or bx + bw, p[2] > 0.99 and by or by + bh
    else
      hx, hy = handle_of(n)
    end
    local hot_h = st.mx and abs(st.mx - hx) <= 8 and abs(st.my - hy) <= 8
    rect("h-b", Z + 6, hx - HANDLE / 2 - 2, hy - HANDLE / 2 - 2, HANDLE + 4, HANDLE + 4, { r = 0, g = 0, b = 0 }, A(255))
    rect("h-f", Z + 7, hx - HANDLE / 2, hy - HANDLE / 2, HANDLE, HANDLE,
      (hot_h or (d and d.kind == "size")) and { r = 255, g = 243, b = 192 } or GOLD, A(255))
    if (d and d.kind == "size") or (now - st.size_at < SIZE_TAG_MS and not moving) then
      local rel = d and d.kind == "size" and d.rel or layout.rel_size(n)
      local text = pct(rel)
      local sp = once("size:" .. text, function(cv)
        local w = r((cv:text_width(text, SIZE_ST) or 30) + 12)
        cv:fill(0, 0, w, 17, { r = 0, g = 0, b = 0, a = 255 })
        cv:fill(1, 1, w - 2, 15, rgba(GOLD, 255))
        cv:text(text, 0, 0, w, 17, SIZE_ST)
        return w, 17
      end)
      use("size-tag", Z + 8, { cg = sp.cg, x = clamp(hx + (hx > F.x + F.w - 60 and -sp.w - 6 or 8), F.x + 2, F.x + F.w - sp.w - 2),
        y = clamp(hy + (hy > F.y + F.h - 24 and -22 or 6), F.y + 2, F.y + F.h - 19), w = sp.w, h = sp.h, alpha = A(255) })
    end
  end
  -- the guides while a piece is dragged
  for i, g in ipairs(st.guides or {}) do
    local col = g.o and { r = 89, g = 215, b = 255 } or (g.label == "Centre" and GOLD or MINT)
    if g.axis == "x" then
      rect("g" .. i, Z + 9, g.at - 0.75, F.y, 1.5, F.h, col, 230)
    else
      rect("g" .. i, Z + 9, F.x, g.at - 0.75, F.w, 1.5, col, 230)
    end
    local lp = label_pic(g.label, TAG_ST, col)
    local lx = g.axis == "x" and clamp(g.at + 4, F.x + 2, F.x + F.w - lp.w - 2) or clamp(F.x + 6, F.x + 2, F.x + F.w - 90)
    local ly = g.axis == "x" and clamp(F.y + F.h - 30, F.y + 2, F.y + F.h - 16) or clamp(g.at + 3, F.y + 2, F.y + F.h - 16)
    use("gl" .. i, Z + 10, { cg = lp.cg, x = lx, y = ly, w = lp.w, h = lp.h, alpha = 255 })
  end
  -- the picked piece's bar
  if st.bar then
    local q = st.bar
    use("bar", Z + 20, { cg = bar_cg, x = r(q.x), y = r(q.y), w = BW, h = bar_h, alpha = A(255) })
    for _, b in ipairs(BAR_BTNS) do
      if st.hot == b.id then
        rect("bar-hot", Z + 21, q.x + 8 + b.x, q.y + 6 + b.y, b.w, b.h, { r = 255, g = 255, b = 255 }, 46)
      end
    end
  end
  -- the card
  local cp = card_pic(st.pad)
  local cb = card_box()
  local outside = moving and st.mx and not inside(st.mx, st.my, cb.x, cb.y, cb.w, cb.h)
  local ca = A(outside and 82 or 255)
  local slide = (1 - k) * -8
  use("card", Z + 30, { cg = cp.cg, x = r(cb.x), y = r(cb.y + slide), w = CW, h = CH, alpha = ca })
  local now_p = layout.preset_now()
  for i, p in ipairs(layout.PRESETS) do
    local ry = cb.y + 12 + PRESET_Y + (i - 1) * PRESET_H + slide
    if now_p == p.id then
      rect("pre-now", Z + 31, cb.x + 12, ry, IW, PRESET_H - 2, GOLD, r(ca * 70 / 255))
      local tp = once("tick", function(cv) tick(cv, 1, 1, MINT) return 18, 16 end)
      use("pre-tick", Z + 33, { cg = tp.cg, x = r(cb.x + 12 + IW - 20), y = r(ry + 4), w = tp.w, h = tp.h, alpha = ca })
    end
    if st.hot == "preset-" .. p.id then
      rect("pre-hot", Z + 32, cb.x + 12, ry, IW, PRESET_H - 2, { r = 255, g = 245, b = 100 }, r(ca * 48 / 255))
    end
  end
  if not now_p then
    local tp = once("custom", function(cv)
      cv:fill(0, 0, 50, 15, { r = 0, g = 0, b = 0, a = 255 })
      cv:text("Custom", 0, 0, 50, 15, CTAG_ST)
      return 50, 15
    end)
    use("custom", Z + 33, { cg = tp.cg, x = r(cb.x + 12 + IW - 50), y = r(cb.y + 13 + slide), w = 50, h = 15, alpha = ca })
  end
  for _, b in ipairs(CARD_BTNS) do
    local bp = card_button_pic(b, st.hot == b.id)
    use("cbtn-" .. b.id, Z + 33, { cg = bp.cg, x = r(cb.x + b.x), y = r(cb.y + BTN_Y + slide), w = b.w, h = 22, alpha = ca })
  end
end

local function agents_now()
  local want = {}
  local function add(id, label, x, y, w, h)
    local rc = { label = label, x = floor(x), y = floor(y), w = max(1, floor(w)), h = max(1, floor(h)) }
    local key = ("%d,%d,%d,%d,%s"):format(rc.x, rc.y, rc.w, rc.h, label)
    want[id] = true
    if st.agents[id] ~= key then
      local ok = pcall(agent.control, id, rc)
      if ok then
        st.agents[id] = key
      end
    end
  end
  for _, c in ipairs(controls()) do
    add("edit-" .. c.id, c.label or c.id, c.x, c.y, c.w, c.h)
  end
  for _, n in ipairs(ORDER) do
    local b = box(n)
    add("edit-piece-" .. n, NAME[n], b.x, b.y, b.w, b.h)
  end
  if st.pick and layout.shown(st.pick) then
    local hx, hy = handle_of(st.pick)
    add("edit-handle", "Size handle", hx - 5, hy - 5, 11, 11)
  end
  add("edit-card", "Edit layout", st.cx, st.cy, CW, 28)
  for id in pairs(st.agents) do
    if not want[id] then
      pcall(agent.control, id)
      st.agents[id] = nil
    end
  end
end

frame = function()
  if not st then
    return
  end
  local now = rq.time_ms()
  st.frames = st.frames + 1
  -- the map left, or the shape changed under it: shut, as it was kept
  if not (pcall(rq.dungeon.active) and rq.dungeon.active()) or layout.shape() ~= st.shape then
    E.stop()
    return
  end
  hud.capture_mouse()
  hud.block_keys()
  modal.set("edit")
  input_step(now)
  if not st then
    return
  end
  local _, _, left = input.mouse()
  if left then
    hud.block_game_input()
  end
  local okp, info = pcall(rq.pad.info)
  st.pad = okp and info and info.last == "pad" or false
  -- drawn again only when what it shows changed: the layout, the pick, the mouse, the card, a drag,
  -- the opening's fade and the size's tag
  local d = st.drag
  local sig = table.concat({ layout.version(), st.pick or "", st.hover or "", st.hot or "", d and d.kind or "",
    d and d.rel or "", d and tostring(d.moved) or "", st.mx or "", st.my or "", st.cx, st.cy, tostring(st.pad),
    #(st.guides or {}), now - st.opened_at < OPEN_MS and now or "", tostring(now - st.size_at < SIZE_TAG_MS) }, "|")
  if sig ~= st.sig then
    st.sig = sig
    st.used = {}
    draw(now)
    sweep()
    agents_now()
    st.draws = (st.draws or 0) + 1
  end
end

-- ---- For the Test Lab ----

function E.debug()
  if not st then
    return { open = false, closes = E.closes or 0, opens = E.opens or 0, last = E.last,
      after = after ~= nil }
  end
  local cb = card_box()
  return {
    open = true, shape = st.shape, pick = st.pick, hover = st.hover, hot = st.hot,
    drag = st.drag and st.drag.kind or nil, guides = #(st.guides or {}), changes = st.changes,
    card = { x = cb.x, y = cb.y, w = cb.w, h = cb.h }, bar = st.bar and { x = st.bar.x, y = st.bar.y, w = st.bar.w, h = st.bar.h },
    preset = layout.preset_now(), moves = st.moves or 0, key_moves = st.key_moves or 0, wheels = st.wheels or 0,
    clicks = st.clicks or 0, composed = st.composed, frames = st.frames, opens = E.opens or 0,
    pad = st.pad, warn = st.pick and layout.shown(st.pick) and #layout.overlaps(st.pick) > 0 or false,
    draws = st.draws or 0, closes = E.closes or 0, sprites = (function() local c = 0 for _ in pairs(st.spr) do c = c + 1 end return c end)(),
  }
end

-- One update's cost, in microseconds, over `n` updates in a row (the mouse still): for the Lab.
-- `drawn`: each one drawn again, as while a piece is dragged.
function E.bench(n, drawn)
  if not st then
    return 0
  end
  n = n or 1000
  local t0 = rq.time_ms()
  for _ = 1, n do
    if drawn then
      st.sig = nil
    end
    frame()
  end
  return (rq.time_ms() - t0) * 1000 / n
end

E.ORDER, E.NAME = ORDER, NAME
E.snap, E.zone_of = snap, zone_of

return E
