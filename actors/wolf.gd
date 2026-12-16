## World origin at the paws. Distance drives the gait so that the same stride
## works for a patrol, a chase, and a move on the battle grid.
extends Sprite2D

const SILVER := preload("res://art/actors/silver_wolf.png")
const DUSK := preload("res://art/actors/dusk_wolf.png")
const FACES := preload("res://art/ui/wolves.png")
const WALK_STRIDE := 24.0
const IDLE_TICKS := [15, 26, 38, 46, 48, 50, 54, 60]
const ACTION_ROW := {"idle": 0, "walk": 1, "attack": 2, "hurt": 3, "down": 4,
	"sleep": 5, "sniff": 6, "howl": 7}


func _init(dark := false) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture = DUSK if dark else SILVER
	hframes = 8
	vframes = 8
	offset.y = -20


func pose(direction: Vector2, distance: float, elapsed: float, action: String, progress: float) -> void:
	if absf(direction.x) > 0.05:
		flip_h = direction.x < 0
	# Offset breathing and blinking between pack mates. Attacks and paws
	# remain tied to the actual movement and action timing.
	if texture == DUSK:
		elapsed += 0.63
	var row: int = ACTION_ROW.get(action, 0)
	var column: int
	match row:
		0:
			column = IDLE_TICKS.bsearch(int(elapsed * 20.0) % IDLE_TICKS[-1], false)
		1:
			column = int(distance * hframes / WALK_STRIDE) % hframes
		5:
			column = int(elapsed * 3.0) % hframes
		6:
			column = int(elapsed * 8.0) % hframes
		_:
			column = clampi(int(progress * hframes), 0, hframes - 1)
	frame_coords = Vector2i(column, row)


static func draw_portrait(hud: CanvasItem, well: Rect2, dark: bool) -> void:
	var area := Rect2(0, 0, 24, 24) if well.size.x >= 24 else Rect2(24, 0, 18, 18)
	if dark:
		area.position.y += 24
	hud.draw_texture_rect_region(FACES, well, area)
