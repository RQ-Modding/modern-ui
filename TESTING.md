# Testing Modern UI

For people and agents who test the mod in the game. Read it before you play a quest's map with it.
Assume nothing about the mod when it is not installed: check `logs\rqmod.log` for
`Loading modern-ui` and the line `modern-ui: on` (or `modern-ui: off` when its setting is off).

What it has (1.0.0): the 3D over the whole screen, the party's cards, the quest drawer, the
PARTY tab, the area map, the encounter bar, the Magnum bar, the menu and the other mods' buttons, the map across a wide
window while exploring, and an edit mode for the pieces' layout.

## What it adds

- **A quest's map in full screen.** The map's 3D view is the whole screen, 1024 × 768 at 0, 0 (the
  game's is 800 × 600 at 8, 8): the game's `g_sMapMode` view `m_nViewX`, `m_nViewY`,
  `m_nViewWidth`, `m_nViewHeight` read 0, 0, 1024, 768, and `rq.sprite.scene()` lists the 3D's
  sprite (z 101, `plugin = "ReignEngine"`) at that size and place.
- **Walking** as before, from anywhere on the screen: the mouse held with the walking button
  (`マップ移動タイプ()` 0: the left one, 1: the right one) walks toward the mouse as seen from the
  screen's middle. The other button's click walks to the point clicked. The arrows and a gamepad
  walk as in the game. The walk's box `g_sPlayerX.m_rcCheck` is 0, 0, 1023, 767. As in the game,
  after a key the mouse counts only once it moves: a click where the mouse rests after an arrow
  does nothing. Leaving the keys' mode (Space on the map, the cursor on the map's buttons) puts the
  mouse on the screen's middle, 512, 384, where it walks nowhere, as the game puts it on its own
  view's middle (408, 308).
- **The wheel** zooms the camera anywhere over the map (when the quest lets the camera move):
  `g_sMapParts.m_rcCheckWheel` is 0, 0, 1023, 767.
- **The panel's picture** (CG 11301) is clear: `g_sMapParts.m_spBase`'s blend rate is 0, and the
  map's parts still count as shown (`T_MapParts@getShow` is true), so every button, number and
  mod's map tab works where it was. Each of the game's pieces stays the game's own, unchanged, over
  the 3D until a part below takes its place (all of them have one since 0.8.0). The result screen at
  a quest's end (CLEAR, ABANDONED) is the game's, with
  the panel's picture: it makes the map's parts again, inactive (`g_sMapParts.m_bActive` false), and
  the mod leaves those.
- **A map's colour** (some maps tint their view) covers the whole screen from the next area.
- **The party's cards** (0.2.0) along the bottom, in the ranks' order 1, 4, 2, 5, 3 from the left,
  the front row (ranks 1 to 3) 32 pixels higher than the back: each the face, the class's icon, the
  name (the short one past 15 letters), LV, HP as a bar and a number, up to six tiles of the
  equipped skills (the hotbar's places, as many as the character's frames) in the game's colours
  with their uses for a skill that has uses, and the EXP bar, or LV LIMIT at the level cap. SPENT
  covers the tiles when no skill but Standby has a use left. The fight's marks show on the card's
  top edge for poison, stun and near death. Under a third of the most HP the bar is the game's
  crimson and pulses. The game's own cards (`g_sMiniStatus`) are hidden on the map
  (`m_bButtonShow` false) and come back when Modern UI is turned off. The cards are mod sprites at
  z 300 (`rq.sprite.scene()` lists them), so the game's windows draw over them. They show while the
  party explores and the map takes input, and fade out in 150 ms under the quest storage, the status
  page, the Party screen, a fight, an event and the result screen (which keeps the game's own cards).
  After one of the game's crossfades (`TransitionUpdateView`: a screen opened from the map, a fight,
  a warp) every piece is hidden at once until the map takes input again, as the crossfade took it out
  of the picture (0.9.0. Before, the first update after a short one drew it again over the new
  screen). Under another mod's page or window of the kit over the map (`rq.uikit.page`,
  `rq.uikit.item_window`, as Loot Preview's map tab opens), where the map's loop goes on, every piece
  fades out as under a dialog while RQ MOD's `rq.hud.captured()` (2.86.0) names another mod
  (`modal.lua`'s `held`), and a click, Enter, S or Esc that would act on a piece as it fades out asks
  `other_page` and does nothing (0.9.0. Before, the pieces stayed and a click on a card beside the
  window opened its status page under it).
- **The mouse over a card** lifts it 5 pixels and opens a panel over it: the full name, LV and the
  cap (∞ with none), the class, HP, EXP, each equipped skill as the fight shows it with its uses,
  and the mark's name. A skill's name takes its row up to the uses (to the row's end when it shows
  none) at the largest size that fits there, 11 design pixels at most, down to 7.5 and then with its
  letters closer (0.9.0. A long name was hard to read). A click (press and release on the same card)
  opens that character's status page, as the game's STATUS button does. The right button closes it
  as always.
- **The keys' mode** (Space on the map): the game's key cursor moves over the cards as over its own,
  hidden ones: Space puts it on the first card, Left and Right go through the cards in the ranks'
  order 1, 4, 2, 5, 3, Up and Down leave them for the map's buttons (since 0.8.0 past the footer's
  hidden ones). The card under the cursor is lifted with its panel. Enter or S opens its status
  page. The mouse, which the game leaves on its hidden card's place, hovers a card only once it is
  moved.
- **Dragging a card** (0.10.0): pressed on a card and moved 6 pixels with the button held, a copy
  of the card (a mod sprite at z 320, 85% opaque) follows the mouse. The card it left is dimmed to
  35%, each empty place shows as a black box at 30% behind the cards, and the place the copy
  overlaps most is lit (its card lifted as by the mouse, an empty place's box gold at 50%). Let go
  over another place: the game's own move (`T_MiniStatus::drop` on its hidden cards, after
  `ミニステータス_更新` so they hold the party as it is) swaps the two members, or moves the member to
  an empty place, from the map's next look at its input (`T_Map@checkInput`). The cards then slide
  to their places in 180 ms (the moved one from where the copy was), with the game's sounds (a drag,
  the party change, an error when the game refuses). Let go over its own place (the game's drop
  sound) or off the cards: the copy goes back and nothing moves. A move is the game's: the members
  keep their status and HP, the Party screen's count of changes (`パーティ入れ替え回数`) does not
  change, and PTA holds the new ranks at once. A dialog or a page over the map while dragging gives
  the drag up (the copy goes back). A move the map's loop does not take within a second is dropped.
  While a card moves, the cards hold the mouse and Esc for themselves (`modal.lua`'s owner `cards`),
  so the menu does not open, and the keys that ended a move are hidden from the game until they come
  up.
- **The keys' move** (0.10.0): in the keys' mode, Enter (the pad's A) held 500 ms on the card under
  the game's cursor starts it: a cyan box blinking every 350 ms on the card, the empty places shown,
  Left and Right picking the place through the ranks' order (empty places too, lit as above), Enter
  again moving (on its own place, the drop sound), Esc, Space (the pad's B) or the right button
  cancelling. Enter tapped (let go before 500 ms) opens the status page as before. The game sees
  none of these keys meanwhile. The game's party overview button is not there: the PARTY tab's Party
  row opens the game's party screen.
- **The quest drawer** (0.3.0) hangs from the top of the screen, 300 × 183 at x 362, a mod sprite at
  z 300 as the cards are (its flights at z 340). Closed, its top is at y -118 and only its handle
  shows: the quest's name (`クエスト_名前(クエスト_攻略番号())`), the area's name under it
  (`◆ＭＡＰ名前` while `g_sMapParts.m_nMapNo` is over 0. Malgrid's strata, as quest 126's, have
  none, and the quest's name stands alone in the middle) and the progress (`◆クエスト進行率`) as a
  bar and its percent, the bar blinking every 500 ms from 90% as the game's does. The game's own
  quest part (`g_sMapParts.m_sQuest`, `m_bShow` false) and area name (`m_sName`,
  `T_DrawText@getShow` false) are hidden while the map's parts are the map's own, and come back when
  Modern UI is turned off. The quest storage's mark (`m_sMark`) is the PARTY tab's (0.4.0).
- **The mouse on the drawer** brings it down whole in 220 ms (its top at 0): the rows Achievements,
  Count and Defeated (`クエスト_ボーナス(n)` over `クエスト_ボーナス最大(n)`, n 1 to 3. "－" for
  -1, a bonus the quest lacks), each with its +1 ball lit while the bonus is at its most (a most
  over 0), and EXP bonus (`◆クエストＥＸＰボーナス`, a percent). It goes back up when the mouse
  leaves it. The game takes no click on it (`rq.hud.block_game_input`): a click there walks nowhere.
- **A pickup or a fight's bonus.** The game plays its flight through `効果_フラッシュ`: `経験値GET`
  and `冒険功績GET` when the party walks onto an EXP bonus or an achievement, and after a fight,
  once the map takes input again, `レベルアップ`, `配置敵撃破` or `レベル配置敵`, each with "＋１"
  in its name when its bonus reached its most. The drawer moves that flight off the screen (x
  -4096: it still plays, for its sound and for what waits on its end) and plays it itself: down to
  the row in 300 ms, the flight's icon along the game's path turned and scaled to end on the row's
  number, its sparkles turned with it (two mod sprites of the same file). At 1000 ms the number
  changes (the EXP bonus rolling for 250 ms), "+N" blinks three times for 500 ms, a bonus at its
  most lights its ball with the game's `＋１玉点灯` (silent, as the game's "＋１" file lights it
  with its sound), and from 4400 ms the drawer goes back up (the act lasts 4750 ms). A rise with no
  flight (a mod's `rq.quests.set_run`, which plays the game's flight only for a bonus reaching its
  most) waits up to a second for one, then shows its "+N" alone. A fall shows at once.
- The drawer shows while the party explores and fades out with the cards (150 ms) under the game's
  windows. The result screen at a quest's end is the game's own, its quest part too.
- **The PARTY tab** (0.4.0) at the screen's left edge, a mod sprite at z 300 as the cards: a frame
  184 high whose top is at y 428 (396 before 0.8.0) and whose left side is off the screen (x -12),
  68 wide shut (the icons, 56 of it on the screen) and 348 open. Its rows from the top, each 36 high
  at y 440, 484, 524 and 564: **Abandon** (Del, in red: the game's 700003), **Fast Move** (W: 700011 while
  `移動速度()` is not 1, else 700012. OFF or ON in the game's box), **Quest Storage** (Q: 700004. Its
  fifteen cells lit with the game's mark, 11332, for each of `アイテム倉庫_数(8, 0, 0)`, and the
  items of 15) and **Party** (P: 700005. The reinforcements left over the most,
  `パーティ入れ替え残り回数(0)` and `パーティ入れ替え回数最大()`, 99/99 with no limit). The game's
  five buttons, the reinforcements' count (`m_sCount`) and the storage's mark (`m_sMark`, `m_bShow`
  false) are hidden while the map's parts are the map's own, and come back as the game has them
  when Modern UI is turned off. The area map's buttons (700001, 700002) are the area map's (0.5.0).
- Shut, the tab is at 55% while the mouse is away from the screen's left edge and whole near it (x
  under 90, y 348 to 607). The mouse on it (its frame and 6 pixels past it) opens it in 200 ms, the
  row under the mouse lit. It shuts in 160 ms once the mouse has been away 250 ms. The game takes no
  click on it (`rq.hud.block_game_input`): a click there walks nowhere.
- **A click on a row** (press and release on the same row) runs the game's own button: the map's
  loop gets its id, as from the game's button, so the party screen, the quest storage, the speed and
  the question to abandon (or the quest storage to give up from, when it holds items) are the
  game's. The game's sounds: the select sound when the mouse comes onto a row, the click sound as it
  goes down, and on a locked Party (`◆クエストパーティ編成禁止` 1) only the error sound, its legend
  "Party cannot be changed." and the row at half its alpha. Nothing runs.
- **The keys' mode** (Space): P, Q, W and Delete run their rows as the game's buttons' keys do (the
  click sound, or the error sound on a locked Party), and open the column for 1.5 s on that row. The
  arrows go through the column as it is laid out: the area map's button, Abandon, Fast Move, Quest
  Storage, Party, the last card, and back up (the game's own way from a card at the end of the cards'
  order up to Party). Left and Right from Abandon or Fast Move go to the cards as from Quest
  Storage. The row under the game's cursor opens the column and is lit. Enter runs it.
- **An item into the quest storage**: the tab whole, still shut, and for 3 s its new cells (up to
  six) blink every 500 ms with a glow round them, "+N" beside the tab with them. A rise while the tab
  is hidden blinks when it shows again. A fall shows at once. The count: the game's own
  (`g_sMapParts.m_sMark.m_nCount`, which the game makes again at each update of the map's parts: a
  pickup, an event's end, the storage closed) looked at every 250 ms, and the tab's own
  (`アイテム倉庫_数(8, 0, 0)`, which walks every item of the save) once a second, as a mod's
  `rq.item.give` writes an item's place without the game's update: such an item blinks within
  about a second.
- Agents: each row is an `rq.agent.control` rectangle under the game's name for its button (`abandon`
  Abandon, `walk-fast` Run or `walk-slow` Walk, `storage` Quest Storage, `party` Party), its row as
  shown (x 0, 44 wide shut, 324 open), registered while the tab shows. `t.press("storage")`,
  `t.abandon()` and `rqmod-ctl press party` work as on the game's buttons.
- The tab fades out with the cards under the game's windows (the party screen, the quest storage,
  a fight, an event) and on the result screen.
- **The area map** (0.5.0) at the screen's top right, mod sprites at z 300 as the cards: shut, a
  square of 52 × 52 with its top right corner at 1012, 12. Open, 198 × 198 with that corner held,
  grown in 220 ms and shrunk in 160 ms (eased). It is the game's map (`T_MapArea`) drawn again from
  the game's pictures as the game lays them, at twice its size so HD mode shows it sharp: the base
  11371, each area found (`クエスト_エリア表示_フラグ`) as 11372 at 5 + 26 a column and a row, a
  passage south (11374) and east (11375) by `クエスト_エリア表示_南` and `_東`, the party's area
  (11373, `マップエリア番号()`) and the goal (11376, `クエスト_ゴールエリア表示`), each over the one
  before. It is open while the game's AREA DISPLAY is (`T_MapParts@getAreaShow`, the game's own
  setting `マップエリア表示()`, kept with the save). The game's area map (`m_sArea`), AREA DISPLAY's
  two buttons (700001, 700002), the camera's bar (`m_sScroll`, `m_bShow` false) and LOCKED
  (`m_spLock`) are hidden while the map's parts are the map's own, and come back as the game has
  them when Modern UI is turned off. The map's screen is still `dungeon` for agents (RQ MOD 2.85.1
  names it so with none of its buttons shown).
- **The mouse on the square** lights it with a yellow glow and, after 150 ms, its legend in the
  game's navy balloon at its left ("Area Map", M), with the select sound as it comes. A click (press
  and release on it) gives the map's loop AREA DISPLAY's id, as the game's button does, so the game
  opens it (the click sound as the button goes down). A click on the open map shuts it. In the open
  map an area under the mouse that the party knows (found, the party's, the goal) is outlined in
  white with its legend, titled by its square as players and the wiki name the areas (the row's
  letter from the top, A to D, and the column's number from the left, 1 to 4: A1 at the top left, D4
  at the bottom right) and saying "You are here.", "The quest's goal is in this area." or "The party
  has been here.". An area not found gives the map's legend and no outline. The game takes no click
  on the square, the map or the bar (`rq.hud.block_game_input`).
- **A new area** (found since the last look on the same quest and floor, the party's own first.
  Looked for when the map waits for input again, as during a move the game's data is part old, part
  new) blinks for 3 s while the map shows: 500 ms lit (its square and the party's mark with a yellow
  glow), 500 ms left out with its new passage, the square lit the while. The map stays as it is.
  Nothing blinks on another quest or on a new run of the same one (fewer areas found than the last
  look's), which forgets what the last run found on each floor.
- **The camera's bar** (198 × 20: Close 11321, the groove from the panel's 11301, Far 11322, the
  thumb from 10006) sits 6 pixels under the open map (and its plate), coming in as the map ends
  growing. With the map shut it shows for 1.2 s under the square when the camera moves (the wheel
  anywhere. PgUp, PgDn, Home and End in the keys' mode: each is `T_MapParts@scrollCameraLength`),
  and stays while the mouse is on it. Close and Far step the game's own bar (`T_ScrollBar@scroll`,
  its value 0 to 25, the camera's length 17.5 + 4.1 a step, which the game saves. With a mod that
  gives the map's camera its own range, as Camera Zoom, that range's steps) with the click sound.
  Held, they go on after 250 ms, a step an update. At an end, the error sound. The thumb drags (the
  drag sound, the drop sound at its release) and a click on the groove puts it there. While the
  camera is locked (`m_bLockCamera`, a quest not cleared yet) LOCKED (11323) covers the groove with
  no thumb, its legend "Camera locked", and a click plays the error sound. Nothing moves.
- **A quest with no area map** (`◆クエストエリア表示禁止` 1, which the game sets for the Epiphany
  Cave of a new game's first quest, Harvesting Season's Strawzend, The Hannies without Arms and
  others): the square is the game's map greyed (white when lit), its legend says so, and a click shows
  the camera's bar alone under it. A click again hides it. The game's AREA DISPLAY does not run, and
  with Modern UI off the game shows its AREA DISPLAY greyed and no area map.
- **A mod's quest of floors** (`rq.quests.define`'s `floors`): the floor's number in the map's
  yellow and its name on a plate 19 high under the map, its right edge on the map's, as wide as its
  text (a name past 198 pixels cut with "...") and as wide as the map open. Its legend "Floor N of
  M". On a floor the party comes to, the plate is lit for 3 s with the floor's first area blinking.
- **The keys' mode** (Space): the arrows reach AREA DISPLAY's hidden button as before (Up from
  Abandon. From it Down to Abandon, Up to the cards' last). The square is lit with its legend while
  the game's cursor is on it, and M (anywhere) or Enter (on it) runs AREA DISPLAY with the click
  sound. After it the game's cursor is on no button, as in the game, and Up puts it back on the
  square. PgUp and PgDn move the camera and show the bar.
- Agents: `area-show` on the square while it is shut and `area-hide` on the open map ("Area
  Display", the game's names for its two buttons), and `camera-close` and `camera-far` (40 × 20 at
  the bar's ends) while the bar shows. `t.press("area-show")` and `rqmod-ctl press area-show` work
  as on the game's button.
- The area map fades out with the cards under the game's windows and on the result screen.
- **The encounter bar** (0.6.0) at the screen's top left, mod sprites at z 300 as the cards: a
  plate of 230 × 34 at 12, 6 (the game's bar stands at 11, 9), the card's marble in its double gold
  line (10110, its line drawn 10 pixels wide) with its shadow. "Encounter" in green at its left. The
  EXP band's trough (10301) of 88 × 8 at 84, 13 in it. And at its right the game's number box (the
  quest drawer's black box, its right end on a slant) with the steps left in white. The bar in the
  trough is the game's own yellow bar 11382, cut to the walk's share of its 86 pixels: the walk is
  `g_sPlayerX.m_fWalkDist1` (4.0 a step, read at each update while the plate shows) up to the
  area's steps (`◆ランダムエンカウント歩数`, read every 250 ms and when the map takes input again)
  times 4, and the count is the steps less the steps walked.
- **Full** (the walk at the steps, when the game rolls 1 in 10 at each step for a fight): the
  game's red bar 11383, "!" in red in the box, and the label in the red of the game's lamp. The label
  and the "!" blink with the lamp, every 250 ms from the moment it is full, dim first.
- **When it shows** (Moru's rule): each quest starts with it hidden, and the first area whose random
  fights are on shows it (`◆ランダムエンカウント有無` above 0 with steps, and
  `ランダムエンカウント_あり()` true: no mod's `rq.encounters.hold`). Then the quest is marked
  (`rq.savedata`'s `encounter-seen`, the quest's number: kept with the save, so a Resume keeps it.
  Set once the map takes input, as a mod's area `setup` may take the fights away while the area
  loads). From then to the quest's end an area without random fights, or with a mod holding them,
  greys it, and an area with them shows it again. The mark goes when the quest ends
  (`rq.quests.on_end`), so the next quest starts hidden. It fades in and out in 200 ms, and greys
  and colours again in 200 ms.
- **The grey look**: the plate under a grey veil with its line drawn again in grey, a grey bar in
  the trough, the label and the count in grey, all at 70% of their light. In an area without random
  fights the trough is empty and the box shows "－". With a mod holding them the bar and the count
  stay where the walk stopped (a step does not count).
- **The mouse on it** (3 pixels round it) lights it (brighter, with a white glow round it) and after
  150 ms shows its legend in the game's navy balloon under it (226 wide at 14, 53, its tail turned
  up toward the plate): "N steps to go. When the bar is full, any step may start a fight.". Full,
  "The bar is full: each step has a 1 in 10 chance of a fight.". Grey, "No random fights in this
  area." or "Random fights are on hold." (grey, the plate is not lit, its legend shows). The game
  takes no click there (`rq.hud.block_game_input`): a click on it walks nowhere. In the keys' mode
  the mouse counts once it moves, as on the cards.
- **The game's bar** (`g_sEncountBar`) is hidden while the map's parts are the map's own: a before
  hook on `T_EncountBar@setShow` turns its true into false (what the game asked through
  `エンカウントバー_表示設定` noted), so its base, bars and lamp stay hidden. It comes back as
  `マップ部品_表示設定` has it when Modern UI is turned off. The game's walk, its rolls and its fights
  are untouched.
- Agents: `encounter` ("Encounter"), the plate's rectangle 12, 6, 230 × 34, while it shows. A press
  there does nothing.
- The plate fades out with the cards under the game's windows, in a fight and on the result screen.
- **The Magnum bar** (0.7.0) at the screen's right edge, on a quest with a Magnum (`◆マグナム最大`
  above 0), mod sprites at z 300 as the cards: a plate of 12 × 198 at 1012, 100, right of the area
  map (whose right edge is 1012), and its foot of 38 × 22 at 986, 297 over the plate's bottom. The
  card's marble in its double gold line (10110, its outer 6 pixels drawn 2 wide, none on the
  screen's edge). In it the EXP band's trough (10301) of 7 × 192 at 1015, 103 holding the game's own
  bar 11316 at 5 × 190, cut from the bottom to the share of `◆マグナム` of `◆マグナム最大` (read
  every 250 ms and when the map takes input again). In the foot the game's number box (the quest
  drawer's black box, its left end on a slant) with the fights won of those needed ("3/8") in white.
- **A won fight** (the game adds 1 to `◆マグナム` at the end of a fight with an enemy downed): the
  bar is hidden in the fight. Back on the map it shows as it was while the HUD fades in, then grows
  to its new height in 450 ms, the count jumps (1.3 times, back in 250 ms) and a white light
  flashes at the bar's new top for 350 ms. A lower value, another max or another quest is shown at
  once.
- **Full** (`◆マグナム` at the max or over: the clear gives the treasure): the box shows the game's
  MAX (11315's letters), the plate glows gold and a light rises up the bar in 650 ms every 1.6 s.
- **The storage full** (full, and the game's `Ｉクエスト倉庫は満杯ですか？()` true: 15 items in the
  quest storage, or no free item. At the clear the treasure would be lost): the line turns the
  encounter bar's full crimson (11383's rows), a crimson veil covers the bar, the MAX turns red, the
  rising light stops and the glow pulses crimson once a second. In and out in 300 ms. While full,
  the game's count of the storage (`g_sMapParts.m_sMark.m_nCount`) is looked at every 250 ms, and
  the game's question asked when it changes and every second.
- **The mouse on it** (the plate and 4 pixels left of it, and its foot) lights it (brighter, a white
  glow) and after 150 ms shows its legend "Magnum Bonus" in the game's navy balloon left of it, 212
  wide, its tail's tip at the mouse's height (held between 112 and 286): "3 of 8 fights won. Win 5
  more, then clear the quest to get its treasure.", or full "8 of 8 fights won. Clear the quest to
  get its treasure.". With the storage full, the warning "Your quest storage is full: make room, or
  the treasure is lost." in red. When a mod rolls the chests' items ahead (`rq.loot.list`'s `magnum`
  row, as Loot Preview does) the legend has the treasure: its icon with its rank's badge and its
  name, or the game's grey picture of its kind (WEAPON, ARMOR, ITEM or SPECIAL) and "Unidentified
  item" for an item of a kind you have none of identified. The game takes no click there
  (`rq.hud.block_game_input`): a click walks nowhere. Where the open area map lies over the bar's
  left 4 pixels, the map takes the mouse. In the keys' mode the mouse counts once it moves.
- **The game's gauge** (`g_sMagnumGauge`) is hidden while the map's parts are the map's own: a
  before hook on `T_MagnumGauge@setShow` turns its true into false (what the game asked through
  `マグナムゲージ_表示設定` noted), so its base and bar stay hidden and never blink. It comes back as
  `マップ部品_表示設定` has it when Modern UI is turned off. The game's Magnum, its treasure and its
  clear are untouched.
- Agents: `magnum` ("Magnum"), the plate's rectangle 1012, 100, 12 × 198, while it shows. A press
  there does nothing.
- The bar fades out with the cards under the game's windows, in a fight and on the result screen.
- **The menu** (0.8.0) at the screen's top right, mod sprites at z 310 to 344: the button, 34 × 34
  at 917, 12, the cards' marble (10110) in its line drawn 2 pixels thin with SYSTEM's gear (10010) in
  its middle. Under the mouse a gold glow, open a green line and glow. After 150 ms on it, its legend
  "Menu" with Esc's key in the game's navy balloon left of it. The area map, open over the corner,
  hides it.
- **Its card**, 288 wide with its right edge under the button's and its top at 50, in the cards'
  frame and marble with a shadow, coming down 8 pixels as it opens (160 ms): SYSTEM (10010's
  button), the Vault (10011) and Trivia (10012), each 34 high with the game's button (lit under the
  mouse or the keys), a line on what it is and its key's cap. SYSTEM's rows open under it (170 ms)
  and its chevron turns down: Suspend Save with "closes the game" in red, Load, Config, Backlog,
  Network, Mods when RQ MOD's MODS row is there, a line, Title Screen and Exit Game, each 22 high with
  the game's icon (10051's). Under them the money with the game's coin, the charisma (its rank in a
  small black box, its points of the most, the game's bar under them), the donations, a line and the
  world's plate (the footer's for the first world, the game's 10032 to 10039 after). A row the game
  would not run now (`システムメニュー_有効確認(20, id)`, `システムバー_ボタン有効`) is at .45 and
  grey. Load then says "no autosave". Trivia's NEW (20000) shows on its row and, growing in, on the
  button.
- **Opening and shutting**: a click on the button or Esc (when no mod's page or the game's choice
  menu holds the screen) opens it. With the area map open, Esc shuts the map (the game's AREA
  DISPLAY) and only the next Esc opens it. Open, it takes the mouse and every key
  (`rq.hud.capture_mouse`, `rq.hud.block_keys`): Esc, Space, the right button, or a click outside or
  on the button shut it, and a key or button still down then stays hidden from the game until let
  go. The mouse lights the row under it and a click (press and release on the same row) runs it. Up
  and Down walk the rows that can run (SYSTEM's only while open, round the ends), Right opens
  SYSTEM's rows, Left shuts them, Enter runs a row when let go, Z shuts SYSTEM's rows and then the
  card, X and C run the Vault and Trivia.
- **Running a row**: the card shuts and the map's next look at its keys (`T_Map@checkKey`) is given
  the footer's button (900001, 900002 or 900003), so the game runs it as its own. For SYSTEM's rows
  the game's menu never shows (`T_SystemMenu@open` skipped) and its choice is the row
  (`T_SystemMenu@select`), so `システムメニュー_処理` runs it with the game's own questions. In the
  keys' mode, with the card shut, Z opens it with SYSTEM's rows and X and C run the Vault and Trivia,
  the click sound and the key's release waited for as with the footer's keys. The key cursor passes
  the footer's place by (`T_Map@moveUp` and `moveDown`), and the opposite arrow takes it back to the
  card it left.
- **The gold**: a pickup's `お金増えた` notes the gold and the money before it, and its Flash お金GET
  is moved off the screen and played again by two sprites at 30 frames a second: its coins where the
  party is, its sparkles on the game's path turned and scaled into the button (1 s), then a glint on
  the button and "+N" with the game's coin left of it (2.6 s, rising in). Gold picked up while one
  flies joins it. The card's money shows the money before it until it lands.
- **The game's footer** (`g_sSystemBar`, `g_sSystemInfo`) is hidden while the map's parts are the
  map's own: before hooks turn `T_SystemBar@setShow`'s, `T_SystemInfo@setShow`'s and
  `setMarkShow`'s true into false (what the game asked noted) and skip `T_SystemInfo@blinkStart`, so
  its numbers never blink. The vault and the status page from the map (`T_SystemBar@setMode` 18 and
  19) and Modern UI turned off give it back as the game asked. So does Trivia run from the map
  (`Ｒ８まめ知識`), which the game shows over the map with the footer, its keys reaching the footer's
  buttons. The footer is hidden again when Trivia ends.
- While the card is open (`modal.lua`), and for one update after it shuts, the cards, the drawer, the
  PARTY tab, the area map, the encounter bar and the Magnum bar take no hover, click or key.
- Agents: `menu` ("Menu"), the button's rectangle, while it shows. While the card is open `system`,
  `vault` and `trivia` (264 × 34) and SYSTEM's shown rows `suspend-save`, `load`, `config`,
  `backlog`, `web`, `mods`, `title-screen` and `quit` (248 × 22).
- The cards stand at the screen's foot (the front row's top at 664.4, the back's at 696.4) and the
  PARTY tab's top at 428, where the footer was (both 32 pixels higher before 0.8.0).
- **Config, Mods, "Modern UI"**: one checkbox, "Modern UI on a quest's map", on by default. Off on a
  map, the game's own screen comes back at once (a map's colour at the next area). On, the full
  screen at once.

Everything else (the hub, fights, scenes, menus) is the game's own. One key of its own, Esc, opens and
shuts the menu (the game's map takes none). In the keys' mode Enter and S on a card do what they do
on the game's cards, P, Q, W, Delete and M are the game's buttons' keys, Z, X and C the footer's,
PgUp and PgDn the game's camera bar's, and the drawer is the mouse's.

## How to check it

1. Start any quest and reach its map: the 3D fills the screen, no frame, the right column's and the
   bottom's pieces over it.
2. Hold the walking button with the mouse near the right edge, over where the game's panel was: the
   party walks right on the screen. The same at the top and the left edge.
3. Click a point on the floor with the other button: the party walks there.
4. Walk with the arrows and with a gamepad: as in the game.
5. Turn it off in Config, Mods, Modern UI, and go back to the map: the game's frame and panel at
   once. Turn it on: full screen again.
6. Win a fight on the map: the map is still in full screen after it.
7. Press Space on the map (the keys' mode) and Space again: the mouse is on the screen's middle, and
   the walking button held there walks nowhere.
8. Leave the quest (Abandon, or clear it): the result screen is the game's own, with its frame and
   the panel's picture, and the game's own cards.
9. On the map, the party's cards along the bottom: each card's name, LV, HP and skills' uses as the
   status page shows them. Use a skill in a fight: its tile's number goes down on the map after it.
10. Put the mouse over a card: it rises and its panel opens over it with every equipped skill, a
    short name large, a passive skill's (no uses) as wide as its row.
    Click it: that character's status page. Close it with the right button: the cards again.
11. Get poisoned (or use the Lab's `rq.chara.set(iic, { status = 1 })`): the poison mark on the
    card's top edge. Lose HP under a third: the crimson bar, pulsing. Use up every skill but
    Standby: SPENT over the tiles.
12. Press Space: the first card rises with its panel. Right: the next card. Enter: its status page.
    Back on the map, Up or Down from a card: the cursor on the map's buttons, past the hidden
    footer, no card raised. The opposite arrow: the card it left again.
13. Open the quest storage, or win a fight: the cards fade out, and come back on the map.
14. On the map, the drawer's handle at the top: the quest's name, the area's under it, and the
    progress's bar and percent as the game's panel showed them with Modern UI off.
15. Put the mouse on it: it comes down with Achievements, Count, Defeated and EXP bonus as the
    game's panel shows them, and a click there walks nowhere. Move the mouse away: it goes back up.
16. Walk onto an EXP bonus or an achievement: the drawer comes down to its row, the icon flies from
    the party into its number, the number changes, "+N" blinks three times and the drawer goes back
    up. A bonus at its most lights its ball.
17. Win a fight against a placed enemy: after the result screen the drawer comes down to Defeated
    with the game's flight (to Count too when a character's EXP reached its most in the fight).
18. Reach 90% of the quest: the progress's bar blinks.
19. Turn Modern UI off on the map: the game's quest panel and area name come back at once.
20. On the map, the PARTY tab at the left edge, shut to its four icons: Fast Move's arrows grey,
    the storage's cells as many as its items, the reinforcements left under the person. Move the
    mouse near the edge: the tab whole. Put it on the tab: it opens with each row's name, key,
    legend and value, as the game's panel showed them with Modern UI off.
21. Click Party: the game's party screen. The right button back. Click Quest Storage: the game's
    storage. Click Fast Move: ON, the party walks faster. Again: OFF.
22. With items in the quest storage, click Abandon: the storage to give up from. Close it and the
    quest goes on. With none, Abandon asks "Abandon this quest?".
23. Pick up an item (a chest): the tab whole, the new cell blinking with "+1" beside it for three
    seconds.
24. On a quest that locks the party, Party reads "Party cannot be changed." and a click plays only
    the error sound.
25. Press Space, then P, Q, W and Delete: each does what the game's button did, the column open on
    its row a moment. Press Up from the cards' last one: the cursor on Party, the column open. Up
    and Down go through it. Enter runs the row.
26. Win a fight or open a window: the tab fades out and comes back on the map. Turn Modern UI off:
    the game's buttons, the reinforcements' count and the storage's mark come back at once.
27. On a quest's map, the square at the top right: the areas found, the passages, the party's area
    and the goal as the game's area map showed them with Modern UI off.
28. Put the mouse on it: lit, its legend. Click it: it opens over the corner, the camera's bar under
    it. Put the mouse on an area: its outline and name. Click the map: it shuts. Turn Modern UI off:
    the game's AREA DISPLAY open or shut as the square was.
29. Walk into a new area: the square lights and the new area blinks for three seconds. The map does
    not open.
30. With the map shut, roll the wheel: the bar a moment under the square. Open the map, hold Far:
    the camera goes out a step at a time. Drag the thumb. Click the groove. On a quest not cleared
    yet: LOCKED, and a click plays the error sound.
31. Press Space and go up the PARTY tab from the cards' last one: past Abandon the square is lit.
    M and Enter open and shut it. PgUp and PgDn show the bar.
32. Play a quest with no area map (Harvesting Season, or a new game's first quest): the square grey.
    A click shows the camera's bar alone.
33. On a mod's quest of floors: the floor's plate under the square. On the stairs to the next floor
    the plate lights and the floor's first area blinks.
34. Turn Modern UI off on the map: the game's area map, AREA DISPLAY, the camera's bar and LOCKED
    come back at once.
35. Start a quest whose first area has no random fights (the Lab's `testlab:mui-enc`, or one with a
    first room of only events): no plate at the top left, and no game bar either.
36. Walk into an area with random fights: the plate fades in with the steps left in its box. Walk,
    and the bar fills and the count goes down with each step.
37. Walk until the bar is full: the bar red, "!" in the box, "Encounter" red and blinking. A fight
    may start at any step. After it the bar starts again from empty.
38. Put the mouse on the plate: it lights, and its legend comes under it with the steps to go (the
    1 in 10 chance when full). Click: the party does not walk.
39. Walk back into an area without random fights (or hold them with a mod): the plate grey, "－" in
    its box (the count where it stopped when held), its legend saying why. Resume the quest from a
    suspend save: still grey there. Leave the quest and start another: hidden again at its start.
40. Turn Modern UI off on the map: the game's encounter bar comes back at once (in an area with
    random fights).
41. Start a quest with a Magnum (Malgrid Dungeon 6th Stratum, 126: 15 fights and one more for each
    time it was cleared, 30 at most): the thin bar at the right edge, empty, "0/15" or more at its
    foot. No game gauge at the bottom right.
42. Win a fight: back on the map the bar grows by one fight, the count jumps and a light flashes
    at the bar's top.
43. Win fights until it is full: MAX in its box, a gold glow and a light rising up the bar.
44. With it full, fill the quest storage to 15 items: the bar, its line and the MAX turn crimson
    and the glow pulses. Its legend warns. Take an item out: gold again.
45. Put the mouse on it: its legend left of it, at the mouse's height. With Loot Preview, the
    treasure with its icon and name (the game's grey picture of its kind and "Unidentified item" for
    a kind you have not identified). Click: the party does not walk. Open the area map and put the
    mouse on its right edge: the map's, not the bar's.
46. Turn Modern UI off on the map: the game's Magnum gauge comes back at once.
47. On a quest's map: no footer at the bottom. The menu's button at the top right. Put the mouse on
    it: a gold glow, and its legend left of it. Click it: the card comes down under it with SYSTEM,
    the Vault, Trivia, your money, charisma, donations and the world.
48. Click SYSTEM: its rows open under it. Load is greyed with "no autosave" until there is an
    autosave. Click Config: the game's Config opens. Close it, and the map is back without the
    footer. The same with Backlog. Click Load and answer No.
49. Open the card and click the Vault: the vault, with the game's footer at its foot. Back on the
    map, no footer. The same with Trivia, and with a character's status page from a card.
50. Open the card and press Esc, then open it and right-click, then open it and click outside it,
    then open it and click the button: each time it shuts and the party does not walk.
51. Open the area map and press Esc: the map shuts. Esc again: the card opens. Esc: it shuts.
52. Press Space for the keys' mode: Z opens the card with SYSTEM's rows. Up, Down, Right and Left go
    through it and Enter runs a row. Shut it. X runs the Vault and C runs Trivia.
53. Pick up gold from a chest or a pot: the coins at the party and the sparkles flying into the
    button, a glint, and "+N" beside it. Open the card at once: the money counts it once it lands.
54. Turn Modern UI off on the map: the game's footer comes back at once with its numbers. On again:
    gone again.

## Forcing it for a test

`rq.mod.get("modern-ui")` returns:

- `set_enabled(on, save)`: on or off. With `save == false` only for this session (the player's
  setting untouched), and `set_enabled(nil, false)` gives the setting back. The Test Lab turns it
  off this way for every scenario but its own.
- `enabled()`: wanted on (the session's value, else the setting). `active()`: its hooks stand now.
- `SCREEN` and `GAME`: the two views, `{ x, y, w, h }`.
- `settings`: its `rq.config.settings` object (`get("on")`, `set("on", v)`).
- `cards` (0.2.0): `debug()` (what each card shows and where: `on`, `alpha`, `hovered`, `sel`, and
  per rank `iic`, `name`, `hp`, `hp_max`, `level`, `capped`, `status`, `spent`, `low`, `tiles`,
  `mark`, `lifted`, `x`, `y`, `w`, `h`, `hp_cg`. `hover` while its panel shows), `refresh()` (read
  at the next update), `recompose(n)` and `bench(n)` for a cost, and `PLACE`, `ORDER`, `S`.
- `drawer` (0.3.0): `debug()` (`on`, `alpha`, `y` (its top now), `hv` (the hover's share), `acts`,
  `pending` (how long a rise has waited for a flight), `shown` and `game` (`quest`, `name`, `area`,
  `prog`, `exp`, and `ach`, `lv`, `def` as `{ count, most }`), the sprites `base`, `fill`, `pct`,
  per row `rows[k]` (`icon`, `num`, `plus`, `ball`, `anim`, `anim_on`) and `fly[k]` (`icon`,
  `spark`, `frames`), each sprite with `x`, `y`, `shown`, `frame`, `alpha`. `act` while one plays
  (`name`, `t`, `top`, `landed`, `rows`, `fly`, `plus`). `said` (its warnings, each once).
  `game_quest_shown`, `game_name_shown`), `refresh()` (read at the next update), `snapshot()`
  (everything as the game has it, no act), `recompose(n)`, `remake(n)` and `bench(n)` for a cost,
  and `X`, `W`, `H`, `TOP`, `CLOSED`, `OPEN`, `HANDLE`, `FLIGHTS`, `FLY`, `REVEAL`, `HIT_X`.
- `party` (0.4.0): `debug()` (`on`, `alpha`, `near`, `k` (open's share), `W` (its width now),
  `hot` (the row lit), `sel` (the row under the game's key cursor), `mouse_row`, `press`, `pending`,
  `peek`, `keys_on`, `mouse_moved`, `shown` and `game` (`quest`, `left`, `most`, `store`, `fast`,
  `active` per row), `rise` and `ev` (an item's blink: `from`, `to`, `t`), the sprites `bg`, `rows`,
  `edge`, `hot_sprite`, `plus` (each with `x`, `y`, `w`, `h`, `shown`, `alpha`, `cg`, `src_w`),
  `rows_cg`, `fresh_cg`, `blank_cg`, `composed`, `events`, `runs` and `last_run` (the rows it ran),
  `sounds` (the game's sounds it played, by function), `agents`, `game_buttons` (each game button's
  show), `game_count`, `game_mark`, `said`), `refresh()` (read at the next update), `recompose(n)`
  and `bench(n)` for a cost, and `TOP`, `FX`, `H`, `W0`, `W1`, `ROW_Y`, `ROW_H`, `ORDER`, `KEYS`,
  `NEAR_X`, `NEAR_Y0`, `NEAR_Y1`, `NEAR_A`, `EVENT_MS`, `PEEK_MS`.
- `map` (0.5.0): `debug()` (`on`, `alpha`, `k` (open's share), `wheel` and `bar_a` (the bar's
  share), `hot` (`quad`, `map`, `cell`, `floor`, `close`, `far`, `thumb`, `groove`, `lock`) and
  `hot_cell`, `lit`, `sel_area` (the game's key cursor on AREA DISPLAY), `press`, `pending`, `tip`
  (the legend's title) and `tip_k`, `bar_only`, `keys_on`, `mouse_moved`, `variant` (`normal`,
  `fresh`, `blank`) and `size` (the picture drawn, 52 or 198), `plate_look` and `bar_look`,
  `composed`, `events`, `runs` (AREA DISPLAY run), `toggles` (the bar alone), `steps` (the bar's
  moves it made) and `moves` (every camera move), `value`, `most`, `input_age`, `game` (`made`,
  `quest`, `forbid`, `open`, `area_show`, `here`, `goal`, `found`, `ns`, `ew` (per area), `locked`,
  `room_name`, `floor`, `floors`, `floor_name`, `most`), `ev` (a blink: `area`, `ns`, `ew`, `floor`,
  `t`), `rise`, `plate` (`w0`, `full`, `text_w`, `name` as shown), `layout` (`e`, `m`, `x`, `y`,
  `plate`, `bar`), the sprites `glow`, `map`, `hover`, `plate_l`, `plate_r`, `plate_t`, `bar`,
  `thumb`, `tip` (each with `x`, `y`, `w`, `h`, `shown`, `alpha`, `cg`), `agents`, `sounds`, `said`,
  and the game's pieces `game_area`, `game_show`, `game_hide`, `game_scroll`, `game_lock`),
  `refresh()` (read at the next update), `recompose(n)` and `bench(n)` for a cost, `area_xy(i)` (an
  area's place in the game's map of 110), and `RX`, `TOP`, `QUAD`, `OPEN`, `MAP`, `BAR_W`, `BAR_H`,
  `GROOVE_X`, `FAR_X`, `THUMB_W`, `RUN`, `PLATE_H`, `EVENT_MS`, `BAR_MS`, `OPEN_MS`, `CLOSE_MS`.
- `encounter` (0.6.0): `debug()` (`on`, `look` (`on`, `grey`, `off`), `show_k` (shown's share), `d`
  (grey's share), `hot`, `tip` (the legend's text) and `tip_k`, `lit` (the lamp), `walked`,
  `composed`, `reads`, `marks` (the quest marked), `ends` (quests ended), `asked` (what the game last
  asked for its bar), `input_age`, `keys_on`, `mouse_moved`, `game` (`quest`, `steps`, `fights`,
  `held`, `seen`), `v` (`none`, `full`, `fw` (the bar's width), `text` (the box's)), the sprites
  `grey`, `base`, `fill`, `label`, `count`, `glow`, `tip`, `tail` (each with `x`, `y`, `w`, `h`,
  `shown`, `alpha`, `cg`, `rotate`, `src_x`, `src_w`, `add`), `agents`, `said`, the game's bar
  `game_show`, `game_base`, `game_made`, `game_steps`, the walk `dist` and the mark `saved`),
  `refresh()` (read at the next update), `tune(t)` (the grey look's numbers, `GREY`), `bench(n, m)`
  for a cost, and `X`, `Y`, `W`, `H`, `TR_X`, `TR_Y`, `FILL_W`, `TIP_X`, `TIP_Y`, `TIP_W`,
  `FADE_MS`, `LAMP_MS`, `SEEN`, `GREY`.
- `magnum` (0.7.0): `debug()` (`on`, `show_k` (shown's share), `hot`, `tip` (the legend's text) and
  `tip_k`, `composed`, `reads`, `asks` (the game asked about its storage), `loot_reads`, `grows`,
  `asked` (what the game last asked for its gauge), `input_age`, `keys_on`, `mouse_moved`, `vt` (the
  value shown once grown), `was` (where the last growth began), `n`, `store_full`, `store_n`,
  `grow_age`, `full_age`, `store_age`, `game` (`quest`, `n`, `v`, `treasure`), `view` (`f` (the
  bar's height), `full`, `wk` (the warning's share), `text` (the box's), `sv` (the value drawn)),
  `loot` (`id`, `cg`, `name`, `seen`, `rank`, as the legend opened), the sprites `glow`, `red_lo`,
  `red_hi`, `hot`, `base`, `fill`, `veil`, `sweep`, `glint`, `line`, `line_red`, `count`, `max`,
  `max_red`, `tip` (each with `x`, `y`, `w`, `h`, `shown`, `alpha`, `cg`, `src_y`, `src_h`, `add`,
  `tint_g`), `agents`, `said`, and the game's gauge `game_show`, `game_base`, `game_made`,
  `game_value`, `game_max`, `game_blink`), `refresh()` (read at the next update), `bench(n, m)` for
  a cost, and `BX`, `BY`, `BW`, `BH`, `FX`, `FY`, `FW`, `FH`, `BAR_X`, `BAR_Y`, `BAR_W`, `BAR_H`,
  `MAX_X`, `MAX_Y`, `TIP_W`, `TIP_TAIL`, `TIP_TOP`, `AY_MIN`, `AY_MAX`, `FADE_MS`, `GROW_MS`,
  `WARN_MS`, `SWEEP_EVERY`, `SWEEP_MS`, `WARNING`. On a quest's map, `rq.ain.set_global` on
  `◆マグナム最大` and `◆マグナム` and then `refresh()` shows any count, also on a quest without a
  Magnum (the game makes its gauge only for a quest with one).
- `menu` (0.8.0): `debug()` (`on`, `show_k`, `open`, `open_k`, `sys` and `sys_k` (SYSTEM's rows),
  `cur` (the entry under the keys or the mouse), `press`, `hover`, `btn_hot`, `tip_k`, `mouse_owns`,
  `keys_on`, `mouse_moved`, `input_age`, `modal`, `rows` (`on` by row id, `mods`, `vault`, `trivia`,
  `new`), `num` (`money`, `rank`, `pts`, `pmax`, `donations`, `world`), `shown` (the numbers drawn:
  the money before a flying gift), `sub_h`, `layout` (each row's place under the card's inside),
  `card_h`, `asked` (what the game last asked for its footer), `hid`, `rehid`, `pick`, `picked`,
  `picks`, `key_picks`, `sys_runs`, `last_row` (SYSTEM's row given to the game), `opens`, `closes`,
  `map_shuts`, `page_asks`, `row_reads`, `num_reads`, `composed`, `acts`, `gains`, `flights_made`,
  `act` (`t`, `n`, `before`, `frame`), `fly_on`, `fly_frames`, `s2x`, `s2y`, `kk`, `th` (the
  flight's start, scale and turn), `sounds`, `held`, the sprites (each with `x`, `y`, `w`, `h`,
  `shown`, `alpha`, `cg`, `z`, `src_*`, `tint_g`, `rotate`. `coins` and `sparks` the flight's),
  `agents`, `said`, and `game` (`mode`, `shown`, `base`, `mark`: the footer's own state)),
  `refresh()`, `bench(n, m)` for a cost, and `BTN_X`, `BTN_Y`, `BTN_W`, `BTN_H`, `CX`, `CY`, `CW`,
  `IX`, `IY`, `IW`, `ROW_H`, `SUB_X`, `SUB_W`, `SUB_ROW`, `LOW_H`, `SLIDE`, `TIP_X`, `TIP_W`,
  `TIP_TAIL`, `PLUS_R`, `PLUS_Y`, `FADE_MS`, `OPEN_MS`, `SHUT_MS`, `SYS_OPEN_MS`, `SYS_SHUT_MS`,
  `FLY`, `PLUS`, `GS_X`, `GS_Y`, `GE_X`, `GE_Y`, `MAIN`, `SUB`, `lay(sk, sub_h)` and
  `sub_layout(mods)`.
- `modal` (0.8.0): `owner` (`"menu"` while the card holds the mouse and the keys) and `busy()`.
  `map.open_k()` (how far the area map is open) and `map.shut()` (Esc's AREA DISPLAY) are the menu's.

## The layout (0.11.0)

Each piece's place, size, opacity at rest and whether it shows come from `layout.lua`: one layout for
a 4:3 window and one for a wide one, each a line in `rq.store.global` (`layout-43`, `layout-wide`)
naming the pieces off their defaults (`name=anchor,dx,dy,size,opacity,shown[,width]`, the width the
encounter bar's). With nothing kept every piece is at its 0.10.0 place.
- **Anchor and offset**: a piece stands at one of the frame's nine points (`tl`, `t`, `tr`, `l`,
  `c`, `r`, `bl`, `b`, `br`), moved by the offset in game units from that point to the same point
  of its box. The boxes at size 1: the cards' five bodies 1008 × 97.6 (at 8, 664.4), the drawer
  open 300 × 183 (362, 0), the PARTY tab shut 68 × 184 (-12, 428), the area map's square 52 (960,
  12), the encounter bar 230 × 34 (12, 6. Its width 180 to 400), the Magnum bar 12 × 198 (1012,
  100), the menu's button 34 (917, 12). The drawer keeps its top at the screen's top. The tab and
  the bar keep their edge (their overhang grows with their size). A box is kept inside the frame,
  and no larger than it (the cards' size is 1.016 at most on a 4:3 window).
- **Size** 0.75 to 1.5: every picture composed at twice the size (glows and shadows at 2 and
  stretched, as `rq.image.compose` takes 256 layers), every place and hit area times the size.
- **Opacity at rest** 0.3 to 1, full under the mouse, open, with a legend or a warning (each
  piece's `debug()` gives `rest_alpha` and its own blend).
- **Hidden**: the piece starts but draws nothing and takes nothing, and the game's own part it
  stands for stays hidden (its `debug()` gives `on` and `hidden`). Until 0.13.0 a hidden piece was not
  started, and the game's own part came back at its old place, the Magnum gauge in the middle of the
  screen. The menu hidden has no button, and Esc still opens its card. With the area map hidden Esc
  opens the menu at once, and Magnum reads no open map.
- **Popups by side** (`layout.side`): the cards' panel above them in the frame's bottom half and
  under them in its top half. The area map grows from the corner nearest the frame's, its bar and
  plate under it (above it when it grows up and they do not fit), its legends on the middle's side.
  The encounter bar's legend under it or over it, its tail turned. Magnum's legend to its left. The
  menu's card under its button in the top half (its top at 50 at least, under the drawer's bar) and
  over it in the bottom half, on the button's outer edge, beside the button toward the middle when
  it fits neither way, "+N" and the legend on the middle's side.
- A change of the layout starts the pieces it names again (`init.lua`), on the map too.
- Each piece's `debug()` gives `box` (the layout box it started with: `x`, `y`, `w`, `h`, `s`),
  `side` and `rest_alpha`.

## A wide window (0.12.0)

On a window wider than 4:3 with "Drawn at the Window's Size" at Everything, Modern UI asks RQ MOD
2.87.0 for the wide frame (`rq.ui.set_wide`) while the map is the player's (`init.lua`):
- **Asked** while `rq.dungeon.exploring()`, and while it is false (a message, a dialog, a choice
  over the map) as long as the map's 3D is drawn and no picture of the game as large as the screen
  is over it (looked at every 200 ms in `rq.sprite.scene()`, the panel's clear picture and the map's
  colour aside). **Let go** in a fight (the map's 3D suspended), a scene with a picture, Config, the
  save screens, the result screen and off the map: RQ MOD fades the sides to black over 250 ms. A
  transition between screens is drawn 4:3 by RQ MOD.
- **The vault and the status page** opened from the map let it go too. The game sets the footer's
  mode to 18 and 19 for them (`C_StoreItem`, `C_Status`), read each update from `g_sSystemBar`, as
  `rq.dungeon.exploring()` stays true in the vault, whose picture covers only the screen's right
  half.
- **The frame F** is the wide frame (`rq.ui.wide()`. At 1920 × 1080, x from -170.67, 1365.33 wide):
  while it is let go or a transition is drawn, the frame the window would give (RQ MOD's plan done
  again from `rq.ui.window()`), so the pieces keep their wide places through a fight. The layout's
  shape is then `wide` (`layout.shape()`), with its own defaults: the cards at 1.22 (their design
  size) with a step of 267.5 between them (their row's width `w`, 1074.2 at size 1, from 1008 to
  1656.8), the encounter bar 300 wide, the rest as at 4:3 at the frame's corners and edges.
- **The game's boxes** over F: the walk box (`g_sPlayerX.m_rcCheck`) and the wheel's
  (`g_sMapParts.m_rcCheckWheel`). A point the mouse walks toward is drawn into the game's view
  toward its middle, its way kept, as the game stands still for a point outside it.
- **The map's colour** (`g_sMap.m_spColor`, laid over the 3D across the game's width) is named in
  the ask's `stretch`, widened across the frame.
- **"Wide exploration"** off (or `set_wide_enabled(false, false)` for a session): nothing asked and
  the 4:3 layout, also when another mod asks for the frame.
- `modern_ui.wide()` gives `asked`, `left`, `right` (nil at 4:3), `covered`, `tint` and `on`.

## The edit mode (0.13.0)

`edit.lua`, opened by the menu card's row Edit layout (agent `edit-layout`, under Trivia), or by
the Edit layout button on Modern UI's Config page (agent `modern-ui-edit-layout`, beside Reset, one
row so the page ends within Config's box at y 668, which does not scroll) when Config was opened on
a quest's map: that one
opens the edit mode once Config shuts and the map is walked again (`rq.dungeon.exploring()`, the
footer's mode not 18 or 19, no piece holding the modal). It edits the layout of the window's shape
at hand.
- **While open** the modal is `edit` (`modern_ui.modal.owner`): the map takes no click, key or
  wheel (`rq.hud.capture_mouse`, `block_keys`, `block_game_input` while the left button is down)
  and the other pieces take nothing. It shuts as it was kept (no toast) when the map is left or the
  window's shape changes.
- **The marks** (z 8400 to 8433): each piece's box outlined in white and named on a tag (above it,
  below it, at its right end or inside it, the first place clear of the card, the bar and the tags
  before it), the picked one in gold (red with a warning when it lies over another piece, by
  `layout.overlaps`, which insets each box 3 units), a hidden one as a faint box with "hidden". The
  picked piece's anchor (a mint dot on the frame and one on its box), its handle (the corner away
  from the anchor, 11 units), the box where its popups open in blue, and in a wide window the 4:3
  middle's edges.
- **The bar** (216 wide) beside the picked piece toward the frame's middle, clear of the card and of
  the pieces when it can be: its name, offset and anchor, Size and Opacity with - and + (agents
  `edit-size-minus`, `edit-size-plus`, `edit-op-minus`, `edit-op-plus`), Hide or Show
  (`edit-hide`), Reset (`edit-reset`), and notes (its rule, "They fill the width at 100%." for the
  cards, its hidden text, "Over the ..." in red). Composed again only when what it shows changes.
- **The card** (288 × 371) where the menu's card was: the presets (agents `edit-preset-default`,
  `-compact`, `-spread`, `-minimal`, each with a picture of its places, the one in use lit with a
  tick, Custom at the top when none is), the keys (the pad's when `rq.pad.info().last` is the pad),
  Reset all (`edit-resetall`), Cancel (`edit-cancel`), Done (`edit-done`). Its title (`edit-card`)
  drags it. It fades to a third while a piece is dragged outside it.
- **Mouse**: a click picks a piece (a hidden one too), a drag moves it after 3 units, snapping within
  7 units to the frame's edges, its margin of 12, its centre lines (in a wide window also x 0 and
  1024) and the other shown pieces' edges and centres (Shift held: no snapping). The anchor is then
  the frame's point by thirds of where the piece stands (the drawer, the tab and Magnum keep
  theirs). Each update the drag moves it the piece starts again (0 to 0.64 ms a piece). The handle
  sizes it from its anchor by steps of 5% (its outline alone while held, the piece at the release),
  the wheel too (over a piece, else the picked one). Agents: `edit-piece-<name>`, `edit-handle`.
- **Keys**: Tab and Shift+Tab, Page Down and Page Up the pieces in the order encounter, drawer,
  tabs (the mod buttons, 0.14.0), menu, map, magnum, cards, party. The arrows 1 unit (Shift: 10), held repeating after 350 ms every
  50 ms. The numpad's + and - (RQ MOD reads no key past 0x92, so not the main ones) the size by 5%.
  O the opacity 10% less, from 30% back to 100%. H hide or show. Enter done (not while the left
  button is down, as an agent's press holds both). Esc cancel. The keys still down when it shuts
  are hidden from the game until they come up.
- **Pad**: RB and LB (Page Down, Page Up), the D-pad (the arrows), LT and RT (the wheel), Y the
  opacity, X hide, A done (Enter), B cancel.
- **Sizes**: 75% of the default up to 150% (the cards up to 100%, and every piece no larger than the
  frame), opacity 30% to 100%.
- **Presets** (`layout.PRESETS`, `layout.preset`): Default, Compact (every piece at 85%, 4 units
  from the edges, the menu left of the area map, Magnum under them), Spread (the corners, the tab
  and Magnum halfway up), Minimal (no encounter bar and no Magnum, the rest at 60%).
  `layout.preset_now()` names the one the layout is (every box within 0.5).
- **Done** (Enter, A) keeps the layout (`layout.save`), **Cancel** (Esc, B) puts the kept one back
  (`layout.revert`), each with a toast ("Layout saved for 4:3 windows.", "Cancelled. The layout is
  as it was."). Reset all sets the defaults, Reset the picked piece's.
- `modern_ui.edit.debug()` gives `open`, `shape`, `pick`, `hover`, `hot`, `drag`, `guides`,
  `changes`, `card`, `bar`, `preset`, `moves`, `key_moves`, `wheels`, `clicks`, `composed`,
  `frames`, `pad`, `warn`, `sprites`, and shut `last` (`keep`, `changes`, `shape`).
  `modern_ui.edit.bench(n)` an update's cost in µs. `modern_ui.layout.kept(shape)` and
  `set_kept(shape, line)` the kept lines.

## The mod buttons, the balloon and the wide screens (0.14.0)

Needs RQ MOD 2.88.0.
- **The mod buttons** (`tabs.lua`, the layout's piece `tabs`, "Mod buttons" in the edit mode): while
  Modern UI is on, `rq.gamebutton.hide("map", true)` hides the game's tabs of the group `"map"`
  (still made, no agent control), and up to four of `rq.gamebutton.groups()`' map entries that are
  `shown` and `placed` with a `button`, read every 200 ms, are square buttons of 34 × 34, 6 apart,
  from the box's end nearest the menu's button (at 4:3 the first at 877, 12, the second at 837). Each
  is the marble square with the entry's icon fitted in 24, greyed (and dimmed) when not `enabled`.
  The mouse on one: a gold glow and, after 500 ms, its legend left of it (the label, the tip's lines,
  "Not now." when greyed) in the navy frame with a tail. A click hands the entry's button to the
  map's loop through an after hook on `T_Map@checkKey`, so RQ MOD runs its `on_click` with the
  game's click sound, or the error sound when greyed. Enter over a button is kept from the map.
  Agents: each button under its entry's id (`loot-preview.previews`). Off, or hidden by the layout:
  the game's tabs back when Modern UI turns off.
- **The balloon** (`balloon.lua`): after `T_MapMessage@showFrame` (`迷宮台詞_表示`), the game's
  frame (`g_sMapMessage.m_sFrame`) is set again and moved so its tail's tip (x 0 or 269, y 56.5 of
  its 270 × 80) is on the speaker's portrait on its card (`cards.portrait(rank)`), a quarter down
  it: on its right edge with the frames 1 and 3, or on its left edge with 2 and 4 when the frame
  would leave the screen past it (the card at the right end). The tense lines keep the navy frames
  (3 and 4). While the cards fade (under another mod's page, a dialog) the frame is hidden by
  `T_BattleMessageFrame@setShow` and shown again with them. On a wide window its sprites (the frame
  and its text lines) are named in the wide frame's `free`, so a card in a band keeps its balloon
  there. `modern_ui.balloon.debug()` gives `places`, `hides`, `hid`, `last` (`rank`, `frame`, `x`,
  `y`, `tip_x`, `tip_y`, `portrait`) and `sprites`.
- **The wide screens** (`init.lua`, `bands.lua`): besides the map, the wide frame is asked in a fight
  (`CBattleMode@IsCreated`) while "Wide fights" is on and under the quest storage screen
  (`rq.ui.quest_storage()` not nil, also Abandon's question with items, CG 11319). On every other
  screen (the title, the hub, the menus, the scenes, a fight with "Wide fights" off, a screen over
  the map) it is asked as kind "screen" while "Bricks at the sides" is on, its bands fading over
  2 s when a transition stops the frame (the game's fades dim them only).
  In a fight the fight background's colour (`g_sBattleBackground.m_spColor`) is named in `stretch`.
  The bands (z 290) are two sprites made at their first showing and made again when the game takes
  them away (the title removes every mod's sprite): in a fight from y 378 (the fight's 3D above) down,
  on the 4:3 screens the whole height, CG 10021's bricks with its gold line toward the game's picture
  from its first whole course (row 19, no line along the top), its bricks repeated past the panel's
  foot (from its mortar row
  753 back to 465, the same bond) down to the band's foot. On the result screen after a win
  (`g_sBattleResult.m_spBase` made, kind "result") the bands the whole height: CG 10300's first or
  last 12 columns (its blue with no text or line) repeated across from y 0 to 378, the bricks under
  it. Under the storage screen the leaves of CG 11320's left part (its clean 0 to 474) at the same
  alpha. `modern_ui.bands.debug()` gives `kind`, `shows`,
  `composed` and `sprites` (`left`, `right`). `modern_ui.wide()` also gives `kind` ("map", "fight",
  "result", "storage", "screen"), `fight`, `result`, `cover_cg`, `fight_tint`, `tint_asked`, `fights_on` and
  `borders_on`. `modern_ui.set_option(key, on)` sets "wide_fights" or "borders" for the session
  (nil gives the setting back).

## Tested in the game

The Test Lab's scenario `modern-ui`, on quest 126's map with the area's objects taken away (a chest
on a walk's way opens its message): the game's view and boxes with it off, the mouse held over the
panel walking nowhere and the wheel there zooming nowhere. Then it turned on there (the view, the
3D's sprite, the walk's and the wheel's boxes, the panel's picture clear and still shown), the mouse
held at the right, top and left edges walking against the arrows' walks back, a click left of the
party picking a point the left arrow's way and the party walking there, a click where the panel was
taken, the wheel there, the pad's stick walking its way as with it off, Space into the keys' mode
and out (the mouse put on the screen's middle), a fight and the map after it, off again on the map,
the quest left with it on (the result screen keeping the panel's picture), and the quest started
again with it on. The frames and the CPU off and on, twice each way.

The scenario `modern-ui-cards` (0.2.0), on quest 126's map with the area's objects taken away: the
game's cards hidden with it on and back with it off. The five cards' places and what each shows
against the status page's data (`rq.chara.get`, `rq.chara.slots`). A tile's uses at 0, every skill's
(SPENT) and back. Poison, near death and low HP (the crimson bar) and back. The mouse over a card
(lifted, its panel). Every card's panel, each skill's name at 7.5 or more inside its room and a
passive skill's as wide as its row (0.9.0), and the game's two longest names (Self-Destruct
Preparation 1, with uses, and Electric Brawling Knowledge) on the first card and taken back, then
Alice's Protection (at 6 in 0.8.0) the same way. A click to that rank's status page and the right
button back. The keys' mode (Space, the first card under the game's cursor, Right to the next, Up
off the cards, Down back, Enter to its status page). The quest storage and a fight hiding the cards,
and the map after each. Off again on the map. The result screen's cards the game's. The frames and
the CPU off and on. Shots at the game's size and with the window at 1440 × 1080.

The scenario `modern-ui-drawer` (0.3.0), on quest 126's map with the area's objects taken away: the
game's quest panel and area name hidden with it on and back with it off. What the drawer shows
against the game's own values. Closed and opened by the mouse, a click on it walking nowhere. An
EXP bonus and two achievements placed beside the party and walked onto (the second at its most, its
ball lit), each flight's icon on its turned path from the party into its number and the game's own
flight off the screen. A fight's two flights at once (`レベル配置敵`) in HD mode. A level-up bonus
at its most (`レベル＋１`). A rise with no flight and a fall. The progress's bar and its blink from
90%. An area's name under the quest's, and none. A placed enemy beaten and its flight after the
result screen. The quest storage and a fight hiding the drawer. Off again on the map. The result
screen's quest part the game's. The costs. Shots at the game's size and with the window at
1440 × 1080.

The scenario `modern-ui-party` (0.4.0), on quest 126's map with the area's objects taken away and
four items in the quest storage: the game's buttons, the reinforcements' count and the storage's
mark hidden with it on and back with it off. What the tab shows against the game's own values. Shut
at 55% and whole near the edge, open on each row by the mouse and shut again, with its width and the
agents' rows. A click off its rows walking nowhere. An item into the storage blinking its cell with
"+1", and two at once. A click on each row (the party screen and back, the quest storage and back,
Fast Move on and off, Abandon's storage closed with the quest kept). Party locked (the error sound,
no screen) and with no limit (99/99). The keys' mode's P, Q, W and Delete with the column open a
moment, the arrows up and down the column from the last card, Right from Abandon to the cards, and
Enter. A fight hiding it. Off again on the map. The result screen without it. The costs. Shots at
the game's size and with the window at 1440 × 1080.

The scenario `modern-ui-map` (0.5.0), on quest 70's map with the area's objects taken away and AREA
DISPLAY off at first (the camera's lock and saved length put back at the end): the game's area map,
AREA DISPLAY, camera bar and LOCKED hidden with it on and back with it off, the screen still
`dungeon`. The square against the game's areas, passages, party and goal (`rq.dungeon.areas`). The
mouse on it (its glow, its legend, the select sound). A click opening it over the corner and
shutting it (the game's AREA DISPLAY each time, the click sound), `area-show` and `area-hide`. An
area's outline and legend in the open map, the party's area titled by its square from the engine's
row and column (0.9.0), none on an area not found. The camera's bar by the wheel with the map shut,
Close and Far by the agents and held to each end, the error sound at an end, the thumb dragged, a
click on the groove, LOCKED (the error sound, the bar and the saved length kept. Camera Zoom's range
puts the lock's bar at 3 of 25). The keys' mode (Up from the last card through the PARTY tab onto
the hidden AREA DISPLAY, M and Enter each way, PgDn and PgUp, Down to Abandon and Up back). No area
map, with the game's `◆クエストエリア表示禁止` set on the same map (the grey square lit white, a click showing
the camera's bar alone and again hiding it, off and on again). A fight hiding it. Off again on the
map. The result screen without it. The Lab's quest of two floors (the plate and its legend, a click
on it opening nothing, a new area reached by `rq.dungeon.go` blinking with the map shut, the second
floor reached so lighting its plate, its long name cut with "...", the open map with the plate and
the bar under it). The costs. Shots at the game's size and with the window at 1440 × 1080.

The scenario `modern-ui-encounter` (0.6.0), on the Lab's quest `testlab:mui-enc` (the Cave's stock
rooms: area 6 with no random fights, its start, and area 7 with 30 steps. Every fight from the map
cancelled by `rq.encounters.on_encounter` so the bar fills and the party walks on): hidden at the
quest's start and never shown in its first area. Shown in area 7 with the quest marked, its count
and bar from the walk, its pieces and the agent at their places, the game's bar hidden though the
game asks for it. Off on the map (the game's bar back) and on again. A step counting. The mouse on it
(the legend, its tail, the glow, a click walking nowhere). The keys' mode (the resting mouse lighting
nothing, the mouse moved lighting it, the mouse parked on the screen's middle out of it). Full (the
red bar, "!", the lamp's blink). Held by a mod (grey, a step not counting, its legend). A fight
hiding it. Grey in area 6 with "－" and its legend, and shown again in area 7. The result screen
without it. The mark forgotten at the quest's end and the plate hidden again at the next run's start.
The costs. Shots at the game's size and with the window at 1440 × 1080.

The scenario `modern-ui-magnum` (0.7.0), on quest 126's map with the area's objects taken away and
its random fights held (the Lab's save: 0 of 30, the treasure rolled at each start, a kind the save
knows in both runs): none at the hub. Shown with the game's own Magnum at the quest's start, then
set to 3 of 8: the plate, its line, the bar from the bottom of its trough, the count and the agent
at their places, the game's gauge hidden though the game asks for it. Off on the map (the game's
gauge back) and on again. The legend (its tail at the mouse's height and held at the bar's ends, the
glow, a click walking nowhere). The treasure as Loot Preview's row has it, known and not (each item
of its kind marked unidentified a moment: the game's grey picture and "Unidentified item"), and no
row without a treasure. The open area map taking the mouse at its edge. The keys' mode (the resting
mouse lighting nothing, the mouse moved lighting it). A won fight against the Cockroach (hidden in
the fight, the game's Magnum one more, 3 of 8 while the HUD fades in, then the growth, the count's
jump and the glint at the new top). Full (MAX, the gold glow, the light rising, the game's gauge
never blinking, over the most still MAX). Full with the quest storage full (15 of the Lab's charms,
the game's own question answering yes: the crimson line, veil and MAX, the glow pulsing, the warning
in the legend) and gold again with room. The result screen and the hub without it. The costs. Shots
at the game's size and with the window at 1440 × 1080.

The scenario `modern-ui-menu` (0.8.0), on quest 126's map with the area's objects taken away and its
random fights held, the game's system menu answering four rows itself all along (Suspend Save,
Network, Title Screen and Exit Game, never run, as they would leave the game's window): the game's
footer hidden on the map though the game asks for it, no blink where its money was after a gift, its
NEW hidden. The button, its legend and its agent, the cards and the PARTY tab 32 pixels lower. The
NEW on the button and on Trivia's row. Off (the game's footer back with its numbers and its blink.
The vault, Trivia and the keys' cursor as the game has them) and on again. The menu opened by a
click and by Esc, shut by Esc, the right button, a click outside and the button again, the cards
taking nothing under it. A click still held after the menu shut walking nowhere. Esc shutting the
open area map first. SYSTEM's rows by a click, by Z (also in the keys' mode) and by Right, their
agents and states. The keys through the card. Load greyed without an autosave and lit with one, its
question answered No. Mods only with a mod's entry. Every row through the game's flow up to
`システムメニュー_処理`, the game's menu never shown (Config and Backlog run and closed). VAULT and
TRIVIA by a click, by X and C and by the card's keys, each screen's footer against the game's own,
Trivia's with the footer shown as the game shows it. TRIVIA greyed (the error's sound, by a click and
by C). The arrows from each card past the footer's place and back to the card. A pickup's gold
watched frame by frame (its path into the button, the game's flight off the screen, the glint, "+N",
the card's money counting it as it lands) and with the card open. Trivia's own keys. The result
screen and the hub with the game's footer and no button. The costs. Shots at the game's size and
with the window at 1440 × 1080.

The scenario `modern-ui-costs` (0.9.0), on quest 126's map at rest with the area's objects taken
away and its random fights held, the mouse over the 3D away from every piece: every piece shown at
once (the encounter bar hidden, as the quest's fights are held), the time until they all show the
first time on a boot and again, with the longest update meanwhile. The pictures the game holds
before and after. One update of every piece together (each piece's `bench`). The frames, the time
between them and the swap's share of it, and the CPU off and on, three times each way at
1024 × 768 and twice with the window at 2048 × 1536 in HD mode, each with VSync on (the Lab's save)
and off (the game's own setting, put back after). An area's entry off and on, three times each way,
on the Lab's quest `testlab:mui-costs` (two of the Cave's stock rooms with no fights, the area
changed by `rq.dungeon.go` from a job). The mod's own start. Shots at the game's size and with the
window at 2048 × 1536.

The scenario `modern-ui-fades` (0.9.0), on quest 126's map with the area's objects taken away and
its random fights held, the game's system menu answering four rows itself (as `modern-ui-menu`):
every piece's fade recorded every 30 ms after each of the game's updates, with the game's
transitions named, through the events the map can show: the game's own (Abandon's question
answered No, the escape device's question, a trap, a chest's messages and the item's card, an item
from somewhere into the quest storage, a scene of the game's, a warp between areas), a mod's
(`rq.ui.confirm`, `notice` and `ask`, `rq.scene.play`, a scene file, a custom object's scene) and
every piece at once through a fight and its result screen, the Party screen and the quest storage
from the PARTY tab, the vault from the menu's card, a status page from a card, Config and Backlog.
For each, every piece at 0 within 600 ms and never back while it lasts, none drawn again after the
game's crossfade (0.9.0), no agent listed, the mouse lighting nothing and a click taking nothing,
and every piece back within 1.5 s of the map taking input again. A member's line on the map and H
in the keys' mode, where the HUD stays. A page of the kit over the map, which `rq.hud.captured()`
names to Modern UI as the Lab's (false for the Lab's own call and with no page), with a click on
the PARTY tab as it fades out acting on none, the same checks as an event, and Esc closing it. A
shot of each.

The scenario `modern-ui-drag` (0.10.0), on quest 126's map with the area's objects taken away and
rank 5 left empty in the hub: rank 1 dragged onto rank 2 with a poisoned member and a downed one at
0 HP (while held, the copy over rank 2, the card left dimmed, the empty place's box, rank 2 lit, the
input the cards'. After, the ranks swapped, each status, HP and place as before, the Party screen's
count of changes the same, the cards at their places). Rank 3 onto the empty place and back. A drop
on its own place, one off the cards and a drag under a notice moving nothing. A click without
moving opening the status page. The keys' move (Space, Enter held, Right, Enter) swapping ranks 1
and 4 with no status page opened after, Esc cancelling it with no menu, Enter tapped opening the
status page, the pad's A held then B cancelling. And `rq.party.set` swapping two ranks with the
poisoned and downed members, which keep their status and HP from RQ MOD 2.86.1. Shots of a drag
over a card and over the empty place, the keys' move, and a drag with the window at 1440 × 1080.

The scenario `modern-ui-layout` (0.11.0), on quest 126's map with the area's objects taken away:
each piece's box at its 0.10.0 place with nothing kept. A layout read as the one in use and never
kept, every piece moved (the cards above the middle with their panel under them, the map to the
bottom left, the encounter bar to the bottom right, the menu along the bottom, the drawer along the
top, the tab and Magnum along their edges), each piece at its box and side. Every piece at sizes 1.5
and 0.75. Every piece at an opacity of 0.4 at rest. Each piece hidden alone (started hidden, the
others at their boxes). A change kept, read back and reset. Shots of each, with the window at 1440 × 1080
too.

The scenario `modern-ui-wide` (0.12.0), on quest 126's map with the area's objects taken away: at
1024 × 768 the 4:3 places with Modern UI asking and no wide frame. At 1920 × 1080 the wide frame
shown, the layout's shape and frame, each piece at the wide default's place and started there, the
menu's card inside the frame, the walk and wheel boxes over it. With the camera held near the party
a click on the floor in the left band walking there and the walk button held toward the right band
walking that way, the wheel in the left band zooming. A dialog over the map keeping the frame. With
"Wide fights" and "Bricks at the sides" held off, the vault and a fight letting it go with the layout kept, and the map after each asking again. "Wide
exploration" off putting the 4:3 places back and on again. Costs with VSync off. 1024 × 768 again
(84 checks). Shots of the map, the menu's card open, the dialog and the fight at 1920 × 1080.

The scenario `modern-ui-edit` (0.13.0), on quest 126's map with the area's objects taken away and its
random fights held, the lines kept for both shapes put aside and put back at the end: a piece's
restart timed. The edit mode opened from the menu's row (the card under the menu's button, Default
lit, nothing picked, its agents), a click held on the floor and an arrow held walking nowhere. Tab,
Shift+Tab, Page Down and Page Up round the pieces, a click picking the map with its bar. The map
dragged near the middle and snapped to both centre lines (the guides shown while held, its anchor
then the middle), dragged with Shift and placed freely, moved by the arrows (1 unit, Shift 10), sized
by the keypad's + and -, the wheel over it, the bar's - and + and the handle (the piece as it was while
the handle is held, sized from its anchor at the release), faded by O and the bar, hidden and shown
by H and the bar's Hide, dropped on the menu's button (red, with the bar's warning) and put back by
Reset. The drawer moving along the top only, the PARTY tab and Magnum up and down only. Compact,
Spread and Minimal (every piece at its box, Minimal's two started hidden with the game's gauge and
bar still hidden), a move making it Custom, Reset all. Costs at rest and drawn again. Cancel and Esc
putting the kept layout back and the map walking again, Enter and Done keeping it. The pad: RB and LB
round the pieces, the card's keys the pad's, the D-pad moving the map and not the party, Y, X, LT
larger and RT smaller, B cancelling. Config's page ending within its box (y 668, Reset beside Edit
layout), its Edit layout pressed on the Mods page and the edit mode open on the map once Config
shuts. At 1280 × 720 the wide layout edited and kept apart from the 4:3 one (154 checks). Shots of each, the wide one of the window.

The scenario `modern-ui-tabs` (0.14.0), on quest 126's map with the area's objects taken away and its
random fights held, with a tab of the Lab's own greyed on demand: off, Loot Preview's tab the game's
with its icon and tip listed and its agent. On, the group hidden with both tabs still made, the two
buttons in order left of the menu's (877 and 837), their sprites and agents. The legend under the
mouse, the greyed one's legend, its click handed to the map with the error sound and its
`on_click` not run. Loot Preview's click with the click sound, its window holding the mouse and the
buttons fading under it, back after Esc. Hidden by the layout and off again (the game's tabs back).
A line from each rank: its frame (3 for a tense line, 2 for the card at the right end), the tail's
tip on the portrait's edge a quarter down it, the frame's sprite there. Hidden under the Lab's page
and back. At 1920 × 1080 the row at the wide place and a line from the first card in the left band,
its sprites in the free list (64 checks). Shots of each.

The scenario `modern-ui-bands` (0.14.0), on quest 126's map at 1920 × 1080: Abandon's question with
two items in the quest storage keeping the frame with the leaves in both bands, then the map's
again. A fight asking for the frame with its colour stretched and the bricks from y 378, the result screen
after the win with its blue the whole height of the bands, the map's after it, and with "Wide fights" off the fight a 4:3 screen with the bricks the whole
height. The title screen with the bricks the whole height, none with "Bricks at the sides" off, and
the hub with them after it and under a scene's line. Back on a map, the mod buttons made again (53
checks). Shots of the storage screen, the fight, the result screen, the fight with it off, the
title, the hub and the scene.
