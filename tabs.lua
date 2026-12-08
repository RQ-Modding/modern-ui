-- Modern UI's mod buttons (0.14.0): the other mods' tabs on a quest's map as buttons in the menu
-- button's look, beside it, shown and hidden with the HUD.
--
-- How RQ MOD has them: a mod's tab on the map (rq.gamebutton's group "map", Loot Preview's and Return
-- Bonsai's) is a button of the game's own at the left edge of the map's panel, at 768, 129 and down.
-- With Modern UI the panel is clear and its 3D fills the screen, so the tab stood alone in the middle
-- of the view, also while the HUD was hidden. Since 2.88.0 rq.gamebutton.hide("map", true) keeps
-- those buttons made but hidden, and no agent's control; rq.gamebutton.groups()' "map" group lists
-- each entry with its label, icon, tip, whether it shows and is enabled, and its button's number
-- while it is made. The map's loop runs a button it is handed (T_Map::checkKey's answer) through
-- T_MapParts::exec, where RQ MOD runs the entry's on_click with the game's click sound, or the error
-- sound while it is not enabled, as a click on the tab does.
--
-- Modern UI's: a square button of the card's marble in its gold line, as the menu's, with the mod's
-- icon in it (greyed while the mod says it cannot be used now), a gold glow under the mouse and the
-- navy legend with the tab's name and tip beside it toward the frame's middle. Up to four, in a row
-- from the layout's box's outer end (by default left of the menu's button, the first entry nearest
-- it). A click hands the button's number to the map's loop. Agents find each as the game's tab was
-- named: the mod's id and the entry's, "loot-preview.previews".

local N = {}

local sprite, image, hud, input, agent = rq.sprite, rq.image, rq.hud, rq.input, rq.agent
local floor, max, min = math.floor, math.max, math.min

local pic = require("canvas")
local map = require("map")
local modal = require("modal")
local trans = require("trans")
local layout = require("layout")

local function yes(v)
  return v == true or v == 1
end

local function r(v)
  return floor(v + 0.5)
end

local function px(v)
  return r(v * 2) / 2
end

local function clamp01(v)
  return v < 0 and 0 or (v > 1 and 1 or v)
end

-- ---- Sizes, in design pixels (the screen's at 1024 by 768 at size 1); the pictures at twice that ----

local K = 2                                     -- composed pixels a design pixel: twice the size
local GK = 2                                    -- the glow's at every size
local SC = 1                                    -- the layout's size
local REST = 1                                  -- the opacity at rest
local HIDDEN = false                            -- hidden by the layout
local BOX, SIDE = nil, nil                      -- the layout's box and side at start, for the Lab
local LEFT = false                              -- the row in the frame's left half
local Z = 300                                   -- "cards", as the menu's
local BTN, GAP, MAX = 34, 6, 4                  -- the buttons, square, and the room between them
local LINE = 2                                  -- the card's double line, its 6 pixels drawn in 2
local GM = 12                                   -- room round a button for its glow
local ICON = 24                                 -- the icon's box in the button
local TIP_W, TIP_TAIL, TIP_TX, TIP_TW, TIP_TOP = 212, 10, 11, 191, 29.5
local TIP_SLIDE = 6

-- ---- Times, in ms ----

local FADE_MS = 200                             -- the buttons shown and hidden with the HUD
local TIP_WAIT, TIP_MS = 150, 120
local INPUT_MS = 250                            -- the map's loop took input this recently
local PICK_MS = 500                             -- a click waits this long for the map's loop
local READ_MS = 200                             -- the entries read this often

-- ---- Pictures ----

local KEY = "modern-ui:tabs-"
local GOLD = { r = 255, g = 214, b = 80 }
local TITLE_ST = { size = 13, bold = true }
local TEXT_ST = { size = 11.5, color = { r = 212, g = 226, b = 255 } }
local OFF_ST = { size = 11.5, color = { r = 255, g = 143, b = 134 } }

local glow_cg = nil
local composed = 0

-- A text cut into lines of `tw` between words, each line of the text on its own.
local function wrap(cv, text, tw, st_)
  local lines = {}
  for para in (text .. "\n"):gmatch("(.-)\n") do
    local line = nil
    for word in para:gmatch("%S+") do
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
  end
  return lines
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

-- A button: the card's marble in its line and the mod's icon in its middle, fitted to 24 by 24 at its
-- own proportions; greyed while the mod's entry is not enabled. Composed once for each icon, state
-- and size.
local faces = {}

local function face(icon, on)
  local key = ("%s%d-%s-%g"):format(KEY .. "btn-", icon, on and "on" or "off", K)
  local cg = faces[key]
  if cg then
    return cg
  end
  local cv = pic.new(0, 0, K)
  cv:part(10110, { 174, 12, 124, 124 }, LINE, LINE, BTN - 2 * LINE, BTN - 2 * LINE)
  thin_line(cv, 0, 0, BTN, BTN)
  local ok, w, h = pcall(hud.cg_size, icon)
  if ok and w and h and w > 0 and h > 0 then
    local s = min(ICON / w, ICON / h)
    local iw, ih = w * s, h * s
    cv:part(icon, nil, (BTN - iw) / 2, (BTN - ih) / 2, iw, ih, on and 255 or 110)
  end
  if not on then
    cv:fill(LINE, LINE, BTN - 2 * LINE, BTN - 2 * LINE, { r = 0, g = 0, b = 0, a = 90 })
  end
  cg = cv:make(key, BTN, BTN)
  faces[key] = cg
  composed = composed + 1
  return cg
end

-- The glow under the mouse, as the menu's button's (0 0 3px rgba(255, 214, 80, .9)), at K 2 at every
-- size, stretched.
local function glow()
  if glow_cg then
    return glow_cg
  end
  local layers = {}
  local b = BTN * GK
  pic.glow_rings(layers, GM * GK, GM * GK, b, b, { { color = GOLD, a = 0.9, sigma = 1.5 * GK } }, 1)
  glow_cg = image.compose(KEY .. "glow", layers, { w = (BTN + 2 * GM) * GK, h = (BTN + 2 * GM) * GK })
  composed = composed + 1
  return glow_cg
end

-- An entry's legend in the navy balloon: its name, its tip and, while it cannot be used, a line that
-- says so. Its tail toward the button: at the balloon's right, or with the row in the frame's left
-- half at its left. Kept by entry until its text, the size or the side changes.
local tips = {}

local function legend(e)
  local text = (e.tip or "") .. "|" .. tostring(e.enabled)
  local key = e.id .. "-" .. K .. (LEFT and "l" or "r")
  local c = tips[e.id]
  if c and c.text == text and c.key == key then
    return c
  end
  local cv = pic.new(0, 0, K)
  local lines = e.tip and wrap(cv, e.tip, TIP_TW, TEXT_ST) or {}
  local off = not e.enabled
  local h = 27 + 14 * (#lines + (off and 1 or 0)) + 8
  if #lines == 0 and not off then
    h = 33
  end
  local bx = LEFT and TIP_TAIL or 0
  cv:nine(pic.navy(), { 0, 0, 260, 80 }, { 14, 14, 14, 14 }, bx, 0, TIP_W, h, 1)
  cv:text(e.label or e.id, bx + TIP_TX, 8, TIP_TW, 16, TITLE_ST)
  for i, ln in ipairs(lines) do
    cv:text(ln, bx + TIP_TX, 27 + 14 * (i - 1), TIP_TW, 14, TEXT_ST)
  end
  if off then
    cv:text("Not now.", bx + TIP_TX, 27 + 14 * #lines, TIP_TW, 14, OFF_ST)
  end
  local ty = min(16, h - 19)
  for j = 0, 13 do
    if LEFT then
      cv:part(10297, { j, 43, 1, 19 }, j, ty, 1, 19)
    else
      cv:part(10297, { 13 - j, 43, 1, 19 }, TIP_W + TIP_TAIL - 14 + j, ty, 1, 19)
    end
  end
  local safe = e.id:gsub("[^%w%-]", "_")
  c = { text = text, key = key, h = h, ty = ty,
    cg = cv:make(KEY .. "tip-" .. safe .. "-" .. K .. (LEFT and "l" or "r"), TIP_W + TIP_TAIL, h) }
  tips[e.id] = c
  composed = composed + 1
  return c
end

-- ---- What the row shows ----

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
  local ok, v = pcall(rq.ain.global, "g_sMapParts", "m_bActive")
  return ok and yes(v)
end

-- The map's own parts on a quest's map (the result screen at a quest's end stays the game's).
local function mine()
  return on_map() and parts_active()
end

local function key_mode()
  local ok, v = pcall(rq.ain.global, "g_sMapParts", "m_bInputKey")
  return ok and yes(v)
end

local function new_sprite(z)
  return sprite.new({ cg = glow(), x = 0, y = 0, z = z, alpha = 0, show = false })
end

local function make_sprites()
  for _, s in pairs(st.s or {}) do
    if alive(s) then
      s:remove()
    end
  end
  st.s = { glow = new_sprite(Z + 20), tip = new_sprite(Z + 44) }
  for i = 1, MAX do
    st.s["btn" .. i] = new_sprite(Z + 21)
  end
  st.set = {}
end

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

-- The map's entries shown and made now, in their order, up to four. An entry's id is the mod's and
-- its own, "loot-preview.previews", as the game's tab was named for agents.
local function read_entries()
  st.reads = st.reads + 1
  local list = {}
  local ok, groups = pcall(rq.gamebutton.groups)
  if not ok then
    say_once("groups", "rq.gamebutton.groups: %s", tostring(groups))
    st.list = list
    return
  end
  for _, g in ipairs(groups) do
    if g.name == "map" then
      for _, e in ipairs(g.entries or {}) do
        if e.shown and e.placed and math.type(e.button) == "integer" then
          if #list < MAX then
            list[#list + 1] = { id = e.id, mod = e.mod, label = e.label, icon = e.icon, tip = e.tip,
              enabled = e.enabled == true, button = e.button }
          end
        end
      end
    end
  end
  st.list = list
end

-- The buttons' boxes: from the box's outer end toward the frame's middle.
local function rects()
  local x, y, w, h, s = layout.box("tabs")
  local bw, gap = BTN * s, GAP * s
  local out = {}
  for i = 1, MAX do
    local bx = LEFT and x + (i - 1) * (bw + gap) or x + w - i * bw - (i - 1) * gap
    out[i] = { x = px(bx), y = px(y), w = bw, h = bw }
  end
  return out
end

local function inside(mx, my, b)
  return mx >= b.x and mx < b.x + b.w and my >= b.y and my < b.y + b.h
end

local function hide_all()
  if st.s then
    for name in pairs(st.s) do
      hide(name)
    end
  end
  agents_set(nil)
end

local function frame()
  st.frames = st.frames + 1
  local now = rq.time_ms()
  local dt = now - (st.frame_at or now)
  st.frame_at = now
  if not mine() then
    if st.shown_on or next(st.agents) then
      hide_all()
      st.shown_on = false
    end
    st.show_k, st.tip_k, st.tip_held, st.rest_k = 0, 0, 0, 0
    st.hot, st.pending, st.read_at = nil, nil, 0
    return
  end
  -- made again when the game took them away (the title removes the mods' sprites)
  if not st.s or not alive(st.s.btn1) then
    make_sprites()
  end
  if now >= st.read_at then
    st.read_at = now + READ_MS
    read_entries()
  end
  local cut = trans.since(st.input_at)
  local hud_on = not cut and not modal.held() and rq.dungeon.exploring() and now - st.input_at <= INPUT_MS
  local want = hud_on and 1 or 0
  if cut then
    st.show_k = 0
  elseif st.show_k ~= want then
    st.show_k = want > st.show_k and min(1, st.show_k + dt / FADE_MS) or max(0, st.show_k - dt / FADE_MS)
  end
  local mk = clamp01(map.open_k() * 3)          -- the open area map hides them, as the menu's button
  local live = not HIDDEN and hud_on and st.show_k > 0.5 and mk < 0.9 and #st.list > 0
  -- the mouse: in the keys' mode it counts only once the player moves it
  local mx, my, _, _, lpress = input.mouse()
  if key_mode() then
    if not st.keys_on then
      st.keys_on, st.mouse_moved = true, false
    elseif st.mx and (mx ~= st.mx or my ~= st.my) then
      st.mouse_moved = true
    end
  else
    st.keys_on = false
  end
  st.mx, st.my = mx, my
  local counts = not st.keys_on or st.mouse_moved
  local R = st.rects
  local hot = nil
  if live and counts and not modal.busy() then
    for i = 1, #st.list do
      if inside(mx, my, R[i]) then
        hot = i
        break
      end
    end
  end
  if hot then
    hud.block_game_input()
    -- an agent's press holds Enter with the click: kept from the map while the button is under it
    if input.key(13) then
      hud.block_keys({ 13 })
    end
    if lpress and not modal.other_page() then
      local e = st.list[hot]
      st.pending = { button = e.button, id = e.id, at = now }
      st.clicks = st.clicks + 1
    end
  end
  if hot ~= st.hot then
    st.tip_held = 0
  end
  st.hot = hot
  if hot then
    st.tip_held = st.tip_held + dt
  else
    st.tip_held = 0
  end
  st.tip_k = clamp01((st.tip_held - TIP_WAIT) / TIP_MS)
  local rt = hot and 1 or 0
  if st.rest_k ~= rt then
    st.rest_k = hot and min(1, st.rest_k + dt / FADE_MS) or max(0, st.rest_k - dt / FADE_MS)
  end
  local ra = REST + (1 - REST) * st.rest_k
  local bk = HIDDEN and 0 or 1
  local ba0 = r(255 * st.show_k * (1 - mk) * bk)
  local ba = r(255 * st.show_k * (1 - mk) * ra * bk)
  local ta = r(255 * st.tip_k * st.show_k * (1 - mk) * ra * bk)
  -- the sprites, set only when what they show changed
  local sig = ("%d|%d|%s|%d"):format(ba, ta, tostring(hot), st.reads)
  if sig ~= st.sig then
    st.sig = sig
    st.shown_on = true
    for i = 1, MAX do
      local e = st.list[i]
      if e and ba > 0 then
        local b = R[i]
        put("btn" .. i, { cg = face(e.icon or 0, e.enabled), x = b.x, y = b.y, w = b.w, h = b.h, alpha = ba,
          show = true })
      else
        hide("btn" .. i)
      end
    end
    if hot and ba > 0 then
      local b, gm = R[hot], GM * SC
      put("glow", { cg = glow(), x = b.x - gm, y = b.y - gm, w = b.w + 2 * gm, h = b.h + 2 * gm, alpha = ba,
        show = true })
    else
      hide("glow")
    end
    if hot and ta > 0 then
      local c = legend(st.list[hot])
      local b = R[hot]
      local w, h = (TIP_W + TIP_TAIL) * SC, c.h * SC
      local slide = (1 - st.tip_k) * TIP_SLIDE * SC
      local x0 = LEFT and b.x + b.w + 2 * SC or b.x - (2 + TIP_TAIL + TIP_W) * SC
      local x, y = layout.clamp(x0, b.y + b.h / 2 - (c.ty + 9.5) * SC + 0.5, w, h - 1)
      put("tip", { cg = c.cg, x = px(LEFT and x - slide or x + slide), y = y - 0.5, w = w, h = h, alpha = ta,
        show = true })
    else
      hide("tip")
    end
  end
  -- agents: each button while the row shows, at any opacity at rest
  local list = nil
  if ba0 > 0 and live then
    list = {}
    for i, e in ipairs(st.list) do
      local b = R[i]
      list[#list + 1] = { id = e.id, label = e.label or e.id, rc = { b.x, b.y, b.w, b.h } }
    end
  end
  agents_set(list)
end

-- ---- On and off ----

local function place()
  local x, y, w, h, s = layout.box("tabs")
  local hs, vs = layout.side("tabs")
  BOX = { x = x, y = y, w = w, h = h, s = s }
  SIDE = { hs, vs }
  REST = layout.alpha("tabs")
  HIDDEN = not layout.shown("tabs")
  SC, K, LEFT = s, 2 * s, hs == "left"
end

---Starts the row: the game's tabs hidden while it runs, Modern UI's buttons in their place, by the
---layout.
function N.start()
  if st then
    return
  end
  place()
  st = {
    show_k = 0, tip_k = 0, tip_held = 0, rest_k = 0, input_at = -1e9, read_at = 0, list = {}, agents = {},
    frames = 0, reads = 0, clicks = 0, picks = 0, late = 0,
  }
  st.rects = rects()
  local ok, err = pcall(rq.gamebutton.hide, "map", true)
  if not ok then
    log("the game's map tabs not hidden: %s", tostring(err))
  end
  local hook = rq.ain.hook
  st.offs = {
    -- a click run by the map's own loop: its answer the tab's button, as a click on it gives
    hook("T_Map@checkKey", { after = function(h)
      local p = st and st.pending
      if not p then
        return
      end
      if rq.time_ms() - p.at > PICK_MS then
        st.pending = nil
        st.late = st.late + 1
        log("mod buttons: %s clicked, but the map's loop took no input for %d ms", p.id, rq.time_ms() - p.at)
        return
      end
      if math.type(h.result) == "integer" and h.result > 0 then
        return
      end
      h.result = p.button
      st.pending = nil
      st.picks = st.picks + 1
      st.picked = p.id
    end }),
    hook("T_Map@checkInput", { before = function()
      if st then
        st.input_at = rq.time_ms()
      end
    end }),
  }
  st.off_frame = rq.on_frame(frame)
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
  if st.s then
    for _, s in pairs(st.s) do
      if alive(s) then
        s:remove()
      end
    end
  end
  local ok, err = pcall(rq.gamebutton.hide, "map", false)
  if not ok then
    log("the game's map tabs given back: %s", tostring(err))
  end
  st = nil
end

-- ---- For the Test Lab ----

local function sprite_info(s)
  if not alive(s) then
    return nil
  end
  local g = s:get()
  return { x = g.x, y = g.y, w = g.w, h = g.h, shown = g.show, alpha = g.alpha, cg = g.cg, z = g.z }
end

function N.debug()
  if not st then
    return { on = false }
  end
  local out = {
    on = true, show_k = st.show_k, tip_k = st.tip_k, rest_k = st.rest_k, hot = st.hot, frames = st.frames,
    reads = st.reads, clicks = st.clicks, picks = st.picks, late = st.late, picked = st.picked,
    composed = composed, hidden = HIDDEN, rest = REST, rest_alpha = REST, left = LEFT, size = SC, box = BOX, side = SIDE,
    entries = {}, rects = st.rects, sprites = {}, agents = {},
  }
  for i, e in ipairs(st.list) do
    out.entries[i] = { id = e.id, label = e.label, icon = e.icon, tip = e.tip,
      enabled = e.enabled, button = e.button }
  end
  if st.s then
    for name, s in pairs(st.s) do
      out.sprites[name] = sprite_info(s)
    end
  end
  for id, v in pairs(st.agents) do
    out.agents[id] = v
  end
  return out
end

return N
