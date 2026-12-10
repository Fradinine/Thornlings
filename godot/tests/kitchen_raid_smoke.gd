extends SceneTree

const Raid := preload("res://kitchen_raid.gd")
const SET := preload("res://kitchen_set.gd")
const DT := 1.0 / 60.0

var raid: Raid
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if change_scene_to_file("res://kitchen_raid.tscn") != OK:
		_expect(false, "Kitchen scene loads")
		quit(1)
		return
	await scene_changed
	raid = current_scene as Raid
	raid.set_physics_process(false)
	await physics_frame
	await physics_frame
	await _floor_raid()
	await _upper_raid()
	await _hiding_and_sight()
	await _capture_and_retry()
	await _guard_attack_and_prediction()
	await _quilt_trap()
	await _sleep_powder()
	await _blocked_climb()
	_check_sprite_library()
	await _input()
	await _action_choice()
	await _stealth_senses()
	_check_seeds()
	if failures == 0:
		print("Kitchen raid passed: extraction, climbing, hiding, capture, seeded loot, controls, vision, noise traps, guard attacks, quilt, and sleep powder.")
	quit(0 if failures == 0 else 1)


func _floor_raid() -> void:
	# Choose a known floor location near the entry without changing the live guard.
	for seed_number in range(1, 25):
		raid.start_raid(seed_number)
		if raid.loot[0].point.x < 8.0:
			break
	_expect(await _walk_to(Vector3(7.52, 0, 6.10)), "Floor scout rounds the entry")
	_expect(await _walk_to(Vector3(7.52, 0, 5.22)), "Floor scout passes the chair without climbing")
	_expect(await _walk_to(raid.loot[0].point), "Floor scout reaches rolled loot")
	raid.interact()
	_expect(raid.loot_count == 1 and raid.loot_value == 1, "Floor loot is collected")
	_expect(await _walk_to(Vector3(7.51, 0, 6.22)), "Floor scout returns to the doorway")
	_expect(await _walk_to(raid.kitchen.exit), "Floor scout reaches extraction")
	raid.interact()
	_expect(raid.raid_state == Raid.RaidState.ESCAPED, "Live guard raid completes without climbing")


func _upper_raid() -> void:
	raid.start_raid(682)
	_expect(await _walk_to(Vector3(7.59, 0, 6.10)), "Upper scout enters the kitchen")
	_expect(await _walk_to(Vector3(7.71, 0, 5.445)), "Upper scout reaches the chair rungs")
	_expect(await _climb(0, false), "Rungs take the scout to the chair seat")
	_expect(await _walk_to(Vector3(8.26, SET.SEAT, 5.445)), "Scout walks across the seat")
	_expect(await _climb(1, false), "Cloth takes the scout from the seat to the table")
	var prize: Vector3 = raid.loot[1].point
	_expect(await _walk_to(Vector3(10.28, SET.WORKTOP, 5.47)), "Scout walks across the table")
	_expect(await _walk_to(Vector3(11.09, SET.WORKTOP, 5.47)), "Scout crosses the breadboard onto the counter")
	if prize.x > 10.90:
		_expect(await _walk_to(Vector3(11.41, SET.WORKTOP, 5.46)), "Scout passes the mug on the counter")
	_expect(await _walk_to(prize), "Scout reaches the seeded elevated prize")
	raid.interact()
	_expect(raid.loot_value == 3, "Elevated loot has greater value")
	_expect(await _walk_to(Vector3(11.36, SET.WORKTOP, 6.11)), "Scout reaches a second way down")
	_expect(await _climb(2, true), "Counter towel leads back to the floor")
	_expect(await _walk_to(Vector3(11.28, 0, 7.38)), "Upper route lands past the patrol lane")
	_expect(await _walk_to(Vector3(7.60, 0, 7.38)), "Scout takes the southern floor route back to the entry")
	_expect(await _walk_to(Vector3(7.46, 0, 6.55)), "Scout rounds the entry wall")
	_expect(await _walk_to(raid.kitchen.exit), "Scout reaches exit with upper loot")
	raid.interact()
	_expect(raid.raid_state == Raid.RaidState.ESCAPED, "Upper route completes a raid with the guard active")

	# Isolate the remaining reverse landings from patrol timing.
	raid.start_raid(682)
	_park_guard()
	raid.scout.position = raid.links[2].from
	_expect(await _climb(2, false), "Counter towel also climbs from the floor")
	raid.scout.position = Vector3(8.96, SET.WORKTOP, 5.445)
	_expect(await _climb(1, true), "Cloth leads down to the chair")
	raid.scout.position = Vector3(8.22, SET.SEAT, 5.445)
	_expect(await _climb(0, true), "Rungs lead down to the floor")


func _hiding_and_sight() -> void:
	raid.start_raid(682)
	raid.guard.position = Vector3(9.54, 0, 6.30)
	raid._look_guard(Vector2.UP)
	raid.scout.position = Vector3(9.54, 0, 5.25)
	await physics_frame
	_expect(not raid._guard_sees(), "Table blocks sight of the scout underneath")
	raid._update_camera(1.0)
	raid._update_camera_occlusion(DT)
	var tabletop_fades := false
	for occluder in raid.kitchen._camera_occluders:
		var point := occluder.visual.position
		if SET.TABLE.has_point(raid._flat(point)) and is_equal_approx(point.y, SET.WORKTOP - 0.035):
			tabletop_fades = tabletop_fades or occluder.opacity < 1.0
	_expect(tabletop_fades, "A tabletop piece between the scout and the camera starts fading")
	_expect(not raid._guard_sees(), "Camera fading preserves the table's sight blocker")
	raid._update_hud()
	_expect(raid.controls._cover.visible and raid.controls._cover.text == "In cover", "Sheltered scout gets a cover cue")
	raid.scout.position.y = SET.WORKTOP
	raid._update_camera(1.0)
	raid._update_camera_occlusion(0.3)
	raid._update_hud()
	_expect(not raid.controls._cover.visible, "Scout on the worktop has no cover cue")
	for occluder in raid.kitchen._camera_occluders:
		var point := occluder.visual.position
		if SET.TABLE.has_point(raid._flat(point)) and is_equal_approx(point.y, SET.WORKTOP - 0.035):
			_expect(is_equal_approx(occluder.opacity, 1.0), "Tabletop restores opacity when it is below the scout")
	_expect(raid._guard_sees(), "Scout is visible on the same table from above")
	raid.scout.position = raid.hide_spots[0].approach
	raid.guard.position = Vector3(11.26, 0, 6.58)
	raid._look_guard(Vector2.UP)
	_expect(raid._guard_sees() and raid._action().kind != "hide", "A watched scout cannot hide")
	raid._look_guard(Vector2.DOWN)
	raid._guard_pause = 3.0
	raid.suspicion = 0.42
	_expect(raid._action().label == "Hide in mug", "The handle offers mug hiding when unobserved")
	raid.interact()
	await _hold(Vector2.ZERO, 32)
	_expect(raid.scout_state == Raid.ScoutState.HIDDEN and not raid._guard_sees(), "Mug conceals the scout")
	var before := raid.suspicion
	await _hold(Vector2.RIGHT, 20)
	_expect(raid.suspicion < before and raid.scout_state == Raid.ScoutState.HIDDEN, "Suspicion fades while the scout stays hidden")
	raid.interact()
	await _hold(Vector2.ZERO, 33)
	_expect(raid.scout_state == Raid.ScoutState.WALK and raid.scout.position.is_equal_approx(raid.hide_spots[0].approach),
		"Climb out returns to the counter")

	_park_guard()
	raid.scout.position = raid.hide_spots[1].approach
	_expect(raid._action().label == "Hide in basket", "Floor basket offers the same hide action")
	raid.interact()
	await _hold(Vector2.ZERO, 32)
	_expect(raid.scout_state == Raid.ScoutState.HIDDEN, "Basket conceals the scout")
	raid.interact()
	await _hold(Vector2.ZERO, 33)
	_expect(is_zero_approx(raid.scout.position.y), "Basket exit returns to the floor")


func _blocked_climb() -> void:
	raid.start_raid(682)
	_park_guard()
	var link := raid.links[0]
	var blocker := StaticBody3D.new()
	blocker.position = link.over + Vector3.UP * 0.04
	var bounds := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.10, 0.08, 0.11)
	bounds.shape = shape
	blocker.add_child(bounds)
	raid.add_child(blocker)
	raid.scout.position = link.from
	await physics_frame
	await _hold(Vector2.RIGHT, 8)
	await _hold(Vector2.ZERO, 58)
	_expect(raid.scout_state == Raid.ScoutState.WALK and raid.scout.position.is_equal_approx(link.from),
		"An obstructed climb returns to its clear origin")
	blocker.queue_free()


func _capture_and_retry() -> void:
	raid.start_raid(682)
	raid.guard.position = Vector3(7.62, 0, 4.33)
	raid.scout.position = Vector3(7.62, 0, 4.66)
	raid._look_guard(Vector2.DOWN)
	await _hold(Vector2.ZERO, 45)
	_expect(raid.raid_state == Raid.RaidState.ACTIVE and raid._attack.kind == raid.GuardAttack.Kind.GRAB,
		"A grab winds up and leaves time to move")
	await _hold(Vector2.ZERO, 51)
	_expect(raid.raid_state == Raid.RaidState.CAPTURED, "The grab catches a scout who remains in reach")
	raid.start_raid(raid.seed_number)
	_expect(raid.seed_number == 682 and raid.raid_state == Raid.RaidState.ACTIVE and is_zero_approx(raid.suspicion),
		"Retry resets capture and suspicion with the same seed")


func _guard_attack_and_prediction() -> void:
	raid.start_raid(682)
	raid.guard.position = Vector3(7.62, 0, 4.33)
	raid.scout.position = Vector3(7.62, 0, 4.66)
	raid._look_guard(Vector2.DOWN)
	await _hold(Vector2.ZERO, 45)
	await _hold(Vector2.RIGHT, 58)
	_expect(raid.raid_state == Raid.RaidState.ACTIVE, "Moving during a grab gets away from the marked reach")

	_start_stomp_case()
	await _hold(Vector2.ZERO, 30)
	_expect(raid._attack.kind == raid.GuardAttack.Kind.STOMP and is_zero_approx(raid._scout_daze),
		"The stomp winds up before applying daze")
	await _hold(Vector2.ZERO, 28)
	_expect(raid._scout_daze > 0.7 and raid.raid_state == Raid.RaidState.ACTIVE,
		"A stomp inside its marked radius causes temporary daze without ending the raid")

	_start_stomp_case()
	await _hold(Vector2.ZERO, 3)
	await _hold(Vector2.DOWN, 55)
	_expect(is_zero_approx(raid._scout_daze) and raid.raid_state == Raid.RaidState.ACTIVE,
		"Leaving the locked stomp target avoids the daze")

	raid.start_raid(682)
	raid.scout.position = Vector3(8.25, 0, 7.58)
	for frame in 30:
		raid.scout.position.x += 0.35 * DT
		raid._observe_scout(DT)
	_expect(raid._chase_target(true).is_equal_approx(raid._last_seen), "Early pursuit reacts to the current position")
	for frame in 451:
		raid.scout.position.x += 0.35 * DT
		raid._observe_scout(DT)
	_expect(raid._chase_target(true).x > raid._last_seen.x + 0.23, "A long chase predicts along observed movement")
	_expect(raid._chase_target(false) == raid._last_seen, "Losing sight only sends the guard to the last known spot")
	_expect(raid.GUARD_PATROL_SPEED < raid.GUARD_CHASE_SPEED and raid.GUARD_CHASE_SPEED < raid.WALK_SPEED,
		"The guard's pursuit is slower than the scout's full movement")


func _quilt_trap() -> void:
	raid.start_raid(682)
	raid.scout.position = SET.QUILT_PULL
	var toward_quilt := raid._flat(SET.QUILT_DROP - SET.QUILT_PULL).normalized()
	raid._scout_heading = toward_quilt
	raid.guard.position = SET.QUILT_DROP + Vector3.RIGHT * 0.51
	raid._look_guard(Vector2.LEFT)
	raid._guard_pause = 0.0
	await physics_frame
	_expect(raid._action("drop-quilt").kind.is_empty(), "The quilt action is absent outside the guard's drop zone")
	raid.interact("drop-quilt")
	_expect(not raid._quilt_used, "An unavailable action cannot consume the quilt")
	for frame in 50:
		await _hold(Vector2.ZERO, 1)
		if raid._action("drop-quilt").kind == "quilt":
			break
	_expect(raid._action("drop-quilt").kind == "quilt", "The patrolling guard enters the quilt's drop zone")
	raid._scout_heading = -toward_quilt
	_expect(raid._action("drop-quilt").kind.is_empty(), "The action gives away no unseen guard")
	raid._scout_heading = toward_quilt
	raid.scout.position.y = SET.WORKTOP
	_expect(raid._action("drop-quilt").kind.is_empty(), "The raised scout cannot pull a floor-level loop")
	raid.scout.position.y = 0.0
	raid._attack.start(raid.GuardAttack.Kind.GRAB, raid.scout.position)
	raid.interact("drop-quilt")
	_expect(raid._quilt_used and raid._guard_down > 0.0 and raid.kitchen.fallen_quilt.visible
		and not raid.kitchen.hanging_quilt.visible, "The quilt drops and temporarily knocks out the guard")
	_expect(not raid._guard_sees() and not raid._guard_can_reach() and raid._attack.kind == raid.GuardAttack.Kind.NONE,
		"The quilt interrupts a grab and disables sight and reach during the knockout")
	var released_at := raid.kitchen.fallen_quilt.position
	var sprite := raid._guard_visual.sprite
	var guard_start := raid.guard.position
	raid._hear_noise(SET.QUILT_PULL)
	await _hold(Vector2.ZERO, 25)
	raid._pose_sprites()
	_expect(raid.kitchen.fallen_quilt.position.y < released_at.y and raid.kitchen.fallen_quilt.position.y > SET.QUILT_FLOOR.y,
		"The released quilt is still in the air during the guard's stagger")
	_expect(sprite.animation == &"stomp" and sprite.frame >= 2 and raid._guard_topple() > 0 and raid._guard_topple() < 1,
		"The guard throws up his arms and tilts before falling")
	await _hold(Vector2.ZERO, 32)
	_expect(raid.kitchen.fallen_quilt.position.is_equal_approx(SET.QUILT_FLOOR) and is_equal_approx(raid._guard_topple(), 1.0),
		"The quilt settles on the floor as the guard completes the fall")
	_expect(raid.guard.position == guard_start and raid._heard_at == Vector2.INF, "The unconscious guard ignores noise")
	_expect(raid._action("drop-quilt").kind.is_empty(), "A used quilt offers no repeat action")
	raid.scout.position = raid.kitchen.exit
	await _hold(Vector2.ZERO, 284)
	raid._pose_sprites()
	_expect(raid._guard_down > 0.0 and sprite.animation == &"grab" and raid._guard_topple() < 0.5,
		"The guard is pushing up from the floor before reactivating")
	await _hold(Vector2.ZERO, 75)
	raid._pose_sprites()
	_expect(raid._guard_down <= 0.0 and raid.guard.position != guard_start, "The guard recovers and resumes patrol")
	_expect(sprite.billboard == BaseMaterial3D.BILLBOARD_ENABLED, "The guard returns to his upright patrol pose")
	raid.start_raid(682)
	_expect(not raid._quilt_used and raid._guard_down == 0.0 and raid.kitchen.hanging_quilt.visible
		and not raid.kitchen.fallen_quilt.visible, "Retry restores the hanging quilt and live guard")


func _sleep_powder() -> void:
	raid.start_raid(682)
	raid._guard_pause = 20.0
	raid.guard.position = Vector3(6.84, 0, 5.00)
	raid.scout.position = Vector3(7.20, 0, 5.00)
	raid._look_guard(Vector2.LEFT)
	raid._scout_heading = Vector2.LEFT
	await physics_frame
	_expect(raid._action("sleep-powder").kind.is_empty(), "A wall blocks use even directly behind the guard")

	raid.guard.position = Vector3(8.96, 0, 6.42)
	raid.scout.position = Vector3(8.55, 0, 6.42)
	raid._scout_heading = Vector2.RIGHT
	_expect(raid._action("sleep-powder").kind.is_empty(), "Sleep powder is absent in front of the guard")
	raid._look_guard(Vector2.UP)
	_expect(raid._action("sleep-powder").kind.is_empty(), "The scout needs the rear approach")
	raid._look_guard(Vector2.RIGHT)
	raid.scout.position.y = SET.WORKTOP
	_expect(raid._action("sleep-powder").kind.is_empty(), "Sleep powder requires the same floor level")
	raid.scout.position.y = 0.0
	raid._scout_heading = Vector2.LEFT
	_expect(raid._action("sleep-powder").kind.is_empty(), "The scout must face the guard")
	raid._scout_heading = Vector2.RIGHT
	raid.scout.position.x -= 0.20
	_expect(raid._action("sleep-powder").kind.is_empty(), "Sleep powder is a close-range action")
	raid.scout.position.x += 0.20
	raid._update_hud()
	var index := raid.controls._action_ids.find("sleep-powder")
	_expect(index >= 0, "The shared action row offers sleep powder from behind")
	if index < 0:
		return
	raid.controls._action_buttons[index].pressed.emit()
	raid._look_guard(Vector2.LEFT)
	await _hold(Vector2.ZERO, 1)
	_expect(raid._powder_charges == 1 and raid._knockout == Raid.Knockout.NONE,
		"Turning before a queued action resolves preserves the charge")
	raid._look_guard(Vector2.RIGHT)
	raid.controls._action_buttons[index].pressed.emit()
	await _hold(Vector2.ZERO, 1)
	_expect(raid._powder_charges == 0 and raid._knockout == Raid.Knockout.POWDER
		and is_equal_approx(raid._guard_down, raid.POWDER_KNOCKOUT_TIME), "One use spends the charge and starts the powder timer")
	_expect(not raid._guard_sees() and not raid._guard_can_reach() and not raid._quilt_used,
		"Powder disables the guard without using the quilt")
	await _hold(Vector2.ZERO, 24)
	raid._pose_sprites()
	_expect(raid._guard_visual._powder_cloud.visible and raid._guard_visual.sprite.frame > 0,
		"Powder has a cloud and a distinct kneeling animation")
	await _hold(Vector2.ZERO, 34)
	raid._pose_sprites()
	_expect(not raid._guard_visual._powder_cloud.visible and raid._guard_visual.sprite.frame == 3
		and is_zero_approx(raid._guard_topple()), "The cloud disperses, leaving the guard slumped")
	raid.scout.position = raid.kitchen.exit
	await _hold(Vector2.ZERO, 242)
	_expect(raid._knockout == Raid.Knockout.NONE and is_zero_approx(raid._guard_down), "The guard recovers after the short powder window")
	raid.scout.position = raid.guard.position + Vector3(-0.3, 0, 0)
	raid._look_guard(Vector2.RIGHT)
	_expect(raid._action("sleep-powder").kind.is_empty(), "Spent powder stays unavailable when the guard recovers")
	raid.start_raid(682)
	_expect(raid._powder_charges == 1 and not raid._guard_visual._powder_cloud.visible, "Retry restores one charge and clears the effect")


func _start_stomp_case() -> void:
	raid.start_raid(682)
	raid.guard.position = Vector3(8.20, 0, 6.31)
	raid.scout.position = Vector3(8.88, 0, 6.31)
	raid._look_guard(Vector2.RIGHT)
	raid.suspicion = 0.83
	raid._guard_pause = 0.0


func _check_sprite_library() -> void:
	var names := {}
	for index in raid.Characters.SCOUTS.size():
		var visual = raid._scout_visual
		names[visual.sheet_name] = true
		_expect(visual.sprite.sprite_frames.has_animation(&"walk_front"), "Every 2b scout sheet has a walk animation")
		raid._cycle_appearance()
	_expect(names.size() == 6, "All six Thornling sprite sheets can be selected")
	var guard_frames = raid._guard_visual.sprite.sprite_frames
	_expect(guard_frames.get_frame_count(&"grab") == 8 and guard_frames.get_frame_count(&"stomp") == 8,
		"Guard attack animations use their complete 2b sprite sheets")


func _input() -> void:
	raid.start_raid(682)
	_park_guard()
	raid.set_physics_process(true)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_D
	press.pressed = true
	Input.parse_input_event(press)
	var old := raid.scout.position
	await _wait_frames(9)
	press.pressed = false
	Input.parse_input_event(press)
	_expect(raid.scout.position.distance_to(old) > 0.10, "Movement uses the keyboard binding")

	raid.scout.position = raid.loot[0].point
	await _wait_frames(3)
	var pad := raid.controls
	var viewport := root.get_visible_rect().size
	_expect(pad.stick_finger == -1 and pad.movement == Vector2.ZERO, "Touch joystick starts hidden")
	var right_side := viewport * Vector2(0.75, 0.45)
	root.push_input(_touch(1, right_side, true), true)
	_expect(pad.stick_finger == -1, "Touching the right half does not start movement")
	root.push_input(_touch(1, right_side, false), true)
	var joystick := viewport * Vector2(0.31, 0.64)
	root.push_input(_touch(2, joystick, true), true)
	_expect(pad.stick_finger == 2 and pad._stick_origin == joystick and pad.movement == Vector2.ZERO,
		"The joystick anchors at the first left-side touch with no initial movement")
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = joystick + Vector2(34, 0)
	root.push_input(drag, true)
	var action_point := pad._action_buttons[0].get_global_rect().get_center()
	root.push_input(_touch(3, action_point, true), true)
	await _wait_frames(2)
	_expect(raid.loot_count == 1 and pad.stick_finger == 2 and pad.movement.x > 0.0,
		"A second finger interacts while the first holds movement")
	root.push_input(_touch(3, action_point, false), true)
	_expect(pad.stick_finger == 2, "Releasing Interact leaves movement active")
	root.push_input(_touch(2, joystick, false), true)
	_expect(pad.stick_finger == -1 and pad.movement == Vector2.ZERO, "Joystick release hides it and stops movement")
	var next_origin := viewport * Vector2(0.14, 0.35)
	root.push_input(_touch(4, next_origin, true), true)
	_expect(pad.stick_finger == 4 and pad._stick_origin == next_origin, "The next left touch sets a new anchor")
	var canceled := _touch(4, next_origin, false)
	canceled.canceled = true
	root.push_input(canceled, true)
	_expect(pad.stick_finger == -1 and pad.movement == Vector2.ZERO, "Canceling hides the joystick")
	raid.set_physics_process(false)


func _action_choice() -> void:
	for seed_number in range(1, 25):
		raid.start_raid(seed_number)
		if raid.loot[0].point.x > 12.0:
			break
	_park_guard()
	raid.set_physics_process(true)
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 0.8
	var old := raid.scout.position
	Input.parse_input_event(motion)
	await _wait_frames(9)
	motion.axis_value = 0.0
	Input.parse_input_event(motion)
	_expect(raid.scout.position.distance_to(old) > 0.07, "Left stick moves the scout")
	await _wait_frames(2)

	raid.scout.position = raid.hide_spots[1].approach
	raid._scout_heading = raid._flat(raid.loot[0].point - raid.scout.position).normalized()
	await _wait_frames(3)
	var controls := raid.controls
	_expect(controls._action_ids == PackedStringArray(["hide-1", "loot-0"]),
		"Basket and nearby loot independently appear at the same time (saw %s at %s facing %s)" % [controls._action_ids, raid.scout.position, raid._scout_heading])
	if controls._action_buttons.size() != 2:
		raid.set_physics_process(false)
		return
	_gamepad_button(JOY_BUTTON_DPAD_DOWN)
	_gamepad_button(JOY_BUTTON_DPAD_DOWN)
	_expect(root.gui_get_focus_owner() == controls._action_buttons[1], "D-pad selects the second visible action")
	_gamepad_button(JOY_BUTTON_A)
	await _wait_frames(3)
	_expect(raid.loot_count == 1 and raid.scout_state == Raid.ScoutState.WALK,
		"Controller confirmation takes loot without entering the basket")
	var point := controls._action_buttons[0].get_global_rect().get_center()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	await _wait_frames(34)
	_expect(raid.scout_state == Raid.ScoutState.HIDDEN, "Mouse can choose the remaining hide action")

	var shortcut := InputEventKey.new()
	shortcut.physical_keycode = KEY_1
	shortcut.pressed = true
	root.push_input(shortcut, true)
	await _wait_frames(34)
	_expect(raid.scout_state == Raid.ScoutState.WALK, "Number shortcut selects climb out")
	raid.set_physics_process(false)


func _gamepad_button(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _stealth_senses() -> void:
	raid.start_raid(682)
	raid.scout.position = Vector3(7.56, 0, 5.94)
	raid._update_camera(1.0)
	var scout_size := raid.camera.unproject_position(raid.scout.position).distance_to(
		raid.camera.unproject_position(raid.scout.position + Vector3.UP * raid.Characters.SCOUT_HEIGHT))
	var fraction := scout_size / root.get_visible_rect().size.y
	_expect(fraction >= 0.065 and fraction < 0.075, "The scout spans roughly 7 percent of the frame height")
	print("Scout vertical projection: %.1f%% of viewport height" % (100.0 * fraction))

	raid.guard.position = Vector3(8.33, 0, 5.94)
	var crumb := raid.loot[0]
	crumb.point = raid.scout.position + Vector3(0.18, 0, 0)
	crumb.visual.position = crumb.point + Vector3.UP * 0.032
	raid._scout_heading = Vector2.RIGHT
	raid._update_senses()
	_expect(raid._scout_sees_guard() and raid._guard_visual.visible, "Scout sees the guard in a clear forward view")
	_expect(crumb.visual.visible and raid._action("loot-0").kind == "loot", "Forward loot is visible and selectable")
	raid._hear_noise(crumb.point)
	raid._update_hud()
	_expect(raid.controls._guard_awareness.visible and raid.controls._guard_awareness.text.strip_edges() == "Investigating",
		"A visible guard investigating a sound gets a distinct cue")
	raid._look_guard(Vector2.LEFT)
	await _hold(Vector2.ZERO, 32)
	raid._update_hud()
	_expect(raid.controls._guard_awareness.visible and raid.controls._guard_awareness.text.strip_edges() == "Spotted",
		"A visible guard who sees the scout gets the spotted cue")
	raid._scout_heading = Vector2.LEFT
	raid._update_senses()
	raid._update_hud()
	_expect(not raid._scout_sees_guard() and not raid._guard_visual.visible, "The guard disappears behind the scout")
	_expect(not raid.controls._guard_awareness.visible, "An unseen guard gets no awareness badge")
	_expect(not crumb.visual.visible and raid._action("loot-0").kind.is_empty(), "Unseen loot and its button are hidden")
	raid.scout.position = Vector3(7.39, 0, 5.00)
	raid.guard.position = Vector3(6.65, 0, 5.00)
	_expect(not raid._scout_sees_guard(), "The wall cuts off an otherwise in-range view")

	raid.start_raid(682)
	raid._patrol_index = raid.REST_WAYPOINT
	var rest_point: Vector2 = raid.PATROL[raid.REST_WAYPOINT]
	raid.guard.position = Vector3(rest_point.x, 0, rest_point.y)
	raid._guard_pause = 0.0
	await _hold(Vector2.ZERO, 30)
	_expect(raid._guard_resting, "Guard rests at the end of the patrol")
	var stopped := raid.guard.position
	await _hold(Vector2.ZERO, 38)
	_expect(raid.guard.position == stopped and not raid.senses.footstep_notification(raid.scout.position, stopped),
		"Quiet rest produces no guard motion or footstep cue")
	raid._hear_noise(Vector3(100, 0, 100))
	_expect(raid._guard_resting, "Distant noise does not wake the guard")

	var traps := raid.kitchen.noise_objects
	_expect(traps.size() >= 6, "Household traps cover the ground and raised routes")
	for trap in traps:
		_expect(raid.kitchen.supports(trap.point), "Noise trap rests on a walkable surface")
	raid.scout.position = traps[1].point + Vector3(-0.14, 0, 0)
	await _hold(Vector2.ZERO, 1)
	_expect(not raid._guard_resting and raid._heard_at == raid._flat(traps[1].point),
		"Stepping into a saucer stack wakes the guard and sets the sound source")
	_expect(raid.senses._footsteps.stream.get_length() > 0.10 and raid.senses._clatter.stream.get_length() > 0.20,
		"The spatial footstep and clatter sounds have playable samples")
	var notice := raid._noise_notice
	await _hold(Vector2.ZERO, 37)
	_expect(raid._noise_notice < notice, "Standing on a noise trap does not trigger it again")
	_expect(raid.guard.position.distance_to(stopped) > 0.20, "Guard walks toward the noise")
	_expect(raid.senses.footstep_notification(raid.scout.position, raid.guard.position),
		"Moving guard produces an audible-range footstep pulse")
	raid._update_camera(1.0)
	raid._update_senses()
	_expect(raid.controls._footsteps.visible, "Moving near the edge displays the directional footstep cue")
	raid._set_guard_resting(true)
	await _hold(Vector2.ZERO, 1)
	raid._update_senses()
	_expect(not raid.controls._footsteps.visible, "Footstep cue clears as soon as the guard stops")


func _check_seeds() -> void:
	var floor_locations := {}
	var high_locations := {}
	var secret_locations := {}
	for seed_number in range(1, 21):
		raid.start_raid(seed_number)
		var original: Array = raid.loot.map(func(item: Dictionary) -> Vector3: return item.point)
		floor_locations[original[0]] = true
		high_locations[original[1]] = true
		secret_locations[original[2]] = true
		raid.start_raid(seed_number)
		var retry: Array = raid.loot.map(func(item: Dictionary) -> Vector3: return item.point)
		_expect(original == retry and not raid.loot[2].revealed, "Retry preserves placements and secrets reset")
		for point: Vector3 in original:
			_expect(raid.kitchen.supports(point), "Loot starts on a walkable surface")
		raid.scout.position = original[2] - Vector3(0, SET.WORKTOP, 0)
		raid._reveal_loot()
		_expect(not raid.loot[2].revealed, "A secret does not reveal from a lower surface")
		raid.scout.position = original[2]
		raid._reveal_loot()
		_expect(raid.loot[2].revealed, "Exploring the correct nook reveals the secret")
	_expect(floor_locations.size() == 4 and high_locations.size() == 3 and secret_locations.size() == 2,
		"Raid seeds use all 4 floor, 3 upper, and 2 secret positions")


func _park_guard() -> void:
	raid.guard.position = Vector3(12.60, 0, 3.30)
	raid._look_guard(Vector2.RIGHT)
	raid._guard_pause = 120.0
	raid._last_seen = Vector2.INF
	raid.suspicion = 0.0


func _walk_to(target: Vector3) -> bool:
	for frame in range(310):
		var delta := target - raid.scout.position
		if delta.length() < 0.037:
			return true
		if raid.raid_state != Raid.RaidState.ACTIVE or raid.scout_state != Raid.ScoutState.WALK:
			break
		var direction := Vector2(delta.x, delta.z)
		await _hold(direction.normalized(), 1)
	print("Walk target %s missed from %s, state %s/%s" % [target, raid.scout.position, raid.raid_state, raid.scout_state])
	return false


func _climb(index: int, reverse: bool) -> bool:
	var link := raid.links[index]
	var direction: Vector2 = -link.direction if reverse else link.direction
	await _hold(Vector2.ZERO, 1)
	await _hold(direction, 8)
	var started := raid.scout_state == Raid.ScoutState.CLIMB
	for frame in range(75):
		if raid.scout_state != Raid.ScoutState.CLIMB:
			break
		await _hold(Vector2.ZERO, 1)
	var target: Vector3 = link.from if reverse else link.to
	if not raid.scout.position.is_equal_approx(target):
		print("Climb %s reverse=%s ended at %s instead of %s" % [index, reverse, raid.scout.position, target])
	return started and raid.scout_state == Raid.ScoutState.WALK and raid.scout.position.is_equal_approx(target)


func _hold(movement: Vector2, frames: int) -> void:
	for i in frames:
		await physics_frame
		if raid.raid_state == Raid.RaidState.ACTIVE:
			raid.step(DT, movement)


func _wait_frames(frames: int) -> void:
	for i in frames:
		await physics_frame


func _touch(index: int, point: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	return event


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)
