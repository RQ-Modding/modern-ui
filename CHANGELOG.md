# Changelog

Each section is a version of the mod, the `version` in `mod.json`. The release workflow copies the
section of a tagged version into the release notes.

## 0.9.0 (not released)

From a first play of 0.8.0. Needs RQ MOD 2.86.0.
- The area map names an area by its square, as players and the wiki do: the row's letter from the
  top (A to D) and the column's number from the left (1 to 4), "B3" where it said "Area 7".
- Abandon's legend in the PARTY tab is "Quest Storage is lost".
- A skill's name in a card's panel takes the room its row has: up to the uses, or to the row's end
  when it shows none, as large as fits there and larger than before, its letters closer before it
  gets small. A long name such as Alice's Protection no longer shrinks to an unreadable size.
- The HUD no longer comes back for a moment over a screen opened from the map (the Party screen,
  the quest storage, the vault, a status page): it leaves with the game's own crossfade and shows
  again when you can walk.
- Under another mod's page or window over the map (such as Loot Preview's) the HUD fades out as
  under the game's dialogs, and comes back when it closes: it stayed shown around it, and a click on
  a card beside the window opened that character's status page under it. A click, Enter, S or Esc
  on a piece while it fades out does nothing.

## 0.8.0 (not released)

The menu.
- On a quest's map the game's footer gives way to a button at the screen's top right: the cards'
  marble in their gold line with SYSTEM's gear. A click on it, or Esc, opens a card under it in the
  cards' frame: SYSTEM, whose rows open under it (Suspend Save, Load, Config, Backlog, Network, Mods
  when a mod adds to SYSTEM's menu, Title Screen and Exit Game, each with the game's icon), the Vault
  and Trivia, each with the game's own button, what it is for and its key, then the money, the
  charisma (its rank, its points and the game's bar), the donations and the world's plate. A row
  that can do nothing now is greyed, and Load says "no autosave" when there is none. CG Mode and
  Music Mode are left out on the map.
- The mouse lights a row and a click runs it as the footer's button or SYSTEM's row did; the game's
  own SYSTEM menu never shows. Esc, Space, the right button, or a click outside or on the button
  shuts it; with the area map open, Esc shuts the map first. In the keys' mode Z opens SYSTEM's rows
  and X and C run the Vault and Trivia as the footer's keys did; open, the arrows and Enter go
  through the card (Right opens SYSTEM's rows, Left shuts them). The key cursor passes the footer's
  place by, and the opposite arrow takes it back to the card it left.
- The mouse on the button shows its legend. Trivia's NEW shows on the button and on its row while
  there is something new.
- Gold picked up flies into the button: the game's coins at the party and its sparkles on a path
  turned into the button, then a glint and "+N" beside it. The card's money counts it as it lands.
- While the card is open the other pieces take no mouse or keys. The cards and the PARTY tab stand
  32 pixels lower, where the footer was.
- The game's footer is hidden on the map and its numbers never blink there; it comes back on the
  vault and the status page opened from the map, in Trivia opened from it (whose keys reach the
  footer's buttons), and when Modern UI is turned off. Agents find the
  button as `menu`, and while the card is open its entries.

## 0.7.0 (not released)

The Magnum bar.
- On a quest with a Magnum the fights won toward its treasure stand on a thin bar at the screen's
  right edge, in the place of the game's gauge: the cards' frame cut thin, the game's own bar
  filling from the bottom in a card's EXP trough, and at its foot the fights won of those needed in
  the game's number box ("3/8"). A won fight grows the bar once the map shows again, the count jumps
  and a light flashes at the bar's new top.
- Full, the box shows the game's MAX, the bar glows gold and a light rises up it. When the quest
  storage is full too, so the treasure would be lost at the clear, the line, the bar and the MAX
  turn crimson and the glow pulses, until the storage has room again.
- The mouse on the bar lights it and shows its legend left of it, at the mouse's height: the fights
  won and left, the warning when the storage is full, and the treasure when a mod knows it ahead
  (Loot Preview): its icon and name, or for an item you have not seen the game's grey picture of its
  kind (WEAPON, ARMOR, ITEM or SPECIAL) and "Unidentified item". A click there walks nowhere, and
  where the open area map is, the map takes the mouse.
- The game's Magnum gauge is hidden on the map and comes back when Modern UI is turned off. Agents
  find the bar as `magnum`.

## 0.6.0 (not released)

The encounter bar.
- On a quest's map the steps to the next random fight stand on a plate at the screen's top left, in
  the place of the game's bar: "Encounter", a bar that fills as the party walks, in the trough of a
  card's EXP, and the steps left in the game's number box. Full, the bar is the game's red one, the
  box shows "!" and the label turns red and blinks with the game's lamp.
- Each quest starts with the plate hidden, and the first area with random fights shows it. From
  then to the quest's end an area without them, or one where a mod holds them, greys it (a dash in
  the box, or the count where the walk stopped), and an area with them shows it again. Whether the
  quest went through such an area is kept with the save, so a Resume keeps it.
- The mouse on the plate lights it and shows its legend under it: the steps to go, the 1 in 10
  chance of a fight at each step once the bar is full, or why it is grey. A click there walks
  nowhere.
- The game's encounter bar is hidden on the map and comes back when Modern UI is turned off. Agents
  find the plate as `encounter`.

## 0.5.0 (not released)

The area map.
- On a quest's map the game's area map is a small square at the screen's top right, drawn from the
  game's own pictures as the game lays them: the areas found, the passages between them, where the
  party is and the goal. The mouse on it lights it with its legend; a click (or M or Enter on it in
  the keys' mode) opens it over the corner into the game's map at 1.8 times, its top right corner
  held, and a click on it shuts it. Whether it is open is the game's AREA DISPLAY, kept with the
  save. In the open map an area under the mouse is outlined with its name.
- A new area blinks in the square for three seconds and lights it; the map does not open by itself.
  On a mod's quest of floors the floor's number and name stand on a plate under the map, lit for a
  moment on a new floor; a long name is cut with three dots.
- The camera's bar (Close, the groove, Far) sits under the open map, and shows a moment under the
  square when the wheel, PgUp or PgDn moves the camera. Close and Far step it (held, they go on),
  the thumb drags and a click on the groove puts it there, all through the game's own bar, so the
  camera's length is the game's and saved as before. While the camera is locked (a quest not cleared
  yet) LOCKED takes the groove's place and a click plays the game's error sound.
- On a quest with no area map the square is grey, and a click on it shows the camera's bar alone.
- The game's AREA DISPLAY, area map, camera bar and LOCKED are hidden on the map and come back when
  Modern UI is turned off. Agents find the square as `area-show`, the open map as `area-hide`, and
  the bar's arrows as `camera-close` and `camera-far`.
- Needs RQ MOD 2.85.1, which names the map's screen `dungeon` while none of its buttons shows.

The cards' frame, round the quest drawer, a card's panel and the PARTY tab:
- Its left side is the card's own left side, so its light runs down to the bottom corner as the
  right side's does; it was a thick, blurred line, darker than the corner it met.
- Under the drawer's handle line the marble is the card's band beside its portrait at nearly its
  own size, so the quest's name and the area's no longer sit on a soft, stretched marble.

## 0.4.0 (not released)

The PARTY tab.
- On a quest's map the map's buttons are one column at the screen's left edge, above the cards, in
  the cards' frame: Abandon, Fast Move, Quest Storage and Party from the top, each with its icon
  (an X, the fast-forward arrows, the storage's fifteen cells, the reinforcements left), its name and
  key (Del, W, Q, P), a short legend and its value in the game's number box (OFF or ON, the items
  of 15, the reinforcements left of the most, 99/99 with no limit). Shut, the column shows only the
  icons, at 55% away from the screen's edge and whole near it; the mouse on it opens it, and a click
  on a row runs the game's own button with its sounds, so the party screen, the quest storage and
  the question to abandon are the game's. A locked PARTY reads "Party cannot be changed." and plays
  the game's error sound.
- In the keys' mode (Space) P, Q, W and Delete do what they do in the game and open the column a
  moment to show it; the arrows go through the column from the area map to the cards, and Enter runs
  the row under the cursor.
- An item into the quest storage blinks its new cells for three seconds, the column whole and "+N"
  beside it.
- The game's buttons, the reinforcements' count and the storage's mark are hidden on the map and
  come back when Modern UI is turned off. Agents find the rows under the game's names (`party`,
  `storage`, `walk-fast` or `walk-slow`, `abandon`).

## 0.3.0 (not released)

The quest drawer.
- On a quest's map the quest's name, the area's name under it and the progress hang from the top
  of the screen in the cards' frame, in the place of the game's panel on the right: closed, the
  drawer shows only that handle, the progress as a bar and its percent, blinking from 90% as the
  game's does. The mouse on it brings the drawer down whole: the achievements, the count of level
  ups and the placed enemies defeated, each with its +1 ball lit at its most, and the EXP bonus, as
  the game's panel shows them ("－" for a bonus the quest lacks). A click on the drawer walks
  nowhere.
- A pickup (an achievement, an EXP bonus) and a fight's bonuses (a level up, a placed enemy
  defeated) bring the drawer down to their row while the game's own flight plays from the party
  into the row's number, its path turned to end there. As it lands the number changes, "+N" blinks
  three times as on the game's panel, a bonus at its most lights its ball with the game's own
  animation, and the drawer goes back up. A number that rises with no flight shows its "+N" too.
- The drawer is drawn from the game's own pictures and Flash files, at twice its size so HD mode
  shows it sharp, and fades out with the cards under the game's windows. The game's quest panel and
  the area's name are hidden on the map and come back when Modern UI is turned off; the quest
  storage's mark stays the game's until the PARTY tab.

## 0.2.0 (not released)

The party's cards.
- On a quest's map the party's five cards are Modern UI's, along the bottom in the ranks' order 1, 4,
  2, 5, 3, the front row higher: the face, the class, the name and the level, HP as a bar and a
  number, the equipped skills as tiles in the game's colours with their uses, EXP, LV LIMIT at the
  level cap, SPENT when no skill but Standby has a use left, the fight's marks for poison, stun and
  near death, and the HP bar crimson and pulsing under a third of the most. Each card is drawn from
  the game's own pictures, at twice its size so HD mode shows it sharp, and made again only when
  what it shows changes.
- The mouse over a card lifts it and opens a panel with the name, the level and its cap, the class,
  HP, EXP and every equipped skill with its uses; a click opens that character's status page. In
  the keys' mode (Space) the game's own cursor moves over the cards as over its own, with the
  arrows in the game's order, and Enter or S opens the status page.
- The cards show while the party explores and fade out under the game's windows (the quest
  storage, the status page, a fight, an event). The game's own cards are hidden on the map and come
  back when Modern UI is turned off; the result screen at a quest's end keeps the game's.
- Moving a party member by dragging a card, and the party overview, come with the PARTY tab.

## 0.1.0 (not released)

The prototype's first step, the frame.
- On a quest's map the 3D fills the whole screen (it was a window of 800 by 600 in a frame): the
  party walks by the mouse held anywhere on the screen, by a click on a point, by the arrows and by
  a gamepad as before, and the wheel zooms anywhere on it. Leaving the keys' mode (Space) puts the
  mouse on the screen's middle, where it walks nowhere, as the game put it on its window's middle.
- The map's panel picture is gone; the game's own pieces (the names, the buttons, the quest's
  numbers, the area map, the cards, the footer, the encounter bar, Magnum) stay where they were
  over the 3D until Modern UI's own replace them. The result screen at a quest's end stays the
  game's, with its frame and the panel's picture.
- Config, Mods: "Modern UI on a quest's map", on by default; off, the game's own map screen comes
  back at once.
