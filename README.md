# Bosh'n Munchkins

A ghoulish side-scrolling arcade platformer in the spirit of the classic 80s knight-versus-the-undead games. Sir Bosh, a mustached knight with a spear, fights his way across a haunted World War battlefield full of zombie soldiers, zombie kids and other monsters. One hit knocks his armor off and leaves him in polka-dot boxers. A second hit turns him into a pile of bones.

Built with **Godot 4.7** (GDScript). All the pixel art was generated with **SpriteLab**. The music is recorded (generated with Suno) and the narrator on the title screen is recorded too; the sound effects are synthesised in code.

![Title screen](docs/screenshots/01-title.png)

## What's in the game

The game has a title menu, **Act 1: "No Man's Graveyard"** (the full act, with a boss) and **Act 2: "The Bunker of Bones"**, a shorter sample level built with the level editor. Pick a level on the title menu.

![Title menu](docs/screenshots/09-menu.png)

| | |
|---|---|
| ![Graveyard, hero in boxers](docs/screenshots/02-graveyard-boxers.png) | ![Sunken village](docs/screenshots/03-sunken-village.png) |
| Hit once: the armor is gone and the zombies keep coming. | The sunken village: helmet plants spit seeds near the checkpoint angel. |
| ![Boss fight](docs/screenshots/04-boss.png) | ![Pile of bones](docs/screenshots/05-bones.png) |
| The boss, Der Eiserne Grenadier, at the chapel gate, with his health bar across the top. | Hit twice: the hero collapses into a pile of bones. |
| ![Act 2](docs/screenshots/07-act2-bunker.png) | ![On-screen controls](docs/screenshots/08-touch-controls.png) |
| Act 2, The Bunker of Bones: iron fences, an urn and a raised ledge. | On-screen controls, shown on the desktop here; they are on by default on phones and tablets. |

### Act 1 walkthrough

1. **Graveyard** – zombie soldiers claw out of the mud; helmeted crows perch on grave crosses and swoop. Tombstones block spears and can be stood on.
2. **Trench** – a step-down trench with barbed wire (hurts on touch), sandbags and sprinting zombie kids.
3. **Flooded crater** – bubbling mud crossed on stone ledges. Falling in is fatal.
4. **Sunken village** – carnivorous plants growing out of rusty helmets, a raised ledge with an urn, and the angel statue checkpoint.
5. **Hill** – a winged red gremlin mid-boss that hovers, dives and spits fireballs.
6. **Chapel gate** – the camera locks for the fight against Der Eiserne Grenadier, a giant undead grenadier who throws grenades and stomps the ground. Beating him drops a treasure chest that clears the act.

### Act 2 (sample)

Act 2 is a shorter level laid out in the level editor, with slopes, ledges, pits and most of the props. It has no boss and no mid-boss yet. Like Act 1, it ends with the stage-clear screen.

### Enemies

| Enemy | Behaviour | Points |
|---|---|---|
| Zombie soldier | Rises from the ground, shambles at you, sinks back after a while | 100 |
| Zombie kid | Sprints in from the screen edge, hops, doubles back | 200 |
| Helmet crow | Perches on a cross, swoops in a wave when you get close | 100 |
| Trench plant | Rooted; lobs pairs of seeds; takes 3 hits | 300 |
| Gremlin (mid-boss) | Hovers out of reach, dives, spits fireballs; drops a crown | 2,000 |
| Der Eiserne Grenadier (boss) | Grenades, ground-shaking stomp, speeds up as he weakens | 10,000 |

### Rules

- **Armor:** the first hit strips the armor, the second kills. Armor can be found in urns or dropped by enemies while you're in boxers.
- **Jumps are committed:** once in the air you can't change direction.
- **Weapons:** only three throws can be on screen at once.
  - *Spear* – straight and strong (the starting weapon).
  - *Dagger* – faster, weaker.
  - *Torch* – lobbed in an arc; leaves a burning patch on the ground.
- **Pickups:** money bag (500), crown (2,000), weapons, armor (1,000 if you're already armored), boss chest (5,000).
- **Timer and lives:** 3 minutes per life, 3 lives. Running out of time kills you. Leftover time becomes a bonus at the end of the act.
- **Checkpoint:** passing the angel statue mid-level makes you respawn there.
- **Top score** is saved between sessions.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | Arrow keys / A D | Left stick |
| Crouch | Down / S | Left stick down |
| Jump | Z / Space / K / Up | A (bottom button) |
| Throw | X / J / Ctrl | X (left button) |
| Pause | Esc (then Q to quit to the menu) | Start |

On phones and tablets the game shows on-screen buttons (left/right/up on the left, duck, fire and jump on the right, and a pause button at the top right). They are on by default on mobile; the **On-Screen Controls** option on the title menu turns them on or off.

In debug builds only: **F2** warps 600 px forward, **F3** toggles invincibility, **F4** kills the hero.

## Running it

1. Open the project folder in Godot 4.7 or newer (`project.godot`).
2. Press **F5** (Play). The game starts on the title screen: press Enter (or tap) to open the menu.
3. In the menu, **Start Game** begins the level chosen on the **Level** line (Act 1 or Act 2). **On-Screen Controls** turns the touch buttons on or off.

The game renders at 640×360 and scales up to the window.

## Project layout

```
scenes/           menu.tscn, level1.tscn, level_editor.tscn (thin scenes; everything is built in code)
scripts/
  game.gd         global state: score, lives, weapon, checkpoint, top score, chosen level (autoload "Game")
  sfx.gd          synthesised sound effects, recorded music and narration (autoload "Sfx")
  menu.gd         title screen and menu
  touch_controls.gd  on-screen buttons for phones and tablets
  level_catalog.gd  element catalogue shared by the level editor and the game
  level_editor.gd   level editor (scenes/level_editor.tscn)
  level1.gd       builds a level from its JSON file; triggers, camera and boss arena
  player.gd       the hero: movement, armor, throwing, death sequence
  projectile.gd   spear / dagger / torch        flame.gd   torch fire patch
  enemy.gd        base class for monsters
  zombie_soldier.gd, zombie_kid.gd, crow.gd, plant.gd, gremlin.gd, boss.gd, urn.gd
  enemy_shot.gd   seeds, fireballs, grenades and blasts
  pickup.gd, chest.gd, hazard.gd, mud_pit.gd, chapel_gate.gd, hud.gd, effects.gd
  cloud_layer.gd, fog_layer.gd  drifting clouds and low mist (see shaders/)
levels/           the levels as JSON: act1_graveyard.json, act2_bunker_of_bones.json
shaders/          clouds, fog and the mud pit
assets/
  sprites/        characters, pickups, props (SpriteLab)
  bg/             level and menu backdrops (SpriteLab)
  tiles/          ground and stone ledge textures
  ui/             title logo (SpriteLab)
  fonts/          Jacquard 12 and Jersey 10 (SIL Open Font License; licences included)
  music/          menu and level music (recorded)
  voice/          title screen narration (recorded)
tools/
  fetch_walk_cycles.py   re-downloads the walk-cycle sheets from SpriteLab
docs/screenshots/ images used in this README
```

To change a level, open it in the level editor and save. The layout is in `levels/`, not in the code.

### Level editor

![Level editor](docs/screenshots/06-level-editor.png)

The editor builds levels by placing things on a canvas. Its left panel lists every element, grouped into categories (Terrain, Spawn zones, Enemies, Props, Scenery, Items, Other). Each entry shows its graphic; click a category header to open or close it.

Terrain comes in styles: dirt, dark, sandy ground; stone, mossy and wooden ledges; and **slopes** (drag from the start height to the end height; the surface is walkable and the ground under it is solid). Props have mirrored and tinted variants of the same sprites. Act 2 (`levels/act2_bunker_of_bones.json`) is a sample level built with these: slopes, ledges of every style, pits, and most of the props. The right panel shows the selected object and lets you fine-tune its position or an urn's contents. The status bar shows the current tool, zoom level, cursor position and whether the level has unsaved changes.

Open `scenes/level_editor.tscn` and press **F6** (Run Current Scene). Drag tiles, platforms, props and enemies from the left palette onto the canvas, or pick a tool and click. Terrain and spawn zones are drawn by dragging across the canvas. Levels are saved as JSON in `levels/`. Act 1 is there as `levels/act1_graveyard.json` and opens by default; **Fit level** (or **0**) shows the whole level, and the scrollbars, shift+wheel and trackpad scroll it.

| Input | Action |
|---|---|
| Drag from palette | Place an object at the drop point |
| Click / drag on canvas | Place point objects, or draw ground, ledges, mud pits and spawn zones |
| Left-drag an object | Move it (with snapping) |
| Right-click | Delete the object under the cursor |
| Del / Backspace | Delete the selected object |
| Ctrl+Z / Ctrl+S | Undo / save |
| Wheel, +/- | Zoom (centred on the cursor) |
| Middle-drag, shift+wheel, scrollbars | Pan |

The JSON format is documented at the top of `scripts/level_editor.gd`. The list of placeable elements and the terrain styles are in `scripts/level_catalog.gd`, shared by the editor and the game. To add a new prop, add an entry there. The game plays the level chosen on the title menu, so edits you save in the editor show up when you play. The gremlin's behaviour and the boss fight are still code; the JSON holds where they happen (`gremlin_trigger`, `arena`, `chapel_gate`).

## Known rough edges

- Only the two knights, the zombie soldier and the zombie kid have real walk cycles. The crow, plant, gremlin and boss are single sprites animated in code.
- Act 2 is a sample level: it has no boss or mid-boss, and finishing it still shows the "To be continued... Act 2" card because there is no Act 3 yet.

## Credits

- Game design and code: built with Claude Code using the Godot AI and SpriteLab MCP servers.
- Art: generated with [SpriteLab](https://spritelab.dev).
- Music and narration: recorded with [Suno](https://suno.com).
- Engine: [Godot](https://godotengine.org).
