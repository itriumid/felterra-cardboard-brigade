class_name Palette
extends RefCounted
## Every color in the game, and they're the game's own: soft rooms, and strong colors only for what
## matters in a fight. The two sides differ in lightness as well as hue, so they can be told apart
## without seeing color, and their outlines differ too: pointed ears and round ones.

## The sides, light enough to read on a dark panel. What they wear is in tools/build_models.py.
const CATS := Color("ff8f9a")
const RATS := Color("3f86e0")
const RATS_BRIGHT := Color("9ccbff")
## Whatever is chosen, ready or worth saying. It never stands for a side.
const ACCENT := Color("ffd873")
const FLOOR := Color("8f86a6")
const FLOOR_LINE := Color("746a8c")
const TILE := Color("b8a888")
const TILE_OTHER := Color("a69679")
const TILE_ODD := Color("78ad93")
const BOARD := Color("b88a72")
const BOARD_OTHER := Color("a07664")
const BOARD_GAP := Color("7d5f63")
const RUG := Color("80a988")
const RUG_BAND := Color("6d9a80")
const RUG_THREAD := Color("dcc98f")
const ROAD_PAINT := Color("ffe08a")
const MILK := Color("e2dacb")
const WALL := Color("cfc6dc")
const OUTSIDE := Color("4b3b56")
const BOX := Color("dc9a50")
const TAPE := Color("fff0c4")
const DARK := Color("3a2c44")
const LIGHT := Color("fff7e8")
## Marks on the floor: whoever the player is, and where a box lands.
const PLAYER := Color("f0304c")
const MARK := Color("4a3560")
const SHOT := Color("ffd23d")
const PEA := Color("a6e04e")
const STAPLE := Color("6a5c96")
const BLAST := Color("ff9b3d")
const PANEL := Color("3a2c44ee")
const CONTROL := Color("574463")
const CONTROL_LIT := Color("6b5679")
const CONTROL_OFF := Color("463650")
const CONTROL_EDGE := Color("a996b6")
const DIM := Color("b9aac3")
const MUTED := Color("dccfe3")
const GOOD := Color("a6ecbd")
const BAD := Color("ffb38a")


static func squad(index: int) -> Color:
	return CATS if index == 0 else RATS


## The squad's color where it has to be read on a dark panel.
static func squad_text(index: int) -> Color:
	return CATS if index == 0 else RATS_BRIGHT
