-- Modern UI's balloon (0.14.0): a party member's line on a quest's map comes out of its card's
-- portrait.
--
-- How the game has it (its code, read for this): 迷宮台詞_表示 → T_MapMessage::show →
-- showFrame(chara, type, text) reads the game's own card (ミニステータス_カード) for its face's place
-- and the member's rank (味方パーティ_検索), then sets one of the four frames of g_sMapMessage.m_sFrame
-- (T_BattleMessageFrame: the CGs 10295 to 10298, 270 by 80, 1 and 3 with the tail at the left, 2 and 4
-- at the right, 3 and 4 for a tense line, type 1) and places it right of the face (its x + 98, at the
-- face's top) or, for rank 3, left of it. The tail's tip is at x 0 or 269, 56.5 under the frame's top.
-- The text is a T_DrawText, a sprite a line, at the frame's own text box; setPos moves both. The
-- game hides it after 2 s. Its z is 9651, over Modern UI's cards.
--
-- With Modern UI the game's cards are hidden where they were, so the balloon came out of the box of
-- whatever card of Modern UI stood there. Here an after hook on showFrame places it again at the
-- speaker's card: its tail's tip on the portrait's right edge, a quarter down it, with the frame whose
-- tail is at its left; where that frame would leave the HUD's frame, the one with its tail at the
-- right on the portrait's left edge. Kept inside the HUD's frame. While the cards are faded out (a
-- dialog, another mod's page over the map) it is hidden, and shown again with them while the game
-- still shows the line. In the wide frame a card in a band would cut the balloon, a game sprite: its
-- sprites are named in rq.ui.set_wide's free (init.lua asks again when they change, by `version`).

local B = {}

local cards = require("cards")
local layout = require("layout")

local ain = rq.ain
local floor, max, min = math.floor, math.max, math.min

local FRAME = { "g_sMapMessage", "m_sFrame" }
local W, H, TIP_Y = 270, 80, 56.5               -- a frame, and its tail's tip under its top
local DOWN = 0.25                               -- the tip this far down the portrait

local st = nil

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

local function int_global(...)
  local ok, v = pcall(ain.global, ...)
  return ok and math.type(v) == "integer" and v or nil
end

-- The game shows a line now.
local function showing()
  local c = int_global("g_sMapMessage", "m_nCharaNo")
  return c ~= nil and c > 0
end

-- The balloon's sprites: its four frames and its text's lines, as numbers.
local function read_sprites()
  local list = {}
  for i = 0, 3 do
    local no = int_global("g_sMapMessage", "m_sFrame", "m_anFrameSp", i)
    if no and no > 0 then
      list[#list + 1] = no
    end
  end
  for i = 0, 7 do
    local a = int_global("g_sMapMessage", "m_sFrame", "m_sText", "m_sLine", "m_asLine", i, "m_nTextSpNo")
    if not a then
      break
    end
    if a > 0 then
      list[#list + 1] = a
    end
    local b = int_global("g_sMapMessage", "m_sFrame", "m_sText", "m_sLine", "m_asLine", i, "m_nShadowSpNo")
    if b and b > 0 then
      list[#list + 1] = b
    end
  end
  table.sort(list)
  local sig = table.concat(list, ",")
  if sig ~= st.sprite_sig then
    st.sprite_sig = sig
    st.sprites = list
    st.version = st.version + 1
  end
end

local function show(b)
  local ok, err = pcall(ain.method, FRAME, "T_BattleMessageFrame@setShow", b)
  if not ok then
    say_once("show", "the balloon's show: %s", tostring(err))
  end
end

-- The balloon at the speaker's portrait. Returns where, or nil.
local function place(chara, ntype, text)
  local okr, rank = pcall(ain.call, "味方パーティ_検索", chara)
  if not okr or math.type(rank) ~= "integer" then
    return nil
  end
  local px, py, pw, ph, alpha = cards.portrait(rank)
  if not px then
    return nil
  end
  local fx, fy, fw, fh = layout.frame()
  local tense = ntype == 1
  local left = px + pw + W <= fx + fw           -- the tail at its left, right of the portrait
  local no = left and (tense and 3 or 1) or (tense and 4 or 2)
  local want = ain.call("戦闘台詞データ_インデクス", no)
  if int_global("g_sMapMessage", "m_sFrame", "m_nIndex") ~= want then
    local ok, err = pcall(ain.method, FRAME, "T_BattleMessageFrame@set", no, text)
    if not ok then
      say_once("set", "the balloon's frame %d: %s", no, tostring(err))
      return nil
    end
  end
  local x = left and px + pw or px - W
  local y = py + ph * DOWN - TIP_Y
  x = max(fx, min(x, fx + fw - W))
  y = max(fy, min(y, fy + fh - H))
  x, y = floor(x + 0.5), floor(y + 0.5)
  local ok, err = pcall(ain.method, FRAME, "T_BattleMessageFrame@setPos", x, y)
  if not ok then
    say_once("pos", "the balloon's place: %s", tostring(err))
    return nil
  end
  st.places = st.places + 1
  st.last = { rank = rank, frame = no, x = x, y = y, tip_x = left and x or x + W - 1, tip_y = y + TIP_Y,
    portrait = { px, py, pw, ph } }
  read_sprites()
  if alpha < 0.5 then
    show(false)
    st.hid = true
  else
    st.hid = false
  end
  return st.last
end

local function frame()
  if not st.hid and not showing() then
    return
  end
  if not showing() then
    st.hid = false
    return
  end
  local rank = st.last and st.last.rank
  local _, _, _, _, alpha = cards.portrait(rank or 1)
  local away = alpha == nil or alpha < 0.5
  if away and not st.hid then
    show(false)
    st.hid = true
    st.hides = st.hides + 1
  elseif not away and st.hid then
    show(true)
    st.hid = false
  end
end

function B.start()
  if st then
    return
  end
  st = { places = 0, hides = 0, version = 0, sprites = {}, sprite_sig = nil, hid = false }
  st.offs = {
    ain.hook("T_MapMessage@showFrame", { after = function(h)
      if st and (h.result == true or h.result == 1) then
        place(h.args[1], h.args[2], h.args[3])
      end
    end }),
  }
  st.off_frame = rq.on_frame(frame)
  read_sprites()
end

function B.stop()
  if not st then
    return
  end
  for _, off in ipairs(st.offs) do
    off()
  end
  st.off_frame()
  if st.hid and showing() then
    show(true)
  end
  st = nil
end

---The balloon's sprites (its frames and its text's lines) for rq.ui.set_wide's free, and a number
---that changes when they do.
function B.sprites()
  if not st then
    return nil, 0
  end
  return st.sprites, st.version
end

function B.debug()
  if not st then
    return { on = false }
  end
  return { on = true, places = st.places, hides = st.hides, hid = st.hid, last = st.last,
    sprites = st.sprites, version = st.version, showing = showing() }
end

return B
