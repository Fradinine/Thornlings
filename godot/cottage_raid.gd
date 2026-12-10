extends "res://cottage.gd"

const RaidControls := preload("res://raid_controls.gd")
const RaidSenses := preload("res://raid_senses.gd")
const GuardAttack := preload("res://guard_attack.gd")
const KitchenRaid := preload("res://kitchen_raid.gd")
const LOOT_REACH := 0.24

var scout: CharacterBody3D
var controls: RaidControls
var carried := 0
var escaped := false
var captured := false
var _scout_visual: Characters
var _senses: RaidSenses
var _occlusion := KitchenSet.new()
var _heading := Vector2.UP
var _age := 0.0
var _taken := PackedByteArray()
var _hidden := false
var _requested := ""
var _attack := GuardAttack.new()
var _warning: MeshInstance3D
var _appearance := 0


func _ready() -> void:
	$Overlay.hide()
	_bind_inputs()
	scout = CharacterBody3D.new()
	scout.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	scout.collision_layer = 0
	scout.collision_mask = KitchenSet.BODY
	scout.safe_margin = 0.001
	add_child(scout)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.031
	capsule.height = 0.106
	collision.shape = capsule
	collision.position.y = 0.054
	scout.add_child(collision)
	_scout_visual = Characters.new()
	scout.add_child(_scout_visual)
	_senses = RaidSenses.new()
	add_child(_senses)
	_senses.setup(scout)
	add_child(_occlusion)
	_warning = _occlusion._ring(Vector3.ZERO, 0.225, GuardAttack.GRAB_RADIUS, 0.012, Color("#efab62"))
	var canvas := CanvasLayer.new()
	add_child(canvas)
	controls = RaidControls.new()
	canvas.add_child(controls)
	controls.retry_requested.connect(func() -> void: show_layout(_map_picker.selected))
	controls.new_raid_requested.connect(_roll_layout)
	controls.interact_requested.connect(func(id: String) -> void: _requested = id)
	controls.appearance_requested.connect(func() -> void:
		_appearance = (_appearance + 1) % Characters.SCOUTS.size()
		_load_appearance())
	_load_appearance()
	super._ready()


func show_layout(index: int) -> void:
	super.show_layout(index)
	if _map_picker.selected != index or layout.is_empty():
		return
	_taken.resize(layout.items.size())
	_taken.fill(0)
	carried = 0
	escaped = false
	captured = false
	_hidden = false
	_requested = ""
	_age = 0.0
	_attack.clear()
	_warning.hide()
	scout.position = _ground(layout.exit)
	scout.velocity = Vector3.ZERO
	_heading = Vector2.UP
	_scout_visual.show()
	_senses.reset_audio()
	controls.clear_touch()
	_occlusion._camera_occluders.clear()
	for part in $Geometry.get_children() + kitchen.find_children("*", "MeshInstance3D", true, false):
		if part is MeshInstance3D and part.position.y > 0.07:
			_occlusion._camera_occluders.append(KitchenSet.CameraOccluder.new(part))
	$Camera3D.size = 1.22
	_update_view(1.0, false, 1.0)


func _bind_inputs() -> void:
	var directions := [
		[&"cottage_left", KEY_A, KEY_LEFT, JOY_AXIS_LEFT_X, -1.0],
		[&"cottage_right", KEY_D, KEY_RIGHT, JOY_AXIS_LEFT_X, 1.0],
		[&"cottage_up", KEY_W, KEY_UP, JOY_AXIS_LEFT_Y, -1.0],
		[&"cottage_down", KEY_S, KEY_DOWN, JOY_AXIS_LEFT_Y, 1.0],
		[&"cottage_interact", KEY_E, KEY_NONE, -1, 0.0],
	]
	for binding: Array in directions:
		if InputMap.has_action(binding[0]):
			continue
		InputMap.add_action(binding[0], 0.20)
		for key: int in [binding[1], binding[2]]:
			if key == KEY_NONE:
				continue
			var keyboard := InputEventKey.new()
			keyboard.physical_keycode = key
			InputMap.action_add_event(binding[0], keyboard)
		if binding[3] >= 0:
			var stick := InputEventJoypadMotion.new()
			stick.device = -1
			stick.axis = binding[3]
			stick.axis_value = binding[4]
			InputMap.action_add_event(binding[0], stick)


func _load_appearance() -> void:
	var appearance: Array = Characters.SCOUTS[_appearance]
	_scout_visual.load_sheet(appearance[1], appearance[2])
	controls.show_appearance(appearance[0])


func _physics_process(delta: float) -> void:
	if layout.is_empty():
		return
	var input := Input.get_vector(&"cottage_left", &"cottage_right", &"cottage_up", &"cottage_down")
	if controls.movement.length_squared() > input.length_squared():
		input = controls.movement
	var camera: Camera3D = $Camera3D
	var right := Vector2(camera.basis.x.x, camera.basis.x.z).normalized()
	var down := Vector2(camera.basis.z.x, camera.basis.z.z).normalized()
	step(delta, right * input.x + down * input.y)


func step(delta: float, direction: Vector2) -> void:
	var before := scout.position
	if not escaped and not captured:
		_age += delta
		if not _hidden:
			_move_scout(direction)
		var guard_before := _guard.position
		_update_guard(delta)
		_senses.update_footsteps(guard_before.distance_to(_guard.position), _guard.position, delta)
		if not _requested.is_empty() or Input.is_action_just_pressed(&"cottage_interact"):
			_interact(_requested)
	_requested = ""
	_update_view(1.0 - exp(-10.0 * delta), scout.position.distance_squared_to(before) > 0.000001, delta)


func _move_scout(direction: Vector2) -> void:
	direction = direction.limit_length()
	if direction.length_squared() > 0.01:
		_heading = direction.normalized()
	scout.velocity = Vector3(direction.x, 0, direction.y) * KitchenRaid.WALK_SPEED
	scout.move_and_slide()
	scout.position.x = clampf(scout.position.x, 0.04, layout.width - 0.04)
	scout.position.z = clampf(scout.position.z, 0.04, layout.depth - 0.04)


func _update_guard(delta: float) -> void:
	if _attack.kind == GuardAttack.Kind.NONE:
		super._physics_process(delta)
		if _guard_can_grab():
			_attack.start(GuardAttack.Kind.GRAB, scout.position)
			_warning.position = scout.position + Vector3.UP * 0.012
			_warning.show()
		return
	if _attack.advance(delta):
		_warning.hide()
		if not _hidden and _near(_attack.target, _attack.radius()) and _near(_guard.position, GuardAttack.GRAB_REACH) \
				and _clear_sight(_guard.position + Vector3.UP * 0.15, scout.position + Vector3.UP * 0.06):
			captured = true
			controls.clear_touch()
	_guard.pose(_guard_heading, _attack.animation(), _attack.time, $Camera3D, _attack.frame())
	if _attack.time >= _attack.duration():
		_attack.clear()


func _guard_can_grab() -> bool:
	if _hidden or patrol.points.is_empty() or not _near(_guard.position, 0.45):
		return false
	var offset := Vector2(scout.position.x - _guard.position.x, scout.position.z - _guard.position.z)
	return (offset.length_squared() < 0.012 or _guard_heading.dot(offset.normalized()) >= 0.5) \
		and _clear_sight(_guard.position + Vector3.UP * 0.15, scout.position + Vector3.UP * 0.06)


func _actions() -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	if escaped or captured:
		return actions
	if _hidden:
		actions.append({"id": "leave-basket", "label": "Climb out"})
		return actions
	if carried > 0 and _near(_ground(layout.exit), LOOT_REACH):
		actions.append({"id": "exit", "label": "Extract loot"})
	for index in _taken.size():
		var point := _ground(layout.items[index])
		if _taken[index] == 0 and _near(point, LOOT_REACH) and _sees(point):
			actions.append({"id": "loot-%d" % index, "label": "Take loot", "index": index})
	if _attack.kind == GuardAttack.Kind.NONE and not _near(_guard.position, 0.55):
		for basket: Dictionary in layout.hidingSpots:
			var point := Vector3(basket.x, 0.018, basket.z)
			if _near(point, 0.53) and _shares_room(point):
				actions.append({"id": "hide", "label": "Hide in basket"})
				break
	return actions


func _interact(requested: String) -> void:
	for action in _actions():
		if not requested.is_empty() and requested != action.id:
			continue
		match action.id:
			"exit":
				escaped = true
				controls.clear_touch()
				_senses.silence_footsteps()
			"hide", "leave-basket":
				_hidden = action.id == "hide"
				_scout_visual.visible = not _hidden
			_:
				_taken[action.index] = 1
				carried += 1
		return


func _update_view(weight: float, walking: bool, delta: float) -> void:
	var camera: Camera3D = $Camera3D
	var focus := scout.position + Vector3(_heading.x * 0.19, 0.13, _heading.y * 0.19)
	camera.position = camera.position.lerp(focus + KitchenRaid.CAMERA_OFFSET, weight)
	camera.look_at(camera.position - KitchenRaid.CAMERA_OFFSET)
	_scout_visual.pose(_heading, &"walk" if walking else &"idle", _age, camera)
	_occlusion.update_camera_occlusion(camera, scout.position, _scout_visual.model_height, not _hidden, delta)
	_senses.orient_listener(camera.global_basis)
	_senses.show_vision(scout.position, _heading, KitchenSet.SIGHT, not _hidden and not captured, not _hidden)
	_guard.visible = not captured and _sees(_guard.position)
	for index in _taken.size():
		loot_markers[index].visible = _taken[index] == 0 and _sees(_ground(layout.items[index]))
	controls.show_footsteps(camera.unproject_position(_guard.position + Vector3.UP * 0.65),
		not escaped and not captured and _senses.footstep_notification(scout.position, _guard.position))
	controls.show_scout_position(camera.unproject_position(scout.position), not _hidden, "Hidden" if _hidden else "")
	var message := "Take loot and return to the green exit"
	if escaped:
		message = "Extracted %d loot" % carried
	elif captured:
		message = "Caught by the human"
	elif _attack.kind != GuardAttack.Kind.NONE and _attack.time < _attack.windup():
		message = "Grab incoming · move away"
	controls.show_raid(int(layout.seed), carried, carried, 0, 0.0, _actions(), message)
	controls._status.text = "Cottage raid test  ·  %s\nLoot %d / %d" % [layout.code, carried, layout.items.size()]
	controls._alert.hide()


func _ground(point: Array) -> Vector3:
	return Vector3(point[0], 0.018, point[1])


func _near(at: Vector3, radius: float) -> bool:
	return Vector2(scout.position.x - at.x, scout.position.z - at.z).length_squared() <= radius * radius


func _shares_room(point: Vector3) -> bool:
	for room: Dictionary in layout.rooms:
		var bounds := Rect2(room.x, room.y, room.w, room.h)
		if bounds.has_point(Vector2(point.x, point.z)):
			return bounds.has_point(Vector2(scout.position.x, scout.position.z))
	return false


func _sees(point: Vector3) -> bool:
	return not _hidden and _senses.faces_point(scout.position, _heading, point) \
		and _clear_sight(scout.position + Vector3.UP * 0.083, point + Vector3.UP * 0.10)


func _clear_sight(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, KitchenSet.SIGHT)).is_empty()
