extends RefCounted
## Element catalogue shared by the level editor and the game.
##
## POINT_TYPES are single objects placed with one click or a palette drag. Optional keys:
##   tex      sprite path            scale    default size
##   flip     mirror horizontally    tint     colour multiplier
##   solid    [w, h] collision box, the object stands on the ground
##   hazard   true = hurts the hero on touch
##
## RANGE_TYPES are drawn by dragging. Their "cat" is the level array they are stored in:
##   ground, ledges -> [x0, x1, top_y, style]
##   slopes         -> [x0, y0, x1, y1, style]   (top surface from (x0,y0) to (x1,y1), solid below)
##   pits           -> [x0, x1]
##   spawners       -> [x0, x1, kind, interval, max_alive]

const SPR := "res://assets/sprites/"
const GROUND_TEX := "res://assets/tiles/ground.png"
const LEDGE_TEX := "res://assets/tiles/stone_ledge.png"
const HERO_TEX := "res://assets/sprites/hero_armor.png"
const GROUND_FILL := Color(0.09, 0.06, 0.05)
const SLOPE_TOP := Color(0.28, 0.42, 0.2)
const SLOPE_DEPTH := 400.0       # how far a slope's solid body extends below its surface

## Colour multipliers applied to terrain textures.
const STYLES := {
	"dirt": Color(1, 1, 1),
	"dark": Color(0.5, 0.45, 0.5),
	"sand": Color(1.0, 0.85, 0.55),
	"stone": Color(1, 1, 1),
	"mossy": Color(0.6, 0.9, 0.6),
	"wood": Color(0.85, 0.55, 0.3),
}

const POINT_TYPES := {
	"tombstone": {"label": "Tombstone", "tex": SPR + "pr_tombstone.png", "scale": 0.7, "solid": [36, 36]},
	"tombstone_b": {"label": "Tombstone (leaning)", "tex": SPR + "pr_tombstone.png", "scale": 0.55, "flip": true, "solid": [28, 28]},
	"sandbags": {"label": "Sandbags", "tex": SPR + "pr_sandbags.png", "scale": 0.75, "solid": [50, 34]},
	"sandbags_b": {"label": "Sandbags (low)", "tex": SPR + "pr_sandbags.png", "scale": 0.55, "flip": true, "solid": [38, 26]},
	"wire": {"label": "Barbed wire (hurts)", "tex": SPR + "pr_wire.png", "scale": 0.8, "hazard": true},
	"cross": {"label": "Grave cross", "tex": SPR + "pr_cross.png", "scale": 0.8},
	"cross_b": {"label": "Grave cross (broken)", "tex": SPR + "pr_cross.png", "scale": 0.6, "flip": true, "tint": Color(0.7, 0.65, 0.6)},
	"skulls": {"label": "Skull pile", "tex": SPR + "pr_skulls.png", "scale": 0.6},
	"skulls_b": {"label": "Skull pile (small)", "tex": SPR + "pr_skulls.png", "scale": 0.4, "flip": true},
	"barrel": {"label": "Barrel", "tex": SPR + "pr_barrel.png", "scale": 0.6},
	"barrel_b": {"label": "Barrel (small)", "tex": SPR + "pr_barrel.png", "scale": 0.42, "flip": true, "tint": Color(0.8, 0.7, 0.6)},
	"sign": {"label": "Sign", "tex": SPR + "pr_sign.png", "scale": 0.6},
	"sign_b": {"label": "Sign (flipped)", "tex": SPR + "pr_sign.png", "scale": 0.5, "flip": true},
	"tree": {"label": "Dead tree", "tex": SPR + "pr_tree.png", "scale": 1.0},
	"tree_b": {"label": "Dead tree (mirrored)", "tex": SPR + "pr_tree.png", "scale": 0.85, "flip": true},
	"tree_c": {"label": "Dead tree (tall, pale)", "tex": SPR + "pr_tree.png", "scale": 1.3, "tint": Color(0.75, 0.85, 0.75)},
	"angel": {"label": "Angel (checkpoint)", "tex": SPR + "pr_angel.png", "scale": 0.9, "tint": Color(0.85, 0.95, 1.0)},
	"urn": {"label": "Urn (holds an item)", "tex": SPR + "pk_urn.png", "scale": 0.5},
	# new art (SpriteLab, game style "Bosh'n Munchkins")
	"headstone": {"label": "Headstone", "tex": "res://assets/sprites/new/headstone.png", "scale": 1.0, "solid": [30, 30]},
	"gravestone_skull": {"label": "Skull gravestone", "tex": "res://assets/sprites/new/gravestone_skull.png", "scale": 1.0, "solid": [30, 30]},
	"grave_slab": {"label": "Grave slab (flat)", "tex": "res://assets/sprites/new/grave_slab.png", "scale": 0.5, "solid": [60, 16]},
	"coffin": {"label": "Upright coffin", "tex": "res://assets/sprites/new/coffin.png", "scale": 1.0, "solid": [30, 40]},
	"crate": {"label": "Wooden crate", "tex": "res://assets/sprites/new/crate.png", "scale": 0.9, "solid": [40, 40]},
	"stone_block": {"label": "Stone wall block", "tex": "res://assets/sprites/new/stone_block.png", "scale": 0.9, "solid": [48, 48]},
	"broken_pillar": {"label": "Broken pillar", "tex": "res://assets/sprites/new/broken_pillar.png", "scale": 1.0, "solid": [26, 50]},
	"cart_wheel": {"label": "Cart wheel", "tex": "res://assets/sprites/new/cart_wheel.png", "scale": 0.9},
	"bone_pile": {"label": "Bone pile", "tex": "res://assets/sprites/new/bone_pile.png", "scale": 0.8},
	"grave_cross_rotten": {"label": "Rotten grave cross", "tex": "res://assets/sprites/new/grave_cross_rotten.png", "scale": 1.0},
	"iron_fence": {"label": "Iron fence", "tex": "res://assets/sprites/new/iron_fence.png", "scale": 0.9},
	"broken_fence": {"label": "Broken fence", "tex": "res://assets/sprites/new/broken_fence.png", "scale": 0.8},
	"dead_shrub": {"label": "Dead shrub", "tex": "res://assets/sprites/new/dead_shrub.png", "scale": 1.0},
	"stump": {"label": "Dead stump", "tex": "res://assets/sprites/new/stump.png", "scale": 0.9},
	"gothic_arch": {"label": "Gothic arch ruin", "tex": "res://assets/sprites/new/gothic_arch.png", "scale": 0.9},
	"gargoyle": {"label": "Gargoyle statue", "tex": "res://assets/sprites/new/gargoyle.png", "scale": 0.9},
	"lamp_post": {"label": "Lamp post", "tex": "res://assets/sprites/new/lamp_post.png", "scale": 1.0},
	"gibbet": {"label": "Gibbet cage", "tex": "res://assets/sprites/new/gibbet.png", "scale": 0.9},
	"candle_plinth": {"label": "Candle plinth", "tex": "res://assets/sprites/new/candle_plinth.png", "scale": 1.0},
	# enemies: placed individually
	"soldier": {"label": "Zombie soldier", "tex": SPR + "zombie_soldier.png", "scale": 1.0},
	"kid": {"label": "Zombie kid", "tex": SPR + "zombie_kid.png", "scale": 1.0},
	"crow": {"label": "Helmet crow", "tex": SPR + "crow.png", "scale": 1.0},
	"plant": {"label": "Trench plant", "tex": SPR + "plant.png", "scale": 1.0},
}

const RANGE_TYPES := {
	"ground": {"label": "Ground", "cat": "ground", "style": "dirt"},
	"ground_dark": {"label": "Dark ground", "cat": "ground", "style": "dark"},
	"ground_sand": {"label": "Sandy ground", "cat": "ground", "style": "sand"},
	"ledge": {"label": "Stone ledge", "cat": "ledges", "style": "stone"},
	"ledge_mossy": {"label": "Mossy ledge", "cat": "ledges", "style": "mossy"},
	"ledge_wood": {"label": "Wooden ledge", "cat": "ledges", "style": "wood"},
	"slope": {"label": "Slope", "cat": "slopes", "style": "dirt"},
	"slope_dark": {"label": "Dark slope", "cat": "slopes", "style": "dark"},
	"pit": {"label": "Mud pit", "cat": "pits"},
	"spawner_soldier": {"label": "Soldier spawn zone", "cat": "spawners", "kind": "soldier", "interval": 2.8, "max": 3},
	"spawner_kid": {"label": "Kid spawn zone", "cat": "spawners", "kind": "kid", "interval": 3.2, "max": 2},
}


static func style_tint(style: String) -> Color:
	return STYLES.get(style, Color.WHITE)


## Texture path used for a terrain style's segments.
static func terrain_texture(cat: String) -> String:
	return LEDGE_TEX if cat == "ledges" else GROUND_TEX
