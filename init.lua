-- Modern UI: a modern exploration HUD on a quest's map.
--
-- 0.1.0 is the frame, the prototype's first step: the map's 3D drawn over the whole screen and the
-- panel's picture made clear. 0.2.0 puts the party's cards in the place of the game's (cards.lua).
-- 0.3.0 hangs the quest's drawer from the top of the screen in the place of the panel's quest part
-- and the area's name (drawer.lua). 0.4.0 puts the PARTY tab at the screen's left edge in the place
-- of the panel's buttons, the reinforcements' count and the quest storage's mark (party.lua). 0.5.0
-- puts the area map at the screen's top right in the place of the panel's AREA DISPLAY, area map,
-- camera bar and LOCKED (map.lua). 0.6.0 puts the encounter bar at the screen's top left in the place
-- of the game's (encounter.lua). 0.7.0 puts the Magnum on a thin bar at the screen's right edge in
-- the place of the game's Magnum gauge (magnum.lua). 0.8.0 puts the menu, a button at the screen's
-- top right, in the place of the game's footer (menu.lua): it opens a card with SYSTEM's rows
-- (Suspend Save, Load, Config, Backlog, Network, Mods, Title Screen, Exit Game), the Vault and
-- Trivia, the money, charisma, donations and the world; Esc opens and closes it, and the gold
-- picked up flies to its button. 0.9.0 names the area map's areas by their squares, as players do
-- (A1 to D4), shortens Abandon's legend and gives a skill's name in a card's panel the room its row
-- has.
-- The game's other pieces stay where they were until the steps that replace them, so the game plays
-- at every step. On a quest's map only; every other screen stays the game's.
--
-- How the game makes its map's screen (its code, read for this):
-- * CMapMode::Clear sets g_sMapMode's view to 8, 8, 800, 600, and CMapMode::Create makes the 3D
--   plugin, its viewport and its projection from it, right after a Release that clears it: an
--   after hook on Clear makes each map full screen. A map already made gets its viewport and its
--   projection again when the setting changes on it.
-- * T_Player::checkMouse takes the mouse only inside its m_rcCheck (8, 8, 800, 600, from
--   T_Player::clearFlag).
-- * CPlayer walks toward the mouse's direction from its own view's middle (408, 308), as the arrows
--   and RQ MOD's pad give it points round that middle: its view stays, and the mouse's point (the
--   start from T_Player@checkDown, the rest from @checkClick, the two calls that pass the mouse) is
--   moved from the screen into it. A walk to a clicked point picks the floor through the plugin's
--   viewport, so it follows. Leaving the keys' mode (Space) puts the mouse on 408, 308
--   (T_MapParts::changeInputKey): the screen's middle instead.
-- * The wheel zooms only inside g_sMapParts.m_rcCheckWheel (8, 8, 807, 607).
-- * T_Map::setColor lays a map's colour as a sprite of 800 x 600 at 8, 8.
-- * The panel's picture is g_sMapParts.m_spBase (CG 11301). T_MapParts::getShow is its show, which
--   the game and RQ MOD's map tabs read, so it is made clear (blend rate 0), never hidden. Only the
--   map's own parts: the result screen at a quest's end makes them again, inactive, over its own
--   picture, and stays the game's.
--
-- Its hooks stand only while it is on, so off it costs nothing.

local M = {}
local started = rq.time_ms()   -- the mod's own start, for the Lab's costs (M.load_ms)

-- The map's 3D view: the whole screen, and the game's own.
local SCREEN = { x = 0, y = 0, w = 1024, h = 768 }
local GAME = { x = 8, y = 8, w = 800, h = 600 }

local ain = rq.ain
local cards = require("cards")
local drawer = require("drawer")
local party = require("party")
local map = require("map")
local encounter = require("encounter")
local magnum = require("magnum")
local menu = require("menu")
local trans = require("trans")
local required_at = rq.time_ms()

local settings = rq.config.settings({
  title = "Modern UI",
  rows = {
    { kind = "checkbox", key = "on", label = "Modern UI on a quest's map", default = true,
      note = "Off: the game's own map screen, from the next area or at once on a map." },
  },
})

local function yes(v)
  return v == true or v == 1
end

local function on_map()
  local ok, active = pcall(rq.dungeon.active)
  return ok and active == true
end

-- ---- The game's view, boxes and pictures ----

-- g_sMapMode's view, which CMapMode::Create reads.
local function set_view(v)
  ain.set_global("g_sMapMode", "m_nViewX", v.x)
  ain.set_global("g_sMapMode", "m_nViewY", v.y)
  ain.set_global("g_sMapMode", "m_nViewWidth", v.w)
  ain.set_global("g_sMapMode", "m_nViewHeight", v.h)
end

-- A map already made: its viewport and projection again, as CMapMode::Create sets them. The
-- engine sizes the 3D sprite and its buffers again; the projection depends on the aspect only.
local function view_now(v)
  set_view(v)
  if not yes(ain.method({ "g_sMapMode" }, "CMapMode@IsCreated")) then
    return
  end
  local plugin = { "g_sMapMode", "m_Plugin" }
  ain.method(plugin, "CReignPlugin@SetViewport", v.x, v.y, v.w, v.h)
  ain.method({ "g_sMapMode" }, "CMapMode@InitProjection", v.w, v.h)
  local function p(field)
    return ain.global("g_sMapMode", "m_Projection", field)
  end
  ain.method(plugin, "CReignPlugin@SetProjection", p("fWidth"), p("fHeight"), p("fNear"), p("fFar"),
    p("fDeg"))
end

-- Where the mouse can walk the party.
local function walk_box(v)
  ain.method({ "g_sPlayerX", "m_rcCheck" }, "T_Rect@set", v.x, v.y, v.w, v.h)
end

-- Where the wheel zooms the camera.
local function wheel_box(v)
  ain.method({ "g_sMapParts", "m_rcCheckWheel" }, "T_Rect@set2", v.x, v.y, v.x + v.w - 1,
    v.y + v.h - 1)
end

-- The panel's picture clear (or back).
-- The map's own parts: マップ部品_作成's bActive, which T_MapParts keeps. The result screen at a
-- quest's end makes them again, inactive, over its own picture (CG 10350 at 8, 8; T_ResultBack), and
-- stays the game's.
local function parts_active()
  local ok, v = pcall(ain.global, "g_sMapParts", "m_bActive")
  return ok and yes(v)
end

local function panel(clear)
  local base = { "g_sMapParts", "m_spBase" }
  if yes(ain.method(base, "T_Sprite@isCreated")) then
    ain.method(base, "T_Sprite@setBlendRate", clear and 0 or 255)
  end
end

-- A map's colour: its size in T_Map::setColor's code, its place after it.
local function colour_size(v)
  local from = v == SCREEN and GAME or SCREEN
  local w = ain.patch_int("T_Map@setColor", from.w, v.w)
  local h = ain.patch_int("T_Map@setColor", from.h, v.h)
  if w ~= 2 or h ~= 2 then
    rq.log(("modern-ui: T_Map@setColor's size changed in %d and %d places (2 and 2 expected)"):format(w, h))
  end
end

local function colour_place(v)
  local sp = { "g_sMap", "m_spColor" }
  if yes(ain.method(sp, "T_Sprite@isCreated")) then
    ain.method(sp, "T_Sprite@setPos", v.x, v.y)
  end
end

-- The mouse's point from the screen into CPlayer's view, for the mouse's walk only: T_Player's
-- checkDown starts it with ３Ｄキャラ_マウス移動開始 and its checkClick goes on with
-- ３Ｄキャラ_マウス移動中, each the one call of the other. The arrows' points and the engine's pad's
-- (its after hooks on checkDownArrow and checkClickArrow) come from elsewhere, round the game's own
-- middle, and are left as they are.
local function into_view(caller)
  return function(h)
    if ain.stack(2)[2] ~= caller then
      return
    end
    local x, y = h.args[1], h.args[2]
    if math.type(x) ~= "integer" or math.type(y) ~= "integer" then
      return
    end
    h.args[1] = GAME.x + (x - SCREEN.x) * GAME.w // SCREEN.w
    h.args[2] = GAME.y + (y - SCREEN.y) * GAME.h // SCREEN.h
  end
end

-- Leaving the keys' mode (Space on the map, T_MapParts::changeInputKey) puts the mouse on the game's
-- view's middle, 408, 308, where a click walks nowhere: the screen's middle now. The hook runs only for
-- that point (checked in C), and moves it only for that caller.
local function park_mouse(h)
  if ain.stack(2)[2] == "T_MapParts@changeInputKey" then
    h.args[1] = SCREEN.x + SCREEN.w // 2
    h.args[2] = SCREEN.y + SCREEN.h // 2
  end
end

-- ---- On and off ----

local offs = nil      -- the hooks' removers while on
local override = nil  -- a session's value (the Test Lab's); nil: the player's setting

local function wanted()
  if override ~= nil then
    return override
  end
  return settings.get("on") == true
end

local function apply()
  if offs then
    return
  end
  local hook = ain.hook
  offs = {
    hook("CMapMode@Clear", { after = function() set_view(SCREEN) end }),
    hook("T_Player@clearFlag", { after = function() walk_box(SCREEN) end }),
    hook("マップ部品_作成", { after = function()
      if parts_active() then
        panel(true)
        wheel_box(SCREEN)
      end
    end }),
    hook("T_MapParts@delete", { after = function() wheel_box(GAME) end }),
    hook("T_Map@setColor", { after = function() colour_place(SCREEN) end }),
    hook("３Ｄキャラ_マウス移動開始", { before = into_view("T_Player@checkDown") }),
    hook("３Ｄキャラ_マウス移動中", { before = into_view("T_Player@checkClick") }),
    hook("マウス_位置設定", { before = park_mouse, only = { [1] = 408, [2] = 308 } }),
  }
  colour_size(SCREEN)
  if on_map() and parts_active() then
    view_now(SCREEN)
    walk_box(SCREEN)
    panel(true)
    wheel_box(SCREEN)
  end
  trans.start()
  cards.start()
  drawer.start({ screen = SCREEN, game = GAME })
  party.start()
  map.start()
  encounter.start()
  magnum.start()
  menu.start({ screen = SCREEN, game = GAME })
  rq.log("modern-ui: on")
end

local function unapply()
  if not offs then
    return
  end
  for _, off in ipairs(offs) do
    off()
  end
  offs = nil
  cards.stop()
  drawer.stop()
  party.stop()
  map.stop()
  encounter.stop()
  magnum.stop()
  menu.stop()
  trans.stop()
  colour_size(GAME)
  if on_map() then
    view_now(GAME)
    walk_box(GAME)
    panel(false)
    wheel_box(GAME)
  end
  rq.log("modern-ui: off")
end

local function sync()
  if wanted() then
    apply()
  else
    unapply()
  end
end

settings.on_change(function(key)
  if key == "on" then
    sync()
  end
end)

local sync_at = rq.time_ms()
sync()
local synced_at = rq.time_ms()

-- ---- For the Test Lab and agents ----

---Turns Modern UI on or off. With `save == false` only for this session (the Test Lab's switch),
---the player's setting untouched; `set_enabled(nil, false)` gives the setting back.
function M.set_enabled(on, save)
  if save == false then
    if on == nil then
      override = nil
    else
      override = on and true or false
    end
  else
    override = nil
    settings.set("on", on and true or false)
  end
  sync()
end

---Whether it is wanted on (the session's value, else the player's setting).
function M.enabled()
  return wanted()
end

---Whether its hooks stand now.
function M.active()
  return offs ~= nil
end

M.SCREEN, M.GAME = SCREEN, GAME
M.settings = settings
M.cards = cards
M.drawer = drawer
M.party = party
M.map = map
M.encounter = encounter
M.magnum = magnum
M.menu = menu
M.modal = require("modal")
M.trans = trans
M.load_ms = rq.time_ms() - started
-- its parts: the pieces' files read, the settings, the hooks placed and the pieces started
M.load_parts = { requires = required_at - started, settings = sync_at - required_at,
  sync = synced_at - sync_at }

return M
