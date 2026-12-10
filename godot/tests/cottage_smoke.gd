extends SceneTree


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
	print("Cottage preview passed: %d codes, %d footprints, two orientations, and deterministic reloads." %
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

	print("Cottage %s smoke check passed: %s solids, %s doorways." % [layout.code, layout.solids.size(), layout.doors.size()])
	return true


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
