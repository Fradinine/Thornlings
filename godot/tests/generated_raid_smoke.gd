extends SceneTree

const CottageRaid := preload("res://cottage_raid.gd")
const DT := 1.0 / 60.0
const SUGAR_INDEX := 4

var raid: CottageRaid
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if change_scene_to_file("res://cottage_raid.tscn") != OK:
		quit(1)
		return
	await scene_changed
	raid = current_scene as CottageRaid
	raid.set_physics_process(false)
	for index in raid._map_picker.item_count:
		raid.show_layout(index)
		await physics_frame
		await physics_frame
		_check_trap_layout()
		_check_quilt_layout()
		_check_loot_art()
		await _loot_and_extract()
	await _hide_and_capture()
	await _pursue_through_door(0)
	await _pursue_through_door(3)
	await _rest_until_noise()
	await _investigate_through_door(0)
	await _investigate_through_door(3)
	await _stomp_and_grab()
	await _evade_stomp()
	await _sleep_powder()
	await _quilt_trap(0)
	await _quilt_trap(3)
	await _visible_loot_pickup()
	await _backpack_capacity()
	await _dropped_loot()
	await _move_packed_loot()
	await _pointer_repack()
	await _drag_from_pickup()
	await _repeat_exit_unload()
	for index in raid._map_picker.item_count:
		await _raised_kitchen_route(index)
	await _controller_round_trip()
	await _controller_disconnect()
	if OS.has_feature("pc"):
		await _pause_on_focus_loss()
	_check_pause_stick()
	await _check_held_movement_on_resume()
	_check_pause_input_switch()
	await _pause_and_quit()
	if failures == 0:
		print("Generated raids passed: raised sugar, mirrored climbs, floor extractions, repeat unloading, pursuit, capture, controller extraction and disconnect, desktop focus loss, analog pause navigation, and checkpoint failure choices.")
	quit(0 if failures == 0 else 1)


func _loot_and_extract() -> void:
	var code: String = raid.layout.code
	var exit := raid._ground(raid.layout.exit)
	_expect(raid.controls._message.text == "Find something to steal",
		"The empty raid starts with a search objective in " + code)
	var item_index := -1
	for index in raid._loot_positions.size():
		var point := raid._loot_positions[index]
		if is_equal_approx(point.y, exit.y) and raid.kitchen.kitchen_area.has_point(Vector2(point.x, point.z)):
			item_index = index
			break
	if not _expect(item_index >= 0, "Expected a floor-level kitchen pickup in " + code):
		return
	var item := raid._loot_positions[item_index]
	if not _expect(await _follow_path(item), "Scout must reach the kitchen pickup with the human active in " + code):
		return
	raid.controls.interact_requested.emit("loot-%d" % item_index)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	if not _expect(raid.carried == 1, "Scout must collect the visible kitchen loot in " + code):
		return
	if not _expect(await _follow_path(exit), "Scout must return to the exit in " + code):
		return
	_expect(not raid.controls._action_ids.has("exit"), "End raid waits for unloading in " + code)
	_expect(raid.controls._message.text == "Unload here to free space in the backpack",
		"The return to the exit prompts the player to unload in " + code)
	await _press_action("unload")
	_expect(not raid.escaped and not raid.captured and raid.carried == 0
		and raid._secured_loot.has(item_index), "Unloading keeps the raid live in " + code)
	_expect(raid.controls._message.text == "Loot secured · return for more or end the raid",
		"After unloading, the player can leave or look for more loot in " + code)
	await _press_action("exit")
	_expect(raid.escaped and not raid.captured and raid.controls._message.text == "Escaped with 1 item",
		"Scout must extract with secured loot in " + code)
	var traps := raid._trap_props.noise_objects.duplicate()
	raid.controls.retry_requested.emit()
	_expect(raid.layout.code == code and raid.carried == 0 and raid._secured_loot.is_empty()
		and raid.scout.position.is_equal_approx(exit), "Retry restores the same cottage and loot.")
	_expect(raid._trap_props.noise_objects == traps and raid._heard_at == Vector2.INF and not raid._guard_resting,
		"Retry restores the same traps and clears the human's reaction.")
	raid.controls.new_raid_requested.emit()
	_expect(raid.layout.code != code and raid.carried == 0, "New Raid chooses a different cottage.")
	print("Kitchen loot and retrace verified for ", code)


func _follow_path(target: Vector3, controller := false) -> bool:
	var start := Vector2(raid.scout.position.x, raid.scout.position.z)
	var finish := Vector2(target.x, target.z)
	var points := raid.patrol._grid.get_point_path(
		raid.patrol._nearest_open_cell(start), raid.patrol._nearest_open_cell(finish))
	if points.is_empty():
		return false
	for point in points:
		if not await _walk_to(Vector3(point.x, target.y, point.y), controller):
			return false
	return await _walk_to(target, controller)


func _walk_to(target: Vector3, controller := false) -> bool:
	for frame in 72:
		var offset := target - raid.scout.position
		if offset.length() < 0.028:
			if controller:
				_set_raid_stick(Vector2.ZERO)
			return true
		if raid.captured:
			break
		await physics_frame
		var heading := Vector2(offset.x, offset.z).normalized()
		if controller:
			var camera := raid.get_node("Camera3D") as Camera3D
			var right := Vector2(camera.basis.x.x, camera.basis.x.z).normalized()
			var down := Vector2(camera.basis.z.x, camera.basis.z.z).normalized()
			_set_raid_stick(Vector2(heading.dot(right), heading.dot(down)))
			raid._physics_process(DT)
		else:
			raid.step(DT, heading)
	if controller:
		_set_raid_stick(Vector2.ZERO)
	print("Walk target ", target, " missed from ", raid.scout.position, ", caught ", raid.captured)
	return false


func _hide_and_capture() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	var basket: Dictionary = raid.layout.hidingSpots[0]
	raid.scout.position = Vector3(basket.x + basket.width * 0.5 + 0.12, 0.018, basket.z)
	raid._guard.position = Vector3(9.5, 0.018, 5.5)
	raid._interact("hide")
	_expect(raid._hidden and not raid._scout_visual.visible, "The basket conceals a nearby scout.")
	var before := raid.scout.position
	await physics_frame
	raid.step(DT, Vector2.RIGHT)
	_expect(raid.scout.position == before, "The scout stays in the hiding spot until emerging.")
	raid._interact("leave-basket")
	_expect(not raid._hidden and raid._scout_visual.visible, "The scout can emerge.")

	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid.scout.position = Vector3(5.3, 0.018, 6.8)
	raid._guard.position = raid.scout.position - Vector3.RIGHT * 0.30
	raid._guard_heading = Vector2.RIGHT
	raid._patrol_pause = 2.0
	for frame in 54:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	_expect(raid.captured and not raid.escaped, "Staying in a lit grab ring ends the test raid.")


func _pursue_through_door(index: int) -> void:
	raid.show_layout(index)
	await physics_frame
	await physics_frame
	var doorway := raid.kitchen.entrance
	var inward := Vector3.LEFT if raid.kitchen.mirrored else Vector3.RIGHT
	raid._guard.position = doorway - inward * 0.54 + Vector3.UP * 0.018
	raid.scout.position = doorway + inward * 0.82 + Vector3.UP * 0.018
	raid._guard_heading = Vector2(inward.x, 0)
	raid._heading = -raid._guard_heading
	raid._patrol_pause = 3.0
	for frame in 100:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if (raid._guard.position - doorway).dot(inward) > 0.04:
			break
	var code: String = raid.layout.code
	if not _expect((raid._guard.position - doorway).dot(inward) > 0.04 and raid._last_seen != Vector2.INF
			and not raid.captured, "The human pursues through the kitchen door in " + code):
		return
	var last_seen := raid._last_seen
	raid.scout.position = doorway - inward * 0.82 + Vector3(0, 0.018, -1.20)
	for frame in 12:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	_expect(raid._last_seen == last_seen and raid._route_goal == last_seen,
		"Breaking sight preserves the true last sighting in " + code)
	var searched := false
	var patrol_rejoined := false
	for frame in 480:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if raid._last_seen == last_seen and raid._search_left < CottageRaid.SEARCH_PAUSE:
			searched = true
		if raid._last_seen == Vector2.INF and not raid._returning_to_patrol:
			patrol_rejoined = true
			break
	_expect(searched and patrol_rejoined and not raid.captured,
		"The human searches and rejoins patrol in " + code)


func _check_trap_layout() -> void:
	var props := raid._trap_props.noise_objects
	_expect(props.size() == raid.layout.rooms.size(), "Each room has a sound trap in " + raid.layout.code)
	for room: Dictionary in raid.layout.rooms:
		var area := Rect2(room.x, room.y, room.w, room.h)
		var count := 0
		for trap in props:
			if area.grow(-0.47).has_point(Vector2(trap.point.x, trap.point.z)):
				count += 1
		_expect(count == 1, "The trap has walking space around it in " + room.name)


func _rest_until_noise() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	var basket: Dictionary = raid.layout.hidingSpots[0]
	raid.scout.position = Vector3(basket.x + basket.width * 0.5 + 0.12, 0.018, basket.z)
	raid._interact("hide")
	if not _expect(raid._hidden, "The scout can wait quietly in a basket while the human patrols."):
		return
	for frame in 6000:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if raid._guard_resting:
			break
	if not _expect(raid._guard_resting, "The human naturally stops to rest in the kitchen."):
		return
	var resting_at := raid._guard.position
	for frame in 120:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	_expect(raid._guard_resting and raid._guard.position == resting_at
		and not raid._senses.footstep_notification(raid.scout.position, resting_at),
		"Quiet rest holds still and produces no footstep cue.")


func _investigate_through_door(index: int) -> void:
	raid.show_layout(index)
	await physics_frame
	await physics_frame
	var spoon := Vector3.INF
	for trap in raid._trap_props.noise_objects:
		if trap.label == "Loose spoon":
			spoon = trap.point
			break
	if not _expect(spoon != Vector3.INF, "A spoon sits on the kitchen floor."):
		return
	var doorway := raid.kitchen.entrance
	var inward := Vector3.LEFT if raid.kitchen.mirrored else Vector3.RIGHT
	var at := doorway - inward * 0.54 + Vector3.UP * 0.018
	raid._guard.position = at
	raid._guard_resting = true
	raid._guard_heading = Vector2(-inward.x, 0)
	raid.scout.position = spoon + Vector3.BACK * 0.28
	for frame in 10:
		await physics_frame
		raid.step(DT, Vector2.UP)
	var heard := Vector2(spoon.x, spoon.z)
	if not _expect(raid._heard_at == heard and not raid._guard_resting and raid._last_seen == Vector2.INF,
			"A nearby spoon clatter wakes the human with only a sound location in " + raid.layout.code):
		return
	var notice := raid._noise_notice
	for frame in 5:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	_expect(raid._noise_notice < notice and raid.controls._message.text == "Loose spoon clattered",
		"Standing inside the ring does not repeat the sound.")
	raid.scout.position = raid._ground(raid.layout.exit)
	var crossed := false
	var found_sound := false
	var resumed := false
	for frame in 1100:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if (raid._guard.position - doorway).dot(inward) > 0.04 and raid._heard_at == heard:
			crossed = true
		if raid._guard.position.distance_to(spoon) < 0.03 and raid._heard_at == heard:
			found_sound = true
		if found_sound and raid._heard_at == Vector2.INF and raid._last_seen == Vector2.INF \
				and not raid._returning_to_patrol:
			resumed = true
			break
	_expect(crossed and found_sound and resumed and not raid.captured,
		"The human investigates across the kitchen door and rejoins patrol in " + raid.layout.code)

	for point in raid.patrol.points:
		var distant := Vector3(point.x, 0.018, point.y)
		if distant.distance_to(spoon) > raid.KitchenRaid.TRAP_HEARING_RANGE + 0.5:
			raid._guard.position = distant
			break
	raid._guard_resting = true
	raid.scout.position = spoon + Vector3.BACK * 0.28
	for frame in 10:
		await physics_frame
		raid.step(DT, Vector2.UP)
	_expect(raid._guard_resting and raid._heard_at == Vector2.INF and raid._noise_notice > 1.2,
		"The spoon clatters again on reentry but cannot wake a human outside hearing range.")


func _start_stomp() -> bool:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid._guard.position = Vector3(5.125, 0.018, 6.875)
	raid.scout.position = raid._guard.position + Vector3.RIGHT * 0.625
	raid._guard_heading = Vector2.RIGHT
	raid._heading = Vector2.LEFT
	raid._patrol_pause = 4.0
	for frame in 56:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if raid._attack.kind != CottageRaid.GuardAttack.Kind.NONE:
			break
	return _expect(raid._attack.kind == CottageRaid.GuardAttack.Kind.STOMP and raid._warning.visible
		and "Stomp incoming" in raid.controls._message.text and is_zero_approx(raid._scout_daze),
		"The spotted scout gets a stomp warning at midrange before being dazed.")


func _stomp_and_grab() -> void:
	if not await _start_stomp():
		return
	for frame in 60:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if raid._scout_daze > 0.0:
			break
	if not _expect(raid._scout_daze > 0.9 and not raid.captured and not raid._warning.visible
			and raid.controls._message.text == "Dazed", "The stomp briefly dazes the scout without ending the raid."):
		return
	var before := raid.scout.position
	await physics_frame
	raid.step(DT, Vector2.RIGHT)
	_expect(is_equal_approx(raid.scout.position.x - before.x,
		CottageRaid.KitchenRaid.WALK_SPEED * CottageRaid.DAZED_WALK_MULTIPLIER * DT),
		"A dazed scout walks more slowly.")
	await physics_frame
	raid.step(DT, Vector2.LEFT)
	for frame in 45:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if raid._attack.kind == CottageRaid.GuardAttack.Kind.GRAB:
			break
	_expect(raid._attack.kind == CottageRaid.GuardAttack.Kind.GRAB and not raid.captured,
		"The human can follow with a grab if the scout stays within reach.")
	for frame in 55:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if raid.captured:
			break
	_expect(raid.captured, "Capture occurs at grab contact.")
	raid.controls.retry_requested.emit()
	_expect(not raid.captured and is_zero_approx(raid._scout_daze) and not raid._warning.visible,
		"Retry clears capture, daze, and the attack warning.")


func _evade_stomp() -> void:
	if not await _start_stomp():
		return
	var target := raid._attack.target
	for frame in 32:
		await physics_frame
		raid.step(DT, Vector2.RIGHT)
	_expect(raid._attack.target == target and not raid._near(target, CottageRaid.GuardAttack.STOMP_RADIUS),
		"The warning stays at its original position while the scout moves out.")
	for frame in 26:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	_expect(is_zero_approx(raid._scout_daze) and not raid.captured and not raid._warning.visible,
		"Leaving the warning ring avoids the stomp.")


func _sleep_powder() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	var powder := "sleep-powder"
	raid._guard.position = Vector3(6.82, 0.018, 5.10)
	raid.scout.position = Vector3(7.16, 0.018, 5.10)
	raid._guard_heading = Vector2.LEFT
	raid._heading = Vector2.LEFT
	_expect(not raid._can_use_powder(), "A wall blocks sleep powder even on a rear approach.")

	raid._guard.position = Vector3(3.72, 0.018, 3.57)
	raid.scout.position = Vector3(3.34, 0.018, 3.57)
	raid._patrol_pause = 8.0
	raid._heading = Vector2.RIGHT
	raid._guard_heading = Vector2.LEFT
	_expect(not raid._can_use_powder(), "The powder action is unavailable from the front.")
	raid._guard_heading = Vector2.UP
	_expect(not raid._can_use_powder(), "The powder action is unavailable from the side.")
	raid._guard_heading = Vector2.RIGHT
	raid.scout.position.y += 0.45
	_expect(not raid._can_use_powder(), "The powder action requires the same floor level.")
	raid.scout.position.y -= 0.45
	raid.scout.position.x -= 0.20
	_expect(not raid._can_use_powder(), "The powder action is close-range.")
	raid.scout.position.x += 0.20
	raid._update_view(1.0, false, DT)
	var button := raid.controls._action_ids.find(powder)
	if not _expect(button >= 0 and raid.controls._action_ids.has("loot-0"),
			"Sleep powder and nearby loot are separate actions on the right."):
		return

	raid.controls._action_buttons[button].pressed.emit()
	await physics_frame
	raid.step(DT, Vector2.LEFT)
	_expect(raid._powder_charges == 1 and is_zero_approx(raid._guard_down)
		and not raid.controls._action_ids.has(powder),
		"Looking away cancels a queued powder use without spending it.")
	raid._heading = Vector2.RIGHT
	raid._attack.start(CottageRaid.GuardAttack.Kind.STOMP, raid.scout.position + Vector3.FORWARD * 0.6)
	raid._warning.show()
	raid._last_seen = Vector2(raid.scout.position.x, raid.scout.position.z - 0.6)
	raid._update_view(1.0, false, DT)
	button = raid.controls._action_ids.find(powder)
	if not _expect(button >= 0, "A valid rear approach offers powder during the guard's windup."):
		return
	raid.controls._action_buttons[button].pressed.emit()
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._powder_charges == 0 and raid._guard_down == CottageRaid.KitchenRaid.POWDER_KNOCKOUT_TIME
		and raid._attack.kind == CottageRaid.GuardAttack.Kind.NONE and not raid._warning.visible
		and raid._last_seen == Vector2.INF and not raid._guard_sees_scout()
		and not raid.controls._action_ids.has(powder), "Powder spends once and ends the human's pursuit and windup.")
	var asleep_at := raid._guard.position
	raid._hear_clatter(asleep_at + Vector3.RIGHT)
	for frame in 22:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	if not _expect(is_instance_valid(raid._guard._powder_cloud), "Powder creates the guard's cloud animation."):
		return
	_expect(raid._guard._powder_cloud.visible and raid._guard.sprite.frame > 0
		and raid._heard_at == Vector2.INF and raid._guard.position == asleep_at
		and not raid._senses.footstep_notification(raid.scout.position, asleep_at),
		"The human slumps quietly and ignores sounds during the knockout.")
	for frame in 39:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	_expect(not raid._guard._powder_cloud.visible and raid._guard.sprite.frame == 3 and raid._guard_down > 0.0,
		"The cloud disperses while the human stays slumped.")

	raid.scout.position = raid._ground(raid.layout.exit)
	for frame in 270:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	_expect(is_zero_approx(raid._guard_down) and raid._guard.position.distance_to(asleep_at) > 0.2
		and not raid.captured, "The human wakes and moves back toward his patrol.")
	raid.scout.position = raid._guard.position - Vector3.RIGHT * 0.32
	raid._heading = Vector2.RIGHT
	raid._guard_heading = Vector2.RIGHT
	_expect(not raid._can_use_powder(), "Spent powder stays unavailable after recovery.")
	raid.controls.retry_requested.emit()
	_expect(raid._powder_charges == 1 and is_zero_approx(raid._guard_down)
		and not raid._guard._powder_cloud.visible, "Retry restores the charge and clears the knockout.")


func _check_quilt_layout() -> void:
	var code: String = raid.layout.code
	if not _expect(is_instance_valid(raid._quilt), "A fitted quilt exists in " + code):
		return
	var drop := Vector2(raid._quilt_drop.x, raid._quilt_drop.z)
	var pull := Vector2(raid._quilt_pull.x, raid._quilt_pull.z)
	var exit := Vector2(raid.layout.exit[0], raid.layout.exit[1])
	_expect(raid.patrol.points.has(drop) and not raid.patrol.route_between(exit, pull).is_empty(),
		"The human crosses the marked spot and the scout can reach the pull ring in " + code)
	_expect(raid._clear_sight(raid._quilt_pull + Vector3.UP * 0.083, raid._quilt_drop + Vector3.UP * 0.10),
		"The scout has a clear view of the human beneath the quilt in " + code)
	_expect(raid._quilt.to_global(raid.KitchenSet.QUILT_PULL).is_equal_approx(raid._quilt_pull),
		"The fitted pull ring coincides with its interaction point in " + code)


func _quilt_trap(index: int) -> void:
	raid.show_layout(index)
	await physics_frame
	await physics_frame
	var id := "drop-quilt"
	var drop := Vector2(raid._quilt_drop.x, raid._quilt_drop.z)
	var waypoint := raid.patrol.points.find(drop)
	if not _expect(waypoint > 0, "The selected quilt has an approach along the patrol."):
		return
	raid.scout.position = raid._quilt_pull
	raid._heading = Vector2(drop.x - raid.scout.position.x, drop.y - raid.scout.position.z).normalized()
	var start_index := maxi(0, waypoint - 3)
	var start := raid.patrol.points[start_index]
	raid._guard.position = Vector3(start.x, 0.018, start.y)
	raid._patrol_index = start_index + 1
	raid._patrol_pause = 0.0
	raid._update_view(1.0, false, DT)
	_expect(not raid.controls._action_ids.has(id), "The player waits until the human approaches the drop zone.")
	for frame in 140:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if raid.controls._action_ids.has(id):
			break
	var button := raid.controls._action_ids.find(id)
	if not _expect(button >= 0, "A passing human makes Drop quilt appear in " + raid.layout.code):
		return
	raid.controls._action_buttons[button].pressed.emit()
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	if not _expect(raid._knockout == raid.KitchenRaid.Knockout.QUILT and raid._powder_charges == 1,
			"The quilt knocks out the human without spending sleep powder."):
		return
	_expect(not raid._quilt.hanging_quilt.visible and raid._quilt.fallen_quilt.visible
		and not raid.controls._action_ids.has(id), "The quilt falls and its contextual action clears.")
	var high := raid._quilt.fallen_quilt.position.y
	for frame in 58:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	_expect(raid._guard_down > 0.0 and high - raid._quilt.fallen_quilt.position.y > 0.8
		and is_equal_approx(raid._quilt.fallen_quilt.rotation.x, -PI * 0.5),
		"The quilt lands flat while the human stays knocked out.")
	raid.scout.position = raid._ground(raid.layout.exit)
	var asleep_at := raid._guard.position
	for frame in 364:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
	_expect(raid._knockout == raid.KitchenRaid.Knockout.NONE and raid._guard.position.distance_to(asleep_at) > 0.15
		and not raid._quilt.hanging_quilt.visible and not raid.captured,
		"The human recovers and the quilt remains spent.")
	var previous_pull := raid._quilt_pull
	raid.controls.retry_requested.emit()
	_expect(raid._quilt.hanging_quilt.visible and not raid._quilt.fallen_quilt.visible
		and raid._quilt_pull == previous_pull, "Retry restores the same rig and pull position.")


func _check_loot_art() -> void:
	var names := ["apple", "spoon", "button", "cloth", "sugar"]
	var footprints := [Vector2(2, 2), Vector2(1, 3), Vector2.ONE, Vector2(2, 1), Vector2.ONE]
	for index in raid.layout.items.size():
		var type := int(raid.layout.items[index][2])
		var marker := raid.loot_markers[index]
		if not _expect(marker.mesh is QuadMesh, "Every generated loot marker uses a sprite quad."):
			continue
		var filename := "res://art/loot/%s.png" % names[type]
		var material := marker.material_override as StandardMaterial3D
		_expect(material.albedo_texture.resource_path == filename,
			"The item uses its baked Sprite Rig art in " + raid.layout.code)
		_expect(marker.mesh.size.is_equal_approx(footprints[type] * CottageRaid.LOOT_CELL_SIZE),
			"The item frame matches its backpack proportions in " + raid.layout.code)


func _visible_loot_pickup() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid.scout.position = raid._ground(raid.layout.items[0]) + Vector3.BACK * 0.16
	raid._heading = Vector2.DOWN
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(not raid.loot_markers[0].visible and not raid.controls._action_ids.has("loot-0"),
		"An item behind the scout has no visible sprite or pickup action.")
	raid._heading = Vector2.UP
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	var button := raid.controls._action_ids.find("loot-0")
	if not _expect(button >= 0 and raid.loot_markers[0].visible
			and raid.controls._action_labels[button] == "Take apple", "A seen item offers its named action."):
		return
	raid.controls._action_buttons[button].pressed.emit()
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid.carried == 1 and not raid.loot_markers[0].visible and not raid.controls._action_ids.has("loot-0"),
		"Picking up the item removes its sprite and action once.")
	_confirm_unsaved_retry()
	_expect(raid.carried == 0 and raid.loot_markers[0].mesh is QuadMesh,
		"Retry restores the item with the same art.")


func _backpack_capacity() -> void:
	var model := CottageRaid.RaidBackpack.new()
	_expect(model.add_item(0, Vector2i(2, 2)) and model.add_item(1, Vector2i(1, 3))
		and model.placements[0] == Rect2i(0, 0, 2, 2) and model.placements[1] == Rect2i(2, 0, 1, 3)
		and not model.add_item(1, Vector2i.ONE) and model.used_cells() == 7,
		"An apple and a spoon occupy distinct rectangles and cannot be added twice.")

	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid._guard_resting = true
	for index in [0, 2, 3, 4]:
		await _try_pickup(index)
	_expect(raid.carried == 4 and raid._backpack.used_cells() == 8,
		"The backpack stores four loot items in eight occupied cells.")
	await _try_pickup(1)
	_expect(raid.carried == 4 and raid._backpack.used_cells() == 8 and raid.loot_markers[1].visible
		and raid.controls._message.text == "No space for that shape",
		"The spoon stays in the cottage if the free cells cannot hold its shape.")

	var backpack_button := raid.controls._action_ids.find("backpack")
	if not _expect(backpack_button >= 0, "The backpack is available through the common controls."):
		return
	var key := InputEventKey.new()
	key.physical_keycode = KEY_1 + backpack_button
	key.pressed = true
	root.push_input(key, true)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._backpack_panel.visible, "A numbered keyboard action opens the backpack.")
	raid._guard_resting = false
	raid._patrol_pause = 0.0
	var scout_at := raid.scout.position
	var guard_at := raid._guard.position
	for frame in 10:
		await physics_frame
		raid.step(DT, Vector2.DOWN)
	_expect(raid._backpack_panel.visible and raid.scout.position.distance_to(scout_at) > 0.1
		and raid._guard.position.distance_to(guard_at) > 0.03,
		"The scout and human keep moving with the backpack open.")
	backpack_button = raid.controls._action_ids.find("backpack")
	raid.controls._action_buttons[backpack_button].grab_focus()
	var confirm := InputEventJoypadButton.new()
	confirm.button_index = JOY_BUTTON_A
	confirm.pressed = true
	root.push_input(confirm, true)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(not raid._backpack_panel.visible, "Controller confirm closes the backpack.")

	_confirm_unsaved_retry()
	_expect(raid.carried == 0 and raid._backpack.used_cells() == 0 and not raid._backpack_panel.visible,
		"Retry empties and closes the backpack.")


func _try_pickup(index: int) -> void:
	_focus_loot(index)
	await _press_action("loot-%d" % index)


func _press_action(id: String) -> void:
	var button := raid.controls._action_ids.find(id)
	if not _expect(button >= 0, "The shared HUD offers " + id):
		return
	raid.controls._action_buttons[button].pressed.emit()
	await physics_frame
	raid.step(DT, Vector2.ZERO)


func _dropped_loot() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid._guard_resting = true
	await _try_pickup(0)
	await _try_pickup(1)
	var original := raid._loot_positions[1]
	var door := raid.kitchen.entrance
	raid.scout.position = door + Vector3(-0.62, 0.018, 0)
	raid._heading = Vector2.RIGHT
	raid._guard.position = door + Vector3(0.40, 0.018, 0)
	raid._guard_heading = Vector2.RIGHT
	await _press_action("backpack")
	await _press_action("next-packed-item")
	var drop_action := raid.controls._action_ids.find("drop-packed-1")
	if not _expect(drop_action >= 0 and raid.controls._action_labels[drop_action] == "Drop spoon",
			"The highlighted backpack item has its own named drop action."):
		return
	var drop_at := raid.scout.position
	await _press_action("drop-packed-1")
	var sound := Vector2(drop_at.x, drop_at.z)
	_expect(raid.carried == 1 and raid._backpack.used_cells() == 4 and raid._loot_positions[1] == drop_at
		and raid.loot_markers[1].visible and raid.controls._message.text == "Spoon clattered",
		"Dropping a spoon frees its cells and returns the same item at the scout's feet.")
	_expect(raid._heard_at == sound and not raid._guard_resting,
		"The human wakes and targets the dropped item's sound.")
	raid.controls.interact_requested.emit("drop-packed-1")
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid.carried == 1 and raid._backpack.placements.has(0),
		"A stale drop action cannot drop another item.")
	await _press_action("loot-1")
	_expect(raid.carried == 2 and raid._backpack.used_cells() == 7 and not raid.loot_markers[1].visible,
		"The dropped item can be collected again exactly once.")

	raid.scout.position = raid._ground(raid.layout.exit)
	var crossed := false
	for frame in 145:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if raid._guard.position.x < door.x - 0.04 and raid._heard_at == sound:
			crossed = true
			break
	_expect(crossed and not raid.captured, "The human follows the clatter through the kitchen doorway.")
	_confirm_unsaved_retry()
	_expect(raid.carried == 0 and raid._loot_positions[1] == original and raid._heard_at == Vector2.INF,
		"Retry puts the item back at its seeded location and clears the sound.")


func _move_packed_loot() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid._guard_resting = true
	for index in [0, 2, 3]:
		await _try_pickup(index)
	await _try_pickup(1)
	var original := raid._backpack.placements[3]
	_expect(not raid._backpack.move_item(3, Rect2i(0, 0, 2, 1))
		and not raid._backpack.move_item(3, Rect2i(3, 2, 2, 1))
		and not raid._backpack.move_item(3, Rect2i(0, 2, 1, 1))
		and raid._backpack.placements[3] == original, "Repacking rejects overlap, overflow, and footprint changes.")
	_expect(not raid._backpack.placements.has(1), "The cloth blocks the spoon's column before rearranging.")

	await _press_action("backpack")
	await _press_action("next-packed-item")
	await _press_action("next-packed-item")
	await _press_action("move-packed-3")
	var first := raid._backpack_panel.move_preview
	_expect(first == Rect2i(0, 2, 2, 1) and raid._backpack.placements[3] == original,
		"The first placement preview leaves the original footprint in place.")
	await _press_action("next-pack-slot")
	raid.controls.interact_requested.emit("place-packed-3-0-2")
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._backpack_panel.move_preview != first and raid._backpack.placements[3] == original,
		"A queued confirmation from the previous slot cannot affect the new preview.")

	var cancel := raid.controls._action_ids.find("cancel-pack-move")
	if not _expect(cancel >= 0, "The move can be canceled through the shared HUD."):
		return
	var tap := InputEventScreenTouch.new()
	tap.index = 7
	tap.pressed = true
	tap.position = raid.controls._action_buttons[cancel].get_global_rect().get_center()
	root.push_input(tap, true)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._backpack_panel.visible and not raid._backpack_panel.move_preview.has_area()
		and raid._backpack.placements[3] == original and is_zero_approx(raid._noise_notice),
		"A touch cancel keeps the item in place without a clatter.")

	await _press_action("move-packed-3")
	_send_pad_button(JOY_BUTTON_B)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._backpack_panel.visible and not raid._backpack_panel.move_preview.has_area()
		and raid._backpack.placements[3] == original and is_zero_approx(raid._noise_notice),
		"The controller back button cancels a move before closing the backpack.")

	await _press_action("move-packed-3")
	raid._guard_resting = false
	raid._patrol_pause = 0.0
	var guard_at := raid._guard.position
	var scout_at := raid.scout.position
	for frame in 8:
		await physics_frame
		raid.step(DT, Vector2.DOWN)
	_expect(raid._backpack_panel.move_preview == first and raid._guard.position.distance_to(guard_at) > 0.02
		and raid.scout.position.distance_to(scout_at) > 0.1, "Movement continues during manual placement.")
	var place := raid.controls._action_ids.find("place-packed-3-0-2")
	if not _expect(place >= 0, "The preview has a matching confirmation action."):
		return
	raid.controls._action_buttons[place].grab_focus()
	var confirm := InputEventJoypadButton.new()
	confirm.button_index = JOY_BUTTON_A
	confirm.pressed = true
	root.push_input(confirm, true)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._backpack.placements[3] == first and raid.carried == 3 and is_zero_approx(raid._noise_notice)
		and not raid._backpack_panel.move_preview.has_area(), "Controller confirm moves only the selected footprint.")
	await _try_pickup(1)
	_expect(raid._backpack.placements.get(1) == Rect2i(3, 0, 1, 3) and raid.carried == 4,
		"The spoon fits into the column freed up by moving the cloth.")
	await _press_action("move-packed-3")
	_confirm_unsaved_retry()
	_expect(raid.carried == 0 and not raid._backpack_panel.move_preview.has_area()
		and raid._pack_move_options.is_empty(), "Retry clears an in-progress placement.")


func _pointer_repack() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid._guard_resting = true
	for index in [0, 2, 3]:
		await _try_pickup(index)
	await _press_action("backpack")
	var pack := raid._backpack_panel
	var grid := pack._grid_area()
	var cell := grid.size.x / CottageRaid.RaidBackpack.SIZE.x
	var original := raid._backpack.placements[3]
	var start := grid.position + (Vector2(original.position) + Vector2.ONE * 0.5) * cell
	var blocked := grid.position + Vector2.ONE * cell * 0.5
	_mouse_pack_button(start, true)
	_mouse_pack_motion(blocked)
	raid._update_view(0.0, false, DT)
	_expect(raid.controls._message.text == "That slot is blocked", "Blocked cells explain why the item cannot fit.")
	_mouse_pack_button(blocked, false)
	_expect(raid._backpack.placements[3] == original and not pack.pointer_active(),
		"A mouse release over occupied cells leaves the original item in place.")
	var clear := grid.position + Vector2(0.5, 2.5) * cell
	_mouse_pack_button(start, true)
	_mouse_pack_motion(clear)
	_expect(pack._pointer_preview == Rect2i(0, 2, 2, 1) and raid._backpack.placements[3] == original,
		"The mouse preview identifies the new spot before it commits.")
	_mouse_pack_button(clear, false)
	_expect(raid._backpack.placements[3] == Rect2i(0, 2, 2, 1) and is_zero_approx(raid._noise_notice),
		"A valid mouse release relocates the cloth quietly.")

	var origin := Vector2(45, grid.end.y + 40)
	_pack_touch(2, origin, true)
	_pack_touch_drag(2, origin + Vector2(40, 0))
	var button := raid._backpack.placements[2]
	var touch_start := grid.position + (Vector2(button.position) + Vector2.ONE * 0.5) * cell
	_pack_touch(3, touch_start, true)
	var touch_target := grid.position + Vector2(3.55, 2.55) * cell
	_pack_touch_drag(3, touch_target)
	_expect(pack._pointer_preview == Rect2i(2, 1, 1, 1) and raid.controls.stick_finger == 2
		and raid.controls.movement.length() > 0.5, "A second finger previews a slot beside the active joystick.")
	var scout_at := raid.scout.position
	for frame in 6:
		await physics_frame
		raid.step(DT, raid.controls.movement)
	_expect(raid.scout.position.distance_to(scout_at) > 0.05 and pack.pointer_active(),
		"The scout moves while the second finger holds loot.")
	_pack_touch(3, touch_target, false)
	_expect(raid._backpack.placements[2] == Rect2i(2, 1, 1, 1) and raid.controls.stick_finger == 2,
		"Touch release commits only the item drag and keeps the joystick active.")
	_pack_touch(2, origin, false)

	var moved := grid.position + Vector2(0.5, 2.5) * cell
	_mouse_pack_button(moved, true)
	_mouse_pack_motion(grid.position + Vector2(1.5, 2.5) * cell)
	pack.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_expect(not pack.pointer_active() and raid._backpack.placements[3] == Rect2i(0, 2, 2, 1),
		"Focus loss cancels an active drag without moving the item.")
	_confirm_unsaved_retry()
	_expect(raid.carried == 0 and not pack.pointer_active(), "Retry clears the pack and drag state.")


func _mouse_pack_button(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)


func _mouse_pack_motion(position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _pack_touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)


func _pack_touch_drag(index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	root.push_input(event, true)


func _focus_loot(index: int) -> void:
	var point := raid._loot_positions[index]
	var approach := point + Vector3.BACK * 0.16
	if raid.kitchen.supports_raised(point) and not raid.kitchen.supports_raised(approach):
		approach = point
	raid.scout.position = approach
	raid._heading = Vector2.UP
	raid._update_view(1.0, false, DT)


func _drag_from_pickup() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid._guard_resting = true
	_focus_loot(0)
	var pack := raid._backpack_panel
	var grid := pack._grid_area()
	var cell := grid.size.x / CottageRaid.RaidBackpack.SIZE.x
	var source := raid.controls._pickup_button_rect(0)
	if not _expect(source.has_area(), "The apple action is available for a direct drag."):
		return
	_mouse_pack_button(source.get_center(), true)
	var apple_aim := grid.position + Vector2(3, 1) * cell
	_mouse_pack_motion(apple_aim)
	_expect(pack.visible and pack.pickup_index == 0 and pack._pointer_preview == Rect2i(2, 0, 2, 2)
		and raid.carried == 0, "Dragging a pickup opens the pack and previews the chosen cells.")
	_mouse_pack_button(apple_aim, false)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._backpack.placements.get(0) == Rect2i(2, 0, 2, 2) and not pack.visible,
		"A valid mouse release packs the apple into the chosen slot.")

	_focus_loot(2)
	source = raid.controls._pickup_button_rect(2)
	_pack_touch(4, source.get_center(), true)
	_pack_touch(4, source.get_center(), false)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._backpack.placements.get(2) == Rect2i(0, 0, 1, 1),
		"A tap still auto-packs without opening the grid.")

	_focus_loot(3)
	source = raid.controls._pickup_button_rect(3)
	var cloth_aim := grid.position + Vector2(3, 0.5) * cell
	_mouse_pack_button(source.get_center(), true)
	_mouse_pack_motion(cloth_aim)
	raid._update_view(0.0, false, DT)
	_expect(raid.controls._message.text == "Blocked slot · release will clatter",
		"The pickup warns before releasing on occupied cells.")
	_mouse_pack_button(cloth_aim, false)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid.carried == 2 and raid._loot_positions[3] == raid.scout.position
		and raid.controls._message.text == "Cloth clattered", "An occupied release drops the item with a clatter.")

	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid._guard_resting = true
	_focus_loot(1)
	var original := raid._loot_positions[1]
	var left := Vector2(48, grid.end.y + 35)
	_pack_touch(2, left, true)
	_pack_touch_drag(2, left + Vector2(38, 0))
	source = raid.controls._pickup_button_rect(1)
	_pack_touch(3, source.get_center(), true)
	var spoon_aim := grid.position + Vector2(1.55, 3.55) * cell
	_pack_touch_drag(3, spoon_aim)
	_expect(pack._pointer_preview == Rect2i(0, 0, 1, 3) and raid.controls.stick_finger == 2,
		"The second finger can preview floor loot while the joystick remains active.")
	_pack_touch(3, raid.controls._pickup_button_rect(1).get_center(), false)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid.carried == 0 and raid._loot_positions[1] == original and is_zero_approx(raid._noise_notice)
		and raid.controls.stick_finger == 2 and not pack.visible, "Returning to the pickup action cancels quietly.")
	source = raid.controls._pickup_button_rect(1)
	_pack_touch(3, source.get_center(), true)
	_pack_touch_drag(3, spoon_aim)
	_pack_touch(3, spoon_aim, false)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._backpack.placements.get(1) == Rect2i(0, 0, 1, 3) and raid.controls.stick_finger == 2,
		"A valid touch release packs the spoon and leaves the joystick active.")
	_pack_touch(2, left, false)

	_focus_loot(0)
	original = raid._loot_positions[0]
	source = raid.controls._pickup_button_rect(0)
	_mouse_pack_button(source.get_center(), true)
	_mouse_pack_motion(apple_aim)
	raid.scout.position += Vector3.BACK * 0.5
	_mouse_pack_button(apple_aim, false)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid.carried == 1 and raid._loot_positions[0] == original and not pack.visible,
		"Moving out of reach during the drag leaves the apple at its original spot.")


func _repeat_exit_unload() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	raid._guard_resting = true
	var exit := raid._ground(raid.layout.exit)
	_expect(not raid.controls._action_ids.has("unload") and not raid.controls._action_ids.has("exit"),
		"An empty scout at the entrance has no loot to unload or extract.")

	await _try_pickup(0)
	raid.controls.interact_requested.emit("unload")
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid.carried == 1 and raid._secured_loot.is_empty(), "A queued unload still needs a nearby exit.")
	_expect(raid.controls._message.text == "Bring loot to the green exit",
		"With loot in the pack, the objective guides the scout back to the exit.")
	raid.scout.position = exit
	raid._update_view(1.0, false, DT)
	await _press_action("backpack")
	var time := raid._age
	await _press_action("unload")
	_expect(raid._secured_loot.has(0) and raid._backpack.used_cells() == 0 and not raid._backpack_panel.visible
		and raid._backpack_panel.selected_item == -1, "Unloading frees the grid and clears the open pack selection.")
	_expect(raid._age > time and is_zero_approx(raid._noise_notice) and not raid.escaped
		and raid.controls._action_ids.has("exit"), "Unloading stays quiet and the player can keep scouting.")

	_focus_loot(0)
	_expect(not raid.loot_markers[0].visible and not raid.controls._action_ids.has("loot-0")
		and not raid.controls._action_ids.has("exit"), "Previously unloaded loot stays gone, and ending needs the exit.")
	await _try_pickup(1)
	_expect(raid.carried == 1 and raid._backpack.used_cells() == 3, "The next trip can fill the freed cells.")
	raid.scout.position = exit
	raid._update_view(1.0, false, DT)
	await _press_action("unload")
	raid.controls.interact_requested.emit("unload")
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid._secured_loot.size() == 2 and raid._secured_loot.has(1) and raid.carried == 0,
		"The deposit retains both items and ignores a duplicate unload.")
	await _press_action("exit")
	_expect(raid.controls._message.text == "Escaped with 2 items" and raid.escaped,
		"The end of the raid reports the total from both trips.")
	raid.controls.new_raid_requested.emit()
	_expect(raid._secured_loot.is_empty() and not raid.escaped, "New raid resets the deposit and outcome.")


func _raised_kitchen_route(index: int) -> void:
	raid.show_layout(index)
	await physics_frame
	await physics_frame
	raid._guard_resting = true
	raid._guard.position = Vector3(-5, 0.018, -5)
	await _try_pickup(0)
	var kitchen := raid.kitchen
	var sugar := raid._loot_positions[SUGAR_INDEX]
	var sugar_on_table := kitchen.fitted_area(CottageRaid.KitchenSet.TABLE).has_point(Vector2(sugar.x, sugar.z))
	var chair := kitchen.climbs[0]
	_expect(is_equal_approx(sugar.y, CottageRaid.KitchenSet.WORKTOP) and kitchen.supports_raised(sugar),
		"The sugar starts on a supported worktop in " + raid.layout.code)
	raid.scout.position = Vector3(sugar.x, chair.from.y, sugar.z)
	raid._update_view(1.0, false, DT)
	_expect(not raid.controls._action_ids.has("loot-%d" % SUGAR_INDEX),
		"The floor directly below the sugar offers no pickup action.")
	raid.scout.position = chair.from
	raid._update_view(1.0, false, DT)
	_expect(raid.controls._message.text == "Move toward the climb", "The rungs have a climb hint.")
	if not _expect(await _climb_fitted_link(0, false), "Climb to the fitted chair in " + raid.layout.code):
		return
	if not _expect(await _climb_fitted_link(1, false), "Climb along the fitted cloth in " + raid.layout.code):
		return
	if sugar_on_table:
		await _take_raised_sugar(sugar)
	for x in [9.65, 10.28, 11.09, 11.33]:
		var point := kitchen.fitted_point(Vector3(x, CottageRaid.KitchenSet.WORKTOP, 5.47))
		if not _expect(await _walk_to(point), "Stay supported across the worktop seams in " + raid.layout.code):
			return
	var counter := raid.scout.position
	if not sugar_on_table:
		await _take_raised_sugar(sugar)
		if not _expect(await _walk_to(counter), "Walk back from the sugar to the central counter."):
			return
	counter = raid.scout.position
	raid._guard.position = Vector3(counter.x, 0.018, counter.z + 0.31)
	_expect(not raid._guard_attack_clear(), "Floor attacks cannot reach the raised scout.")
	raid._guard.position = Vector3(-5, 0.018, -5)
	await _press_action("backpack")
	await _press_action("drop-packed-0")
	_expect(raid._loot_positions[0].is_equal_approx(counter) and not raid._backpack.placements.has(0),
		"Dropped loot stays on the counter at the scout's height.")
	await _press_action("loot-0")
	_expect(raid._backpack.placements.has(0), "The scout can recover loot at the same height.")

	var outward := Vector2.LEFT if kitchen.mirrored else Vector2.RIGHT
	for frame in 30:
		await physics_frame
		raid.step(DT, outward)
	_expect(kitchen.supports_raised(raid.scout.position), "Walking against an edge stays on the counter.")
	var towel := kitchen.climbs[2]
	if not _expect(await _walk_to(kitchen.fitted_point(Vector3(11.33, CottageRaid.KitchenSet.WORKTOP, 5.47))),
			"Return to the center of the counter."):
		return
	if not _expect(await _climb_fitted_link(2, true), "Descend the counter towel in " + raid.layout.code):
		return
	_expect(raid.scout.position.is_equal_approx(towel.from), "The towel returns to the generated floor height.")
	if index == 0:
		var aisle := kitchen.fitted_point(Vector3(11.33, towel.from.y, 7.05))
		var exit := raid._ground(raid.layout.exit)
		if _expect(await _walk_to(aisle) and await _follow_path(exit), "Carry the sugar to the exit on foot."):
			await _press_action("unload")
			_expect(raid._secured_loot.has(SUGAR_INDEX) and raid.carried == 0 and not raid.escaped,
				"The raised sugar is secured by unloading at the exit.")
	for link in [2, 1, 0]:
		raid.scout.position = kitchen.climbs[link].from if link == 2 else kitchen.climbs[link].to
		_expect(await _climb_fitted_link(link, link != 2),
			"Reverse direction works for climb %d in %s." % [link, raid.layout.code])
	raid.scout.position = chair.from
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	for frame in 8:
		await physics_frame
		raid.step(DT, chair.direction)
	_expect(raid._climb.active, "The final climb starts before Retry.")
	_confirm_unsaved_retry()
	_expect(not raid._climb.active and raid.scout.position.is_equal_approx(raid._ground(raid.layout.exit)),
		"Retry clears an active climb and places the scout at the exit.")
	_expect(raid._loot_positions[SUGAR_INDEX].is_equal_approx(sugar) and raid._loot_in_world(SUGAR_INDEX),
		"Retry restores the sugar to the same worktop.")


func _take_raised_sugar(target: Vector3) -> void:
	if not _expect(await _walk_to(target), "Reach the seeded sugar on foot in " + raid.layout.code):
		return
	_expect(raid.loot_markers[SUGAR_INDEX].visible, "The sugar becomes visible on the worktop.")
	await _press_action("loot-%d" % SUGAR_INDEX)
	_expect(raid._backpack.placements.has(SUGAR_INDEX) and not raid.loot_markers[SUGAR_INDEX].visible,
		"The raised sugar fills a backpack slot and leaves the worktop.")


func _climb_fitted_link(index: int, reverse: bool) -> bool:
	var link := raid.kitchen.climbs[index]
	var direction: Vector2 = -link.direction if reverse else link.direction
	var target: Vector3 = link.from if reverse else link.to
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	for frame in 56:
		await physics_frame
		raid.step(DT, direction)
		if raid._climb.active:
			break
	if not raid._climb.active:
		return false
	for frame in 100:
		await physics_frame
		raid.step(DT, Vector2.ZERO)
		if not raid._climb.active:
			return raid.scout.position.is_equal_approx(target)
	return false


func _controller_round_trip() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	var exit := raid._ground(raid.layout.exit)
	if not _expect(await _follow_path(raid._loot_positions[1], true), "The left stick reaches the kitchen spoon."):
		return
	if not _expect(await _press_with_controller("loot-1") and raid.carried == 1, "The controller picks up the spoon."):
		return
	var backpack_button := raid.controls._action_ids.find("backpack")
	if not _expect(backpack_button >= 0 and raid.controls._action_buttons[backpack_button].text.begins_with("Y / △"),
		"The closed backpack shows the controller shortcut."):
		return
	_send_pad_button(JOY_BUTTON_Y)
	await physics_frame
	raid._physics_process(DT)
	backpack_button = raid.controls._action_ids.find("backpack")
	_expect(raid._backpack_panel.visible and backpack_button >= 0
		and raid.controls._action_buttons[backpack_button].text.begins_with("B / ○"),
		"Y opens the backpack and its contextual label shows B to close.")
	_send_pad_button(JOY_BUTTON_B)
	await physics_frame
	raid._physics_process(DT)
	_expect(not raid._backpack_panel.visible and raid.carried == 1 and is_zero_approx(raid._noise_notice),
		"B closes the backpack without dropping the spoon.")
	if not _expect(await _follow_path(exit, true), "The left stick returns to the green exit."):
		return
	if not _expect(await _press_with_controller("unload") and raid._secured_loot.has(1) and raid.carried == 0,
			"The controller unloads the spoon."):
		return
	_send_pad_button(JOY_BUTTON_A)
	await physics_frame
	raid._physics_process(DT)
	var exit_index := raid.controls._action_ids.find("exit")
	if not _expect(not raid.escaped and exit_index >= 0, "A fresh A press after unloading does not end the raid."):
		return
	_expect(raid.controls._action_buttons[exit_index].has_focus(), "A highlights End raid before activating it.")
	_send_pad_button(JOY_BUTTON_A)
	await physics_frame
	raid._physics_process(DT)
	_expect(raid.escaped and raid._secured_loot.has(1), "The next deliberate A press completes the raid.")


func _set_raid_stick(direction: Vector2) -> void:
	var axis_x := InputEventJoypadMotion.new()
	axis_x.axis = JOY_AXIS_LEFT_X
	axis_x.axis_value = direction.x
	Input.parse_input_event(axis_x)
	var axis_y := InputEventJoypadMotion.new()
	axis_y.axis = JOY_AXIS_LEFT_Y
	axis_y.axis_value = direction.y
	Input.parse_input_event(axis_y)
	Input.flush_buffered_events()


func _press_with_controller(id: String) -> bool:
	var index := raid.controls._action_ids.find(id)
	if index < 0:
		return false
	var target := raid.controls._action_buttons[index]
	for attempt in raid.controls._controls_in_order().size():
		if target.has_focus():
			break
		_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	if not target.has_focus():
		return false
	_send_pad_button(JOY_BUTTON_A)
	await physics_frame
	raid._physics_process(DT)
	return true


func _controller_disconnect() -> void:
	raid.show_layout(0)
	raid.set_physics_process(true)
	var menu := raid._pause_menu
	var stick := InputEventJoypadMotion.new()
	stick.device = 2
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.8
	root.push_input(stick, true)
	Input.joy_connection_changed.emit(3, false)
	_expect(not paused, "Disconnecting an unused controller leaves the raid running.")

	var age := raid._age
	Input.joy_connection_changed.emit(2, false)
	_expect(paused and menu._resume.has_focus() and menu._controller_notice.visible,
		"Losing the active stick pauses with an explanation.")
	await physics_frame
	await physics_frame
	_expect(is_equal_approx(raid._age, age), "The raid freezes after a controller disconnect.")
	Input.joy_connection_changed.emit(2, true)
	_expect(paused, "Reconnecting the controller leaves Resume up to the player.")
	_send_pad_button(JOY_BUTTON_A, 2)
	_expect(not paused, "A reconnected controller can resume the raid.")
	root.push_input(stick, true)
	Input.joy_connection_changed.emit(2, false)
	_expect(paused, "Movement on a reused controller ID counts as fresh input.")
	_menu_key(KEY_ENTER)
	_expect(not paused, "The keyboard can resume after the controller disconnects.")

	_send_pad_button(JOY_BUTTON_DPAD_DOWN, 2)
	_menu_key(KEY_F8)
	Input.joy_connection_changed.emit(2, false)
	_expect(not paused, "A controller disconnect leaves keyboard play uninterrupted.")

	_send_pad_button(JOY_BUTTON_START, 2)
	menu.request_quit()
	var quit_detail: String = menu._detail.text
	Input.joy_connection_changed.emit(2, false)
	_expect(paused and menu._confirming and menu._resume.has_focus()
		and menu._controller_notice.visible and menu._detail.text == quit_detail,
		"A disconnect explains the lost input without replacing the quit warning.")
	_pause_key()
	_expect(paused and menu._controller_notice.visible, "Cancel keeps the controller warning in Pause.")
	_pause_key()
	_expect(not paused and not menu._controller_notice.visible, "Resume clears the controller warning.")
	raid.set_physics_process(false)


func _pause_on_focus_loss() -> void:
	raid.show_layout(0)
	raid.set_physics_process(true)
	var menu := raid._pause_menu
	var age := raid._age
	raid._requested = "backpack"
	root.focus_exited.emit()
	_expect(paused and menu._resume.has_focus() and menu._detail.visible
		and menu._detail.text.begins_with("Game window inactive."), "Switching away opens a focused pause menu.")
	await physics_frame
	await physics_frame
	_expect(is_equal_approx(raid._age, age) and raid._requested.is_empty(),
		"An unfocused raid freezes and clears pending interactions.")
	root.focus_entered.emit()
	_expect(paused, "Returning to the window leaves the raid paused.")
	_menu_key(KEY_ENTER)
	await physics_frame
	await physics_frame
	_expect(not paused and raid._age > age, "Resume continues the raid after focus returns.")
	raid.set_physics_process(false)

	root.close_requested.emit()
	root.focus_exited.emit()
	_expect(paused and menu._confirming, "Losing focus preserves the quit confirmation.")
	_pause_key()
	_pause_key()
	raid.escaped = true
	root.focus_exited.emit()
	_expect(not paused, "Losing focus leaves the completed raid result visible.")


func _check_pause_stick() -> void:
	raid.show_layout(0)
	var menu := raid._pause_menu
	_send_menu_stick(0.8)
	_send_pad_button(JOY_BUTTON_START, 4)
	_send_menu_stick(0.9)
	_expect(paused and menu._resume.has_focus(), "A stick held while opening Pause leaves Resume focused.")
	_send_menu_stick(0.0)
	_send_menu_stick(0.30)
	_expect(menu._resume.has_focus(), "A small stick movement does not change focus.")

	_send_menu_stick(0.8)
	if menu._display_mode != null:
		_expect(menu._display_mode.has_focus(), "The left stick reaches the display setting.")
		_send_menu_stick(0.4)
		_send_menu_stick(0.95)
		_expect(menu._display_mode.has_focus(), "Holding the stick does not scroll through more choices.")
		_send_menu_stick(0.0)
		_send_menu_stick(0.8)
	_expect(menu._audio_mute.has_focus(), "The left stick reaches the sound setting.")
	_send_menu_stick(0.0)
	_send_menu_stick(0.8)
	_expect(menu._quit.has_focus() and not menu._confirming, "A new stick tilt highlights Quit.")
	_send_pad_button(JOY_BUTTON_A, 4)
	_send_menu_stick(0.95)
	_expect(menu._confirming and menu._resume.has_focus(), "A held tilt cannot skip Cancel in the confirmation.")
	_send_menu_stick(0.0)
	_send_menu_stick(0.8)
	_expect(menu._quit.has_focus(), "A fresh tilt reaches the confirmation button.")
	_send_menu_stick(0.0)
	_send_pad_button(JOY_BUTTON_B, 4)
	_send_pad_button(JOY_BUTTON_B, 4)
	_expect(not paused, "Controller B returns to the raid from the confirmation.")


func _send_menu_stick(strength: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 4
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = strength
	root.push_input(event, true)


func _check_held_movement_on_resume() -> void:
	raid.show_layout(0)
	await physics_frame
	await physics_frame
	_send_pad_button(JOY_BUTTON_START)
	_set_raid_stick(Vector2(0.0, 0.85))
	_set_raid_stick(Vector2(0.0, -0.85))
	_expect(raid._pause_menu._resume.has_focus(), "The stick navigates back to Resume.")
	var start := raid.scout.position
	_send_pad_button(JOY_BUTTON_A)
	raid._physics_process(DT)
	_expect(not paused and raid.scout.position.is_equal_approx(start), "A held stick cannot move the scout on Resume.")
	_set_raid_stick(Vector2.ZERO)
	raid._physics_process(DT)
	_set_raid_stick(Vector2(0.0, -0.85))
	raid._physics_process(DT)
	_expect(not raid.scout.position.is_equal_approx(start), "A new tilt moves the scout after returning to neutral.")
	_set_raid_stick(Vector2.ZERO)


func _check_pause_input_switch() -> void:
	var controls := raid.controls
	_pause_key()
	_send_pad_button(JOY_BUTTON_A)
	_expect(not paused and controls.input_mode == CottageRaid.RaidControls.InputMode.CONTROLLER
		and controls._controls_hint.text.contains("Left stick"),
		"Resuming with the controller updates the HUD without a second raid input.")
	_send_pad_button(JOY_BUTTON_START)
	_pause_key()
	_expect(not paused and controls.input_mode == CottageRaid.RaidControls.InputMode.KEYBOARD_MOUSE
		and controls._controls_hint.text.contains("WASD"),
		"Resuming with the keyboard restores the keyboard HUD immediately.")


func _pause_and_quit() -> void:
	raid.show_layout(0)
	var menu := raid._pause_menu
	raid.set_physics_process(true)
	var age := raid._age
	_pause_key()
	_expect(paused and menu.visible and menu._resume.has_focus() and not menu._detail.visible,
		"Escape opens a focused pause menu without a disconnect notice.")
	await physics_frame
	await physics_frame
	_expect(is_equal_approx(raid._age, age), "The live raid stands still while paused.")
	_menu_key(KEY_UP)
	_expect(menu._quit.has_focus(), "Up wraps from Resume to Quit.")
	_menu_key(KEY_DOWN)
	_expect(menu._resume.has_focus(), "Down wraps from Quit to Resume.")
	_menu_key(KEY_TAB, true)
	_expect(menu._quit.has_focus(), "Shift+Tab wraps to the last visible option.")
	_menu_key(KEY_TAB)
	_menu_key(KEY_RIGHT)
	_expect(menu._resume.has_focus(), "Tab wraps to Resume and Right keeps that focus.")
	_menu_key(KEY_DOWN)
	if menu._display_mode != null:
		_expect(menu._display_mode.has_focus(), "The down arrow reaches the display setting.")
		_menu_key(KEY_DOWN)
	_expect(menu._audio_mute.has_focus(), "The down arrow reaches the sound setting.")
	var initial_mute := AudioServer.is_bus_mute(0)
	_menu_key(KEY_ENTER)
	_expect(paused and menu._audio_mute.has_focus() and AudioServer.is_bus_mute(0) != initial_mute,
		"Enter toggles the game audio and keeps Pause focused.")
	_menu_key(KEY_ENTER)
	_expect(AudioServer.is_bus_mute(0) == initial_mute, "Toggling the sound again restores the original setting.")
	_menu_key(KEY_DOWN)
	_expect(menu._quit.has_focus(), "The down arrow reaches Quit to desktop.")
	_menu_key(KEY_ENTER)
	_expect(menu._confirming and menu._resume.has_focus(), "Enter opens confirmation with Cancel focused.")
	_expect(menu._detail.text.contains("green exit"), "An active raid explains where to save before quitting.")
	_menu_key(KEY_UP)
	_expect(menu._quit.has_focus(), "Quit confirmation wraps from Cancel to Quit.")
	_menu_key(KEY_TAB)
	_expect(menu._resume.has_focus(), "Tab from Quit returns to Cancel and skips hidden settings.")
	_pause_key()
	_expect(not menu._confirming and paused, "Escape backs out of confirmation.")
	_pause_key()
	await physics_frame
	await physics_frame
	_expect(not paused and not menu.visible and raid._age > age, "Escape resumes the same raid.")
	raid.set_physics_process(false)

	_send_pad_button(JOY_BUTTON_START)
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	if menu._display_mode != null:
		_expect(menu._display_mode.has_focus() and not menu._display_mode.text.is_empty(),
			"Controller focus reaches the desktop display setting.")
		_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_expect(menu._audio_mute.has_focus(), "A controller can select the sound setting.")
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_expect(menu._quit.has_focus(), "A controller can select Quit to desktop.")
	_send_pad_button(JOY_BUTTON_A)
	_expect(paused and menu._confirming and menu._resume.has_focus(), "Quit asks for confirmation and focuses Cancel.")
	_expect((menu._display_mode == null or not menu._display_mode.visible) and not menu._audio_mute.visible,
		"The quit confirmation only offers Cancel and Quit.")
	_send_pad_button(JOY_BUTTON_B)
	_expect(paused and not menu._confirming, "Controller B cancels the quit confirmation.")
	_send_pad_button(JOY_BUTTON_B)
	_expect(not paused, "Controller B resumes from the pause menu.")

	var viewport := Rect2(Vector2.ZERO, raid.controls.size)
	var touch_button := raid.controls._pause.get_global_rect()
	_expect(viewport.encloses(touch_button), "The Pause button fits on screen.")
	_pack_touch(7, touch_button.get_center(), true)
	_pack_touch(7, touch_button.get_center(), false)
	_expect(paused and menu.visible, "The visible Pause button opens the menu on touch.")
	var tap := menu._resume.get_global_rect().get_center()
	_pack_touch(7, tap, true)
	_pack_touch(7, tap, false)
	_expect(not paused, "A touch on Resume closes the pause menu.")

	var requested: Array[bool] = []
	menu.quit_requested.disconnect(quit)
	menu.quit_requested.connect(func() -> void: requested.append(true))
	if OS.has_feature("pc"):
		_expect(not auto_accept_quit, "Desktop close requests use the raid confirmation.")
		root.close_requested.emit()
		_expect(paused and menu._confirming and menu._resume.has_focus(),
			"The window close request pauses with Cancel focused.")
		root.close_requested.emit()
		_expect(requested.is_empty() and menu._confirming, "Repeated window close requests leave the choice open.")
		_send_pad_button(JOY_BUTTON_B)
		_expect(paused and not menu._confirming, "Cancel returns from the window close prompt to Pause.")
		_send_pad_button(JOY_BUTTON_B)
		_expect(not paused, "Resume restores the raid after canceling a window close.")
	_send_pad_button(JOY_BUTTON_START)
	_send_pad_button(JOY_BUTTON_DPAD_UP)
	_send_pad_button(JOY_BUTTON_A)
	_expect(requested.is_empty(), "Selecting Quit once keeps the executable running.")
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_send_pad_button(JOY_BUTTON_A)
	_expect(requested == [true], "The confirmed Quit button requests a clean process exit.")
	_send_pad_button(JOY_BUTTON_B)
	_send_pad_button(JOY_BUTTON_B)
	_check_failed_save(requested)
	_check_failed_capture_clear(requested)
	_check_restart_confirmation()
	_check_unreadable_checkpoint_restart()


func _confirm_unsaved_retry() -> void:
	raid.controls.retry_requested.emit()
	var menu := raid._pause_menu
	_expect(paused and menu._resume.has_focus() and menu._detail.text == "You will lose the loot from this raid.",
		"Retry warns about discarding the current loot and focuses Cancel.")
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_send_pad_button(JOY_BUTTON_A)


func _check_restart_confirmation() -> void:
	var menu := raid._pause_menu
	var attempts: Array[bool] = []
	var restart := func() -> bool:
		attempts.append(true)
		return true
	menu.request_restart("Start new raid", restart, "Your saved checkpoint will be discarded.")
	_expect(paused and menu._resume.has_focus(), "Checkpoint restart defaults to Cancel.")
	_send_pad_button(JOY_BUTTON_A)
	_expect(not paused and attempts.is_empty(), "Cancel returns to the raid without restarting.")
	menu.request_restart("Retry raid", restart, "Your saved checkpoint will be discarded.")
	if OS.has_feature("pc"):
		root.close_requested.emit()
		_expect(menu._heading.text == "Quit the game?" and menu._resume.has_focus() and attempts.is_empty(),
			"A desktop close request replaces a restart confirmation without executing it.")
		_send_pad_button(JOY_BUTTON_B)
		_send_pad_button(JOY_BUTTON_B)
		menu.request_restart("Retry raid", restart, "Your saved checkpoint will be discarded.")
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_send_pad_button(JOY_BUTTON_A)
	_expect(not paused and attempts == [true], "Affirming a restart invokes it once and resumes play.")


func _check_failed_save(requested: Array[bool]) -> void:
	var menu := raid._pause_menu
	var save_results: Array[bool] = [false, true, false]
	menu.open()
	menu.save_checkpoint = func() -> bool: return save_results.pop_front()
	menu.request_quit()
	_expect(not menu._quit_without_saving.visible, "The normal save confirmation offers Save and quit.")
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_send_pad_button(JOY_BUTTON_A)
	_expect(paused and requested.size() == 1 and menu._quit.has_focus()
		and menu._quit.text == "Retry save" and menu._quit_without_saving.visible,
		"A failed save keeps the game open and focuses Retry save.")
	_menu_key(KEY_DOWN)
	_expect(menu._quit_without_saving.has_focus(), "The keyboard reaches the fallback after a failed save.")
	_menu_key(KEY_DOWN)
	_expect(menu._resume.has_focus(), "Down wraps from the fallback back to Cancel.")
	_menu_key(KEY_TAB, true)
	_menu_key(KEY_UP)
	_expect(menu._quit.has_focus(), "Reverse keyboard navigation returns to Retry save.")
	_send_pad_button(JOY_BUTTON_A)
	_expect(requested.size() == 2, "A successful retry requests a normal quit.")

	_send_pad_button(JOY_BUTTON_B)
	_expect(paused and not menu._quit_without_saving.visible, "Cancel clears the save failure choices.")
	menu.request_quit()
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_send_pad_button(JOY_BUTTON_A)
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_expect(menu._quit_without_saving.has_focus(), "A controller can reach Quit without saving after a failure.")
	_send_pad_button(JOY_BUTTON_A)
	_expect(requested.size() == 3 and save_results.is_empty(), "Quit without saving exits without another save attempt.")
	_send_pad_button(JOY_BUTTON_B)
	_send_pad_button(JOY_BUTTON_B)


func _check_failed_capture_clear(requested: Array[bool]) -> void:
	var menu := raid._pause_menu
	var initial_quits := requested.size()
	var clear_results: Array[bool] = [false, true, false]
	menu.open()
	menu.clear_checkpoint_on_quit = func() -> bool: return clear_results.pop_front()
	menu.request_quit()
	_expect(menu._resume.has_focus() and menu._quit.text == "Clear checkpoint and quit",
		"Quitting a captured raid asks to clear its pending checkpoint.")
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_send_pad_button(JOY_BUTTON_A)
	_expect(paused and requested.size() == initial_quits and menu._quit.has_focus()
		and menu._quit.text == "Retry clearing checkpoint" and menu._quit_without_saving.text == "Quit anyway"
		and menu._detail.text.contains("may return"), "A failed clear explains the stale save and focuses Retry.")
	_send_pad_button(JOY_BUTTON_A)
	_expect(requested.size() == initial_quits + 1, "A successful clear can quit.")
	_send_pad_button(JOY_BUTTON_B)
	menu.request_quit()
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_send_pad_button(JOY_BUTTON_A)
	_send_pad_button(JOY_BUTTON_DPAD_DOWN)
	_send_pad_button(JOY_BUTTON_A)
	_expect(requested.size() == initial_quits + 2 and clear_results.is_empty(),
		"Choosing Quit anyway exits without attempting another clear.")
	_send_pad_button(JOY_BUTTON_B)
	_send_pad_button(JOY_BUTTON_B)


func _check_unreadable_checkpoint_restart() -> void:
	var starting_code: String = raid.layout.code
	var menu := raid._pause_menu
	raid._checkpoint_unavailable = true
	raid.controls.new_raid_requested.emit()
	_expect(paused and menu._confirming and menu._resume.has_focus()
		and menu._detail.text.contains("unreadable checkpoint"), "New raid confirms before clearing an unreadable checkpoint.")
	_send_pad_button(JOY_BUTTON_A)
	_expect(not paused and raid._checkpoint_unavailable and raid.layout.code == starting_code,
		"Cancel preserves the unavailable checkpoint and current layout.")
	raid._checkpoint_unavailable = false


func _pause_key() -> void:
	_menu_key(KEY_ESCAPE)


func _menu_key(key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _send_pad_button(button: JoyButton, device := 0) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		failures += 1
		push_error(description)
	return condition
