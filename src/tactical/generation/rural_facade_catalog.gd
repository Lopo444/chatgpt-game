extends RefCounted
## Versioned, bounded visual recipe IDs. Never consumes the battlefield RNG.
const VERSION := 1
const MIX_PRIME := 2147483647
const WINDOW_NARROW := 0
const WINDOW_TALL := 1
const WINDOW_WIDE := 2
const DOOR_TIMBER := 0
const DOOR_TRANSOM := 1
const DOOR_PAIRED := 2
# The public labels and slot order remain stable within this version.
const RECIPES := [
    ["farm_lane", WINDOW_NARROW, WINDOW_TALL, DOOR_TIMBER, 0],
    ["orchard_end", WINDOW_TALL, WINDOW_NARROW, DOOR_TRANSOM, 1],
    ["market_smallholding", WINDOW_WIDE, WINDOW_TALL, DOOR_PAIRED, 2],
    ["dairy_lane", WINDOW_TALL, WINDOW_WIDE, DOOR_TIMBER, 3],
    ["old_post_house", WINDOW_WIDE, WINDOW_NARROW, DOOR_TRANSOM, 0],
    ["corner_grange", WINDOW_NARROW, WINDOW_WIDE, DOOR_PAIRED, 1],
    ["estate_cottage", WINDOW_TALL, WINDOW_TALL, DOOR_PAIRED, 2],
    ["weavers_yard", WINDOW_WIDE, WINDOW_WIDE, DOOR_TIMBER, 3],
    ["ridge_cottage", WINDOW_NARROW, WINDOW_NARROW, DOOR_TRANSOM, 1]
]
# X is relative to the permanent slot center; Y is height in the reference shell.
const WINDOWS := [
    Rect2(-.55,1.0,1.10,1.76),
    Rect2(-.69,.80,1.38,2.08),
    Rect2(-.88,1.16,1.76,1.54)
]
const DOORS := [
    Rect2(-.625,.265,1.25,2.17),
    Rect2(-.610,.265,1.22,2.165),
    Rect2(-.81,.265,1.62,2.27)
]

static func is_valid(recipe: int) -> bool:
    return recipe >= 0 and recipe < RECIPES.size()

static func identifier(recipe: int) -> String:
    if not is_valid(recipe):
        return ""
    return "v%d/%s" % [VERSION,RECIPES[recipe][0]]

static func choose(map_seed: int, lot: Vector2, profile_salt := 0) -> int:
    # Quantize to a quarter metre and mix within signed int64 range.
    # A lot's choice depends on neither iteration order nor RNG call count.
    var x := posmod(roundi(lot.x*4.),MIX_PRIME)
    var z := posmod(roundi(lot.y*4.),MIX_PRIME)
    var salt := posmod(profile_salt,MIX_PRIME)
    var mixed := posmod(posmod(map_seed,MIX_PRIME)*48271 + x*69621 + VERSION*1619 + salt*15773,MIX_PRIME)
    mixed = posmod((mixed ^ (mixed >> 16))*48271 + z*69069,MIX_PRIME)
    mixed = posmod((mixed ^ (mixed >> 13))*69621,MIX_PRIME)
    return posmod(mixed ^ (mixed >> 16),RECIPES.size())

static func silhouette_style(recipe: int) -> int:
    return int(RECIPES[recipe][4])

static func profile(recipe: int, door: bool, side: bool) -> int:
    return int(RECIPES[recipe][3 if door else (2 if side else 1)])

static func aperture(profile_id: int, door: bool) -> Rect2:
    return DOORS[profile_id] if door else WINDOWS[profile_id]
