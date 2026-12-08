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
-- has. 0.10.0 moves a member by dragging its card, or by the keys, as the game's cards do. 0.11.0
-- reads each piece's place, size and opacity from a layout (layout.lua): a piece the layout hides is
-- not started, and a piece whose entry changes is started again. 0.12.0 fills a window wider than
-- 4:3 while exploring (RQ MOD's wide frame, rq.ui.set_wide): the map's 3D across the window's whole
-- width and the pieces at its edges, by the wide layout; fights, scenes and every other screen stay
-- 4:3, their bands fading to black.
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
local balloon = require("balloon")
local bands = require("bands")
local drawer = require("drawer")
local party = require("party")
local map = require("map")
local encounter = require("encounter")
local magnum = require("magnum")
local menu = require("menu")
local tabs = require("tabs")
local trans = require("trans")
local layout = require("layout")
local edit = require("edit")
local modal = require("modal")
local required_at = rq.time_ms()

-- The pieces in the order they start, each with what its start takes.
local PIECES = {
  { name = "cards", mod = cards },
  { name = "balloon", mod = balloon },
  { name = "drawer", mod = drawer, opts = true },
  { name = "party", mod = party },
  { name = "map", mod = map },
  { name = "encounter", mod = encounter },
  { name = "magnum", mod = magnum },
  { name = "menu", mod = menu, opts = true },
  { name = "tabs", mod = tabs },
}

local page_draw = nil  -- the page's Reset and Edit layout buttons, below

-- Each note one line and the buttons in one row, so the page stays within Config's box (it ends at
-- y 668, over Return to game; the page does not scroll).
local settings = rq.config.settings({
  title = "Modern UI",
  reset = false,
  rows = {
    { kind = "checkbox", key = "on", label = "Modern UI on a quest's map", default = true,
      note = "Off: the game's own map screen, from the next area or at once on a map." },
    { kind = "checkbox", key = "wide", label = "Wide exploration", default = true,
      note = "On a window wider than 4:3, with Drawn at the Window's Size at Everything, the map fills it." },
    { kind = "checkbox", key = "wide_fights", label = "Wide fights", default = true,
      note = "On the same window, a fight's 3D fills its width too, with the game's bricks under it." },
    { kind = "checkbox", key = "borders", label = "Bricks at the sides", default = true,
      note = "On the same window, the game's bricks beside the title, the town, the menus and the scenes." },
    { kind = "label", dim = true, text = "Move, size or hide the HUD's pieces with Edit layout, here or in the map's menu." },
    { kind = "label", dim = true, text = "Each window shape keeps its own layout." },
  },
  draw = function(ui, box)
    if page_draw then
      page_draw(ui, box)
    end
  end,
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
-- middle, and are left as they are. CPlayer::CalcMoveVec walks the way from its view's middle and
-- stands still for a point outside its view, so a point in a wide frame's band (0.12.0) is drawn in
-- toward the middle, the way kept, until it is inside.
local function into_view(caller)
  return function(h)
    if ain.stack(2)[2] ~= caller then
      return
    end
    local x, y = h.args[1], h.args[2]
    if math.type(x) ~= "integer" or math.type(y) ~= "integer" then
      return
    end
    local cx, cy = GAME.x + GAME.w / 2, GAME.y + GAME.h / 2
    local dx = (x - SCREEN.x) * GAME.w / SCREEN.w + GAME.x - cx
    local dy = (y - SCREEN.y) * GAME.h / SCREEN.h + GAME.y - cy
    local k = math.min(1, (GAME.w / 2 - 1) / math.max(math.abs(dx), 1e-9),
      (GAME.h / 2 - 1) / math.max(math.abs(dy), 1e-9))
    h.args[1] = math.floor(cx + dx * k)
    h.args[2] = math.floor(cy + dy * k)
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

local offs = nil      -- the hooks' removers while on

-- ---- The wide frame (0.12.0) ----
-- On a window wider than 4:3, with "Drawn at the Window's Size" at Everything, RQ MOD draws the frame
-- across the window's whole width while a mod asks (rq.ui.set_wide): the map's 3D, drawn over the
-- whole screen here, sees past the sides of the game's view, and the pieces stand at the frame's
-- edges by the wide layout. It is asked only while the player explores, and under the map's own
-- messages and dialogs; it is let go in a fight (the map's 3D suspended), in the vault and the status
-- page opened from the map (the footer's mode), when a picture of the game covers the map (a scene,
-- Config, the save screens) and off the map, where the bands fade to black. The map's colour, laid over its 3D across the game's width, is widened with it.

local WIDE_FADE = 250   -- the bands fade to black over this when it is let go, in ms
local WALLS_FADE = 2000 -- the bricks' (kind "screen"): the game's fades between screens dim them only
local MAX_ASPECT = 2.4  -- RQ MOD's default: the frame at most this wide for its height
local LOOK_MS = 200     -- off the walk, what is over the map is looked at this often
local PLAN_MS = 500     -- while the frame is not shown, the one the window gives read this often

local wide = { asked = false, tint = nil, tint_read = false, look_at = 0, covered = false,
  plan_at = 0, pl = nil, pr = nil, l = nil, r = nil, scene_at = 0, fight = false,
  kind = nil, cover_cg = nil, store_at = 0, storage = false }
local wide_override = nil  -- a session's value (the Test Lab's); nil: the player's setting
local option_override = {} -- the same for "wide_fights" and "borders" (0.14.0)

local function option(key)
  local v = option_override[key]
  if v ~= nil then
    return v
  end
  return settings.get(key) ~= false
end

local function wide_on()
  if wide_override ~= nil then
    return wide_override
  end
  return settings.get("wide") ~= false
end

-- A T_Sprite's number while it is made, else nil.
local function sprite_no(path)
  local ok, made = pcall(ain.method, path, "T_Sprite@isCreated")
  if not (ok and yes(made)) then
    return nil
  end
  local ok2, no = pcall(ain.global, path[1], path[2], "m_nSpNo")
  return ok2 and math.type(no) == "integer" and no > 0 and no or nil
end

-- Whether the map is out of sight: its 3D suspended (a fight) or not drawn, or a picture of the game
-- over it as large as the screen (the panel's own picture and the map's colour aside).
local function map_covered()
  local ok, sp = pcall(ain.global, "g_sMapMode", "m_Plugin", "m_sp")
  if not ok or math.type(sp) ~= "integer" then
    return true
  end
  local ok2, held = pcall(ain.method, { "g_sMapMode", "m_Plugin" }, "CReignPlugin@IsSuspend")
  if ok2 and yes(held) then
    return true
  end
  local base = sprite_no({ "g_sMapParts", "m_spBase" })
  local seen = false
  for _, row in ipairs(rq.sprite.scene()) do
    if not seen then
      seen = row.kind == "sprite" and row.no == sp
    elseif (row.kind == "part" or row.kind == "sprite" and row.no ~= base and row.no ~= wide.tint)
        and row.x <= 8 and row.y <= 8 and row.x + row.w >= 1016 and row.y + row.h >= 600 then
      return true, row.kind == "sprite" and row.cg or nil
    end
  end
  return not seen
end

-- The quest storage screen over the map (Abandon's question, or the storage alone): its leaves go on
-- into the bands (0.14.0). Found by rq.ui.quest_storage, and by its CG where it covers the map.
local STORAGE = { [11319] = true, [11320] = true }

-- A fight shown: the fight's 3D made and not suspended (CBattleMode keeps its plugin between fights,
-- suspended).
local function fight_shown()
  local ok, made = pcall(ain.method, { "g_sBattleMode" }, "CBattleMode@IsCreated")
  if not (ok and yes(made)) then
    return false
  end
  local ok2, held = pcall(ain.method, { "g_sBattleMode", "m_Plugin" }, "CReignPlugin@IsSuspend")
  return ok2 and not yes(held)
end

-- The vault (18) and the status page (19) opened from the map set the footer's mode (C_StoreItem,
-- C_Status), and the map reads as walked under them: rq.dungeon.exploring() is true in the vault,
-- whose picture covers only the screen's right half.
local function footer_away()
  local ok, m = pcall(ain.global, "g_sSystemBar", "m_nMode")
  return ok and (m == 18 or m == 19)
end

-- What the frame is asked for (0.14.0): "map" while exploring and under the map's own messages and
-- dialogs, "storage" under the quest storage screen, "fight" and "result" (a fight's result screen)
-- with Wide fights, "screen" with Bricks at the sides on every other screen (the title, the town, the
-- menus, the scenes, a fight with Wide fights off, the vault and a picture over the map), nil for
-- none (the map with Wide exploration off). A fight is looked at every LOOK_MS.
local function wide_want()
  if not offs then
    return nil
  end
  local now = rq.time_ms()
  if now >= wide.scene_at then
    wide.scene_at = now + LOOK_MS
    wide.fight = fight_shown()
    wide.fight_tint = wide.fight and sprite_no({ "g_sBattleBackground", "m_spColor" }) or nil
    -- the result screen after a win (T_BattleResult, CG 10300 at 0, 0), over the fight's field
    wide.result = wide.fight and sprite_no({ "g_sBattleResult", "m_spBase" }) ~= nil
  end
  local walls = option("borders") and "screen" or nil
  if wide.fight then
    if option("wide_fights") then
      return wide.result and "result" or "fight"
    end
    return walls
  end
  if not on_map() or not parts_active() then
    return walls
  end
  local explore = wide_on()
  if footer_away() then
    wide.covered, wide.look_at = true, 0
    return walls
  end
  -- the quest storage window over the map (the map reads as explored under it)
  if now >= wide.store_at then
    wide.store_at = now + LOOK_MS
    local ok, qs = pcall(rq.ui.quest_storage)
    wide.storage = ok and qs ~= nil
  end
  if wide.storage then
    return explore and "storage" or walls
  end
  if rq.dungeon.exploring() then
    wide.covered, wide.look_at, wide.cover_cg = false, 0, nil
    return explore and "map" or nil
  end
  if now >= wide.look_at then
    wide.look_at = now + LOOK_MS
    wide.covered, wide.cover_cg = map_covered()
  end
  if wide.covered then
    return (explore and STORAGE[wide.cover_cg]) and "storage" or walls
  end
  return explore and "map" or nil
end

local function wide_ask(kind)
  local want = kind ~= nil
  if want and not wide.tint_read then
    wide.tint, wide.tint_read = sprite_no({ "g_sMap", "m_spColor" }), true
    wide.asked = nil  -- asked again with it
  end
  -- the map's balloon drawn through the bands where its card stands (0.14.0): asked again when its
  -- sprites change
  local free, fv = nil, 0
  if kind == "map" then
    free, fv = balloon.sprites()
  end
  -- the map's colour widened on the map and under its storage screen, a fight background's colour
  -- (g_sBattleBackground's m_spColor, laid over the fight's 3D) in a fight
  local tint = nil
  if kind == "map" or kind == "storage" then
    tint = wide.tint
  elseif kind == "fight" or kind == "result" then
    tint = wide.fight_tint
  end
  if want == wide.asked and kind == wide.kind and (not want or fv == wide.free_v and tint == wide.tint_asked) then
    return
  end
  wide.asked, wide.kind, wide.free_v, wide.tint_asked = want, kind, fv, tint
  if want then
    rq.ui.set_wide(true, { fade = kind == "screen" and WALLS_FADE or WIDE_FADE, stretch = tint and { tint } or nil,
      free = free and #free > 0 and free or nil })
  else
    rq.ui.set_wide(false, { fade = WIDE_FADE })
  end
end

-- The bands RQ MOD's wide frame has for this window, as it plans them, in game units; nil when the
-- window gives none (not wider than 4:3, or HD mode not at Everything).
local function planned()
  local w = rq.ui.window()
  local v = w.view
  if not w.hd or not v or v.y ~= 0 or v.w <= 0 then
    return nil
  end
  local room_l, room_r = v.x, w.pixels_w - v.x - v.w
  if room_l < 1 or room_r < 1 then
    return nil
  end
  local extra = math.floor(MAX_ASPECT * v.h) - v.w
  local l, r = room_l, room_r
  if l + r > extra then
    l = math.min(room_l, extra // 2)
    r = math.min(room_r, extra - l)
    l = math.min(room_l, extra - r)
  end
  if l < 1 or r < 1 then
    return nil
  end
  return l * 1024 / v.w, r * 1024 / v.w
end

local function round3(v)
  return v and math.floor(v * 1000 + 0.5) / 1000
end

-- The frame's bands: the frame shown, else (let go, or a transition) the one the window would give,
-- so the pieces keep their wide places through a fight; nil at 4:3, and with "Wide exploration" off
-- (the pieces then stay in the game's picture, also when another mod asks for the frame).
local function frame_bands()
  if not wide_on() then
    return nil
  end
  local w = rq.ui.wide()
  if w.shown then
    return round3(w.left), round3(w.right)
  end
  if w.why == "not asked" or w.why == "a transition" then
    local now = rq.time_ms()
    if now >= wide.plan_at then
      wide.plan_at = now + PLAN_MS
      local l, r = planned()
      wide.pl, wide.pr = round3(l), round3(r)
    end
    return wide.pl, wide.pr
  end
  return nil
end

-- The frame F as a box of whole game units, for the game's walk and wheel boxes.
local function frame_box()
  local x, y, w, h = layout.frame()
  local x0 = math.floor(x)
  return { x = x0, y = math.floor(y), w = math.ceil(x + w) - x0, h = math.ceil(h) }
end

local function wide_update()
  local kind = wide_want()
  wide_ask(kind)
  -- the bands' bricks or leaves while the frame shows (0.14.0)
  if kind == "fight" or kind == "result" or kind == "screen" or kind == "storage" then
    local w = rq.ui.wide()
    if w.shown then
      bands.show(kind, w.left, w.right)
    else
      bands.show(nil)
    end
  else
    bands.show(nil)
  end
  local l, r = frame_bands()
  if l == wide.l and r == wide.r then
    return
  end
  wide.l, wide.r = l, r
  if l then
    layout.set_frame(-l, 0, 1024 + l + r, 768, "wide")
  else
    layout.set_frame(0, 0, 1024, 768, "43")
  end
  if on_map() and parts_active() then
    walk_box(frame_box())
    wheel_box(frame_box())
  end
end

-- ---- On and off ----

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
  -- The frame first, while no piece runs: they start at their places for the window's shape.
  wide.tint_read, wide.asked, wide.l, wide.r, wide.plan_at = false, false, nil, nil, 0
  wide.kind, wide.scene_at, wide.fight, wide.result = nil, 0, false, false
  wide.store_at, wide.storage = 0, false
  bands.start()
  local ok, l, r = pcall(planned)
  if ok and l and wide_on() then
    wide.l, wide.r = round3(l), round3(r)
    layout.set_frame(-wide.l, 0, 1024 + wide.l + wide.r, 768, "wide")
  else
    layout.set_frame(0, 0, 1024, 768, "43")
  end
  local hook = ain.hook
  offs = {
    hook("CMapMode@Clear", { after = function() set_view(SCREEN) end }),
    hook("T_Player@clearFlag", { after = function() walk_box(frame_box()) end }),
    hook("マップ部品_作成", { after = function()
      wide.tint_read = false
      if parts_active() then
        panel(true)
        wheel_box(frame_box())
      end
    end }),
    hook("T_MapParts@delete", { after = function() wheel_box(GAME) end }),
    hook("T_Map@setColor", { after = function()
      colour_place(SCREEN)
      wide.tint_read = false
    end }),
    hook("３Ｄキャラ_マウス移動開始", { before = into_view("T_Player@checkDown") }),
    hook("３Ｄキャラ_マウス移動中", { before = into_view("T_Player@checkClick") }),
    hook("マウス_位置設定", { before = park_mouse, only = { [1] = 408, [2] = 308 } }),
    rq.on_frame(wide_update),
  }
  colour_size(SCREEN)
  if on_map() and parts_active() then
    view_now(SCREEN)
    walk_box(frame_box())
    panel(true)
    wheel_box(frame_box())
  end
  trans.start()
  -- a piece the layout hides starts too: it keeps the game's own part hidden and draws nothing
  for _, p in ipairs(PIECES) do
    p.mod.start(p.opts and { screen = SCREEN, game = GAME } or nil)
  end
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
  edit.stop()
  for _, p in ipairs(PIECES) do
    p.mod.stop()
  end
  trans.stop()
  bands.stop()
  if wide.asked then
    rq.ui.set_wide(false, { fade = WIDE_FADE })
  end
  wide.asked, wide.l, wide.r, wide.kind = false, nil, nil, nil
  layout.set_frame(0, 0, 1024, 768, "43")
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

-- The page's Edit layout: from Config opened on a quest's map, the edit mode opens once Config shuts
-- and the map is walked again.
local edit_asked = false

page_draw = function(ui)
  local can = offs ~= nil and on_map()
  ui.space(0, 4)
  ui.row({ gap = 12, h = 40, align = "center" }, function()
    if ui.button("Reset", { id = "reset", tip = "Puts every setting on this page back to its default." }) then
      settings.reset()
    end
    if ui.button("Edit layout", { id = "modern-ui-edit-layout", disabled = not can }) and can then
      edit_asked = true
      rq.log("modern-ui: the edit mode asked for from Config")
    end
    local text = not can and "Open Config from a quest's map to use it."
      or edit_asked and "It opens when you close Config." or "Opens on the map when you close Config."
    ui.label(text, { dim = true })
  end)
end

local function asked_frame()
  if not edit_asked then
    return
  end
  if not offs or not on_map() then
    edit_asked = false
    return
  end
  local ok, open = pcall(rq.config.is_open)
  if (ok and open) or not parts_active() or footer_away() or modal.owner ~= nil or not rq.dungeon.exploring() then
    return
  end
  edit_asked = false
  edit.open()
end
rq.on_frame(asked_frame)

-- A layout's change while on: each piece it names stopped and started again, hidden or not.
layout.on_change(function(names)
  if not offs then
    return
  end
  for _, p in ipairs(PIECES) do
    if names[p.name] then
      p.mod.stop()
      p.mod.start(p.opts and { screen = SCREEN, game = GAME } or nil)
    end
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

---Turns the wide frame's ask on or off, as `set_enabled` does Modern UI (`save == false`: this
---session only; `set_wide_enabled(nil, false)` gives the setting back).
function M.set_wide_enabled(on, save)
  if save == false then
    wide_override = on
  else
    wide_override = nil
    settings.set("wide", on and true or false)
  end
end

---Turns "Wide fights" or "Bricks at the sides" on or off for this session (the Test Lab's
---switch), the player's setting untouched; nil gives the setting back. `key` "wide_fights" or
---"borders" (0.14.0).
function M.set_option(key, on)
  option_override[key] = on
end

---The wide frame as Modern UI sees it: whether it asks, the bands its frame has (nil at 4:3) and
---whether the map is out of sight.
function M.wide()
  return { asked = wide.asked == true, left = wide.l, right = wide.r, covered = wide.covered,
    tint = wide.tint, on = wide_on(), kind = wide.kind, fight = wide.fight, result = wide.result,
    cover_cg = wide.cover_cg, fight_tint = wide.fight_tint, tint_asked = wide.tint_asked,
    fights_on = option("wide_fights"), borders_on = option("borders") }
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
M.wide_update = wide_update   -- for the Test Lab's costs
M.settings = settings
M.cards = cards
M.balloon = balloon
M.bands = bands
M.drawer = drawer
M.party = party
M.map = map
M.encounter = encounter
M.magnum = magnum
M.menu = menu
M.tabs = tabs
M.modal = require("modal")
M.trans = trans
M.layout = layout
M.edit = edit
M.load_ms = rq.time_ms() - started
-- its parts: the pieces' files read, the settings, the hooks placed and the pieces started
M.load_parts = { requires = required_at - started, settings = sync_at - required_at,
  sync = synced_at - sync_at }

return M
