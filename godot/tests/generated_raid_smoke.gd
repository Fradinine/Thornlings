extends SceneTree

const CottageRaid := preload("res://cottage_raid.gd")
const DT := 1.0 / 60.0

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
		await _loot_and_extract()
	await _hide_and_capture()
	await _pursue_through_door(0)
	await _pursue_through_door(3)
	if failures == 0:
		print("Generated raids passed: five kitchen round trips, retry, reroll, hiding, capture, and pursuit through both kitchen orientations.")
	quit(0 if failures == 0 else 1)


func _loot_and_extract() -> void:
	var code: String = raid.layout.code
	var exit := raid._ground(raid.layout.exit)
	var item_index := -1
	for index in raid.layout.items.size():
		var item: Array = raid.layout.items[index]
		if raid.kitchen.kitchen_area.has_point(Vector2(item[0], item[1])):
			item_index = index
			break
	if not _expect(item_index >= 0, "Expected a kitchen pickup in " + code):
		return
	var item := raid._ground(raid.layout.items[item_index])
	if not _expect(await _follow_path(item), "Scout must reach the kitchen pickup with the human active in " + code):
		return
	raid.controls.interact_requested.emit("loot-%d" % item_index)
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	if not _expect(raid.carried == 1, "Scout must collect the visible kitchen loot in " + code):
		return
	if not _expect(await _follow_path(exit), "Scout must return to the exit in " + code):
		return
	raid.controls.interact_requested.emit("exit")
	await physics_frame
	raid.step(DT, Vector2.ZERO)
	_expect(raid.escaped and not raid.captured, "Scout must extract in " + code)
	raid.controls.retry_requested.emit()
	_expect(raid.layout.code == code and raid.carried == 0 and raid.scout.position.is_equal_approx(exit),
		"Retry restores the same cottage and loot.")
	raid.controls.new_raid_requested.emit()
	_expect(raid.layout.code != code and raid.carried == 0, "New Raid chooses a different cottage.")
	print("Kitchen loot and retrace verified for ", code)


func _follow_path(target: Vector3) -> bool:
	var start := Vector2(raid.scout.position.x, raid.scout.position.z)
	var finish := Vector2(target.x, target.z)
	var points := raid.patrol._grid.get_point_path(
		raid.patrol._nearest_open_cell(start), raid.patrol._nearest_open_cell(finish))
	if points.is_empty():
		return false
	for point in points:
		if not await _walk_to(Vector3(point.x, target.y, point.y)):
			return false
	return await _walk_to(target)


func _walk_to(target: Vector3) -> bool:
	for frame in 72:
		var offset := target - raid.scout.position
		if offset.length() < 0.028:
			return true
		if raid.captured:
			break
		await physics_frame
		raid.step(DT, Vector2(offset.x, offset.z).normalized())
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


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		failures += 1
		push_error(description)
	return condition
