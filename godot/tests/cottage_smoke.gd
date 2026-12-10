extends SceneTree

const KitchenSet := preload("res://kitchen_set.gd")
const CottageKitchen := preload("res://cottage_kitchen.gd")


func _initialize() -> void:
	call_deferred("_check_cottage")


func _check_cottage() -> void:
	if change_scene_to_file("res://cottage.tscn") != OK:
		_fail("The cottage scene failed to load.")
		return
	await scene_changed

	var cottage := current_scene as Node3D
	var initial: Dictionary = cottage.get("layout")
	if initial.get("code") != "682-100":
		_fail("Expected cottage map code 682-100.")
		return
	var picker: OptionButton = cottage.get_node("Overlay/Controls/Actions/MapCode")
	var roll: Button = cottage.get_node("Overlay/Controls/Actions/RollLayout")
	if picker.item_count < 5:
		_fail("Expected the baseline cottage and four exported variants.")
		return
	var kitchens_on_left := false
	var kitchens_on_right := false
	var footprints := {}
	for index in picker.item_count:
		picker.item_selected.emit(index)
		await physics_frame
		await physics_frame
		var layout: Dictionary = cottage.get("layout")
		if layout.code != picker.get_item_text(index) or picker.selected != index:
			_fail("Changing the selected code did not load the matching layout.")
			return
		if not _check_geometry(cottage, layout):
			return
		footprints[Vector2i(layout.width, layout.depth)] = true
		for room: Dictionary in layout.rooms:
			if room.kind == "kitchen":
				kitchens_on_left = kitchens_on_left or int(room.x) == 0
				kitchens_on_right = kitchens_on_right or int(room.x) > 0
	if footprints.size() < 3 or not kitchens_on_left or not kitchens_on_right:
		_fail("The preview should cover several footprints and both kitchen orientations.")
		return
	for attempt in 10:
		var previous := picker.selected
		roll.pressed.emit()
		if picker.selected == previous:
			_fail("Rolling again should switch to a different cottage.")
			return
	picker.item_selected.emit(0)
	await physics_frame
	await physics_frame
	if cottage.get("layout") != initial or not _check_geometry(cottage, initial):
		_fail("Revisiting a map code must restore its geometry.")
		return
	print("Cottage preview passed: %d codes, %d footprints, fitted furniture and clear routes, and deterministic reloads." %
		[picker.item_count, footprints.size()])
	quit()


func _check_geometry(cottage: Node3D, layout: Dictionary) -> bool:
	if cottage.get_node("Markers").get_child_count() != layout.items.size() + layout.patrol.size() + 1:
		_fail("Expected a marker for every loot item, patrol point, and the exit.")
		return false
	var bodies := cottage.get_node("Geometry").find_children("*", "StaticBody3D", true, false)
	if bodies.size() != layout.solids.size() + 1:
		_fail("Expected only the current layout's walls, baskets, and floor to have collision.")
		return false

	var space := cottage.get_world_3d().direct_space_state
	for solid: Array in layout.solids:
		var center := Vector3(solid[0], 0.2, solid[1])
		var ray := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 2.0, center)
		if space.intersect_ray(ray).is_empty():
			_fail("Missing collision at %s." % center)
			return false

	for door: Dictionary in layout.doors:
		# Map-generator door y is the ground-plane z coordinate.
		var center := Vector3(door.x, 0.3, door.y)
		var across := Vector3(0.49, 0, 0)
		if door.v:
			center.z += 0.5
		else:
			center.x += 0.5
			across = Vector3(0, 0, 0.49)
		var ray := PhysicsRayQueryParameters3D.create(center - across, center + across)
		if not space.intersect_ray(ray).is_empty():
			_fail("Blocked doorway at %s." % center)
			return false

	return _check_kitchen(cottage, layout, space)


func _check_kitchen(cottage: Node3D, layout: Dictionary, space: PhysicsDirectSpaceState3D) -> bool:
	var kitchen: CottageKitchen = cottage.get("kitchen")
	var kitchen_on_left := is_zero_approx(kitchen.kitchen_area.position.x)
	if kitchen.mirrored != kitchen_on_left:
		_fail("The fitted kitchen must face the adjoining main room.")
		return false
	for footprint in [KitchenSet.CHAIR, KitchenSet.TABLE, KitchenSet.BOARD, KitchenSet.COUNTER]:
		if not kitchen.kitchen_area.encloses(kitchen.fitted_area(footprint)):
			_fail("A fitted piece extends past the kitchen walls.")
			return false
	var supports := [
		Vector3(8.20, KitchenSet.SEAT, 5.44),
		Vector3(9.70, KitchenSet.WORKTOP, 5.47),
		Vector3(10.40, KitchenSet.WORKTOP, 5.47),
		Vector3(10.66, KitchenSet.WORKTOP, 5.47),
		Vector3(10.92, KitchenSet.WORKTOP, 5.47),
		Vector3(11.32, KitchenSet.WORKTOP, 5.47),
	]
	for point: Vector3 in supports:
		var at := kitchen.fitted_point(point)
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, at - Vector3.UP * 0.05)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not is_equal_approx(hit.position.y, at.y):
			_fail("Expected the fitted climb landing or bridge at %s." % at)
			return false

	for waypoint: Array in layout.patrol:
		var original := Vector2(waypoint[0], waypoint[1])
		if not kitchen.kitchen_area.has_point(original):
			continue
		var patrol := kitchen.patrol_position(original)
		var lane := Vector3(patrol.x, 0.28, patrol.y)
		var door := kitchen.entrance + Vector3.UP * lane.y
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(door, lane)).is_empty():
			_fail("Kitchen furniture blocks the route from the entry to the patrol point.")
			return false
	print("Cottage %s passed walls, doorways, and furniture fit." % layout.code)
	return true


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
