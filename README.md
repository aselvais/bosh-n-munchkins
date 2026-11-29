# Bosh'n Munchkins

A ghoulish side-scrolling arcade platformer in the spirit of the classic 80s knight-versus-the-undead games. Sir Bosh, a mustached knight with a spear, fights his way across a haunted World War battlefield full of zombie soldiers, zombie kids and other monsters. One hit knocks his armor off and leaves him in polka-dot boxers. A second hit turns him into a pile of bones.

Built with **Godot 4.7** (GDScript). All the pixel art was generated with **SpriteLab**; music and sound effects are synthesised in code, so the project contains no audio files.

![Title screen](docs/screenshots/01-title.png)

## What's in the game

The game currently has a title menu and one complete level, **Act 1: "No Man's Graveyard"**.

| | |
|---|---|
| ![Graveyard, hero in boxers](docs/screenshots/02-graveyard-boxers.png) | ![Sunken village](docs/screenshots/03-sunken-village.png) |
| Hit once: the armor is gone and the zombies keep coming. | The sunken village: helmet plants spit seeds near the checkpoint angel. |
| ![Boss fight](docs/screenshots/04-boss.png) | ![Pile of bones](docs/screenshots/05-bones.png) |
| The boss, Der Eiserne Grenadier, lobbing a stick grenade. | Hit twice: skeleton, then a pile of bones. |

### Act 1 walkthrough

1. **Graveyard** – zombie soldiers claw out of the mud; helmeted crows perch on grave crosses and swoop. Tombstones block spears and can be stood on.
2. **Trench** – a step-down trench with barbed wire (hurts on touch), sandbags and sprinting zombie kids.
3. **Flooded crater** – bubbling mud crossed on stone ledges. Falling in is fatal.
4. **Sunken village** – carnivorous plants growing out of rusty helmets, a raised ledge with an urn, and the angel statue checkpoint.
5. **Hill** – a winged red gremlin mid-boss that hovers, dives and spits fireballs.
6. **Chapel gate** – the camera locks for the fight against Der Eiserne Grenadier, a giant undead grenadier who throws grenades and stomps the ground. Beating him drops a treasure chest that clears the act.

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
| Jump | Z / Space / K | A (bottom button) |
| Throw | X / J / Ctrl | X (left button) |
| Pause | Esc (then Q to quit to the menu) | Start |

In debug builds only: **F2** warps 600 px forward, **F3** toggles invincibility, **F4** kills the hero.

## Running it

1. Open the project folder in Godot 4.7 or newer (`project.godot`).
2. Press **F5** (Play). The game starts on the title screen.

The game renders at 640×360 and scales up to the window.

## Project layout

```
scenes/           menu.tscn, level1.tscn (thin scenes; everything is built in code)
scripts/
  game.gd         global state: score, lives, weapon, checkpoint, top score (autoload "Game")
  sfx.gd          synthesised sound effects and music (autoload "Sfx")
  menu.gd         title screen
  level1.gd       Act 1: terrain, props, spawners, triggers, boss arena — layout is data at the top
  player.gd       the hero: movement, armor, throwing, death sequence
  projectile.gd   spear / dagger / torch        flame.gd   torch fire patch
  enemy.gd        base class for monsters
  zombie_soldier.gd, zombie_kid.gd, crow.gd, plant.gd, gremlin.gd, boss.gd, urn.gd
  enemy_shot.gd   seeds, fireballs, grenades and blasts
  pickup.gd, chest.gd, hazard.gd, mud_pit.gd, chapel_gate.gd, hud.gd, effects.gd
assets/
  sprites/        characters, pickups, props (SpriteLab)
  bg/             level and menu backdrops (SpriteLab)
  tiles/          ground and stone ledge textures
  ui/             title logo (SpriteLab)
tools/
  fetch_walk_cycles.py   re-downloads the walk-cycle sheets from SpriteLab
docs/screenshots/ images used in this README
```

To change the level, edit the constants at the top of `scripts/level1.gd`: `GROUND`, `LEDGES`, `PITS`, `TOMBSTONES`, `PLANTS`, `URNS`, `SPAWNERS` and so on.

## Known rough edges

- Only the two knights, the zombie soldier and the zombie kid have real walk cycles. The crow, plant, gremlin and boss are single sprites animated in code.
- Act 2 ("The Bunker of Bones") is only a teaser line on the stage-clear screen.

## Credits

- Game design and code: built with Claude Code using the Godot AI and SpriteLab MCP servers.
- Art: generated with [SpriteLab](https://spritelab.dev).
- Engine: [Godot](https://godotengine.org).
