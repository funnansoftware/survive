extends Node2D
## All coordinates are world pixels. The player's origin is between the boots.
const Homestead := preload("res://world/homestead.gd")
const EastTrail := preload("res://world/east_trail.gd")
const Daylight := preload("res://world/daylight.gd")
const Camp := preload("res://world/camp.gd")
const FieldSave := preload("res://world/field_save.gd")
const SessionType := preload("res://network/session.gd")
const MainMenu := preload("res://menu/main_menu.gd")
const Hero := preload("res://actors/hero.gd")
const Pack := preload("res://world/inventory.gd")
const WATER := preload("res://art/field/water.png")
const WALK_SPEED := 94.0
const SNEAK_SPEED := WALK_SPEED * 0.55
const FOLLOW_RATE := 7.0
const FOCUS := Vector2(0, -13)
const FOOTFALL := Hero.STRIDE / 2.0

@onready var session: SessionType = get_node("/root/Session")
@onready var player: CharacterBody2D = $Actors/Player
@onready var camera: Camera2D = $Camera2D
@onready var size: Vector2 = $Ground.texture.get_size()
@onready var controls := $Interface/Controls
@onready var rain := $Rain
@onready var gathering := $Gathering
@onready var hud := $Interface/Pack
@onready var tracks := $Tracks
@onready var encounter := $Encounter
var hero := Hero.new()
var reflection := Hero.new()
var distance := 0.0
var elapsed := 0.0
var follow_position: Vector2
var closing := false
var daylight: Daylight
var camp: Camp
var trail: EastTrail
var home: Homestead
var save: FieldSave
var save_path := "" if OS.has_environment("SURVIVE_CI_SMOKE") else "user://field.sav"


func _ready() -> void:
	assert(size == WATER.get_size())
	get_tree().auto_accept_quit = false
	var mirror := ShaderMaterial.new()
	mirror.shader = preload("res://world/reflection.gdshader")
	mirror.set_shader_parameter("water", WATER)
	$Scenery.populate($Actors, $Reflections, mirror, $LeafLitter)
	$Reflections.add_child(reflection)
	reflection.material = mirror
	reflection.scale.y = -0.84
	reflection.position = player.position
	$Scenery.shadow(player, Vector2.ZERO, 12, 4)
	player.add_child(hero)
	hud.settings.levels_changed.connect($Audio.set_levels)
	controls.interact_requested.connect(_interact)
	gathering.setup($Actors, $Scenery, $Audio, size)
	trail = EastTrail.new(self)
	daylight = Daylight.new(self)
	camp = Camp.new(self)
	home = Homestead.new(self)
	if not session.has_local_player():
		save_path = ""
	save = FieldSave.new(self, save_path)
	hud.setup(gathering, controls, encounter, camp)
	rain.setup(WATER)
	encounter.setup(self, mirror)
	gathering.pack.changed.connect(_equipment_changed)
	$Scenery.tree_felled.connect(encounter._update_sight)
	save.load_latest()
	home.advance(1.0)
	gathering.pack.changed.connect(save.request)
	camp.update_nearest()
	reflection.position = player.position
	follow_position = player.position + FOCUS
	camera.limit_right = int(size.x)
	camera.limit_bottom = int(size.y)
	get_window().size_changed.connect(_resize)
	_resize()
	# Screen tint sits over the world, behind the controls.
	var tint := ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://world/atmosphere.gdshader")
	tint.material = shade
	$Interface.add_child(tint)
	$Interface.move_child(tint, 0)
	if not session.has_local_player():
		_disable_local_player()
	if session.menu_requested:
		daylight.set_time(18.7)
		var menu := MainMenu.new()
		menu.name = "MainMenu"
		menu.start_requested.connect(_reload_field)
		menu.quit_requested.connect(_quit)
		$Interface.add_child(menu)
	elif session.mode == SessionType.Mode.CLIENT:
		_watch_server()
	elif session.is_authority():
		session.publish_clock(daylight.total_hours)
		if session.mode == SessionType.Mode.HOST:
			encounter._notify("Hosting on port %d" % session.host_port)


func _disable_local_player() -> void:
	player.hide()
	player.collision_layer = 0
	player.collision_mask = 0
	reflection.hide()
	$Scenery.set_physics_process(false)
	$Audio.set_muted(true)
	hud.set_process(false)
	hud.visible = session.mode == SessionType.Mode.CLIENT
	for node in [controls, gathering]:
		node.hide()
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for animal in encounter.animals.values():
		animal.body.hide()
		animal.reflection.hide()


func _watch_server() -> void:
	hud.show_connection("Connecting..." if session.failure.is_empty() else session.failure)
	session.failed.connect(_client_failed)
	session.clock_received.connect(_receive_clock)
	var leave := MainMenu.leave_button()
	$Interface.add_child(leave)
	leave.pressed.connect(leave_game)
	if session.failure.is_empty() and session.clock_hours >= 0:
		_receive_clock(session.clock_hours)


func _client_failed(reason: String) -> void:
	if session.menu_requested:
		_reload_field()
	else:
		hud.show_connection(reason)


func _unhandled_input(event: InputEvent) -> void:
	if session.mode == SessionType.Mode.CLIENT and not session.menu_requested and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		leave_game()


func _receive_clock(hours: float) -> void:
	daylight.advance(hours - daylight.total_hours)
	hud.show_connection("Connected", true)


func _interact() -> void:
	if not session.has_local_player() or hud.open or encounter.active or camp.resting > 0 or gathering.busy:
		return
	if hud.cottage.focused():
		hud.cottage.interact()
	elif hud.campsite.focused():
		hud.campsite.open_rest()
	else:
		gathering.interact()


func new_game() -> void:
	if not session.has_local_player():
		return
	if closing or get_tree().current_scene != self or not save.clear_progress():
		encounter._notify("Could not start a new game")
		return
	_reload_field()


func leave_game() -> void:
	if closing:
		return
	if session.has_local_player() and not save_path.is_empty() and not save.flush():
		encounter._notify("Could not save. Try again.")
		return
	session.return_to_menu()
	_reload_field()


func _reload_field() -> void:
	closing = true
	$Audio.set_muted(true)
	get_tree().reload_current_scene.call_deferred()


func _equipment_changed() -> void:
	var axe: bool = gathering.pack.equipped == Pack.Item.AXE
	hero.axe_equipped = axe
	reflection.axe_equipped = axe
	encounter.rules.wielding_axe = axe
	var cloak: bool = gathering.pack.cloak_equipped
	hero.cloak_equipped = cloak
	reflection.cloak_equipped = cloak
	encounter.rules.cloak_equipped = cloak


func _resize() -> void:
	var window := get_window()
	var portrait := window.size.y > window.size.x
	var design := Vector2i(270, 480) if portrait else Vector2i(480, 270)
	if window.content_scale_size != design:
		window.content_scale_size = design
	_follow(0.0)


func _follow(delta: float) -> void:
	var view := get_viewport_rect().size
	# Even an ultrawide window must fit entirely inside the map.
	var zoom_factor := maxf(1.0, maxf(view.x / size.x, view.y / size.y))
	camera.zoom = Vector2.ONE * zoom_factor
	var half := (view / (2.0 * zoom_factor)).ceil().min(size * 0.5)
	var target := player.position + FOCUS
	if hud._menu == hud.Menu.HOME:
		target = Homestead.CENTER + Vector2(0, 30)
	elif not encounter.active:
		target.x += encounter.field_lookahead(half.x)
		# Keep the roof below the clock when approaching on a short screen.
		if half.y < 190 and home.stage >= Homestead.Stage.WALLS:
			var weight := 1.0 - smoothstep(38, 104, player.position.distance_to(Homestead.ENTRY))
			target.y = lerpf(target.y, minf(target.y, Homestead.CENTER.y + half.y - 134), weight)
	elif encounter.camera_actor in encounter.duel.turn_order:
		target = encounter.body_for(encounter.camera_actor).position + FOCUS
	else:
		target = encounter.focus()
		target.y -= encounter.camera_offset(view.y) / zoom_factor
	var goal := target.clamp(half, size - half)
	# On rotation the old portrait offset could put the grid under the buttons.
	if encounter.active and delta == 0.0:
		follow_position = goal
	else:
		follow_position = follow_position.lerp(goal, 1.0 - exp(-FOLLOW_RATE * delta))
	follow_position = follow_position.clamp(half, size - half)
	if camera.position != follow_position.round():
		camera.position = follow_position.round()
		if camp.nearest.is_finite() or home.action() != Homestead.Action.NONE or hud._menu == hud.Menu.PLACE:
			hud.queue_redraw()


func _physics_process(delta: float) -> void:
	if closing:
		return
	if session.has_local_player():
		_advance_player(delta)
	elif session.is_authority():
		encounter.roam(delta, Vector2.INF)
		camp.advance_world(delta / Camp.SECONDS_PER_HOUR)
	if session.is_authority():
		session.publish_clock(daylight.total_hours)
	if session.mode != SessionType.Mode.SERVER:
		_follow(delta)
		var view := get_viewport_rect().size / camera.zoom
		rain.advance(delta, Rect2(camera.position - view * 0.5, view))


func _advance_player(delta: float) -> void:
	var before := player.position
	var speed := SNEAK_SPEED if encounter.sneaking else WALK_SPEED
	speed *= trail.pace(before)
	speed *= encounter.rules.speed() / float(encounter.rules.SPEED)
	var movement: Vector2 = controls.movement()
	var blocked: bool = gathering.busy or hud.open or encounter.active or camp.resting > 0
	player.velocity = Vector2.ZERO if blocked else movement * speed
	if not player.velocity.is_zero_approx():
		player.move_and_slide()
	player.position = player.position.clamp(Vector2(16, 36), size - Vector2(16, 9))
	encounter.advance(delta)
	camp.advance(delta)
	trail.advance(delta)
	home.advance(delta)
	$Audio.update_biome(player.position.x, daylight.hour)
	_update_pose(before, delta)
	if not encounter.active:
		gathering.advance(delta, hero, reflection, not movement.is_zero_approx())
	save.advance(delta, player.position != before)


func _update_pose(before: Vector2, delta: float) -> void:
	var traveled := player.position - before
	var stride := floori(distance / FOOTFALL)
	distance += traveled.length()
	elapsed += delta
	var direction := traveled.normalized() if traveled.length() > 0.01 else Vector2.ZERO
	reflection.position = player.position
	if camp.resting > 0:
		camp.pose()
	elif not gathering.busy and not encounter.posing():
		hero.pose(direction, distance, elapsed, encounter.sneaking)
		reflection.pose(direction, distance, elapsed, encounter.sneaking)
	# Use the individual boot for shoreline contacts. Entering clear water also
	# triggers a splash between footfalls, without leaving an extra print.
	var left := stride % 2 == 0
	var boot := player.position + direction.orthogonal() * (3.0 if left else -3.0)
	var entering: bool = rain.is_wet(player.position) and not rain.is_wet(before)
	var struck := floori(distance / FOOTFALL) > stride
	if entering or (struck and rain.is_wet(boot)):
		tracks.wash()
		rain.splash(player.position if entering else boot, direction)
		$Audio.step(true)
		encounter.make_noise(boot, 46.0 if encounter.sneaking else 102.0)
	elif struck:
		tracks.stamp(boot, direction, left)
		$Audio.step(false, tracks.is_mud(boot))
		if not encounter.sneaking:
			encounter.make_noise(boot, 55.0)


func _notification(what: int) -> void:
	if save and not closing and what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST,
			NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		save.flush()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not closing:
		_quit()


func _quit() -> void:
	closing = true
	$Audio.set_muted(true)
	# Allow the audio mixer to release the looping Ogg before exiting.
	await get_tree().create_timer(0.08).timeout
	get_tree().quit()
