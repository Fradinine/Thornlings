extends "res://cottage.gd"

const RaidControls := preload("res://raid_controls.gd")
const RaidPauseMenu := preload("res://raid_pause_menu.gd")
const UserConfig := preload("res://user_config.gd")
const RAID_SETUP_PATH := "user://raid_setup.cfg"
const RAID_CHECKPOINT_PATH := "user://raid_checkpoint.cfg"
const RAID_CHECKPOINT_VERSION := 1
const RaidBackpack := preload("res://raid_backpack.gd")
const BackpackPanel := preload("res://raid_backpack_panel.gd")
const RaidSenses := preload("res://raid_senses.gd")
const GuardAttack := preload("res://guard_attack.gd")
const RaidClimb := preload("res://raid_climb.gd")
const KitchenRaid := preload("res://kitchen_raid.gd")
const LOOT_REACH := 0.24
const LOOT_CELL_SIZE := 0.058
const SUGAR_TYPE := 4
# The fixtures use the same ordered type IDs as the browser cottage generator.
const LOOT_ART := [
	{"name": "apple", "cells": Vector2i(2, 2), "texture": preload("res://art/loot/apple.png")},
	{"name": "spoon", "cells": Vector2i(1, 3), "texture": preload("res://art/loot/spoon.png")},
	{"name": "button", "cells": Vector2i(1, 1), "texture": preload("res://art/loot/button.png")},
	{"name": "cloth", "cells": Vector2i(2, 1), "texture": preload("res://art/loot/cloth.png")},
	{"name": "sugar", "cells": Vector2i(1, 1), "texture": preload("res://art/loot/sugar.png")},
]
const GUARD_SIGHT_RANGE := 1.65
const DAZED_WALK_MULTIPLIER := 0.36
const SEARCH_PAUSE := 1.05
const ROUTE_REFRESH := 0.22
const TRAP_NOTICE := 1.45
const TRAP_RADIUS := 0.18
const TRAP_PROPS := {
	"main": ["Tin lid", "lid"],
	"kitchen": ["Loose spoon", "spoon"],
	"pantry": ["Stacked saucers", "plates"],
	"bed": ["Tin lid", "lid"],
}

class CottageControls extends RaidControls:
	var backpack_panel: BackpackPanel

	func _input(event: InputEvent) -> void:
		if backpack_panel.pickup_index >= 0:
			var source := _pickup_button_rect(backpack_panel.pickup_index)
			if source.has_area():
				backpack_panel.pickup_cancel_area = source
		if backpack_panel.handle_pointer(event) or _start_pickup_pointer(event):
			var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
			_set_input_mode(InputMode.TOUCH if touch else InputMode.KEYBOARD_MOUSE)
			get_viewport().set_input_as_handled()
			return
		super._input(event)

	func _action_caption(index: int) -> String:
		var caption := super._action_caption(index)
		if input_mode == InputMode.CONTROLLER:
			match _action_ids[index]:
				"backpack":
					return ("B / ○   " if backpack_panel.visible else "Y / △   ") + caption
				"cancel-pack-move":
					return "B / ○   " + caption
		return caption

	func _gamepad_action(index: JoyButton) -> void:
		var action: String
		if index == JOY_BUTTON_Y:
			action = "backpack"
		elif index == JOY_BUTTON_B and backpack_panel.visible:
			action = "cancel-pack-move" if backpack_panel.move_preview.has_area() else "backpack"
		else:
			super._gamepad_action(index)
			return
		if not backpack_panel.pointer_active() and _action_ids.has(action):
			interact_requested.emit(action)
			get_viewport().set_input_as_handled()

	func _start_pickup_pointer(event: InputEvent) -> bool:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return false
		var position: Vector2
		var pointer: int
		if event is InputEventScreenTouch and event.pressed and not event.canceled:
			position = event.position
			pointer = event.index
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			position = event.position
			pointer = BackpackPanel.MOUSE_POINTER
		else:
			return false
		for index in _action_ids.size():
			var id := _action_ids[index]
			var target := _action_buttons[index].get_global_rect()
			if id.begins_with("loot-") and target.has_point(position):
				return backpack_panel.begin_pickup(int(id.trim_prefix("loot-")), pointer, position, target)
		return false

	func _pickup_button_rect(index: int) -> Rect2:
		var slot := _action_ids.find("loot-%d" % index)
		return Rect2() if slot < 0 else _action_buttons[slot].get_global_rect()

var scout: CharacterBody3D
var controls: CottageControls
var _pause_menu: RaidPauseMenu
var _previous_auto_accept_quit := true
var carried: int:
	get:
		return _backpack.placements.size()
var escaped := false
var captured := false
var _scout_visual: Characters
var _senses: RaidSenses
var _occlusion := KitchenSet.new()
var _heading := Vector2.UP
var _age := 0.0
var _wait_for_movement_release := false
var _loot_positions := PackedVector3Array()
var _secured_loot: Dictionary[int, bool] = {}
var _backpack := RaidBackpack.new()
var _climb := RaidClimb.new()
var _backpack_panel: BackpackPanel
var _pack_move_options: Array[Rect2i] = []
var _pack_notice := 0.0
var _hidden := false
var _requested := ""
var _released_pickup := -1
var _released_slot := Rect2i()
var _attack := GuardAttack.new()
var _scout_daze := 0.0
var _powder_charges := 1
var _guard_down := 0.0
var _knockout := KitchenRaid.Knockout.NONE
var _quilt: KitchenSet
var _quilt_pull := Vector3.ZERO
var _quilt_drop := Vector3.ZERO
var _warning: MeshInstance3D
var _appearance := 0
var _starting_layout_code := ""
var _startup_checkpoint: ConfigFile
var _checkpoint_unavailable := false
var _has_checkpoint := false
var suspicion := 0.0
var _last_seen := Vector2.INF
var _seen_velocity := Vector2.ZERO
var _pursuit_age := 0.0
var _search_left := 0.0
var _returning_to_patrol := false
var _guard_route := PackedVector2Array()
var _route_goal := Vector2.INF
var _route_refresh := 0.0
var _trap_props: KitchenSet
var _on_traps := PackedByteArray()
var _noise_notice := 0.0
var _noise_caption := ""
var _heard_at := Vector2.INF
var _guard_resting := false


func _ready() -> void:
	$Overlay.hide()
	_bind_inputs()
	_load_raid_setup()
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
	_backpack_panel = BackpackPanel.new()
	canvas.add_child(_backpack_panel)
	_backpack_panel.item_repositioned.connect(func() -> void: _pack_notice = 0.0)
	_backpack_panel.pickup_released.connect(func(index: int, slot: Rect2i) -> void:
		_released_pickup = index
		_released_slot = slot)
	_backpack_panel.hide()
	controls = CottageControls.new()
	controls.backpack_panel = _backpack_panel
	controls.allow_pause = true
	canvas.add_child(controls)
	_pause_menu = RaidPauseMenu.new()
	canvas.add_child(_pause_menu)
	controls.pause_requested.connect(_pause_menu.open)
	_pause_menu.input_used.connect(controls.track_pause_input)
	controls.controller_disconnected.connect(func() -> void:
		_pause_menu.open("Controller disconnected.\nReconnect or use another input to resume."))
	_pause_menu.resumed.connect(func() -> void: _wait_for_movement_release = _movement_held())
	_pause_menu.quit_requested.connect(get_tree().quit)
	if OS.has_feature("pc"):
		_previous_auto_accept_quit = get_tree().auto_accept_quit
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_pause_menu.request_quit)
		get_window().focus_exited.connect(_pause_on_focus_loss)
	_pause_menu.opened.connect(func() -> void:
		controls.clear_touch()
		_backpack_panel.cancel_pointer_drag()
		_requested = ""
		_released_pickup = -1
		_pause_menu.quit_without_save_detail = _quit_without_save_detail()
		_pause_menu.save_checkpoint = _save_checkpoint if _can_save_checkpoint() else Callable()
		_pause_menu.clear_checkpoint_on_quit = _clear_checkpoint if captured and _has_checkpoint else Callable())
	controls.retry_requested.connect(_request_raid_restart.bind("Retry raid", _retry_raid))
	controls.new_raid_requested.connect(_request_raid_restart.bind("Start new raid", _new_raid))
	controls.interact_requested.connect(func(id: String) -> void: _requested = id)
	controls.appearance_requested.connect(func() -> void:
		_appearance = (_appearance + 1) % Characters.SCOUTS.size()
		_load_appearance()
		_save_raid_setup())
	_load_appearance()
	super._ready()
	if _startup_checkpoint != null:
		_restore_checkpoint()
		_startup_checkpoint = null
	elif _checkpoint_unavailable and not layout.is_empty():
		_pause_menu.open("Could not restore your saved raid.\nA fresh raid is ready."
			+ "\nRetry or start a new raid to clear the old checkpoint.")


func _exit_tree() -> void:
	if OS.has_feature("pc"):
		get_window().close_requested.disconnect(_pause_menu.request_quit)
		get_window().focus_exited.disconnect(_pause_on_focus_loss)
		get_tree().auto_accept_quit = _previous_auto_accept_quit


func _pause_on_focus_loss() -> void:
	if not escaped and not captured:
		_pause_menu.open("Game window inactive.\nSelect Resume when you're ready.")


func _load_raid_setup() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var config := ConfigFile.new()
	if config.load(RAID_SETUP_PATH) != OK:
		return
	var code: Variant = config.get_value("raid", "cottage", "")
	if code is String:
		_starting_layout_code = code
	_restore_scout(config.get_value("raid", "scout", ""))


func _restore_scout(scout_id: Variant) -> void:
	if scout_id is String:
		for index in Characters.SCOUTS.size():
			if Characters.SCOUTS[index][1] == scout_id:
				_appearance = index
				break


func _initial_layout_index() -> int:
	if DisplayServer.get_name() != "headless" and FileAccess.file_exists(RAID_CHECKPOINT_PATH):
		var config := ConfigFile.new()
		if config.load(RAID_CHECKPOINT_PATH) == OK:
			for index in _layouts.size():
				if _checkpoint_matches(config, _layouts[index]):
					_startup_checkpoint = config
					return index
		_checkpoint_unavailable = true
	for index in _layouts.size():
		if _layouts[index].code == _starting_layout_code:
			return index
	return super._initial_layout_index()


func _request_raid_restart(label: String, restart: Callable) -> void:
	var has_unsaved_loot := not escaped and not captured and (carried > 0 or not _secured_loot.is_empty())
	var detail := ""
	if _has_checkpoint:
		detail = "Your saved checkpoint will be discarded."
	elif _checkpoint_unavailable:
		detail = "The unreadable checkpoint will be discarded."
		if has_unsaved_loot:
			detail += "\nYou will lose the loot from this raid."
	elif has_unsaved_loot:
		detail = "You will lose the loot from this raid."
	if detail.is_empty():
		restart.call()
	else:
		_pause_menu.request_restart(label, restart, detail)


func _retry_raid() -> bool:
	if not _clear_checkpoint(true):
		return false
	show_layout(_map_picker.selected)
	return true


func _new_raid() -> bool:
	if not _clear_checkpoint(true):
		return false
	_roll_layout()
	_save_raid_setup()
	return true


func _save_raid_setup() -> void:
	if layout.is_empty() or DisplayServer.get_name() == "headless":
		return
	var config := ConfigFile.new()
	config.set_value("raid", "cottage", layout.code)
	config.set_value("raid", "scout", Characters.SCOUTS[_appearance][1])
	var error := UserConfig.save(config, RAID_SETUP_PATH)
	if error != OK:
		push_warning("Could not save the raid setup: %s" % error_string(error))


func _checkpoint_matches(config: ConfigFile, cottage: Dictionary) -> bool:
	var version: Variant = config.get_value("raid", "version", 0)
	var code: Variant = config.get_value("raid", "cottage", "")
	if not version is int or version != RAID_CHECKPOINT_VERSION or not code is String or code != cottage.code:
		return false
	var items: Variant = config.get_value("raid", "secured", PackedInt32Array())
	var positions: Variant = config.get_value("raid", "positions", PackedVector3Array())
	var powder: Variant = config.get_value("raid", "powder", -1)
	var quilt_spent: Variant = config.get_value("raid", "quilt_spent", "")
	var item_count: int = cottage.items.size()
	if not items is PackedInt32Array or items.is_empty() or items.size() > item_count \
			or not positions is PackedVector3Array or positions.size() != item_count \
			or not powder is int or powder < 0 or powder > 1 or not quilt_spent is bool:
		return false
	var seen := {}
	for index: int in items:
		if index < 0 or index >= item_count or seen.has(index):
			return false
		seen[index] = true
	for point: Vector3 in positions:
		if not point.is_finite() or point.x < 0.0 or point.x > cottage.width \
				or point.z < 0.0 or point.z > cottage.depth or point.y < 0.0 or point.y > KitchenSet.WORKTOP + 0.001:
			return false
	return true


func _quit_without_save_detail() -> String:
	if escaped:
		return "This raid is complete."
	if captured:
		return "The raid ended when you were caught."
	var warning := "Progress since the checkpoint will be lost." if _has_checkpoint else "Unsaved progress will be lost."
	return warning + "\nTo save, unload loot at the green exit."


func _can_save_checkpoint() -> bool:
	return DisplayServer.get_name() != "headless" and not escaped and not captured \
		and not layout.is_empty() and _at_exit() and carried == 0 and not _secured_loot.is_empty()


func _save_checkpoint() -> bool:
	if not _can_save_checkpoint():
		return false
	var config := ConfigFile.new()
	config.set_value("raid", "version", RAID_CHECKPOINT_VERSION)
	config.set_value("raid", "cottage", layout.code)
	config.set_value("raid", "scout", Characters.SCOUTS[_appearance][1])
	config.set_value("raid", "secured", PackedInt32Array(_secured_loot.keys()))
	config.set_value("raid", "positions", _loot_positions)
	config.set_value("raid", "powder", _powder_charges)
	config.set_value("raid", "quilt_spent", is_instance_valid(_quilt) and not _quilt.hanging_quilt.visible)
	var error := UserConfig.save(config, RAID_CHECKPOINT_PATH)
	if error != OK:
		push_warning("Could not save the raid checkpoint: %s" % error_string(error))
		return false
	_has_checkpoint = true
	_checkpoint_unavailable = false
	return true


func _restore_checkpoint() -> void:
	var config := _startup_checkpoint
	_restore_scout(config.get_value("raid", "scout", ""))
	_load_appearance()
	for index: int in config.get_value("raid", "secured"):
		_secured_loot[index] = true
	var positions: PackedVector3Array = config.get_value("raid", "positions")
	for index in positions.size():
		_move_world_loot(index, positions[index])
	_powder_charges = config.get_value("raid", "powder")
	if config.get_value("raid", "quilt_spent") and is_instance_valid(_quilt):
		_quilt.hanging_quilt.hide()
		_quilt.pose_quilt_drop(Vector3.ZERO, 1.0, 1.0)
		_quilt.fallen_quilt.show()
	_has_checkpoint = true
	_update_view(1.0, false, 0.0)


func _clear_checkpoint(discard_unavailable := false) -> bool:
	if not _has_checkpoint and not (discard_unavailable and _checkpoint_unavailable):
		return true
	var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(RAID_CHECKPOINT_PATH))
	if error != OK and FileAccess.file_exists(RAID_CHECKPOINT_PATH):
		push_warning("Could not clear the raid checkpoint: %s" % error_string(error))
		return false
	_has_checkpoint = false
	_checkpoint_unavailable = false
	return true


func show_layout(index: int) -> void:
	super.show_layout(index)
	if _map_picker.selected != index or layout.is_empty():
		return
	_backpack.placements.clear()
	_secured_loot.clear()
	_climb.reset()
	_loot_positions.clear()
	var icons: Array[Texture2D] = []
	var footprints: Array[Vector2i] = []
	var sugar_spot := posmod(int(layout.seed), KitchenSet.SUGAR_SPOTS.size())
	for item_index in layout.items.size():
		var item: Array = layout.items[item_index]
		_loot_positions.append(_ground(item))
		if item.size() > 2 and int(item[2]) == SUGAR_TYPE:
			_move_world_loot(item_index, kitchen.fitted_point(KitchenSet.SUGAR_SPOTS[sugar_spot]))
		var art := _loot_art(item)
		icons.append(art.get("texture"))
		footprints.append(art.get("cells", Vector2i.ONE))
	_backpack_panel.selected_item = -1
	_cancel_pack_move()
	_backpack_panel.show_contents(_backpack, icons, footprints)
	_backpack_panel.hide()
	_pack_notice = 0.0
	escaped = false
	captured = false
	_hidden = false
	_requested = ""
	_released_pickup = -1
	_age = 0.0
	_attack.clear()
	_scout_daze = 0.0
	_powder_charges = 1
	_guard_down = 0.0
	_knockout = KitchenRaid.Knockout.NONE
	_guard.hide_powder_cloud()
	_warning.hide()
	_clear_guard_alert()
	_returning_to_patrol = false
	_guard_route.clear()
	_guard_resting = false
	_noise_notice = 0.0
	_build_noise_traps()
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
	_build_quilt_trap()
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


func _movement_held() -> bool:
	return Input.is_action_pressed(&"cottage_left") or Input.is_action_pressed(&"cottage_right") \
		or Input.is_action_pressed(&"cottage_up") or Input.is_action_pressed(&"cottage_down")


func _physics_process(delta: float) -> void:
	if layout.is_empty():
		return
	# Windows can report a minimized window without a focus-loss signal.
	if OS.has_feature("pc") and DisplayServer.get_name() != "headless" and get_window().mode == Window.MODE_MINIMIZED:
		_pause_on_focus_loss()
		return
	var input := Vector2.ZERO
	if _wait_for_movement_release:
		_wait_for_movement_release = _movement_held()
	if not _wait_for_movement_release:
		input = Input.get_vector(&"cottage_left", &"cottage_right", &"cottage_up", &"cottage_down")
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
		_scout_daze = maxf(0.0, _scout_daze - delta)
		_noise_notice = maxf(0.0, _noise_notice - delta)
		_pack_notice = maxf(0.0, _pack_notice - delta)
		if not _hidden:
			_move_scout(delta, direction)
		_check_noise_traps()
		var guard_before := _guard.position
		_update_guard(delta)
		_senses.update_footsteps(guard_before.distance_to(_guard.position), _guard.position, delta)
		if _released_pickup >= 0:
			_resolve_dragged_pickup(_released_pickup, _released_slot)
		elif not _backpack_panel.pointer_active() and (not _requested.is_empty() or Input.is_action_just_pressed(&"cottage_interact")):
			_interact(_requested)
	_released_pickup = -1
	_requested = ""
	_update_view(1.0 - exp(-10.0 * delta), scout.position.distance_squared_to(before) > 0.000001, delta)


func _move_scout(delta: float, direction: Vector2) -> void:
	if _climb.active:
		_climb.advance(scout, delta)
		return
	direction = direction.limit_length()
	if _climb.try_start(scout, kitchen.climbs, direction, delta):
		if _climb.active:
			_heading = _climb.heading
		return
	if direction.length_squared() > 0.01:
		_heading = direction.normalized()
	var speed := KitchenRaid.WALK_SPEED * (DAZED_WALK_MULTIPLIER if _scout_daze > 0.0 else 1.0)
	var before := scout.position
	scout.velocity = Vector3(direction.x, 0, direction.y) * speed
	scout.move_and_slide()
	if before.y > CottageKitchen.FLOOR_HEIGHT and not kitchen.supports_raised(scout.position):
		scout.position = before
		scout.velocity = Vector3.ZERO
	scout.position.x = clampf(scout.position.x, 0.04, layout.width - 0.04)
	scout.position.z = clampf(scout.position.z, 0.04, layout.depth - 0.04)


func _loot_art(item: Array) -> Dictionary:
	var type := int(item[2]) if item.size() > 2 else -1
	return LOOT_ART[type] if type >= 0 and type < LOOT_ART.size() else {}


func _add_loot_marker(item: Array) -> MeshInstance3D:
	var art := _loot_art(item)
	if art.is_empty():
		return super._add_loot_marker(item)
	var quad := QuadMesh.new()
	quad.size = Vector2(art.cells) * LOOT_CELL_SIZE
	var material := StandardMaterial3D.new()
	material.albedo_texture = art.texture
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var marker := MeshInstance3D.new()
	marker.mesh = quad
	marker.material_override = material
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.position = _ground(item) + Vector3.UP * (quad.size.y * 0.4 + 0.004)
	$Markers.add_child(marker)
	return marker


func _build_noise_traps() -> void:
	if is_instance_valid(_trap_props):
		remove_child(_trap_props)
		_trap_props.queue_free()
	_trap_props = KitchenSet.new()
	add_child(_trap_props)
	var reserved := PackedVector2Array([Vector2(layout.exit[0], layout.exit[1])])
	for item: Array in layout.items:
		reserved.append(Vector2(item[0], item[1]))
	for room: Dictionary in layout.rooms:
		var area := Rect2(room.x, room.y, room.w, room.h)
		var fraction := Vector2(0.68, 0.73)
		if room.kind == "kitchen":
			fraction.x = 0.72 if kitchen.mirrored else 0.28
		var point := patrol.open_point_in(area.grow(-0.48), area.position + area.size * fraction, reserved)
		if point == Vector2.INF:
			continue
		var prop: Array = TRAP_PROPS.get(room.kind, TRAP_PROPS.main)
		_trap_props._noise_object(prop[0], Vector3(point.x, 0.018, point.y), TRAP_RADIUS, prop[1])
	# The ring is the contact area. Keep these small props out of the walking grid.
	for child in _trap_props.get_children():
		if child is StaticBody3D:
			child.collision_layer = 0
	_on_traps.resize(_trap_props.noise_objects.size())
	_on_traps.fill(0)


func _build_quilt_trap() -> void:
	_quilt = null
	var kitchen_floor := kitchen.kitchen_area.grow(-0.40)
	var preferred := kitchen.fitted_point(KitchenSet.QUILT_DROP)
	var center := Vector2(preferred.x, preferred.z)
	var rest := Vector2.INF
	for index in patrol.stops:
		if kitchen.kitchen_area.has_point(patrol.points[index]):
			rest = patrol.points[index]
			break
	var inward := -0.5 if kitchen.mirrored else 0.5
	var pull_offsets := [Vector2(-inward, 0.5), Vector2(-inward, -0.5),
		Vector2(inward, 0.5), Vector2(inward, -0.5)]
	var drop := Vector2.INF
	var pull := Vector2.INF
	var nearest := INF
	for point in patrol.points:
		var distance := point.distance_squared_to(center)
		if distance >= nearest or not kitchen_floor.has_point(point) or point.distance_to(rest) < 0.50:
			continue
		for offset: Vector2 in pull_offsets:
			var candidate := point + offset
			if not kitchen_floor.has_point(candidate) or not patrol.is_open_point(candidate):
				continue
			var clear := true
			for trap in _trap_props.noise_objects:
				var trap_floor := Vector2(trap.point.x, trap.point.z)
				if candidate.distance_to(trap_floor) < 0.31 or point.distance_to(trap_floor) < 0.31:
					clear = false
					break
			if clear:
				drop = point
				pull = candidate
				nearest = distance
				break
	if drop == Vector2.INF:
		return
	_quilt_drop = Vector3(drop.x, 0.018, drop.y)
	_quilt_pull = Vector3(pull.x, 0.018, pull.y)
	_quilt = KitchenSet.new()
	kitchen.add_child(_quilt)
	# Map the authored rig onto both selected aisle points while preserving its height.
	var source := KitchenSet.QUILT_PULL - KitchenSet.QUILT_DROP
	var offset := _quilt_pull - _quilt_drop
	_quilt.basis = Basis.from_scale(Vector3(offset.x / source.x, 1.0, offset.z / source.z))
	_quilt.position = _quilt_drop - _quilt.basis * KitchenSet.QUILT_DROP
	_quilt._build_quilt()
	for mesh in _quilt.hanging_quilt.get_children():
		_occlusion._camera_occluders.append(KitchenSet.CameraOccluder.new(mesh))
	for mesh in _quilt.fallen_quilt.get_children():
		var occluder := KitchenSet.CameraOccluder.new(mesh)
		_quilt._falling_quilt_occluders.append(occluder)
		_occlusion._camera_occluders.append(occluder)


func _check_noise_traps() -> void:
	for index in _on_traps.size():
		var trap := _trap_props.noise_objects[index]
		var inside := not _hidden and not _climb.active \
			and RaidClimb.near_on_surface(scout.position, trap.point, trap.radius)
		if inside and _on_traps[index] == 0:
			_clatter(trap.point, trap.label)
		_on_traps[index] = int(inside)


func _clatter(point: Vector3, label: String) -> void:
	_noise_caption = "%s clattered" % label
	_noise_notice = TRAP_NOTICE
	_senses.clatter(point)
	_hear_clatter(point)


func _hear_clatter(point: Vector3) -> void:
	if _guard_down > 0.0 or _last_seen != Vector2.INF or _attack.kind != GuardAttack.Kind.NONE \
			or _guard.position.distance_to(point) > KitchenRaid.TRAP_HEARING_RANGE:
		return
	_heard_at = Vector2(point.x, point.z)
	_guard_resting = false
	_patrol_pause = 0.0
	_route_goal = Vector2.INF
	_search_left = SEARCH_PAUSE


func _clear_guard_alert() -> void:
	suspicion = 0.0
	_last_seen = Vector2.INF
	_seen_velocity = Vector2.ZERO
	_pursuit_age = 0.0
	_search_left = 0.0
	_route_goal = Vector2.INF
	_route_refresh = 0.0
	_heard_at = Vector2.INF


func _update_guard(delta: float) -> void:
	if patrol.points.is_empty():
		return
	if _guard_down > 0.0:
		var before := _guard_down
		_guard_down = maxf(0.0, _guard_down - delta)
		if _knockout == KitchenRaid.Knockout.QUILT and before > KitchenRaid.QUILT_KNOCKOUT_TIME - KitchenRaid.QUILT_LAND_TIME:
			var elapsed := KitchenRaid.QUILT_KNOCKOUT_TIME - _guard_down
			_quilt.pose_quilt_drop(_quilt.to_local(_guard.position),
				smoothstep(0.0, KitchenRaid.QUILT_CONTACT_TIME, elapsed),
				smoothstep(KitchenRaid.QUILT_CONTACT_TIME, KitchenRaid.QUILT_LAND_TIME, elapsed))
		if _guard_down > 0.0:
			return
		_knockout = KitchenRaid.Knockout.NONE
		_guard.hide_powder_cloud()
	var seen := _guard_sees_scout()
	suspicion = clampf(suspicion + delta * (1.4 if seen else -0.44), 0.0, 1.0)
	if seen and (suspicion >= KitchenRaid.SPOTTED_THRESHOLD or _last_seen != Vector2.INF):
		_last_seen = Vector2(scout.position.x, scout.position.z)
		_heard_at = Vector2.INF
		var velocity := Vector2(scout.velocity.x, scout.velocity.z)
		_seen_velocity = _seen_velocity.lerp(velocity, 1.0 - exp(-6.0 * delta))
		_pursuit_age += delta
		_search_left = SEARCH_PAUSE
		_returning_to_patrol = false
	if _attack.kind == GuardAttack.Kind.NONE:
		_update_guard_route(delta, seen)
		_begin_guard_attack()
		return
	if _attack.advance(delta):
		_warning.hide()
		var in_ring := not _hidden and _near(_attack.target, _attack.radius()) and _guard_attack_clear()
		if _attack.kind == GuardAttack.Kind.STOMP:
			_senses.stomp(_attack.target)
			if in_ring:
				_scout_daze = GuardAttack.DAZE_DURATION
		elif in_ring and _near(_guard.position, GuardAttack.GRAB_REACH):
			captured = true
			controls.clear_touch()
			if not _clear_checkpoint():
				_pause_menu.open("Caught by the human.\nCould not clear the saved checkpoint.")
	_guard.pose(_guard_heading, _attack.animation(), _attack.time, $Camera3D, _attack.frame())
	if _attack.time >= _attack.duration():
		_attack.clear()


func _update_guard_route(delta: float, seen: bool) -> void:
	if _last_seen != Vector2.INF:
		var goal := _last_seen
		if seen:
			var lead := 0.65 * smoothstep(0.9, 6.0, _pursuit_age)
			var predicted := goal + _seen_velocity * lead
			if _clear_sight(Vector3(goal.x, 0.14, goal.y), Vector3(predicted.x, 0.14, predicted.y)):
				goal = predicted
		if not seen and _route_goal != _last_seen:
			_route_goal = Vector2.INF
		if _walk_guard_route(goal, KitchenRaid.GUARD_CHASE_SPEED, delta) and not seen:
			_search_left -= delta
			if _search_left <= 0.0:
				_last_seen = Vector2.INF
				_seen_velocity = Vector2.ZERO
				_pursuit_age = 0.0
				_returning_to_patrol = true
				_route_goal = Vector2.INF
	elif _heard_at != Vector2.INF:
		if _walk_guard_route(_heard_at, PATROL_SPEED, delta):
			_search_left -= delta
			if _search_left <= 0.0:
				_heard_at = Vector2.INF
				_returning_to_patrol = true
				_route_goal = Vector2.INF
	elif _returning_to_patrol:
		_returning_to_patrol = not _walk_guard_route(patrol.points[_patrol_index], PATROL_SPEED, delta)
	elif _guard_resting:
		_guard.pose(_guard_heading, &"look", _age, $Camera3D)
	else:
		var previous := _patrol_index
		super._physics_process(delta)
		_guard_resting = _patrol_index != previous and patrol.stops.has(previous) \
			and kitchen.kitchen_area.has_point(patrol.points[previous])


func _walk_guard_route(goal: Vector2, speed: float, delta: float) -> bool:
	var current := Vector2(_guard.position.x, _guard.position.z)
	_route_refresh -= delta
	if _route_goal == Vector2.INF or (_route_refresh <= 0.0 and goal.distance_to(_route_goal) >= 0.16):
		# Finish the current clear segment before switching to a new route.
		var start := current if _guard_route.is_empty() else _guard_route[0]
		_guard_route = patrol.route_between(start, goal)
		_route_goal = goal
		_route_refresh = ROUTE_REFRESH
	if _guard_route.is_empty():
		_guard.pose(_guard_heading, &"idle", _age, $Camera3D)
		return true
	var next := _guard_route[0]
	if not current.is_equal_approx(next):
		_guard_heading = current.direction_to(next)
	var at := current.move_toward(next, speed * delta)
	_guard.position = Vector3(at.x, _guard.position.y, at.y)
	_guard.pose(_guard_heading, &"walk", _age, $Camera3D)
	if at.is_equal_approx(next):
		_guard_route.remove_at(0)
	return _guard_route.is_empty()


func _guard_sees_scout() -> bool:
	if _hidden or _guard_resting or _guard_down > 0.0 or not _near(_guard.position, GUARD_SIGHT_RANGE):
		return false
	var offset := Vector2(scout.position.x - _guard.position.x, scout.position.z - _guard.position.z)
	return (offset.length_squared() < 0.012 or _guard_heading.dot(offset.normalized()) >= 0.5) \
		and _clear_sight(_guard.position + Vector3.UP * 0.78, scout.position + Vector3.UP * 0.065)


func _begin_guard_attack() -> void:
	if _hidden or _guard_resting or not _near(_guard.position, GuardAttack.STOMP_REACH):
		return
	var offset := Vector2(scout.position.x - _guard.position.x, scout.position.z - _guard.position.z)
	if offset.length_squared() >= 0.012 and _guard_heading.dot(offset.normalized()) < 0.5:
		return
	if not _guard_attack_clear():
		return
	var reach := GuardAttack.GRAB_REACH if _scout_daze > 0.0 else 0.45
	var kind := GuardAttack.Kind.NONE
	if offset.length_squared() <= reach * reach:
		kind = GuardAttack.Kind.GRAB
	elif _scout_daze <= 0.0 and _last_seen != Vector2.INF and _guard_sees_scout():
		kind = GuardAttack.Kind.STOMP
	if kind == GuardAttack.Kind.NONE:
		return
	if not offset.is_zero_approx():
		_guard_heading = offset.normalized()
	_attack.start(kind, scout.position)
	_warning.position = _attack.target + Vector3.UP * 0.012
	var scale_to_radius := _attack.radius() / GuardAttack.GRAB_RADIUS
	_warning.scale.x = scale_to_radius
	_warning.scale.z = scale_to_radius
	_warning.show()


func _guard_attack_clear() -> bool:
	return scout.position.y - _guard.position.y <= KitchenRaid.ATTACK_FLOOR_HEIGHT \
		and _clear_sight(_guard.position + Vector3.UP * 0.15, scout.position + Vector3.UP * 0.06)


func _can_use_powder() -> bool:
	if _powder_charges <= 0 or _guard_down > 0.0 or patrol.points.is_empty() \
			or not _near(_guard.position, KitchenRaid.POWDER_REACH) \
			or absf(scout.position.y - _guard.position.y) > KitchenRaid.SURFACE_REACH:
		return false
	var offset := Vector2(scout.position.x - _guard.position.x, scout.position.z - _guard.position.z)
	return offset.length_squared() >= 0.0081 and _guard_heading.dot(offset) <= -0.5 * offset.length() \
		and _sees(_guard.position)


func _can_drop_quilt() -> bool:
	return is_instance_valid(_quilt) and _quilt.hanging_quilt.visible and _guard_down <= 0.0 \
		and absf(scout.position.y - _quilt_pull.y) <= KitchenRaid.SURFACE_REACH \
		and _near(_quilt_pull, KitchenRaid.QUILT_PULL_REACH) and not _near(_quilt_drop, KitchenRaid.QUILT_DROP_RADIUS) \
		and _guard.position.distance_to(_quilt_drop) <= KitchenRaid.QUILT_DROP_RADIUS \
		and _sees(_guard.position) and _clear_sight(scout.position + Vector3.UP * 0.083, _quilt_pull + Vector3.UP * 0.07)


func _knock_out_guard(cause: KitchenRaid.Knockout, duration: float) -> void:
	_knockout = cause
	_guard_down = duration
	_returning_to_patrol = _returning_to_patrol or _last_seen != Vector2.INF or _heard_at != Vector2.INF
	_clear_guard_alert()
	_guard_resting = false
	_patrol_pause = 0.0
	if _guard_route.size() > 1:
		_guard_route.resize(1)
	_attack.clear()
	_warning.hide()
	_senses.silence_footsteps()


func _actions() -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	if escaped or captured or _climb.active or (_backpack_panel.pointer_active() and _backpack_panel.pickup_index < 0):
		return actions
	if not _pack_move_options.is_empty():
		var id := _backpack_panel.selected_item
		var at := _backpack_panel.move_preview.position
		var item_name: String = _loot_art(layout.items[id]).get("name", "loot")
		actions.append({"id": "place-packed-%d-%d-%d" % [id, at.x, at.y], "kind": "place-packed-item",
			"label": "Place " + item_name, "index": id})
		if _pack_move_options.size() > 1:
			actions.append({"id": "next-pack-slot", "label": "Next slot"})
		actions.append({"id": "cancel-pack-move", "label": "Cancel move"})
		return actions
	if _hidden:
		actions.append({"id": "leave-basket", "label": "Climb out"})
		_append_backpack_actions(actions)
		return actions
	if _at_exit():
		if carried > 0:
			actions.append({"id": "unload", "label": "Unload pack"})
		elif not _secured_loot.is_empty():
			actions.append({"id": "exit", "label": "End raid"})
	if _can_drop_quilt():
		actions.append({"id": "drop-quilt", "label": "Drop quilt"})
	if _can_use_powder():
		actions.append({"id": "sleep-powder", "label": "Use sleep powder"})
	for index in layout.items.size():
		var item: Array = layout.items[index]
		if _can_pick_up(index):
			var name: String = _loot_art(item).get("name", "loot")
			actions.append({"id": "loot-%d" % index, "label": "Take " + name, "index": index})
	if _guard_down > 0.0 or (_attack.kind == GuardAttack.Kind.NONE \
			and not _near(_guard.position, 0.55) and not _guard_sees_scout()):
		for basket: Dictionary in layout.hidingSpots:
			var point := Vector3(basket.x, 0.018, basket.z)
			if RaidClimb.near_on_surface(scout.position, point, 0.53) and _shares_room(point):
				actions.append({"id": "hide", "label": "Hide in basket"})
				break
	_append_backpack_actions(actions)
	return actions


func _append_backpack_actions(actions: Array[Dictionary]) -> void:
	var pack_label := "Close backpack" if _backpack_panel.visible else "Backpack"
	actions.append({"id": "backpack", "label": pack_label})
	var selected := _backpack_panel.selected_item
	if not _backpack_panel.visible or not _backpack.placements.has(selected):
		return
	if carried > 1:
		actions.append({"id": "next-packed-item", "label": "Next item"})
	var name: String = _loot_art(layout.items[selected]).get("name", "loot")
	if not _backpack.move_options(selected).is_empty():
		actions.append({"id": "move-packed-%d" % selected, "kind": "move-packed-item",
			"label": "Move " + name, "index": selected})
	if not _hidden:
		actions.append({"id": "drop-packed-%d" % selected, "kind": "drop-packed-item",
			"label": "Drop " + name, "index": selected})


func _cancel_pack_move() -> void:
	_pack_move_options.clear()
	_backpack_panel.move_preview = Rect2i()


func _select_next_packed_item() -> void:
	var items := _backpack.placements.keys()
	if items.is_empty():
		_backpack_panel.selected_item = -1
	else:
		var next_index := (items.find(_backpack_panel.selected_item) + 1) % items.size()
		_backpack_panel.selected_item = items[next_index]
	_backpack_panel.queue_redraw()


func _loot_in_world(index: int) -> bool:
	return not _backpack.placements.has(index) and not _secured_loot.has(index)


func _can_pick_up(index: int) -> bool:
	if escaped or captured or _hidden or _climb.active or not _loot_in_world(index):
		return false
	var point := _loot_positions[index]
	return RaidClimb.near_on_surface(scout.position, point, LOOT_REACH) and _sees(point)


func _resolve_dragged_pickup(index: int, slot: Rect2i) -> void:
	if not _can_pick_up(index):
		return
	if not slot.has_area():
		_interact("loot-%d" % index)
	elif _backpack.add_at(index, slot):
		_finish_packing()
	else:
		_drop_loot_at_scout(index)


func _drop_packed_item(index: int) -> void:
	if not _backpack.placements.erase(index):
		return
	_drop_loot_at_scout(index)
	_select_next_packed_item()


func _move_world_loot(index: int, point: Vector3) -> void:
	loot_markers[index].position += point - _loot_positions[index]
	_loot_positions[index] = point


func _drop_loot_at_scout(index: int) -> void:
	_move_world_loot(index, scout.position)
	_pack_notice = 0.0
	var name: String = _loot_art(layout.items[index]).get("name", "Loot")
	_clatter(scout.position, name.capitalize())


func _at_exit() -> bool:
	return not _hidden and RaidClimb.near_on_surface(scout.position, _ground(layout.exit), LOOT_REACH)


func _unload_backpack() -> void:
	for index: int in _backpack.placements:
		_secured_loot[index] = true
	_backpack.placements.clear()
	_select_next_packed_item()
	_backpack_panel.hide()
	_pack_notice = 0.0


func _interact(requested: String) -> void:
	for action in _actions():
		if not requested.is_empty() and requested != action.id:
			continue
		match action.get("kind", action.id):
			"unload":
				_unload_backpack()
			"exit":
				if not _clear_checkpoint():
					_pause_menu.open("Could not clear your saved checkpoint.\nResume and choose End raid again.")
					return
				escaped = true
				controls.clear_touch()
				_senses.silence_footsteps()
			"drop-quilt":
				_knock_out_guard(KitchenRaid.Knockout.QUILT, KitchenRaid.QUILT_KNOCKOUT_TIME)
				_quilt.hanging_quilt.hide()
				_quilt.pose_quilt_drop(_quilt.to_local(_guard.position), 0.0, 0.0)
				_quilt.fallen_quilt.show()
			"sleep-powder":
				_powder_charges -= 1
				_knock_out_guard(KitchenRaid.Knockout.POWDER, KitchenRaid.POWDER_KNOCKOUT_TIME)
			"hide", "leave-basket":
				_hidden = action.id == "hide"
				_scout_visual.visible = not _hidden
			"backpack":
				_backpack_panel.visible = not _backpack_panel.visible
				if _backpack_panel.visible and _backpack_panel.selected_item == -1:
					_select_next_packed_item()
			"next-packed-item":
				_select_next_packed_item()
			"move-packed-item":
				_pack_move_options = _backpack.move_options(action.index)
				_backpack_panel.move_preview = _pack_move_options[0]
			"next-pack-slot":
				var next := _pack_move_options.find(_backpack_panel.move_preview) + 1
				_backpack_panel.move_preview = _pack_move_options[next % _pack_move_options.size()]
			"place-packed-item":
				if _backpack.move_item(action.index, _backpack_panel.move_preview):
					_pack_notice = 0.0
				_cancel_pack_move()
			"cancel-pack-move":
				_cancel_pack_move()
			"drop-packed-item":
				_drop_packed_item(action.index)
			_:
				var footprint: Vector2i = _loot_art(layout.items[action.index]).get("cells", Vector2i.ONE)
				if _backpack.add_item(action.index, footprint):
					_finish_packing()
				else:
					_pack_notice = 1.6
		return


func _finish_packing() -> void:
	if _backpack_panel.visible and _backpack_panel.selected_item == -1:
		_select_next_packed_item()
	else:
		_backpack_panel.queue_redraw()
	_pack_notice = 0.0


func _update_view(weight: float, walking: bool, delta: float) -> void:
	var camera: Camera3D = $Camera3D
	var focus := scout.position + Vector3(_heading.x * 0.19, 0.13, _heading.y * 0.19)
	camera.position = camera.position.lerp(focus + KitchenRaid.CAMERA_OFFSET, weight)
	camera.look_at(camera.position - KitchenRaid.CAMERA_OFFSET)
	var pose := &"walk" if walking else &"idle"
	if _climb.active and not captured:
		pose = &"climb"
	_scout_visual.pose(_heading, pose, _age, camera)
	_occlusion.update_camera_occlusion(camera, scout.position, _scout_visual.model_height, not _hidden, delta)
	_senses.orient_listener(camera.global_basis)
	_senses.show_vision(scout.position, _heading, KitchenSet.SIGHT, not _hidden and not captured, not _hidden)
	_guard.visible = not captured and _sees(_guard.position)
	var knockout_caption := ""
	if _knockout == KitchenRaid.Knockout.POWDER:
		var elapsed := KitchenRaid.POWDER_KNOCKOUT_TIME - _guard_down
		var slump := smoothstep(0.10, KitchenRaid.POWDER_SLUMP_TIME, elapsed) \
			* smoothstep(0.0, KitchenRaid.POWDER_RISE_TIME, _guard_down)
		_guard.pose_powder_reaction(_guard_heading, camera, elapsed, slump)
		knockout_caption = "Drowsy" if elapsed < KitchenRaid.POWDER_SLUMP_TIME else "Knocked out"
	elif _knockout == KitchenRaid.Knockout.QUILT:
		var elapsed := KitchenRaid.QUILT_KNOCKOUT_TIME - _guard_down
		var rise := 1.0 - clampf(_guard_down / KitchenRaid.QUILT_RISE_TIME, 0.0, 1.0)
		var topple := smoothstep(KitchenRaid.QUILT_CONTACT_TIME, KitchenRaid.QUILT_LAND_TIME, elapsed) \
			* smoothstep(0.0, KitchenRaid.QUILT_RISE_TIME, _guard_down)
		_guard.pose_quilt_reaction(_guard_heading, camera, topple, elapsed - KitchenRaid.QUILT_CONTACT_TIME, rise)
		if topple > 0.0:
			# Shift along the orthographic view axis to keep the painted pose above the floor.
			var sprite := _guard.sprite
			var bounds := sprite.global_transform * sprite.get_aabb()
			var clearance := maxf(0.0, _quilt_drop.y + 0.05 - bounds.position.y)
			sprite.global_position += camera.global_basis.z * (clearance / camera.global_basis.z.y)
		if elapsed >= KitchenRaid.QUILT_LAND_TIME:
			knockout_caption = "Knocked out"
	for index in layout.items.size():
		loot_markers[index].visible = _loot_in_world(index) and _sees(_loot_positions[index])
	if escaped or captured:
		if not _pack_move_options.is_empty():
			_cancel_pack_move()
		_backpack_panel.cancel_pointer_drag()
		_backpack_panel.hide()
	controls.show_footsteps(camera.unproject_position(_guard.position + Vector3.UP * 0.65),
		not escaped and not captured and _senses.footstep_notification(scout.position, _guard.position))
	controls.show_scout_position(camera.unproject_position(scout.position), not _hidden, "Hidden" if _hidden else "")
	var secured := _secured_loot.size()
	var message := "Find something to steal" if carried == 0 and secured == 0 else "Bring loot to the green exit"
	if escaped:
		message = "Escaped with 1 item" if secured == 1 else "Escaped with %d items" % secured
	elif captured:
		message = "Caught by the human"
	elif _attack.kind != GuardAttack.Kind.NONE and _attack.time < _attack.windup():
		message = "Stomp incoming · step out of the ring" if _attack.kind == GuardAttack.Kind.STOMP else "Grab incoming · move away"
	elif _scout_daze > 0.0:
		message = "Dazed"
	elif _climb.active:
		message = "Climbing"
	elif _noise_notice > 0.0:
		message = _noise_caption
	elif _backpack_panel.pointer_active():
		message = _backpack_panel.placement_hint()
	elif _pack_notice > 0.0:
		message = "No space for that shape"
	elif _at_exit() and carried > 0:
		message = "Unload here to free space in the backpack"
	elif _at_exit() and secured > 0:
		message = "Loot secured · return for more or end the raid"
	elif is_instance_valid(_quilt) and _quilt.hanging_quilt.visible and not _hidden \
			and _near(_quilt_pull, KitchenRaid.QUILT_PULL_REACH) and not _can_drop_quilt():
		message = "Wait for the human under the quilt"
	elif not _hidden:
		for link in kitchen.climbs:
			if RaidClimb.near_on_surface(scout.position, link.from, 0.21) \
					or RaidClimb.near_on_surface(scout.position, link.to, 0.20):
				message = "Move toward the climb"
				break
	var awareness := ""
	if _guard.visible and not escaped:
		if _guard_down > 0.0:
			awareness = "Waking up" if _guard_down < 1.0 else knockout_caption
		elif _last_seen != Vector2.INF:
			awareness = "Spotted" if _guard_sees_scout() else "Searching"
		elif _heard_at != Vector2.INF:
			awareness = "Investigating"
		elif _guard_resting:
			awareness = "Resting"
	controls.show_guard_awareness(camera.unproject_position(_guard.position + Vector3.UP * 0.38), awareness)
	controls.show_raid(int(layout.seed), carried, carried, _powder_charges, suspicion, _actions(), message)
	controls._status.text = "Cottage raid test  ·  %s\nCarried %d  ·  Secured %d/%d  ·  Powder %d" \
		% [layout.code, carried, secured, layout.items.size(), _powder_charges]
	controls._alert.visible = suspicion > 0.0 and not escaped and not captured


func _ground(point: Array) -> Vector3:
	return Vector3(point[0], CottageKitchen.FLOOR_HEIGHT, point[1])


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
