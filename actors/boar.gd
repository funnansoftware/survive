## The boar's origin is at ground level between its hooves. The caller owns
## movement and action timing so the same turn can be played back at any speed.
extends Sprite2D

const WALK_STRIDE := 24.0
const IDLE_TICKS := [15, 26, 41, 45, 50, 54, 58, 60]
const ACTION_ROW := {"idle": 0, "walk": 1, "attack": 2, "hurt": 3, "down": 4,
	"sleep": 5, "sniff": 6}


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture = preload("res://art/actors/boar.png")
	hframes = 8
	vframes = 7
	offset.y = -16


func pose(direction: Vector2, distance: float, elapsed: float, action: String, progress: float) -> void:
	if absf(direction.x) > 0.05:
		flip_h = direction.x < 0
	var row: int = ACTION_ROW.get(action, 0)
	var column: int
	match row:
		0:
			var tick: int = int(elapsed * 20.0) % IDLE_TICKS[-1]
			column = IDLE_TICKS.bsearch(tick, false)
		1:
			column = int(distance * hframes / WALK_STRIDE) % hframes
		5:
			column = int(elapsed * 2.5) % hframes
		6:
			column = int(elapsed * 5.0) % hframes
		_:
			column = clampi(int(progress * hframes), 0, hframes - 1)
	frame_coords = Vector2i(column, row)
