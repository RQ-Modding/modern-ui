-- Modern UI's modal owner (0.8.0): the piece that takes the mouse and the keys for itself, if any.
--
-- The piece that does (the menu's open card) names itself with set("menu") and clears it with
-- set(nil); it hides the game's input itself (rq.hud.capture_mouse, rq.hud.block_keys). The other
-- pieces read the real mouse and keys (rq.input), which those calls leave as they are, so they ask
-- busy() on each update and take no hover, legend, click or Enter while it is true.
--
-- Another mod's page over the map (0.9.0): a page or a window of the kit (rq.uikit.page, and
-- rq.uikit.item_window, which Loot Preview's map tab opens) hides the game's mouse and keys the
-- same way while the map's loop goes on under it, so the HUD stayed around it and a click on a card
-- outside its box opened the card's status page under it. held() asks RQ MOD (rq.hud.captured,
-- 2.86.0) whether a mod other than this one held the mouse on the last whole update: each piece
-- fades out under it as under a dialog. other_page() also says the game's choice menu shows, and is
-- asked last as a click, Enter, S or Esc is about to act on a piece, so none acts while a piece
-- still fades out under a page (the tab and the area map take the mouse until they reach 0).

local M = { owner = nil, asks = 0, by = nil }
function M.set(who) M.owner = who end
function M.busy() return M.owner ~= nil end

---Whether another mod's page held the mouse on the last whole update; M.by names that mod.
function M.held()
  local held, by = rq.hud.captured()
  M.by = held and by or nil
  return held == true
end

function M.other_page()
  M.asks = M.asks + 1
  local okc, c = pcall(rq.ui.choosing)
  if okc and c then
    return true
  end
  return M.held()
end

return M
