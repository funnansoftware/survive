extends RefCounted
## A hide hanging behind the boots and a fur collar above the shoulders.
## These two layers leave the scarf, pack and original character sheet intact.
const Art := preload("res://actors/hero_art.gd")
const INKS := {
	"x": Color("271e29"), "a": Color("492436"), "b": Color("773832"),
	"c": Color("ab5b31"), "d": Color("da8640"), "e": Color("ffd061"),
	"A": Color("22243a"), "B": Color("293954"), "C": Color("34576a"),
	"D": Color("438791"), "E": Color("75c9bd"),
	"l": Color("935337"), "m": Color("d88a49"), "n": Color("ffd47e"),
	"w": Color("fff2c6"),
}
const HEM := [
	".....xxxxxxxxxxxxxxxxxxx.....",
	"....xddcccccccccccccccdcx....",
	"....xDCBBBBBBBBBBBBBBBCCx....",
	"...xDCCBBAAABBBAAABBBCBCBx...",
	"...xDCBCBAAAAAAAAAAABCBCBx...",
	"...xCCBCBAAAAAAAAAAABCCBBx...",
	"..xDCBCBAAAAAAAAAAAAABCBBBx..",
	"..xECCBBAAAAAAAAAAAAABCCBBx..",
	".xDCCBCBABAAAAAAAAABABBCCBBx.",
	".xDCBCCBABAAAAAAAAABABBCBCBx.",
	"xEDBCDCABBBAAAAAAABBBABCCBCBx",
	"xDCBCDBABBBCCBBBBBCCBBABBCBBx",
	"xecxeddbccddddcccccdcbbcdbcCx",
	"xbxxcbxcbbccccbbbccxcbxccxxbx",
	"xx.xaxxbxxbxxbxxbbxxbxxbx..xx",
	"...xx..x..x..x..xx..x..x.....",
]
const TRAIN := [
	"...........xxxxxxxxxxxxx.",
	"..........xdcccccccccccbx",
	".........xDCCBBBBBBBBBCBx",
	"........xDCCCCBBBBABBBCBx",
	".......xDCCCCBBCBBAABBCCx",
	"......xDCCCBBCCBBBBAABBCx",
	"....xxDCCBBCCCBBBBAABBBBx",
	"..xxEDCCBBCCCBBBBAAABBABx",
	".xDCCCBBCCCCBBBAAABBBBAAx",
	"..xxCBBCDCBBCBAABBBCBBAAx",
	".xxCBDDDCCCBBAABBCBCBBAx.",
	"xCCBBDDCBCBBABBBBBCBBAAx.",
	"xBxxEDCCBBBCCBBBCBBCBBAx.",
	"x.xCxCBxEDDDCCBCBBBCBBx..",
	"..xx.xxcedccbcdCBBxxCx...",
	"......xbbxxbxxxcxx..x....",
	"......xx..xx...x.........",
]
const FRONT := [
	"...xx............xx....",
	"..xmnx..........xnmx...",
	".xnwwnmxx....xxmnnnmx..",
	"xnwnmnnwml..lmnnmmnmlx.",
	"xmnnmlmnmxwexmnmlmmlx..",
	"xmmlmlllxedexlmllmlx...",
	".xlxlmlx.xbx.xlmlx.....",
	"..x.xlx...x...xlx......",
	".....x.........x.......",
]
const BACK := [
	"....xx...........xx....",
	"..xmnnx.........xnnmx..",
	".xnwnwnmxxxxxxxmnnmnmx.",
	"xnwnnnnnnnmmmmnnmmnmmnx",
	"xmnmmnmnwnnmnmnmmmlmmlx",
	"xlmmlmlmmmnmmlmlllmlllx",
	".xlxlxlxllmlxllxxlxlxx.",
	"..x..x..xxlx.xx..x.x...",
	"..........x............",
]
const SIDE := [
	".....xxx.......",
	"...xxnnnxx.....",
	"..xmnwnnnmx....",
	".xnnnnmmnnmxxx.",
	"xnmnnmlmmnnmexx",
	"xmlmllmllmmxwex",
	".xlxlmlxllxlbx.",
	"..x.xlx.xx.xx..",
	".....x.........",
]
# Shoulder displacement follows the same pose order as fighter.png.
const SHIFT := [
	0, 0, 0, 0, 0, -2, -3, -1, 3, 6, 7, 5, 2, 0, -1, -5, -4, -2, 0,
	0, 0, 0, 0, 0, 0, 0, 0, -1, -3, -5, -7, -10, -11,
]
const DIP := [
	0, -1, -1, 0, 0, 1, 2, -1, -2, 1, 3, 3, 1, 0, 0, 3, 4, 1, 0,
	1, 3, 2, 0, -2, -2, -1, 0, 1, 4, 7, 11, 15, 17,
]
const CHOP_SHIFT := [0, -1, -2, -3, -3, -2, 1, 5, 6, 5, 3, 1, 0]
const CHOP_DIP := [0, 1, 1, 0, -1, -2, -1, 3, 5, 4, 3, 1, 0]
const LEAN := [1, 1, 0, -1, -1, -1, 0, 1]
const RISE := [0, 1, 2, 1]
const PIECES := [FRONT, SIDE, BACK, HEM, TRAIN]
const ANCHORS: Array[Vector2i] = [
	Vector2i(-11, -1), Vector2i(-15, -2), Vector2i(-11, -2),
	Vector2i(-14, 0), Vector2i(-20, 0),
]
const CELL := Vector2i(48, 24)

static var _atlas: ImageTexture
var _hem := Sprite2D.new()
var _fur := Sprite2D.new()
var _clip: StringName
var _frame := -1


func _init(hero: AnimatedSprite2D) -> void:
	if not _atlas:
		_atlas = _bake()
	_hem.show_behind_parent = true
	for layer in [_hem, _fur]:
		layer.texture = _atlas
		layer.hframes = PIECES.size()
		layer.vframes = 2
		# The reflected traveller supplies a water mask and animated ripples.
		layer.use_parent_material = true
		hero.add_child(layer)


static func _bake() -> ImageTexture:
	var atlas := Image.create(PIECES.size() * CELL.x, CELL.y * 2, false, Image.FORMAT_RGBA8)
	for i in PIECES.size():
		var rows: Array = PIECES[i]
		for flutter in (2 if i >= 3 else 1):
			var start := Vector2i(i, flutter) * CELL + Vector2i(24, 4) + ANCHORS[i]
			for y in rows.size():
				# Keep the shoulders fixed while the loose hem swings under them.
				var sway := 0 if i < 3 else roundi(y * y * (1 - 2 * flutter) / 220.0)
				for x in rows[y].length():
					var key: String = rows[y][x]
					if key != ".":
						atlas.set_pixelv(start + Vector2i(x + sway, y), INKS[key])
	return ImageTexture.create_from_image(atlas)


func show_layers(equipped: bool) -> void:
	_frame = -1
	_hem.visible = equipped
	_fur.visible = equipped


func pose(hero: AnimatedSprite2D, view: int) -> void:
	_hem.self_modulate = hero.self_modulate
	_fur.self_modulate = hero.self_modulate
	if _frame == hero.frame and _clip == hero.animation:
		return
	_frame = hero.frame
	_clip = hero.animation
	var index := _frame
	var side: bool = view == Art.SIDE or view == hero.Facing.LEFT
	var shift := 0
	var dip := 0
	var action := String(_clip).get_slice("_", 0)
	var crouch := 6 if view == Art.FRONT else 4
	match action:
		"default":
			index %= SHIFT.size()
			shift = SHIFT[index] if side else roundi(SHIFT[index] * 0.6)
			dip = DIP[index]
		"chop":
			shift = CHOP_SHIFT[index]
			if not side:
				shift = roundi(shift * (0.6 if view == Art.FRONT else -0.6))
			dip = CHOP_DIP[index]
		"gather":
			dip = roundi(Art.DROP[index] * 0.6)
			shift = dip if side else 0
			if view == Art.FRONT:
				dip = mini(Art.DROP[index], 7)
		"idle", "crouch":
			dip = (crouch if action == "crouch" else 0) - int(index == 1)
		"walk", "sneak":
			dip = crouch - int(index % 4 == 2) if action == "sneak" else -RISE[index % 4]
			shift = 0 if side else LEAN[index]
	var facing := Art.SIDE if side else view
	var lean := shift if view != hero.Facing.LEFT else -shift
	var flutter := PIECES.size() if index % 4 in [1, 2] else 0
	_hem.frame = (4 if side else 3) + flutter
	_hem.offset = Vector2(lean, -10 + mini(dip, 1))
	_fur.offset = Vector2(lean, -10 + mini(dip, 7))
	_fur.frame = facing
	_fur.visible = dip < 10
	_hem.flip_h = view == hero.Facing.LEFT
	_fur.flip_h = _hem.flip_h
