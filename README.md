# Modern UI

<img width="1920" height="1032" alt="image" src="https://github.com/user-attachments/assets/4739b44b-a9b1-4c81-97e5-667ba557ebb8" />
<img width="1920" height="1032" alt="image" src="https://github.com/user-attachments/assets/656ee874-1c76-4e41-bbfb-47f0e28465db" />

A modern exploration HUD for Rance Quest Magnum on a quest's map: the 3D over the whole screen and
the game's panels made into lighter pieces round it, in the game's own style.

The 3D fills the screen, and the party's cards, the quest
drawer, the PARTY tab, the area map, the encounter bar, the Magnum bar, the menu and the other mods'
buttons are new, in the place of the game's panel and footer.

## What it changes

- **On a quest's map**, the 3D fills the whole screen instead of a window in a frame. Walking works
  as before: the mouse held toward a direction anywhere on the screen, a click on a point, the
  arrows, a gamepad. The wheel zooms anywhere over the map.
- **On a wide window** (16:9, 21:9), the map fills the window's whole width while you explore, and
  the pieces stand at its edges (RQ MOD 2.87.0, with "Drawn at the Window's Size" at Everything).
  In a fight the 3D fills the whole width too, with the game's bricks at the sides under it, and
  the result screen's blue goes on across the sides after a win. The question to abandon a quest
  with the quest storage shows the storage's leaves across the window. The screens that stay 4:3
  (the title, the town, the menus, the scenes) get the same bricks at their sides instead of black.
- **The party's cards** along the bottom: the face, the class, the name and level, HP as a bar and
  a number, the equipped skills with their uses, EXP, SPENT when the skills are used up, and the
  marks for poison, stun and near death, with the HP bar pulsing crimson when it runs low. Put the
  mouse over a card for every skill and its uses. Click it for the character's status page. In the
  keys' mode (Space) the arrows go through the cards and Enter opens the status page.
- **Moving a member**: drag a card onto another to swap their ranks, or onto an empty place, as on
  the game's own cards. The member keeps its HP and state. With the keys, hold Enter on a card,
  pick the place with Left and Right and press Enter (Esc cancels). On a gamepad, hold A.
- **The quest drawer** at the top of the screen: the quest's name, the area's under it and the
  progress. Put the mouse on it and it comes down with the quest's bonuses (achievements, level
  ups, placed enemies defeated, each with its ball lit at its most) and the EXP bonus. When you pick
  one up, or a fight adds to one, the drawer comes down by itself and the game's own flight lands
  on its number, "+N" blinks, and the drawer goes back up.
- **The PARTY tab** at the left edge, above the cards: Abandon, Fast Move, Quest Storage and Party
  in one column, shut to their icons until the mouse comes. Open, each row has its key, a short
  legend and its value (Fast Move's ON or OFF, the items in the quest storage, the reinforcements
  left). A click runs it as the game's button did. P, Q, W and Delete work in the keys' mode as
  before, and the arrows go through the column. An item that goes into the quest storage blinks
  in its cells.
- **The area map** at the top right: a small square with the areas you have found, where you are and
  the goal. Click it (or press M in the keys' mode) and it opens over the corner. Click it again to
  shut it. In the open map, the mouse on an area names its square as players do (A1 at the top left
  to D4 at the bottom right). A new area blinks in it. Under the open map is the camera's bar:
  Close, Far and the thumb move the camera as the game's bar did, and the wheel, PgUp or PgDn show
  it a moment under the square. On a mod's quest of floors the floor's number and name are on a
  plate under the map.
- **The encounter bar** at the top left: the steps to the next random fight, a bar that fills as
  you walk and the steps left in its box. Full, it turns red with "!" and blinks. It shows from the
  quest's first area with random fights, and after that an area without them greys it. Put the
  mouse on it for its legend.
- **The Magnum bar** at the right edge, on a quest with a Magnum: the fights won toward its
  treasure, filling from the bottom, with "3/8" at its foot. Full, it shows MAX and glows gold. If
  the quest storage is full too (the treasure would be lost), it turns crimson and pulses until you
  make room. Put the mouse on it for its legend, with the treasure when Loot Preview knows it.
- **The menu** at the top right: a button with SYSTEM's gear. Click it, or press Esc, and a card
  opens under it: SYSTEM (click it and its rows open: Suspend Save, Load, Config, Backlog, Network,
  Mods, Title Screen and Exit Game, with Load greyed and "no autosave" until there is one), the Vault
  and Trivia, Edit layout, then your money, charisma, donations and the world. Esc, a right click or a click
  outside shuts it. With the area map open, Esc shuts the map first. In the keys' mode Z, X and C
  work as the footer's keys did, and the arrows and Enter go through the card. Gold you pick up
  flies into the button, with "+N" beside it, and Trivia's NEW shows on it.
- **The other mods' buttons**: the tabs other mods add on the map (such as Loot Preview's) become
  square buttons left of the menu's button, in its look, each with its icon. Put the mouse on one
  for its name and legend. A click runs it as the game's tab did. A button its mod has turned off
  is greyed and says "Not now."
- **A party member's line** on the map (the game's balloon) comes out of the face on that member's
  card.
- **Your own layout**: pick Edit layout in the menu, or on Modern UI's Config page (it opens on the
  map when Config shuts). Every piece is outlined and named. Drag one to move it. It snaps to the
  edges, the centre lines and the other pieces, and Shift places it freely. The handle on its corner
  or the wheel sizes it, from 75% to 150% (the cards up to 100%). The bar beside the picked piece
  has its size, its opacity at rest, Hide and Reset. A piece over another is outlined in red but
  allowed. The card has four presets (Default, Compact, Spread, Minimal), Reset all, Cancel and
  Done. Keys: Tab, the arrows (Shift: 10), the numpad's + and -, O for the opacity, H to hide,
  Enter and Esc. A gamepad works too. A 4:3 window and a wide one each keep their own layout.
- Every piece fades out while the game shows a message, a question, a scene or another screen, and
  comes back when you can walk again, also under another mod's window over the map (such as Loot
  Preview's).
- The frame, the panel's picture and the footer are gone. The vault, a character's status page and
  Trivia opened from the map keep the game's footer.
- Every other screen (the hub, the fights' panels, the scenes, the menus, the result screen at a
  quest's end) is the game's own.

## Settings

Config, Mods, **Modern UI**: "Modern UI on a quest's map" (on by default). Turned off, the game's own
map screen comes back at once. "Wide exploration" (on by default): on a window wider than 4:3, the
map fills the whole window while you explore. Off, the map stays 4:3. "Wide fights" (on by
default): on the same window, a fight's 3D fills the window's width too. "Bricks at the sides"
(on by default): on the same window, the game's bricks at the sides of the screens that stay 4:3. **Edit
layout**: open Config
from the menu on a quest's map, press it, then close Config. The edit mode opens on the map.

## Install

Needs [RQ MOD](https://github.com/RQ-Modding/RQ-Mod) with loader **2.88.0** or newer. Put the `modern-ui` folder in the game's `mods` folder.

## Credits

`pics/clear.png` is one clear pixel, made for this mod (it hides a picture of the game's where
the HUD needs none), under the mod's MIT license.

## License

MIT, see `LICENSE`. The mod draws the game's own pictures from the game's files while it runs. It
holds none of them.
