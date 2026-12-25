extends Node2D
## Screen coordinates are virtual pixels, shared by drawing and the hit tests.
const Gathering := preload("res://world/gathering.gd")
const Pack := preload("res://world/inventory.gd")
const FONT := preload("res://art/ui/field.fnt")
const ICONS := preload("res://art/ui/supplies.png")
const FRAMES := preload("res://art/ui/frames.png")
const VINES := preload("res://art/ui/vines.png")
const VINE_ROW := 264
const PACK_VINES := Rect2(0, 0, 244, 264)
const GOAL_VINES := Rect2(244, 0, 126, 55)
const ACTION_VINES := Rect2(244, 56, 105, 50)
const BAG_VINES := Rect2(244, 108, 47, 47)
const LEFT_VINES := Rect2(292, 108, 32, 42)
const RIGHT_VINES := Rect2(324, 108, 32, 42)
const Settings := preload("res://world/settings.gd")
const FighterSheet := preload("res://world/fighter_sheet.gd")
const Portraits := preload("res://world/party_portraits.gd")
const HomesteadHUD := preload("res://world/homestead_hud.gd")
const ChestHUD := preload("res://world/chest_hud.gd")
const CampHUD := preload("res://world/camp_hud.gd")
const TimeHUD := preload("res://world/time_hud.gd")
const TrailMap := preload("res://world/trail_map.gd")
const BattleHUD := preload("res://world/encounter_hud.gd")
const FIGHTER_ICONS := preload("res://art/ui/fighter.png")
const SETTINGS_ICONS := preload("res://art/ui/settings.png")
const VOLUME_LABELS := ["Master", "Ambience", "Sound effects"]
const FREE := -1
const MOUSE := -2
const RISE := 38.0
const LIFETIME := 1.08
const PAPER := Color("fff3cc")
const GOLD := Color("ffd47c")
const INK := Color("14191f")
const EYE := [
	"........xxxxxxxx........",
	"......xxqgggggggxx......",
	"....xxqqggooooggogxx....",
	"...xqggobxxxxxxboogox...",
	"..xqgobxxxttttxxxbobxx..",
	".xqgoxssxtmmtttxssxogox.",
	"xqgoxswwxwwxxxtxwwwxogox",
	"xgoxwwwxtwwxxxttxwwwxobx",
	"xboxwwwxtmxxxxttxwwwxobx",
	"xbogxwwwxtmttmtxwwwxobbx",
	".xbogxssxttmmttxssxobbx.",
	"..xbogboxxttttxxbboxbx..",
	"...xxbogoxxxxxxooobxx...",
	".....xbbooggggoobbx.....",
	"......xxbbbooobbxx......",
	"........xxxxxxxx........",
]
const THEMES := ["Briar", "Dusk", "Ember", "Birch", "Field"]
# Panels can be light or dark. Buttons, slot counts and floating loot always
# sit on dark backgrounds or outlines, so they keep light lettering.
const PALETTES := [
	{body=PAPER, heading=Color("ffda88"), muted=Color("bbd9b7"), ready=Color("afef84"),
		shadow=INK, line=Color("477351"), sample=Color("318553"), accent=Color("ffda88")},
	{body=Color("f3edff"), heading=Color("e9c4ff"), muted=Color("c6c0ee"), ready=Color("92f5e1"),
		shadow=INK, line=Color("6f608e"), sample=Color("7854ae"), accent=Color("f2d2ff")},
	{body=Color("fff1d8"), heading=Color("ffbf74"), muted=Color("ecbeb1"), ready=Color("ffe993"),
		shadow=INK, line=Color("8b5148"), sample=Color("af3641"), accent=Color("ffd585")},
	{body=Color("271c18"), heading=Color("6a321d"), muted=Color("563d2b"), ready=Color("204c30"),
		shadow=Color("fff7d877"), line=Color("b98a5b"), sample=Color("ecd09a"), accent=GOLD},
	{body=PAPER, heading=GOLD, muted=Color("c3c7ac"), ready=Color("adeda1"),
		shadow=INK, line=Color("6f6951"), sample=Color("846047"), accent=GOLD},
]
# Utility columns in the original supplies atlas, independent of item IDs.
const BAG := 5
const HAMMER := 6
const PANEL := Vector2(216, 236)
const GOAL := Rect2(8, 8, 110, 39)

enum Device { TOUCH, KEYS, PAD }
enum Menu { NONE, PACK, SETTINGS, SHEET, PLACE, REST, MAP, HOME, CHEST }
enum Frame { PANEL, BUTTON, POCKET, SELECTED, CLOSE }

class Pickup:
	var item: int
	var amount: int
	var origin: Vector2
	var age := 0.0

	func _init(kind: int, count: int, point: Vector2) -> void:
		item = kind
		amount = count
		origin = point

	func opacity() -> float:
		return 1.0 - smoothstep(0.25, 1.0, age / LIFETIME)

	func position(camera: Transform2D, width: float) -> Vector2:
		var point := camera * origin - Vector2(0, RISE * age / LIFETIME)
		point.x = clampf(point.x, 18, width - 18)
		return point.round()

static var _eyes: ImageTexture
var settings := Settings.new()
var encounter: Node2D
var battle: BattleHUD
var _animal_marks := {}
var campsite: CampHUD
var cottage: HomesteadHUD
var storage: ChestHUD
var sheet_page: int = FighterSheet.Page.FIGHTER
var sheet_member := 0
var sheet_ability := -1
var _menu := Menu.NONE
var _settings_row := 0
var _new_game_prompt := false
var _erase_selected := false
var _pointer := FREE
var open: bool:
	get: return _menu != Menu.NONE
var settings_open: bool:
	get: return _menu == Menu.SETTINGS
var left_handed: bool:
	get: return _controls.touch_device and settings.left_handed

var selected := 0
var crafting := false
var theme_index := 0
var _colors: Dictionary = PALETTES[0]
var _field: Gathering
var _controls: Node2D
var _device := Device.KEYS
var _message := ""
var _icon := -1
var _seconds := 0.0
var _back_quits := true
var _pickups: Array[Pickup] = []
var _frames: Array[StyleBoxTexture] = []
var _ate := 0.0
var _food_added := 0
var _clock_minute := -1
var _clock_hint := ""
var _connection := ""
var _show_server_time := false


func setup(gathering: Gathering, controls, field_encounter, camp) -> void:
	# Tile the edges and center at one texel per world pixel, even on odd widths.
	for i in Frame.size():
		var frame := StyleBoxTexture.new()
		frame.texture = FRAMES
		frame.set_texture_margin_all(6)
		frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		frame.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_frames.append(frame)
	settings.load_preferences()
	_apply_theme(maxi(0, THEMES.find(settings.palette)))
	_field = gathering
	_controls = controls
	encounter = field_encounter
	battle = BattleHUD.new(self, encounter)
	campsite = CampHUD.new(self, camp)
	cottage = HomesteadHUD.new(self, encounter.get_parent().home)
	storage = ChestHUD.new(self, cottage.home.chest)
	_device = Device.TOUCH if controls.touch_device else Device.KEYS
	gathering.notice.connect(_notify)
	gathering.collected.connect(_collected)
	gathering.pack.changed.connect(queue_redraw)
	get_viewport().size_changed.connect(_finish_slider)
	get_viewport().size_changed.connect(queue_redraw)
	queue_redraw()


func _apply_theme(index: int) -> void:
	theme_index = index
	_colors = PALETTES[index]
	for i in _frames.size():
		_frames[i].region_rect = Rect2(32 * i, 32 * index, 32, 32)
	queue_redraw()


func _choose_theme(index: int) -> void:
	if theme_index == index:
		return
	_apply_theme(index)
	settings.palette = THEMES[index]
	settings.save()


func _notify(message: String, icon: int) -> void:
	_message = message
	_icon = icon
	_seconds = 2.4
	queue_redraw()


func _collected(item: int, amount: int, feet: Vector2) -> void:
	_seconds = 0.0
	# Anchor each reward where it was picked up. Near the north edge let
	# it rise from below the boots so it clears the top row of controls.
	var screen := _field.get_global_transform_with_canvas() * feet
	var x := get_viewport_rect().size.x - screen.x if left_handed else screen.x
	var under_controls := (_goal_visible() and x < GOAL.end.x + 18) or x > get_viewport_rect().size.x - 64
	var clock := _clock_rect().grow(18)
	under_controls = under_controls or (screen.x >= clock.position.x and screen.x < clock.end.x)
	var headroom := 44 + RISE + 10 + (GOAL.end.y if under_controls else 0.0)
	# One harvest can award several stacks on the same tick. Move the
	# first icons up together, keeping the last one clear of the boots.
	_pickups.append(Pickup.new(item, amount, feet))
	var rows := 1
	while rows < _pickups.size() and _pickups[-1 - rows].age == 0.0:
		rows += 1
	var height := (rows - 1) * 18
	var offset := -44 if screen.y >= headroom + height else 54 + height
	for i in rows:
		_pickups[-1 - i].origin = feet + Vector2(0, offset - 18 * i)
	queue_redraw()


func _process(delta: float) -> void:
	if _field and not open and not encounter.active:
		_track_animals()
		var minute := floori(encounter.get_parent().daylight.hour * 60.0)
		var hint := TimeHUD.sneak_hint(encounter) if encounter.sneaking and campsite.camp.resting <= 0 else ""
		if _clock_minute != minute or _clock_hint != hint:
			_clock_minute = minute
			_clock_hint = hint
			queue_redraw()
	if _ate > 0:
		_ate = maxf(_ate - delta, 0)
		if _ate == 0:
			queue_redraw()
	if not _pickups.is_empty():
		for pickup in _pickups:
			pickup.age += delta
		while not _pickups.is_empty() and _pickups.front().age >= LIFETIME:
			_pickups.pop_front()
		queue_redraw()
	if _seconds > 0.0:
		_seconds -= delta
		if _seconds <= 0.0:
			queue_redraw()


func _goal_rect() -> Rect2:
	if left_handed:
		return Rect2(Vector2(get_viewport_rect().size.x - GOAL.end.x, GOAL.position.y), GOAL.size)
	return GOAL


func _goal_visible() -> bool:
	if cottage.home.show_goal():
		return true
	var trail = encounter.get_parent().trail
	return not trail.lit if trail and trail.eastern() else not _field.repaired


func _clock_rect() -> Rect2:
	var width := get_viewport_rect().size.x
	var size := Vector2(78, GOAL.size.y)
	var x := floorf((width - size.x) / 2)
	if _goal_visible():
		# On narrow phones leave room for both sets of thorns.
		x = maxf(x, GOAL.end.x + 16)
	if left_handed:
		x = width - size.x - x
	return Rect2(Vector2(x, GOAL.position.y), size)


func _corner_button(y: float) -> Rect2:
	var x := 28.0 if left_handed else get_viewport_rect().size.x - 28
	return Rect2(x - 21, y - 21, 42, 42)


func _settings_button() -> Rect2:
	return _corner_button(28)


func _bag_button() -> Rect2:
	return _corner_button(get_viewport_rect().size.y - 32)


func _sneak_rect() -> Rect2:
	var hit := _corner_button(_bag_button().get_center().y - 46)
	if left_handed:
		# On short screens the last party portrait can reach into the tap margin.
		for i in encounter.party.size():
			var slot := _portrait(i)
			if hit.intersects(slot):
				hit = hit.grow_individual(0, hit.position.y - slot.end.y, 0, 0)
	return hit


func _portrait(index := 0) -> Rect2:
	var frame: Rect2 = encounter.hud_frame() if encounter.active else get_viewport_rect()
	var slot := Portraits.slot(frame.size, index, encounter.party.size(), encounter.active)
	slot.position += frame.position
	return slot


func _portrait_at(point: Vector2) -> int:
	for i in encounter.party.size():
		if _portrait(i).has_point(point):
			return i
	return -1


func _panel() -> Rect2:
	return Rect2(((get_viewport_rect().size - PANEL) / 2).floor(), PANEL)


func _slot(index: int) -> Rect2:
	return Rect2(_panel().position + Vector2(15 + index % 4 * 48, 40 + (index >> 2) * 41), Vector2(42, 37))


func _pack_tab(craft: bool) -> Rect2:
	return Rect2(_panel().position + Vector2(105 if craft else 14, 8), Vector2(71 if craft else 86, 28))


func _craft_button() -> Rect2:
	return Rect2(_panel().position + Vector2(15, 190), Vector2(186, 34))


func _equip_button() -> Rect2:
	return Rect2(_panel().position + Vector2(14, 166), Vector2(88, 27))


func _drop_button() -> Rect2:
	return Rect2(_panel().position + Vector2(106, 166), Vector2(96, 27))


func _swatch(index: int) -> Rect2:
	return Rect2(_panel().position + Vector2(64 + index * 28, 198), Vector2(28, 28))


func toggle(menu := Menu.PACK, member := 0) -> void:
	if _field.busy:
		return
	if _menu == Menu.PLACE:
		campsite.finish()
	elif _menu == Menu.HOME:
		cottage.home.preview(false)
	if not open:
		campsite.craft_index = 0
	_finish_slider()
	_menu = Menu.NONE if open else menu
	crafting = false
	_settings_row = 0
	_new_game_prompt = false
	sheet_page = FighterSheet.Page.FIGHTER
	sheet_member = member
	sheet_ability = -1
	if open:
		_back_quits = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false if open else _back_quits
	_controls._release()
	_seconds = 0
	_pickups.clear()
	_ate = 0.0
	if _menu == Menu.PACK and not _field.pack.slots[selected]:
		for i in Pack.CAPACITY:
			if _field.pack.slots[i]:
				selected = i
				break
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_finish_slider()
		_show_ability(-1)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and open:
		toggle()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and encounter and encounter.active:
		battle.back()
	elif what == NOTIFICATION_EXIT_TREE and open:
		get_tree().quit_on_go_back = _back_quits


func _drop() -> void:
	if _field.pack.slots[selected]:
		toggle()
		_field.drop(selected)


# A few minutes pass every time the player walks. Avoid wasting a
# whole meal when less than one hour can fit in the food meter.
func _food_gain(item: int) -> int:
	var rules = encounter.rules
	return mini(Pack.FOOD[item], floori(rules.FOOD_MAX - rules.food_hours))


func _pack_action() -> void:
	var pack := _field.pack
	if not crafting:
		var stack := pack.slots[selected]
		if stack and Pack.FOOD.has(stack.item):
			var gain := _food_gain(stack.item)
			if gain > 0 and campsite.camp.eat(selected):
				_food_added = gain
				_ate = 1.2
				queue_redraw()
		else:
			pack.toggle_equip(selected)
		return
	if campsite.fire_recipe:
		campsite.begin()
		return
	# A second tap opens the new equipment in the pack.
	var item := campsite.product
	if pack.count(item) > 0:
		crafting = false
	elif not _field.craft(item):
		return
	for i in Pack.CAPACITY:
		if pack.slots[i] and pack.slots[i].item == item:
			selected = i
			break
	queue_redraw()


func _dismiss_at(point: Vector2) -> bool:
	var panel := _panel()
	return not panel.has_point(point) or Rect2(panel.position + Vector2(179, 1), Vector2(36, 36)).has_point(point)


func _tap(point: Vector2) -> bool:
	if open:
		if _dismiss_at(point):
			toggle()
		elif _pack_tab(not crafting).grow(2).has_point(point):
			crafting = not crafting
			queue_redraw()
		elif crafting:
			if _craft_button().has_point(point):
				_pack_action()
			else:
				campsite.tap_recipe(point)
		elif _equip_button().has_point(point):
			_pack_action()
		elif _drop_button().has_point(point):
			_drop()
		else:
			for i in THEMES.size():
				if _swatch(i).has_point(point):
					_choose_theme(i)
					return true
			for i in Pack.CAPACITY:
				if _slot(i).grow(2).has_point(point):
					selected = i
					queue_redraw()
					break
		return true
	if _settings_button().grow(2).has_point(point):
		toggle(Menu.SETTINGS)
	elif _bag_button().grow(2).has_point(point):
		toggle()
	elif _clock_rect().grow(8).has_point(point):
		toggle(Menu.MAP)
	elif _goal_rect().has_point(point) and _goal_visible():
		var trail = encounter.get_parent().trail
		if cottage.home.show_goal() or (trail and trail.eastern()):
			toggle(Menu.MAP)
			return true
		var recipe := _field.fence_recipe()
		if _field.pack.has_materials(recipe):
			_notify("Mend the gap by the west sign", Gathering.HAMMER)
		elif _field.pack.count(Pack.Item.STICK) < recipe.get(Pack.Item.STICK, 0):
			_notify("Follow the path west for sticks", Pack.Item.STICK)
		else:
			_notify("Cut cattails along the banks", Pack.Item.CATTAIL)
	else:
		return false
	return true


func _slider(index: int) -> Rect2:
	return Rect2(_panel().position + Vector2(22, 61 + 43 * index), Vector2(172, 8))


func _hand_button(left: bool) -> Rect2:
	return Rect2(_panel().position + Vector2(15 if left else 68, 192), Vector2(48, 30))


func _main_menu_button() -> Rect2:
	if _controls.touch_device:
		return Rect2(_panel().position + Vector2(122, 192), Vector2(79, 30))
	return Rect2(_panel().position + Vector2(51, 195), Vector2(114, 28))


func _choose_hand(left: bool) -> void:
	settings.left_handed = left
	settings.save()
	_controls.queue_redraw()
	queue_redraw()


func _set_slider(x: float) -> void:
	var track := _slider(_settings_row)
	settings.set_level(_settings_row, roundi(100.0 * (x - track.position.x) / track.size.x))
	queue_redraw()


func _finish_slider() -> void:
	if _pointer != FREE:
		_pointer = FREE
		settings.save()
		queue_redraw()


func _drag_slider(event: InputEvent) -> void:
	# Capture just the pointer that started the gesture, even outside the panel.
	if event is InputEventScreenDrag and event.index == _pointer:
		_set_slider(event.position.x)
	elif event is InputEventScreenTouch and event.index == _pointer:
		if not event.pressed or event.canceled:
			if not event.canceled:
				_set_slider(event.position.x)
			_finish_slider()
	elif _pointer == MOUSE and event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseMotion:
			_set_slider(event.position.x)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and (not event.pressed or event.canceled):
			if not event.canceled:
				_set_slider(event.position.x)
			_finish_slider()


func _new_game_button() -> Rect2:
	return Rect2(_panel().position + Vector2(102, 7), Vector2(74, 25))


func _confirmation_button(erase: bool) -> Rect2:
	return Rect2(_panel().position + Vector2(15, 177 if erase else 133), Vector2(186, 36))


func _confirm_input(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	var activate := key in [KEY_ENTER, KEY_SPACE, KEY_E] or pad == JOY_BUTTON_A
	if key in [KEY_UP, KEY_DOWN, KEY_W, KEY_S] or pad in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		_erase_selected = not _erase_selected
	elif key == KEY_ESCAPE or pad in [JOY_BUTTON_B, JOY_BUTTON_START] or (activate and not _erase_selected) \
			or (tapped and (_dismiss_at(event.position) or _confirmation_button(false).has_point(event.position))):
		_new_game_prompt = false
	elif activate or (tapped and _confirmation_button(true).has_point(event.position)):
		toggle()
		encounter._field.new_game()
	queue_redraw()


func _settings_input(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	if _new_game_prompt:
		_confirm_input(event, key, pad, tapped)
	elif key == KEY_ESCAPE or pad in [JOY_BUTTON_START, JOY_BUTTON_B]:
		toggle()
	elif _pointer != FREE:
		_drag_slider(event)
	elif key == KEY_H or pad == JOY_BUTTON_X or (tapped and _main_menu_button().has_point(event.position)):
		toggle()
		encounter._field.leave_game()
	elif key == KEY_N or pad == JOY_BUTTON_Y or (tapped and _new_game_button().has_point(event.position)):
		_new_game_prompt = true
		_erase_selected = false
		queue_redraw()
	elif tapped:
		var point: Vector2 = event.position
		if _dismiss_at(point):
			toggle()
			return
		for i in settings.levels.size():
			if _slider(i).grow(12).has_point(point):
				_settings_row = i
				_pointer = event.index if event is InputEventScreenTouch else MOUSE
				_set_slider(point.x)
				return
		if _controls.touch_device:
			for left: bool in [true, false]:
				if _hand_button(left).grow(2).has_point(point):
					_settings_row = settings.levels.size()
					_choose_hand(left)
					return
	elif key in [KEY_UP, KEY_W, KEY_DOWN, KEY_S] or pad in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		var up := key in [KEY_UP, KEY_W] or pad == JOY_BUTTON_DPAD_UP
		var count := settings.levels.size() + int(_controls.touch_device)
		_settings_row = posmod(_settings_row + (-1 if up else 1), count)
		queue_redraw()
	elif key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D] or pad in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		var left := key in [KEY_LEFT, KEY_A] or pad == JOY_BUTTON_DPAD_LEFT
		if _settings_row < settings.levels.size():
			settings.set_level(_settings_row, settings.levels[_settings_row] + (-5 if left else 5))
			settings.save()
			queue_redraw()
		else:
			_choose_hand(left)


func _show_ability(index: int) -> void:
	if sheet_ability != index:
		sheet_ability = index
		queue_redraw()


func _sheet_input(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	var fighter_page := sheet_page == FighterSheet.Page.FIGHTER
	if key in [KEY_F, KEY_ESCAPE] or pad in [JOY_BUTTON_BACK, JOY_BUTTON_B] or (tapped and _dismiss_at(event.position)):
		toggle()
	elif tapped:
		var index := FighterSheet.ability_at(self, event.position) if fighter_page else -1
		_show_ability(-1 if index == sheet_ability else index)
		for i in FighterSheet.TABS.size():
			if FighterSheet.tab(self, i).grow(FighterSheet.TAB_GAP * 0.5).has_point(event.position):
				sheet_page = i
				queue_redraw()
				return
	elif fighter_page and event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_show_ability(FighterSheet.ability_at(self, event.position))
	elif fighter_page and (key in [KEY_UP, KEY_DOWN, KEY_W, KEY_S] or pad in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]):
		# Include the unselected summary in the cycle. Left and right still switch tabs.
		var step := -1 if key in [KEY_UP, KEY_W] or pad == JOY_BUTTON_DPAD_UP else 1
		_show_ability(posmod(sheet_ability + 1 + step, FighterSheet.ABILITY_NAMES.size() + 1) - 1)
	elif key in [KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_A, KEY_D] or pad in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		var previous := key in [KEY_LEFT, KEY_A] or pad in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER]
		sheet_page = posmod(sheet_page + (-1 if previous else 1), FighterSheet.TABS.size())
		sheet_ability = -1
		queue_redraw()


func handle(event: InputEvent) -> bool:
	if not _field:
		return false
	var key := KEY_NONE
	var pad := JOY_BUTTON_INVALID
	var device := _device
	var tapped := false
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		device = Device.TOUCH
		tapped = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not event.canceled and event.device != InputEvent.DEVICE_ID_EMULATION:
		device = Device.KEYS
		tapped = true
	elif event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode
		device = Device.KEYS
	elif event is InputEventJoypadButton and event.pressed:
		pad = event.button_index
		device = Device.PAD
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.3:
		device = Device.PAD
	if device != _device:
		_device = device
		queue_redraw()
	if key == KEY_M and _pointer == FREE:
		settings.toggle_mute()
		queue_redraw()
		return true
	if campsite.camp.resting > 0:
		return true
	if _menu == Menu.HOME:
		cottage.handle(event, key, pad, tapped)
		return true
	if _menu == Menu.CHEST:
		storage.handle(event, key, pad, tapped)
		return true
	if _menu == Menu.PLACE:
		campsite.placement(event, key, pad, tapped)
		return true
	if _menu == Menu.REST:
		campsite.choose_rest(event, key, pad, tapped)
		return true
	if settings_open:
		_settings_input(event, key, pad, tapped)
		return true
	if _menu == Menu.SHEET:
		_sheet_input(event, key, pad, tapped)
		return true
	var map_key := key == KEY_T or pad == JOY_BUTTON_RIGHT_STICK
	if _menu == Menu.MAP:
		if map_key or key == KEY_ESCAPE or pad == JOY_BUTTON_B or (tapped and _dismiss_at(event.position)):
			toggle()
		return true
	var sheet_key := key == KEY_F or pad == JOY_BUTTON_BACK
	if not open and (sheet_key or tapped):
		var member := 0 if sheet_key else _portrait_at(event.position)
		if member >= 0:
			if not encounter.locked:
				toggle(Menu.SHEET, member)
			return true
	if not open and encounter.active:
		battle.handle(event, key, pad, tapped)
		return true
	if not open and map_key:
		toggle(Menu.MAP)
		return true
	if not open and (key == KEY_SHIFT or pad == JOY_BUTTON_LEFT_STICK
			or (tapped and _sneak_rect().has_point(event.position))):
		encounter.toggle_sneak()
		return true
	if tapped:
		return _tap(event.position) or cottage.tap(event.position) or campsite.tap_fire(event.position) \
			or encounter.try_engage(event.position)
	if not open and (key == KEY_Q or pad == JOY_BUTTON_X):
		return encounter.try_engage()
	if not open and (key == KEY_ESCAPE or pad == JOY_BUTTON_START):
		toggle(Menu.SETTINGS)
		return true
	if key == KEY_C or pad in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		var step := -1 if pad == JOY_BUTTON_LEFT_SHOULDER else 1
		_choose_theme(posmod(theme_index + step, THEMES.size()))
		return true
	if key in [KEY_I, KEY_TAB] or (not open and pad == JOY_BUTTON_Y):
		toggle()
		return true
	if open:
		if key == KEY_ESCAPE or pad == JOY_BUTTON_B:
			toggle()
		elif key == KEY_R or pad == JOY_BUTTON_Y:
			crafting = not crafting
		elif key in [KEY_E, KEY_ENTER, KEY_SPACE] or pad == JOY_BUTTON_A:
			_pack_action()
		elif crafting:
			if key in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT] or pad in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
				var left := key in [KEY_A, KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT
				campsite.craft_index = posmod(campsite.craft_index + (-1 if left else 1), CampHUD.CRAFTS.size())
				queue_redraw()
			return true
		elif key == KEY_Q or pad == JOY_BUTTON_X:
			_drop()
		elif key in [KEY_A, KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT:
			selected = posmod(selected - 1, Pack.CAPACITY)
		elif key in [KEY_D, KEY_RIGHT] or pad == JOY_BUTTON_DPAD_RIGHT:
			selected = (selected + 1) % Pack.CAPACITY
		elif key in [KEY_W, KEY_UP, KEY_S, KEY_DOWN] or pad in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
			selected = (selected + 4) % Pack.CAPACITY
		else:
			return true
		queue_redraw()
		return true
	return false


func _text(point: Vector2, value: String, color := PAPER, shadow := INK) -> void:
	var baseline := point.round() + Vector2(0, 8)
	draw_string(FONT, baseline + Vector2.DOWN, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, shadow)
	draw_string(FONT, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)


func _panel_text(point: Vector2, value: String, color: Color) -> void:
	_text(point, value, color, _colors.shadow)


func _center(rect: Rect2, value: String, color := PAPER) -> void:
	var size := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	_text(rect.get_center() - size / 2, value, color)


func _image(item: int, center: Vector2, small := false, tint := Color.WHITE) -> void:
	# Use native icon sizes, including the smaller row for floating loot.
	var sheet := ICONS if small else Gathering.ATLAS
	var side := 16 if small else 24
	var size := Vector2(side, side)
	var row := 0
	if item >= Pack.Item.MEAT:
		sheet = Gathering.HUNT
		item -= Pack.Item.MEAT
		row = 24 if small else 0
	elif item == Pack.Item.AXE or item == Pack.Item.TIMBER:
		sheet = Gathering.WOODCRAFT
		item -= Pack.Item.AXE
		row = 24 if small else 0
	elif item == Gathering.BAG:
		item = BAG
	elif item == Gathering.HAMMER:
		item = HAMMER
	draw_texture_rect_region(sheet, Rect2((center - size / 2).round(), size),
		Rect2(Vector2(item * side, row), size), tint)


func _outlined_text(baseline: Vector2, value: String, color: Color) -> void:
	for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_string(FONT, baseline + offset, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, color.a))
	draw_string(FONT, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)


# Cache snapped positions so an idle HUD doesn't redraw at physics speed.
func _track_animals() -> void:
	var marks := {}
	var view := get_viewport_rect()
	var camera := _field.get_global_transform_with_canvas()
	for animal in encounter.animals.values():
		var asleep: bool = animal.brain.sleeping
		if not (asleep or animal.brain.investigating) or not encounter.rules.hp_for(animal.id):
			continue
		var pos: Vector2 = camera * animal.body.position
		var lift := 24 if asleep else 36
		pos += Vector2(-3, -lift + 2 * sin(encounter._clock * 3 + animal.id))
		if pos.y > 54 and view.has_point(pos) and not _portrait(0).grow(6).has_point(pos):
			marks[animal.id] = Vector3i(roundi(pos.x), roundi(pos.y), int(asleep))
	if _animal_marks != marks:
		_animal_marks = marks
		queue_redraw()


func _draw_pickups() -> void:
	var camera := _field.get_global_transform_with_canvas()
	for pickup in _pickups:
		var center := pickup.position(camera, get_viewport_rect().size.x)
		# Keep loot readable near the west edge when the camera can no longer follow.
		for i in encounter.party.size():
			var slot := _portrait(i).grow_individual(17, 9, 17, 31)
			if slot.has_point(center):
				center.x = slot.end.x
		var label := "+%d" % pickup.amount
		var alpha := pickup.opacity()
		_outlined_text(center + Vector2(-15, 3), label, Color(PAPER, alpha))
		_image(pickup.item, center + Vector2(7, 0), true, Color(Color.WHITE, alpha))


func _box(rect: Rect2, frame := Frame.PANEL) -> void:
	draw_style_box(_frames[frame], rect)


func _vines(rect: Rect2, region: Rect2) -> void:
	var source := Rect2(region.position + Vector2(0, theme_index * VINE_ROW), region.size)
	draw_texture_rect_region(VINES, Rect2(rect.get_center() - region.size / 2, region.size), source)


func _hint(keys: String, pad: String) -> String:
	return [ "", keys, pad ][_device]


func show_connection(message: String, show_time := false) -> void:
	_connection = message
	_show_server_time = show_time
	queue_redraw()


func _draw_connection() -> void:
	var text := _connection
	var daylight = encounter.get_parent().daylight
	if _show_server_time:
		text += "   •   Day %d   %s" % [daylight.day, TimeHUD.time_text(daylight.hour)]
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	width += 44 if _show_server_time else 24
	var rect := Rect2(floorf((get_viewport_rect().size.x - width) / 2), 9, width, 27)
	_box(rect)
	if _show_server_time:
		TimeHUD.symbol(self, rect.position + Vector2(9, 6), daylight.hour)
		rect = rect.grow_individual(-20, 0, 0, 0)
	_center(rect, text, _colors.heading)


func _draw() -> void:
	if not _field:
		return
	if _connection:
		_draw_connection()
		return
	if _menu == Menu.HOME:
		cottage.draw()
		return
	if _menu == Menu.PLACE:
		campsite.draw_placement()
		return
	if open:
		_draw_menu()
		return
	if campsite.camp.resting > 0 and campsite.camp._long_rest:
		var shade := sin(PI * campsite.camp.resting / campsite.camp.REST_DURATION)
		draw_rect(get_viewport_rect(), Color(0.035, 0.055, 0.14, shade * 0.32))
	for i in encounter.party.size():
		Portraits.draw(self, _portrait(i), encounter.party[i])
	battle.draw_rolls()
	if encounter.active:
		battle.draw()
		return
	for mark: Vector3i in _animal_marks.values():
		var pos := Vector2(mark.x, mark.y)
		if mark.z:
			_outlined_text(pos, "z", Color("c2ddff"))
			_outlined_text(pos + Vector2(5, -5), "Z", Color("c2ddff"))
		else:
			_outlined_text(pos, "?", Color("ffdb71"))
	campsite.draw_prompt()
	cottage.draw_prompt()
	if not _pickups.is_empty():
		_draw_pickups()
	var trail = encounter.get_parent().trail
	if cottage.home.show_goal():
		cottage.draw_goal()
	elif trail and trail.eastern():
		if not trail.lit:
			trail.draw_goal(self)
	elif not _field.repaired:
		_draw_goal()
	TimeHUD.draw(self, _clock_rect(), _clock_hint)
	TrailMap.draw_compass(self, _clock_rect(), _clock_hint)
	Portraits.draw_food(self, _portrait(0), encounter.rules)
	_draw_corner(_settings_button(), true)
	_draw_corner(_bag_button(), false)
	_draw_sneak()
	if trail:
		trail.draw_overlay(self)
	if encounter.notice_time > 0:
		var alpha := smoothstep(0.0, 0.4, encounter.notice_time)
		var notice: String = encounter.notice
		if encounter.fighter_dice.rolling and encounter.sneaking:
			notice = "Stealth    DC %d" % encounter.last_stealth_dc
		var width := FONT.get_string_size(notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var y := 65 if _seconds > 0 or encounter.fighter_dice.visible else 72
		var baseline := Vector2(floorf((get_viewport_rect().size.x - width) / 2), y)
		_outlined_text(baseline, notice, Color(encounter.notice_color, alpha))
	if _seconds > 0:
		var width := FONT.get_string_size(_message, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 36
		var y := 74 if encounter.notice_time > 0 else 62
		var r := Rect2(floorf((get_viewport_rect().size.x - width) / 2), y, width, 26)
		_box(r)
		_vines(Rect2(r.position, Vector2(16, 26)), LEFT_VINES)
		_vines(Rect2(r.end - Vector2(16, 26), Vector2(16, 26)), RIGHT_VINES)
		_image(_icon, r.position + Vector2(14, 13), true)
		_panel_text(r.position + Vector2(26, 8), _message, _colors.ready)


func _draw_goal() -> void:
	var recipe := _field.fence_recipe()
	var ready := _field.pack.has_materials(recipe)
	var goal := _goal_rect()
	_box(goal)
	_vines(goal, GOAL_VINES)
	var p := goal.position
	_image(Gathering.HAMMER, p + Vector2(14, 12), true)
	_panel_text(p + Vector2(25, 7), "Mend west fence", _colors.ready if ready else _colors.heading)
	var x := 17
	for item in recipe:
		var n := _field.pack.count(item)
		var needed: int = recipe[item]
		_image(item, p + Vector2(x, 26), true)
		_panel_text(p + Vector2(x + 12, 21), "%d/%d" % [mini(n, needed), needed],
			_colors.ready if n >= needed else _colors.body)
		x += 49


func _fighter_icon(index: int, center: Vector2) -> void:
	var size := Vector2(24, 24) if index == 0 else Vector2(16, 16)
	var start := 0 if index == 0 else 24 + 16 * (index - 1)
	draw_texture_rect_region(FIGHTER_ICONS, Rect2((center - size * 0.5).round(), size),
		Rect2(Vector2(start, 0), size))


func _gear(center: Vector2) -> void:
	draw_texture_rect_region(SETTINGS_ICONS, Rect2(center - Vector2(12, 12), Vector2(24, 24)),
		Rect2(0, 0, 24, 24))


static func _eye_icons() -> ImageTexture:
	var palette := {
		"x": Color("271e29"), "b": Color("784731"), "o": Color("dc9550"),
		"g": GOLD, "q": Color("fff6d3"), "w": PAPER, "s": Color("b9c4b4"),
		"t": Color("248d85"), "m": Color("82f0c7"),
	}
	var sheet := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	for y in EYE.size():
		for x in 24:
			var pixel: String = EYE[y][x]
			if pixel != ".":
				sheet.set_pixel(x, y + 4, palette[pixel])
				sheet.set_pixel(x + 24, y + 4, palette[pixel])
	# The bright diagonal also distinguishes sneaking without relying on color.
	var stroke := [INK, INK, Color("baffdd"), Color("62dda8"), INK, INK]
	for i in range(3, 21):
		for j in stroke.size():
			sheet.set_pixel(24 + i, 20 - i + j, stroke[j])
	return ImageTexture.create_from_image(sheet)


func _draw_sneak() -> void:
	if not _eyes:
		_eyes = _eye_icons()
	var center := _sneak_rect().get_center().round()
	var region := Rect2(24 if encounter.sneaking else 0, 0, 24, 24)
	draw_texture_rect_region(_eyes, Rect2(center - Vector2(12, 12), region.size), region)
	var shortcut := _hint("Shift", "L3")
	if shortcut:
		_center(Rect2(center + Vector2(-21, 13), Vector2(42, 11)), shortcut, _colors.accent)


func _draw_corner(hit: Rect2, gear: bool) -> void:
	var center := hit.get_center()
	if gear:
		_gear(center)
	else:
		_image(Gathering.BAG, center)
	var shortcut := _hint("Esc", "Start") if gear else _hint("I", "Y")
	if shortcut:
		_center(Rect2(center + Vector2(-21, 13), Vector2(42, 11)), shortcut, _colors.accent)


func _draw_menu() -> void:
	draw_rect(get_viewport_rect(), Color("0a1019a6"))
	var panel := _panel()
	var p := panel.position
	_box(panel)
	_vines(panel, PACK_VINES)
	_box(Rect2(p + Vector2(184, 8), Vector2(22, 21)), Frame.CLOSE)
	_center(Rect2(p + Vector2(184, 8), Vector2(22, 21)), "B" if _device == Device.PAD else "X")
	if settings_open:
		_draw_settings(p)
	elif _menu == Menu.SHEET:
		FighterSheet.draw(self, encounter.party[sheet_member], sheet_page)
	elif _menu == Menu.CHEST:
		storage.draw(p)
	elif _menu == Menu.REST:
		campsite.draw_rest(p)
	elif _menu == Menu.MAP:
		TrailMap.draw(self, p)
	else:
		_draw_pack(p)


func _draw_settings(p: Vector2) -> void:
	_gear(p + Vector2(22, 18))
	if _new_game_prompt:
		_panel_text(p + Vector2(40, 13), "Start a new game?", _colors.heading)
		draw_rect(Rect2(p + Vector2(15, 35), Vector2(186, 1)), _colors.line)
		_panel_text(p + Vector2(16, 53), "This erases your Fighter's progress", _colors.body)
		_panel_text(p + Vector2(16, 70), "and everything in this field.", _colors.body)
		_panel_text(p + Vector2(16, 99), "Your settings will stay.", _colors.muted)
		for erase: bool in [false, true]:
			var r := _confirmation_button(erase)
			var selected_action := _erase_selected == erase
			_box(r, Frame.SELECTED if selected_action else Frame.BUTTON)
			_center(r, "Erase and restart" if erase else "Keep playing", Color("ffad99") if erase else PAPER)
		return
	_panel_text(p + Vector2(40, 13), "Settings", _colors.heading)
	_box(_new_game_button(), Frame.BUTTON)
	_center(_new_game_button(), _hint("N  ", "Y  ") + "New game")
	for y in [35, 166]:
		draw_rect(Rect2(p + Vector2(15, y), Vector2(186, 1)), _colors.line)
	for i in settings.levels.size():
		_draw_slider(i)
	if _controls.touch_device:
		var selected := _settings_row == settings.levels.size() and _device != Device.TOUCH
		_panel_text(p + Vector2(16, 175), "Handedness", _colors.heading if selected else _colors.body)
		for left: bool in [true, false]:
			var r := _hand_button(left)
			var chosen := left_handed == left
			_box(r, Frame.SELECTED if chosen else Frame.BUTTON)
			_center(r, "Left" if left else "Right", _colors.accent if chosen else PAPER)
			if chosen:
				var check := r.position + Vector2(3, 15)
				for j in 8:
					var pixel := check + Vector2(j, 2 - absi(j - 2))
					draw_rect(Rect2(pixel + Vector2.DOWN, Vector2(1, 2)), INK)
					draw_rect(Rect2(pixel, Vector2(1, 2)), _colors.accent)
	else:
		var pad := _device == Device.PAD
		_panel_text(p + Vector2(16, 179), "D-pad" if pad else "Arrow keys", _colors.heading)
		_panel_text(p + Vector2(95, 179), "Adjust volume", _colors.body)
	_box(_main_menu_button(), Frame.BUTTON)
	_center(_main_menu_button(), _hint("H  ", "X  ") + "Main menu")


func _draw_slider(index: int) -> void:
	var track := _slider(index)
	var amount := settings.levels[index]
	var focus := index == _settings_row and (_pointer != FREE or _device != Device.TOUCH)
	var label := track.position + Vector2(15, -18)
	var icon := Rect2(track.position + Vector2(-6, -21), Vector2(16, 16))
	draw_texture_rect_region(SETTINGS_ICONS, icon, Rect2(24 + 16 * index, 0, 16, 16))
	_panel_text(label, VOLUME_LABELS[index], _colors.heading if focus else _colors.body)
	var value := "%d%%" % amount
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_panel_text(Vector2(track.end.x + 5 - width, label.y), value, _colors.heading)
	# Dark inset and a stepped, brass-edged handle at the exact touch position.
	var slot := track.grow_individual(5, 1, 5, 1)
	draw_rect(slot, _colors.line)
	draw_rect(slot.grow(-1), INK)
	var filled := roundi(track.size.x * amount / 100.0)
	var fill := Rect2(track.position + Vector2(0, 2), Vector2(filled, 4))
	draw_rect(fill, _colors.accent.darkened(0.32))
	draw_rect(Rect2(fill.position, Vector2(filled, 2)), _colors.accent)
	for i in range(1, 4):
		draw_rect(Rect2(track.position + Vector2(i * 43, 6), Vector2(1, 2)), _colors.muted)
	var center := track.position + Vector2(filled, 4)
	for x in range(-7, 8):
		var h := 8 - absi(x)
		draw_rect(Rect2(center + Vector2(x, -h), Vector2(1, 2 * h)), INK)
		if h > 1:
			draw_rect(Rect2(center + Vector2(x, 1 - h), Vector2(1, 2 * h - 2)), _colors.accent)
		if h > 3:
			draw_rect(Rect2(center + Vector2(x, 3 - h), Vector2(1, 2 * h - 6)), _colors.sample)
	draw_rect(Rect2(center - Vector2(2, 2), Vector2(3, 2)), PAPER if focus else _colors.accent)
	if focus:
		for x in 4:
			draw_rect(Rect2(track.position + Vector2(-12 + x, x), Vector2(1, 8 - 2 * x)), _colors.heading)


# Each section of the bar corresponds to a six-hour pip beside the portrait.
func _food_meter(at: Vector2, clock := false) -> void:
	var rules = encounter.rules
	var hours: float = rules.food_hours
	var limit: float = rules.FOOD_MAX
	var fill := Color("f39949") if hours > rules.HUNGRY_AT else Color("ed5042")
	var shine := Color("ffdc83") if hours > rules.HUNGRY_AT else Color("ffab6a")
	_image(Pack.Item.ROAST, at + Vector2(8, 8), true)
	_panel_text(at + Vector2(19, 3), "Food", _colors.body)
	for i in 4:
		var corner := at + Vector2(47 + i * 13, 5)
		draw_rect(Rect2(corner - Vector2.ONE, Vector2(13, 8)), INK)
		draw_rect(Rect2(corner, Vector2(11, 6)), Color("483028"))
		var width := ceili(11 * clampf(4.0 * hours / limit - i, 0, 1))
		draw_rect(Rect2(corner, Vector2(width, 6)), fill)
		draw_rect(Rect2(corner, Vector2(width, 2)), shine)
	_panel_text(at + Vector2(103, 3), "%d/%dh" % [ceili(hours), int(limit)], _colors.heading)
	if clock:
		var hour: float = encounter.get_parent().daylight.hour
		TimeHUD.symbol(self, at + Vector2(140, 0), hour)
		_panel_text(at + Vector2(158, 3), TimeHUD.time_text(hour), _colors.body)
		return
	var status := "Fed"
	if _ate > 0:
		status = "+%dh" % _food_added
	elif rules.exhaustion > 0:
		status = "Tired %d" % rules.exhaustion
	elif hours <= rules.HUNGRY_AT:
		status = "Hungry"
	elif limit - hours < 1.0:
		status = "Full"
	_panel_text(at + Vector2(151, 3), status, _colors.ready if _ate > 0 else _colors.muted)


func _draw_pack(p: Vector2) -> void:
	var pack := _field.pack
	var filled := Pack.CAPACITY - pack.slots.count(null)
	for craft: bool in [false, true]:
		var tab := _pack_tab(craft)
		var active := crafting == craft
		var title := "Craft" if craft else "Pack"
		if not active:
			title = _hint("R  ", "Y  ") + title
		elif not craft:
			title += " %d/%d" % [filled, Pack.CAPACITY]
		_box(tab, Frame.SELECTED if active else Frame.BUTTON)
		_image(Gathering.HAMMER if craft else Gathering.BAG, tab.position + Vector2(15, 14), true)
		_center(tab.grow_individual(-18, 0, 0, 0), title, _colors.accent if active else PAPER)
	if crafting:
		_draw_recipe(p)
		return
	for i in Pack.CAPACITY:
		var r := _slot(i)
		var slot := pack.slots[i]
		_box(r, Frame.SELECTED if i == selected else Frame.POCKET)
		if slot:
			_image(slot.item, r.get_center() - Vector2(1, 3))
			if pack.is_equipped(slot.item):
				_checkmark(r.end - Vector2(13, 7))
			elif slot.item not in Pack.UNIQUE:
				_text(r.end - Vector2(11, 13), str(slot.count))
		else:
			draw_rect(Rect2(r.get_center() - Vector2.ONE, Vector2(2, 2)), _colors.line)
	_food_meter(p + Vector2(15, 120))
	draw_rect(Rect2(p + Vector2(15, 138), Vector2(186, 1)), _colors.line)
	var stack := pack.slots[selected]
	var action := ""
	var enabled := true
	if stack:
		_panel_text(p + Vector2(16, 141), Pack.NAMES[stack.item], _colors.heading)
		var status := "%d / %d" % [stack.count, Pack.LIMIT]
		var equipped := pack.is_equipped(stack.item)
		if stack.item == Pack.Item.AXE:
			status = "Axe equipped" if equipped else "Sword equipped"
			action = "Use sword" if equipped else "Equip axe"
		elif stack.item == Pack.Item.CLOAK:
			status = "Equipped" if equipped else "In pack"
			action = "Remove" if equipped else "Wear cloak"
		elif Pack.FOOD.has(stack.item):
			var gain := _food_gain(stack.item)
			enabled = gain > 0
			action = "Eat +%dh" % gain if enabled else "Full"
		var width := FONT.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		_panel_text(p + Vector2(200 - width, 141), status, _colors.ready if equipped else _colors.muted)
		_panel_text(p + Vector2(16, 153), Pack.NOTES[stack.item], _colors.muted)
		_box(_drop_button(), Frame.BUTTON)
		_center(_drop_button(), _hint("Q  ", "X  ") + "Put down")
	else:
		_panel_text(p + Vector2(16, 141), "Empty slot", _colors.muted)
		_panel_text(p + Vector2(16, 153), "Gather items out in the field.", _colors.muted)
	if action:
		_box(_equip_button(), Frame.BUTTON if enabled else Frame.POCKET)
		_center(_equip_button(), (_hint("E  ", "A  ") if enabled else "") + action, PAPER if enabled else CampHUD.DIM)
	else:
		_panel_text(p + Vector2(16, 175), _hint("Esc  Close", "B  Close"), _colors.muted)
	_draw_swatches(p)


func _draw_recipe(p: Vector2) -> void:
	var pack := _field.pack
	var item := campsite.product
	var owned := pack.count(item) > 0
	var ready := pack.can_craft(item)
	campsite.draw_recipes(p)
	var hint := "Free a slot in your pack."
	if campsite.fire_recipe:
		ready = pack.has_materials(Pack.CAMP_RECIPE)
		owned = false
		if ready:
			hint = "Choose dry, open ground."
		elif pack.count(Pack.Item.TIMBER) < Pack.CAMP_RECIPE[Pack.Item.TIMBER]:
			hint = "Chop a tree for timber."
		else:
			hint = "Look for stones near the banks."
	elif item == Pack.Item.CLOAK:
		if owned:
			hint = "Wearing hide cloak  •  +1 AC" if pack.cloak_equipped else "Wear your cloak from the pack."
		elif ready:
			hint = "Keeps your weapon equipped."
		elif not pack.count(Pack.Item.HIDE) or not pack.count(Pack.Item.BONE):
			hint = "Gather hide and bone after a hunt."
		elif not pack.count(Pack.Item.CATTAIL):
			hint = "Gather cattails along the banks."
	elif pack.equipped == item:
		var action := _hint("Press E", "Press A")
		hint = "Axe equipped  •  %s near a tree" % ("Tap" if action.is_empty() else action)
	elif owned:
		hint = "Equip your axe from the pack."
	elif ready:
		hint = "Switch back to your sword in Pack."
	elif pack.count(Pack.Item.STICK) == 0:
		hint = "Look for sticks along the road."
	elif pack.count(Pack.Item.STONE) == 0:
		hint = "Look for stones near the crossroads."
	elif pack.count(Pack.Item.CATTAIL) == 0:
		hint = "Gather cattails along the banks."
	var width := FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_panel_text(p + Vector2((PANEL.x - width) / 2, 170), hint, _colors.ready if owned else _colors.muted)
	var enabled := ready or owned
	var title := "View in pack" if owned else "Craft & equip"
	if campsite.fire_recipe:
		title = "Choose site"
	_box(_craft_button(), Frame.SELECTED if enabled else Frame.POCKET)
	_center(_craft_button(), (_hint("E  ", "A  ") if enabled else "") + title,
		_colors.accent if enabled else Color("97988c"))


func _checkmark(origin: Vector2) -> void:
	for outline in [true, false]:
		for x in 8:
			var point := origin + Vector2(x, -absi(x - 2))
			var stroke := Rect2(point, Vector2(1, 2))
			draw_rect(stroke.grow(1) if outline else stroke, INK if outline else PAPER)


func _draw_swatches(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(15, 195), Vector2(186, 1)), _colors.line)
	_panel_text(p + Vector2(16, 201), "Color", _colors.muted)
	var shortcut := _hint("C", "RB")
	if shortcut:
		var keycap := Rect2(p + Vector2(44, 199), Vector2(18, 14))
		_box(keycap, Frame.POCKET)
		_center(keycap, shortcut, _colors.accent)
	_panel_text(p + Vector2(16, 213), THEMES[theme_index], _colors.heading)
	for i in THEMES.size():
		var button := _swatch(i).grow(-2)
		var chosen := theme_index == i
		_box(button, Frame.SELECTED if chosen else Frame.POCKET)
		var sample: Color = PALETTES[i].sample
		var top := button.position + Vector2(5, 5)
		draw_rect(Rect2(top, Vector2(14, 14)), sample)
		for y in 14:
			draw_rect(Rect2(top + Vector2(0, y), Vector2(14 - y, 1)), sample.lightened(0.23))
		if chosen:
			# The check mark keeps the selection visible without relying on hue.
			_checkmark(top + Vector2(3, 9))
