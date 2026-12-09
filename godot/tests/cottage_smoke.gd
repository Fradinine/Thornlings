extends SceneTree


func _initialize() -> void:
	call_deferred("_check_cottage")


func _check_cottage() -> void:
	if change_scene_to_file("res://cottage.tscn") != OK:
		_fail("The cottage scene failed to load.")
		return
	await scene_changed
	await physics_frame
	await physics_frame

	var cottage := current_scene as Node3D
	var layout: Dictionary = cottage.get("layout")
	if layout.get("code") != "682-100":
		_fail("Expected cottage map code 682-100.")
		return
	if cottage.get_node("Markers").get_child_count() != layout.items.size() + layout.patrol.size() + 1:
		_fail("Expected a marker for every loot item, patrol point, and the exit.")
		return

	var space := cottage.get_world_3d().direct_space_state
	for solid: Array in layout.solids:
		var center := Vector3(solid[0], 0.2, solid[1])
		var ray := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 2.0, center)
		if space.intersect_ray(ray).is_empty():
			_fail("Missing collision at %s." % center)
			return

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
			return

	print("Cottage %s smoke check passed: %s solids, %s doorways." % [layout.code, layout.solids.size(), layout.doors.size()])
	quit()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
