extends Node3D

const KitchenSet := preload("res://kitchen_set.gd")
const RaidControls := preload("res://raid_controls.gd")
const Characters := preload("res://raid_characters.gd")
const RaidSenses := preload("res://raid_senses.gd")
const GuardAttack := preload("res://guard_attack.gd")
const FIXTURE := "res://fixtures/cottage-682-100.json"
const CAMERA_OFFSET := Vector3(-3.7, 5.7, 5.6)
const WALK_SPEED := 1.32
const GUARD_PATROL_SPEED := 0.64
const GUARD_CHASE_SPEED := 0.92
const SPOTTED_THRESHOLD := 0.66
const ATTACK_FLOOR_HEIGHT := 0.12
const CLIMB_SPEED := 0.96
const CLIMB_REACH := 0.125
const CLIMB_HOLD := 0.115
const SURFACE_REACH := 0.055
const LOOT_REACH := 0.24
const GUARD_CELL := 0.25
const REST_WAYPOINT := 4
const TRAP_HEARING_RANGE := 3.8
const QUILT_DROP_RADIUS := 0.39
const QUILT_PULL_REACH := 0.20
const QUILT_KNOCKOUT_TIME := 6.0
const QUILT_CONTACT_TIME := 0.22
const QUILT_LAND_TIME := 0.78
const QUILT_RISE_TIME := 0.68
const POWDER_REACH := 0.44
const POWDER_KNOCKOUT_TIME := 4.5
const POWDER_SLUMP_TIME := 0.85
const POWDER_RISE_TIME := 0.65
const PATROL := [
	Vector2(12.16, 6.81), Vector2(8.82, 6.82), Vector2(7.58, 4.26),
	Vector2(10.39, 4.05), Vector2(11.99, 4.50),
]

enum ScoutState { WALK, CLIMB, ENTER_HIDE, HIDDEN, EXIT_HIDE }
enum RaidState { ACTIVE, ESCAPED, CAPTURED }
enum Knockout { NONE, QUILT, POWDER }

@onready var kitchen: KitchenSet = $Kitchen
@onready var scout: CharacterBody3D = $Scout
@onready var guard: Node3D = $Guard
@onready var camera: Camera3D = $Camera3D

var controls: RaidControls
var senses: RaidSenses
var seed_number := 682
var raid_state := RaidState.ACTIVE
var scout_state := ScoutState.WALK
var loot_count := 0
var loot_value := 0
var suspicion := 0.0
var links: Array[Dictionary] = []
var hide_spots: Array[Dictionary] = []
var loot: Array[Dictionary] = []

var _scout_visual: Characters
var _guard_visual: Characters
var _scout_variant := 0
var _scout_walking := false
var _guard_walking := false
var _animation_age := 0.0
var _scout_daze := 0.0
var _attack := GuardAttack.new()
var _attack_ring: MeshInstance3D
var _ring_material: StandardMaterial3D
var _rest_label: Label3D
var _guard_resting := false
var _guard_down := 0.0
var _knockout := Knockout.NONE
var _powder_charges := 1
var _quilt_used := false
var _heard_at := Vector2.INF
var _scout_heading := Vector2.RIGHT
var _on_traps: Array[bool] = []
var _noise_label := ""
var _noise_notice := 0.0
var _guard_grid := AStarGrid2D.new()
var _guard_heading := Vector2(-1, 0)
var _guard_path: PackedVector2Array
var _patrol_index := 0
var _guard_pause := 0.0
var _guard_repath := 0.0
var _guard_target := Vector2.INF
var _last_seen := Vector2.INF
var _chase_time := 0.0
var _unseen_time := 0.0
var _observed_velocity := Vector2.ZERO
var _climb_key := -1
var _blocked_link := -1
var _climb_hold := 0.0
var _climb_path: Array[Vector3] = []
var _climb_origin := Vector3.ZERO
var _hide_index := -1
var _hide_progress := 0.0
var _requested_action := ""


func _ready() -> void:
	var fixture := FileAccess.get_file_as_string(FIXTURE)
	var layout: Variant = JSON.parse_string(fixture)
	if not layout is Dictionary:
		push_error("Kitchen raid could not read the cottage fixture.")
		set_physics_process(false)
		return
	kitchen.furnish(layout)
	links.assign([
		{"from": Vector3(7.79, 0, 5.445), "over": Vector3(7.91, 0.47, 5.445),
			"to": Vector3(8.14, KitchenSet.SEAT, 5.445), "direction": Vector2.RIGHT},
		{"from": Vector3(8.34, KitchenSet.SEAT, 5.445), "over": Vector3(8.66, 0.79, 5.445),
			"to": Vector3(8.87, KitchenSet.WORKTOP, 5.445), "direction": Vector2.RIGHT},
		{"from": Vector3(11.33, 0, 6.68), "over": Vector3(11.33, 0.79, 6.39),
			"to": Vector3(11.33, KitchenSet.WORKTOP, 6.15), "direction": Vector2.UP},
	])
	hide_spots.assign([
		{"label": "Hide in mug", "base": KitchenSet.MUG, "rim": 0.116,
			"approach": Vector3(11.10, KitchenSet.WORKTOP, 5.04)},
		{"label": "Hide in basket", "base": KitchenSet.BASKET, "rim": 0.36,
			"approach": Vector3(12.25, 0, 7.19)},
	])
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.031
	shape.height = 0.106
	collider.shape = shape
	collider.position.y = 0.054
	scout.add_child(collider)
	_scout_visual = Characters.new()
	scout.add_child(_scout_visual)
	_load_scout_appearance()
	_guard_visual = Characters.new()
	guard.add_child(_guard_visual)
	_guard_visual.load_sheet("guard", Characters.GUARD_HEIGHT)
	_setup_attack_marker()
	_rest_label = Label3D.new()
	_rest_label.text = "Resting"
	_rest_label.position.y = 1.48
	_rest_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rest_label.font_size = 26
	_rest_label.pixel_size = 0.0022
	_rest_label.modulate = Color("#f3e5c9")
	_guard_visual.add_child(_rest_label)
	senses = RaidSenses.new()
	add_child(senses)
	senses.setup(scout)
	_build_guard_grid()
	_setup_lighting()
	_setup_controls()
	start_raid(seed_number)


func _setup_controls() -> void:
	_bind(&"raid_left", [KEY_A, KEY_LEFT])
	_bind(&"raid_right", [KEY_D, KEY_RIGHT])
	_bind(&"raid_up", [KEY_W, KEY_UP])
	_bind(&"raid_down", [KEY_S, KEY_DOWN])
	_bind(&"raid_interact", [KEY_E])
	_bind(&"raid_retry", [KEY_R])
	_bind_stick(&"raid_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_stick(&"raid_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_stick(&"raid_up", JOY_AXIS_LEFT_Y, -1.0)
	_bind_stick(&"raid_down", JOY_AXIS_LEFT_Y, 1.0)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	controls = RaidControls.new()
	controls.interact_requested.connect(func(action_id: String) -> void: _requested_action = action_id)
	controls.retry_requested.connect(func() -> void: start_raid(seed_number))
	controls.new_raid_requested.connect(_new_raid)
	controls.appearance_requested.connect(_cycle_appearance)
	canvas.add_child(controls)
	controls.show_appearance(Characters.SCOUTS[_scout_variant][0])


func _load_scout_appearance() -> void:
	var appearance: Array = Characters.SCOUTS[_scout_variant]
	_scout_visual.load_sheet(appearance[1], appearance[2])


func _cycle_appearance() -> void:
	_scout_variant = (_scout_variant + 1) % Characters.SCOUTS.size()
	_load_scout_appearance()
	controls.show_appearance(Characters.SCOUTS[_scout_variant][0])
	_pose_sprites()


func _setup_attack_marker() -> void:
	_attack_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.89
	ring.outer_radius = 1.0
	ring.rings = 24
	ring.ring_segments = 8
	_attack_ring.mesh = ring
	_attack_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_material = StandardMaterial3D.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.render_priority = 10
	_attack_ring.material_override = _ring_material
	add_child(_attack_ring)
	_attack_ring.hide()


func _bind(action: StringName, keys: Array[int]) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)


func _bind_stick(action: StringName, axis: JoyAxis, direction: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = -1
	event.axis = axis
	event.axis_value = direction
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
	InputMap.action_set_deadzone(action, 0.20)


func _setup_lighting() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#252e24")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e2dfce")
	environment.ambient_light_energy = 0.42
	world.environment = environment
	add_child(world)


func _new_raid() -> void:
	var next := randi_range(1, 999999)
	start_raid(next if next != seed_number else next + 1)


func start_raid(new_seed: int) -> void:
	for item in loot:
		item.visual.hide()
		item.visual.queue_free()
	loot.clear()
	seed_number = new_seed
	raid_state = RaidState.ACTIVE
	scout_state = ScoutState.WALK
	loot_count = 0
	loot_value = 0
	suspicion = 0.0
	_climb_key = -1
	_blocked_link = -1
	_climb_hold = 0.0
	_climb_path.clear()
	_hide_index = -1
	_requested_action = ""
	scout.position = kitchen.entrance + Vector3(0.22, 0, 0.15)
	scout.velocity = Vector3.ZERO
	_scout_heading = Vector2.RIGHT
	_scout_walking = false
	_guard_walking = false
	_animation_age = 0.0
	_scout_daze = 0.0
	_attack.clear()
	_attack_ring.hide()
	_guard_down = 0.0
	_knockout = Knockout.NONE
	_powder_charges = 1
	_guard_visual.hide_powder_cloud()
	_quilt_used = false
	kitchen.hanging_quilt.show()
	kitchen.fallen_quilt.hide()
	_scout_visual.show()
	guard.position = Vector3(12.16, 0, 6.81)
	_look_guard(Vector2.UP)
	_patrol_index = 1
	_guard_pause = 1.0
	_guard_repath = 0.0
	_guard_target = Vector2.INF
	_clear_chase()
	_guard_path.clear()
	_heard_at = Vector2.INF
	_set_guard_resting(false)
	_guard_visual.hide()
	senses.reset_audio()
	_on_traps.resize(kitchen.noise_objects.size())
	_on_traps.fill(false)
	_noise_notice = 0.0
	controls.clear_touch()
	controls.show_footsteps(Vector2.ZERO, false)
	_place_loot()
	_update_camera(1.0)
	_update_camera_occlusion(1.0)
	_pose_sprites()


func _place_loot() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	_add_loot(rng, [
		Vector3(7.68, 0, 4.79), Vector3(9.54, 0, 5.32), Vector3(12.15, 0, 7.35),
		Vector3(10.49, 0, 3.65),
	], "Take crumb", 1, Color("#e2bc71"))
	_add_loot(rng, [
		Vector3(9.85, KitchenSet.WORKTOP, 5.67), Vector3(11.49, KitchenSet.WORKTOP, 6.17),
		Vector3(11.48, KitchenSet.WORKTOP, 4.86),
	], "Take amber sugar", 3, Color("#f6ad54"))
	_add_loot(rng, [
		Vector3(9.70, KitchenSet.WORKTOP, 5.05), Vector3(11.58, KitchenSet.WORKTOP, 5.93),
	], "Take hidden keepsake", 5, Color("#83d3b8"), true)


func _add_loot(rng: RandomNumberGenerator, points: Array[Vector3], label: String,
		value: int, color: Color, secret := false) -> void:
	var point := points[rng.randi_range(0, points.size() - 1)]
	var visual: MeshInstance3D = kitchen.box(kitchen, point + Vector3.UP * 0.032,
		Vector3(0.080, 0.058, 0.060) if not secret else Vector3(0.062, 0.055, 0.062), color)
	visual.rotation.y = PI * 0.25
	visual.hide()
	loot.append({"point": point, "visual": visual, "label": label, "value": value,
		"revealed": not secret, "taken": false})


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed(&"raid_retry"):
		start_raid(seed_number)
	var input := Input.get_vector(&"raid_left", &"raid_right", &"raid_up", &"raid_down")
	if controls.movement.length_squared() > input.length_squared():
		input = controls.movement
	if raid_state == RaidState.ACTIVE:
		step(delta, _world_input(input))
	_update_camera(1.0 - exp(-10.0 * delta))
	_update_camera_occlusion(delta)
	_pose_sprites()
	_update_senses()
	_update_hud()


func _world_input(screen: Vector2) -> Vector2:
	var right := _flat(camera.basis.x).normalized()
	var down := _flat(camera.basis.z).normalized()
	return right * screen.x + down * screen.y


func step(delta: float, input: Vector2) -> void:
	_animation_age += delta
	_scout_daze = maxf(0.0, _scout_daze - delta)
	var scout_start := scout.position
	match scout_state:
		ScoutState.WALK:
			_walk(delta, input)
		ScoutState.CLIMB:
			_advance_climb(delta)
		ScoutState.ENTER_HIDE, ScoutState.EXIT_HIDE:
			_advance_hide(delta)
	_scout_walking = scout_start.distance_squared_to(scout.position) > 0.000001
	_noise_notice = maxf(0.0, _noise_notice - delta)
	_check_noise_traps()
	var guard_start := guard.position
	_update_guard(delta)
	var guard_travel := guard_start.distance_to(guard.position)
	_guard_walking = guard_travel > 0.0005
	senses.update_footsteps(guard_travel, guard.position, delta)
	_reveal_loot()
	if raid_state == RaidState.ACTIVE:
		if not _requested_action.is_empty():
			interact(_requested_action)
		elif Input.is_action_just_pressed(&"raid_interact"):
			interact()
	_requested_action = ""


func _walk(delta: float, input: Vector2) -> void:
	if _try_climb(delta, input):
		return
	if input.length_squared() > 0.01:
		_scout_heading = input.normalized()
	var speed := WALK_SPEED * (0.36 if _scout_daze > 0.0 else 1.0)
	var motion := Vector3(input.x, 0, input.y) * speed
	var previous := scout.position
	if not kitchen.supports(previous + motion * delta):
		if not kitchen.supports(previous + Vector3(motion.x * delta, 0, 0)):
			motion.x = 0.0
		if not kitchen.supports(previous + Vector3(0, 0, motion.z * delta)):
			motion.z = 0.0
	scout.velocity = motion
	scout.move_and_slide()
	if not kitchen.supports(scout.position):
		scout.position = previous


func _try_climb(delta: float, input: Vector2) -> bool:
	if input.length() < 0.32:
		_climb_key = -1
		_climb_hold = 0.0
		_blocked_link = -1
		return false
	for index in links.size():
		var link := links[index]
		if index == _blocked_link:
			if not _near(link.from, CLIMB_REACH + 0.05) and not _near(link.to, CLIMB_REACH + 0.05):
				_blocked_link = -1
			continue
		for reverse in [false, true]:
			var entry: Vector3 = link.to if reverse else link.from
			var direction: Vector2 = -link.direction if reverse else link.direction
			if not _near(entry, CLIMB_REACH) or input.normalized().dot(direction) < 0.62:
				continue
			var key := index * 2 + int(reverse)
			if _climb_key != key:
				_climb_key = key
				_climb_hold = 0.0
			_climb_hold += delta
			if _climb_hold >= CLIMB_HOLD:
				_climb_origin = entry
				_climb_path.assign([entry, link.over, link.from if reverse else link.to])
				_blocked_link = index
				_scout_heading = direction
				scout_state = ScoutState.CLIMB
			# Hold at the foothold during the short intent check.
			return true
	_climb_key = -1
	_climb_hold = 0.0
	return false


func _advance_climb(delta: float) -> void:
	var goal: Vector3 = _climb_path.front()
	var motion := scout.position.move_toward(goal, CLIMB_SPEED * delta) - scout.position
	if scout.test_move(scout.global_transform, motion):
		scout.position = _climb_origin
		_climb_path.clear()
		scout_state = ScoutState.WALK
		return
	scout.position += motion
	if scout.position.distance_squared_to(goal) < 0.000001:
		scout.position = goal
		_climb_path.pop_front()
		if _climb_path.is_empty():
			scout_state = ScoutState.WALK


func _advance_hide(delta: float) -> void:
	var spot := hide_spots[_hide_index]
	var entering := scout_state == ScoutState.ENTER_HIDE
	_hide_progress = minf(1.0, _hide_progress + delta / 0.48)
	var travel := _hide_progress if entering else 1.0 - _hide_progress
	var base: Vector3 = spot.base
	var approach: Vector3 = spot.approach
	var rim_height: float = spot.rim
	if travel < 0.36:
		scout.position = approach + Vector3.UP * (rim_height * travel / 0.36)
	elif travel < 0.72:
		scout.position = approach.lerp(base, (travel - 0.36) / 0.36) + Vector3.UP * rim_height
	else:
		scout.position = base + Vector3.UP * lerpf(rim_height, 0.01, (travel - 0.72) / 0.28)
	if _hide_progress >= 1.0:
		scout_state = ScoutState.HIDDEN if entering else ScoutState.WALK
		_scout_visual.visible = not entering
		if not entering:
			_hide_index = -1


func interact(action_id := "") -> void:
	var action := _action(action_id)
	match action.kind:
		"exit":
			raid_state = RaidState.ESCAPED
			controls.clear_touch()
			senses.silence_footsteps()
		"hide":
			_hide_index = action.index
			_hide_progress = 0.0
			scout_state = ScoutState.ENTER_HIDE
		"emerge":
			_hide_progress = 0.0
			_scout_visual.show()
			scout_state = ScoutState.EXIT_HIDE
		"quilt":
			_drop_quilt()
		"powder":
			_powder_charges -= 1
			_knock_out_guard(Knockout.POWDER, POWDER_KNOCKOUT_TIME)
		"loot":
			var item := loot[action.index]
			item.taken = true
			item.visual.hide()
			loot_count += 1
			loot_value += item.value


func _action(action_id := "") -> Dictionary:
	for action in _available_actions():
		if action_id.is_empty() or action.id == action_id:
			return action
	return {"kind": "", "label": ""}


func _available_actions() -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	if raid_state != RaidState.ACTIVE:
		return actions
	if scout_state == ScoutState.HIDDEN:
		actions.append({"id": "emerge", "kind": "emerge", "label": "Climb out"})
		return actions
	if scout_state != ScoutState.WALK:
		return actions

	if loot_count > 0 and _near(kitchen.exit, 0.22):
		actions.append({"id": "exit", "kind": "exit", "label": "Extract loot"})
	if _can_drop_quilt():
		actions.append({"id": "drop-quilt", "kind": "quilt", "label": "Drop quilt"})
	if _can_use_powder():
		actions.append({"id": "sleep-powder", "kind": "powder", "label": "Use sleep powder"})
	for index in hide_spots.size():
		var spot := hide_spots[index]
		if _near(spot.approach, 0.14) and not _guard_sees() and not _guard_can_reach():
			actions.append({"id": "hide-%d" % index, "kind": "hide", "label": spot.label, "index": index})
	var nearby_loot: Array[Dictionary] = []
	for index in loot.size():
		var item := loot[index]
		if item.revealed and not item.taken and _near(item.point, LOOT_REACH) and _scout_sees_loot(item.point):
			nearby_loot.append({"id": "loot-%d" % index, "kind": "loot", "label": item.label,
				"index": index, "distance": scout.position.distance_squared_to(item.point)})
	nearby_loot.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	actions.append_array(nearby_loot)
	return actions


func _can_drop_quilt() -> bool:
	return not _quilt_used and _guard_down <= 0.0 \
		and _near(KitchenSet.QUILT_PULL, QUILT_PULL_REACH) \
		and _flat(scout.position - KitchenSet.QUILT_DROP).length() > QUILT_DROP_RADIUS \
		and _flat(guard.position - KitchenSet.QUILT_DROP).length() <= QUILT_DROP_RADIUS \
		and _clear_sight(scout.position + Vector3.UP * 0.075, KitchenSet.QUILT_PULL + Vector3.UP * 0.075) \
		and _scout_sees_guard()


func _drop_quilt() -> void:
	_quilt_used = true
	_knock_out_guard(Knockout.QUILT, QUILT_KNOCKOUT_TIME)
	kitchen.hanging_quilt.hide()
	kitchen.pose_quilt_drop(guard.position, 0.0, 0.0)
	kitchen.fallen_quilt.show()


func _can_use_powder() -> bool:
	if _powder_charges <= 0 or _guard_down > 0.0 or not _near(guard.position, POWDER_REACH):
		return false
	var offset := _flat(scout.position - guard.position)
	return offset.length_squared() >= 0.0081 \
		and _guard_heading.dot(offset) <= -0.5 * offset.length() \
		and _scout_can_look_at(guard.position) \
		and _clear_sight(scout.position + Vector3.UP * 0.083, guard.position + Vector3.UP * 0.15)


func _knock_out_guard(cause: Knockout, duration: float) -> void:
	_knockout = cause
	_guard_down = duration
	_set_guard_resting(false)
	_guard_pause = 0.6
	_guard_path.clear()
	_guard_target = Vector2.INF
	_heard_at = Vector2.INF
	_clear_chase()
	_attack.clear()
	suspicion = 0.0
	senses.silence_footsteps()


func _reveal_loot() -> void:
	if scout_state != ScoutState.WALK:
		return
	for item in loot:
		if not item.revealed and _near(item.point, 0.22) and _scout_sees_loot(item.point):
			item.revealed = true


func _near(point: Vector3, radius: float) -> bool:
	return absf(point.y - scout.position.y) <= SURFACE_REACH \
		and _flat(point - scout.position).length_squared() <= radius * radius


func _check_noise_traps() -> void:
	for index in kitchen.noise_objects.size():
		var trap := kitchen.noise_objects[index]
		var inside := scout_state == ScoutState.WALK and _near(trap.point, trap.radius)
		if inside and not _on_traps[index]:
			_noise_label = "%s clattered" % trap.label
			_noise_notice = 1.45
			senses.clatter(trap.point)
			_hear_noise(trap.point)
		_on_traps[index] = inside


func _hear_noise(at: Vector3) -> void:
	if _guard_down > 0.0 or guard.position.distance_to(at) > TRAP_HEARING_RANGE or _last_seen != Vector2.INF:
		return
	_heard_at = _flat(at)
	_guard_pause = 0.0
	_guard_target = Vector2.INF
	_set_guard_resting(false)


func _set_guard_resting(value: bool) -> void:
	_guard_resting = value
	_rest_label.visible = value


func _build_guard_grid() -> void:
	var size := Vector2i(kitchen.kitchen_area.size / GUARD_CELL)
	_guard_grid.region = Rect2i(Vector2i.ZERO, size)
	_guard_grid.cell_size = Vector2.ONE * GUARD_CELL
	_guard_grid.offset = kitchen.kitchen_area.position + Vector2.ONE * (GUARD_CELL * 0.5)
	_guard_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_guard_grid.update()
	for x in size.x:
		for z in size.y:
			var id := Vector2i(x, z)
			var point := _guard_grid.get_point_position(id)
			var solid := not kitchen.kitchen_area.grow(-0.18).has_point(point)
			for obstacle in kitchen.human_obstacles:
				solid = solid or obstacle.grow(0.18).has_point(point)
			_guard_grid.set_point_solid(id, solid)


func _nearest_guard_cell(point: Vector2) -> Vector2i:
	var closest := Vector2i.ZERO
	var best := INF
	for x in _guard_grid.region.size.x:
		for z in _guard_grid.region.size.y:
			var id := Vector2i(x, z)
			if not _guard_grid.is_point_solid(id):
				var distance := point.distance_squared_to(_guard_grid.get_point_position(id))
				if distance < best:
					closest = id
					best = distance
	return closest


func _clear_chase() -> void:
	_last_seen = Vector2.INF
	_chase_time = 0.0
	_unseen_time = 0.0
	_observed_velocity = Vector2.ZERO


func _observe_scout(delta: float) -> void:
	var spot := _flat(scout.position)
	if _last_seen != Vector2.INF and _unseen_time < 0.12:
		var measured := ((spot - _last_seen) / maxf(delta, 0.001)).limit_length(WALK_SPEED)
		_observed_velocity = _observed_velocity.lerp(measured, 1.0 - exp(-6.0 * delta))
	else:
		_observed_velocity = Vector2.ZERO
	_last_seen = spot
	_unseen_time = 0.0
	_chase_time += delta


func _chase_target(seen: bool) -> Vector2:
	if not seen:
		return _last_seen
	var lead := 0.96 * smoothstep(1.25, 8.0, _chase_time)
	var guess := _last_seen + _observed_velocity * lead
	var height := scout.position.y + 0.09
	if _clear_sight(Vector3(_last_seen.x, height, _last_seen.y), Vector3(guess.x, height, guess.y)):
		return guess
	return _last_seen


func _ground_attack_clear(point: Vector3) -> bool:
	return _clear_sight(guard.position + Vector3.UP * 0.17, point + Vector3.UP * 0.055)


func _begin_attack() -> bool:
	if scout.position.y > ATTACK_FLOOR_HEIGHT or scout_state == ScoutState.HIDDEN:
		return false
	var offset := _flat(scout.position - guard.position)
	var distance := offset.length()
	if distance > GuardAttack.STOMP_REACH or not _ground_attack_clear(scout.position):
		return false

	var kind := GuardAttack.Kind.NONE
	if distance <= 0.45 or (_scout_daze > 0.0 and distance <= GuardAttack.GRAB_REACH):
		kind = GuardAttack.Kind.GRAB
	elif _scout_daze <= 0.0:
		kind = GuardAttack.Kind.STOMP
	if kind == GuardAttack.Kind.NONE:
		return false
	_look_guard(offset.normalized())
	_attack.start(kind, Vector3(scout.position.x, 0, scout.position.z))
	_guard_path.clear()
	_guard_target = Vector2.INF
	return true


func _advance_attack(delta: float) -> void:
	if _attack.advance(delta):
		var caught_in_zone := scout_state != ScoutState.HIDDEN and scout.position.y <= ATTACK_FLOOR_HEIGHT \
			and _flat(scout.position - _attack.target).length() <= _attack.radius() \
			and _ground_attack_clear(scout.position)
		if _attack.kind == GuardAttack.Kind.STOMP:
			senses.stomp(_attack.target)
			if caught_in_zone:
				_scout_daze = GuardAttack.DAZE_DURATION
		elif caught_in_zone and _flat(scout.position - guard.position).length() <= GuardAttack.GRAB_REACH:
			raid_state = RaidState.CAPTURED
			controls.clear_touch()
	if raid_state == RaidState.ACTIVE and _attack.time >= _attack.duration():
		_attack.clear()


func _update_guard(delta: float) -> void:
	if _guard_down > 0.0:
		var before := QUILT_KNOCKOUT_TIME - _guard_down
		_guard_down = maxf(0.0, _guard_down - delta)
		if _knockout == Knockout.QUILT and before < QUILT_LAND_TIME:
			var elapsed := QUILT_KNOCKOUT_TIME - _guard_down
			kitchen.pose_quilt_drop(guard.position, smoothstep(0.0, QUILT_CONTACT_TIME, elapsed),
				smoothstep(QUILT_CONTACT_TIME, QUILT_LAND_TIME, elapsed))
		if _guard_down <= 0.0:
			_knockout = Knockout.NONE
			_guard_visual.hide_powder_cloud()
		return
	var seen := _guard_sees()
	suspicion = clampf(suspicion + delta * (1.40 if seen else -0.44), 0.0, 1.0)
	if _guard_resting:
		return
	if seen and (suspicion >= SPOTTED_THRESHOLD or _last_seen != Vector2.INF):
		_observe_scout(delta)
		_heard_at = Vector2.INF
		_guard_pause = 0.0
	elif _last_seen != Vector2.INF:
		_unseen_time += delta
	if _attack.kind != GuardAttack.Kind.NONE:
		_advance_attack(delta)
		return
	if seen and suspicion >= 0.80 and _begin_attack():
		return
	if _guard_pause > 0.0:
		_guard_pause -= delta
		return
	var chasing := _last_seen != Vector2.INF
	var investigating := _heard_at != Vector2.INF
	var target: Vector2 = PATROL[_patrol_index]
	if chasing:
		target = _chase_target(seen)
	elif investigating:
		target = _heard_at
	_guard_repath -= delta
	if _guard_target == Vector2.INF or (_guard_repath <= 0.0 and target.distance_to(_guard_target) >= GUARD_CELL * 0.8):
		_guard_target = target
		_guard_repath = 0.24
		var start := _nearest_guard_cell(_flat(guard.position))
		var goal := _nearest_guard_cell(target)
		_guard_path = _guard_grid.get_point_path(start, goal, true)
		if _guard_path.size() > 1 and _flat(guard.position).distance_to(_guard_path[0]) < GUARD_CELL * 0.60:
			_guard_path.remove_at(0)
	if not _guard_path.is_empty():
		var position_2d := _flat(guard.position)
		var next := _guard_path[0]
		var heading := (next - position_2d).normalized()
		if heading.length_squared() > 0.01:
			_look_guard(heading)
		var moved := position_2d.move_toward(next, delta * (GUARD_CHASE_SPEED if chasing else GUARD_PATROL_SPEED))
		guard.position = Vector3(moved.x, 0, moved.y)
		if moved.is_equal_approx(next):
			_guard_path.remove_at(0)
		return
	if chasing and seen:
		_look_guard((_flat(scout.position) - _flat(guard.position)).normalized())
		return
	if chasing:
		_clear_chase()
		_guard_pause = 0.95
	elif investigating:
		_heard_at = Vector2.INF
		_guard_pause = 1.15
	else:
		var stops_to_rest := _patrol_index == REST_WAYPOINT
		_patrol_index = (_patrol_index + 1) % PATROL.size()
		if stops_to_rest:
			_set_guard_resting(true)
		else:
			_guard_pause = 0.68
	_guard_target = Vector2.INF


func _look_guard(direction: Vector2) -> void:
	if direction.length_squared() > 0.01:
		_guard_heading = direction


func _guard_sees() -> bool:
	if _guard_resting or _guard_down > 0.0 or scout_state == ScoutState.HIDDEN:
		return false
	var relative := _flat(scout.position - guard.position)
	return relative.length_squared() < 3.6 * 3.6 \
		and (relative.length_squared() < 0.012 or _guard_heading.dot(relative.normalized()) >= 0.50) \
		and _guard_has_clear_view()


func _guard_has_clear_view() -> bool:
	return _clear_sight(guard.position + Vector3.UP * Characters.GUARD_EYE, scout.position + Vector3.UP * 0.065)


func _guard_can_reach() -> bool:
	if _guard_resting or _guard_down > 0.0:
		return false
	var relative := scout.position - guard.position
	return _flat(relative).length_squared() < 0.56 * 0.56 \
		and _clear_sight(guard.position + Vector3.UP * maxf(0.17, scout.position.y + 0.12),
			scout.position + Vector3.UP * 0.055)


func _clear_sight(from: Vector3, to: Vector3) -> bool:
	if from.is_equal_approx(to):
		return true
	var query := PhysicsRayQueryParameters3D.create(from, to, KitchenSet.SIGHT)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _update_camera(weight: float) -> void:
	var facing := Vector3(_scout_heading.x, 0, _scout_heading.y)
	var focus := scout.position + facing * 0.19 + Vector3.UP * 0.13
	camera.position = camera.position.lerp(focus + CAMERA_OFFSET, weight)
	camera.look_at(camera.position - CAMERA_OFFSET)
	senses.orient_listener(camera.global_basis)


func _update_camera_occlusion(delta: float) -> void:
	kitchen.update_camera_occlusion(camera, scout.global_position, _scout_visual.model_height,
		_scout_visual.visible, delta)


func _scout_sees_loot(point: Vector3) -> bool:
	return _scout_can_look_at(point) and _clear_sight(
		scout.position + Vector3.UP * 0.083, point + Vector3.UP * 0.042)


func _scout_can_look_at(point: Vector3) -> bool:
	return scout_state != ScoutState.HIDDEN and senses.faces_point(scout.position, _scout_heading, point)


func _scout_sees_guard() -> bool:
	if not _scout_can_look_at(guard.position):
		return false
	var eye := scout.position + Vector3.UP * 0.083
	var tall_point := 1.16 if _guard_resting else 1.36
	var visible_height := lerpf(tall_point, 0.15, _guard_topple()) if _knockout != Knockout.POWDER \
		else lerpf(tall_point, 0.78, _powder_slump())
	return _clear_sight(eye, guard.position + Vector3.UP * 0.15) \
		or (visible_height > 0.17 and _clear_sight(eye, guard.position + Vector3.UP * visible_height))


func _guard_topple() -> float:
	if _knockout != Knockout.QUILT:
		return 0.0
	var elapsed := QUILT_KNOCKOUT_TIME - _guard_down
	return smoothstep(QUILT_CONTACT_TIME, QUILT_LAND_TIME, elapsed) * smoothstep(0.0, QUILT_RISE_TIME, _guard_down)


func _powder_slump() -> float:
	var elapsed := POWDER_KNOCKOUT_TIME - _guard_down
	return smoothstep(0.10, POWDER_SLUMP_TIME, elapsed) * smoothstep(0.0, POWDER_RISE_TIME, _guard_down)


func _pose_sprites() -> void:
	var scout_pose := &"walk" if _scout_walking else &"idle"
	if scout_state in [ScoutState.CLIMB, ScoutState.ENTER_HIDE, ScoutState.EXIT_HIDE]:
		scout_pose = &"climb"
	elif _scout_daze > 0.0:
		scout_pose = &"crouch"
	_scout_visual.pose(_scout_heading, scout_pose, _animation_age, camera)
	if _knockout == Knockout.POWDER:
		_guard_visual.pose_powder_reaction(_guard_heading, camera, POWDER_KNOCKOUT_TIME - _guard_down, _powder_slump())
	elif _knockout == Knockout.QUILT:
		var from_contact := QUILT_KNOCKOUT_TIME - _guard_down - QUILT_CONTACT_TIME
		var rise := 1.0 - clampf(_guard_down / QUILT_RISE_TIME, 0.0, 1.0)
		_guard_visual.pose_quilt_reaction(_guard_heading, camera, _guard_topple(), from_contact, rise)
	elif _attack.kind != GuardAttack.Kind.NONE:
		_guard_visual.pose(_guard_heading, _attack.animation(), _attack.time, camera, _attack.frame())
	else:
		var guard_pose := &"walk" if _guard_walking else (&"look" if _guard_resting else &"idle")
		_guard_visual.pose(_guard_heading, guard_pose, _animation_age, camera)

	_attack_ring.visible = raid_state == RaidState.ACTIVE and _attack.kind != GuardAttack.Kind.NONE \
		and _attack.time < _attack.windup() + 0.18
	if _attack_ring.visible:
		var radius := _attack.radius()
		_attack_ring.position = _attack.target + Vector3.UP * 0.013
		_attack_ring.scale = Vector3(radius, 0.028, radius)
		_ring_material.albedo_color = Color(0.97, 0.67, 0.30, 0.88) if _attack.time < _attack.windup() \
			else Color(0.93, 0.42, 0.24, 0.88)


func _update_senses() -> void:
	var active := raid_state == RaidState.ACTIVE
	var eyes_open := scout_state != ScoutState.HIDDEN and raid_state != RaidState.CAPTURED
	senses.show_vision(scout.position, _scout_heading, KitchenSet.SIGHT, eyes_open, _scout_visual.visible)
	_guard_visual.visible = eyes_open and _scout_sees_guard()
	for item in loot:
		item.visual.visible = eyes_open and item.revealed and not item.taken and _scout_sees_loot(item.point)
	var projected := camera.unproject_position(guard.position + Vector3.UP * 0.65)
	controls.show_footsteps(projected, active and senses.footstep_notification(scout.position, guard.position))


func _update_hud() -> void:
	var message := ""
	match raid_state:
		RaidState.ESCAPED: message = "Raid complete"
		RaidState.CAPTURED: message = "Caught by the guard"
		_:
			if _attack.kind != GuardAttack.Kind.NONE and _attack.time < _attack.windup():
				message = "Grab incoming · move away" if _attack.kind == GuardAttack.Kind.GRAB else "Stomp incoming · step out of the ring"
			elif _scout_daze > 0.0:
				message = "Dazed"
			elif scout_state == ScoutState.CLIMB:
				message = "Climbing"
			elif _near(kitchen.exit, 0.53) or (loot_count == 0 and scout.position.x < 7.60):
				message = "Find loot and return to the green mat"
			elif _noise_notice > 0.0:
				message = _noise_label
			elif not _quilt_used and scout_state == ScoutState.WALK and _near(KitchenSet.QUILT_PULL, QUILT_PULL_REACH):
				message = "Wait for the human under the quilt" if not _can_drop_quilt() else ""
			elif scout_state == ScoutState.WALK:
				for link in links:
					if _near(link.from, 0.21) or _near(link.to, 0.20):
						message = "Move toward the climb"
						break
	controls.show_raid(seed_number, loot_count, loot_value, _powder_charges, suspicion, _available_actions(), message)
	var cover := ""
	var awareness := ""
	if raid_state == RaidState.ACTIVE:
		if scout_state == ScoutState.HIDDEN:
			cover = "Hidden"
		elif kitchen.under_furniture(scout.position) and not _guard_has_clear_view():
			cover = "In cover"
		if _guard_visual.visible:
			if _guard_down > 0.0:
				if _guard_down < 1.0:
					awareness = "Waking up"
				elif _knockout == Knockout.POWDER:
					awareness = "Drowsy" if POWDER_KNOCKOUT_TIME - _guard_down < POWDER_SLUMP_TIME else "Knocked out"
				elif QUILT_KNOCKOUT_TIME - _guard_down >= QUILT_LAND_TIME:
					awareness = "Knocked out"
			elif _last_seen != Vector2.INF:
				awareness = "Spotted" if _guard_sees() else "Searching"
			elif _heard_at != Vector2.INF:
				awareness = "Investigating"
	controls.show_scout_position(camera.unproject_position(scout.global_position), _scout_visual.visible, cover)
	var guard_anchor := guard.global_position + Vector3.UP * lerpf(0.38, 0.14, _guard_topple())
	controls.show_guard_awareness(camera.unproject_position(guard_anchor), awareness)
