-- Modern UI's look at the game's transitions (0.9.0), shared by the pieces.
--
-- The game goes from one screen to the next through a crossfade (EFFECT's _EFFECT and the system's
-- 全表示): TRANS_Begin keeps the last frame drawn, then TransitionUpdateView blends it into the new
-- screen with no update of the game's until the end. The crossfade takes the HUD out with the map,
-- but a screen opened from the map (the Party screen, the quest storage, the vault, a status page)
-- ends its crossfade 100 to 250 ms after the map's last input, while each piece still counts that
-- input as recent, so the first update after it drew the HUD again over the new screen. A piece
-- whose map took no input since the last transition is hidden at once (`since`), and shows again as
-- the map takes input.
--
-- One before hook on TransitionUpdateView while Modern UI is on: a time kept at each step of a
-- transition, nothing between them.

local M = { at = -1e9 }
local off = nil

function M.start()
  if not off then
    off = rq.ain.hook("TransitionUpdateView", { before = function()
      M.at = rq.time_ms()
    end })
  end
end

function M.stop()
  if off then
    off()
    off = nil
  end
  M.at = -1e9
end

---Whether the game ran a transition since `input_at` (the map's last input as a piece saw it).
function M.since(input_at)
  return M.at >= input_at
end

return M
