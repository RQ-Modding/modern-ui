# Modern UI

A modern exploration HUD for Rance Quest Magnum on a quest's map: the 3D over the whole screen and
the game's panels made into lighter pieces round it, in the game's own style.

**A prototype, not released yet.** The 3D fills the screen, and the party's cards, the quest
drawer, the PARTY tab, the area map, the encounter bar, the Magnum bar and the menu are new, in the
place of the game's panel and footer.

## What it changes

- **On a quest's map**, the 3D fills the whole screen instead of a window in a frame. Walking works
  as before: the mouse held toward a direction anywhere on the screen, a click on a point, the
  arrows, a gamepad. The wheel zooms anywhere over the map.
- **The party's cards** along the bottom: the face, the class, the name and level, HP as a bar and
  a number, the equipped skills with their uses, EXP, SPENT when the skills are used up, and the
  marks for poison, stun and near death, with the HP bar pulsing crimson when it runs low. Put the
  mouse over a card for every skill and its uses; click it for the character's status page. In the
  keys' mode (Space) the arrows go through the cards and Enter opens the status page.
- **The quest drawer** at the top of the screen: the quest's name, the area's under it and the
  progress. Put the mouse on it and it comes down with the quest's bonuses (achievements, level
  ups, placed enemies defeated, each with its ball lit at its most) and the EXP bonus. When you pick
  one up, or a fight adds to one, the drawer comes down by itself and the game's own flight lands
  on its number, "+N" blinks, and the drawer goes back up.
- **The PARTY tab** at the left edge, above the cards: Abandon, Fast Move, Quest Storage and Party
  in one column, shut to their icons until the mouse comes. Open, each row has its key, a short
  legend and its value (Fast Move's ON or OFF, the items in the quest storage, the reinforcements
  left); a click runs it as the game's button did. P, Q, W and Delete work in the keys' mode as
  before, and the arrows go through the column. An item that goes into the quest storage blinks
  in its cells.
- **The area map** at the top right: a small square with the areas you have found, where you are and
  the goal. Click it (or press M in the keys' mode) and it opens over the corner; click it again to
  shut it. In the open map, the mouse on an area names its square as players do (A1 at the top left
  to D4 at the bottom right). A new area blinks in it. Under the open map is the camera's bar:
  Close, Far and the thumb move the camera as the game's bar did, and the wheel, PgUp or PgDn show
  it a moment under the square. On a mod's quest of floors the floor's number and name are on a
  plate under the map.
- **The encounter bar** at the top left: the steps to the next random fight, a bar that fills as
  you walk and the steps left in its box; full, it turns red with "!" and blinks. It shows from the
  quest's first area with random fights, and after that an area without them greys it. Put the
  mouse on it for its legend.
- **The Magnum bar** at the right edge, on a quest with a Magnum: the fights won toward its
  treasure, filling from the bottom, with "3/8" at its foot. Full, it shows MAX and glows gold; if
  the quest storage is full too (the treasure would be lost), it turns crimson and pulses until you
  make room. Put the mouse on it for its legend, with the treasure when Loot Preview knows it.
- **The menu** at the top right: a button with SYSTEM's gear. Click it, or press Esc, and a card
  opens under it: SYSTEM (click it and its rows open: Suspend Save, Load, Config, Backlog, Network,
  Mods, Title Screen and Exit Game; Load is greyed with "no autosave" until there is one), the Vault
  and Trivia, then your money, charisma, donations and the world. Esc, a right click or a click
  outside shuts it; with the area map open, Esc shuts the map first. In the keys' mode Z, X and C
  work as the footer's keys did, and the arrows and Enter go through the card. Gold you pick up
  flies into the button, with "+N" beside it, and Trivia's NEW shows on it.
- Every piece fades out while the game shows a message, a question, a scene or another screen, and
  comes back when you can walk again, also under another mod's window over the map (such as Loot
  Preview's).
- The frame, the panel's picture and the footer are gone. The vault, a character's status page and
  Trivia opened from the map keep the game's footer.
- Every other screen (the hub, the fights, the scenes, the menus, the result screen at a quest's
  end) is the game's own.

## Settings

Config, Mods, **Modern UI**: "Modern UI on a quest's map" (on by default). Turned off, the game's own
map screen comes back at once.

## Install

Needs RQ MOD 2.86.0 or newer. Put the `modern-ui` folder in the game's `mods` folder.

## License

MIT, see `LICENSE`. The mod draws the game's own pictures from the game's files while it runs; it
holds none of them.
