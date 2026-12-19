extends SceneTree

const KitchenSet := preload("res://kitchen_set.gd")
const CottageKitchen := preload("res://cottage_kitchen.gd")
const CottagePatrol := preload("res://cottage_patrol.gd")


func _initialize() -> void:
	call_deferred("_check_cottage")


func _check_cottage() -> void:
	if change_scene_to_file("res://cottage.tscn") != OK:
		_fail("The cottage scene failed to load.")
		return
	await scene_changed

	var cottage := current_scene as Node3D
	cottage.set_physics_process(false)
	var initial: Dictionary = cottage.get("layout")
	var patrol: CottagePatrol = cottage.get("patrol")
	var initial_route := patrol.points.duplicate()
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
	if cottage.get("layout") != initial or patrol.points != initial_route or not _check_geometry(cottage, initial):
		_fail("Revisiting a map code must restore its geometry and patrol.")
		return
	var guard: Node3D = cottage.get("_guard")
	var before := guard.position
	for frame in range(90):
		cottage.call("_physics_process", 1.0 / 60.0)
	if guard.position.distance_to(before) < 0.25:
		_fail("The guard should resume walking after the opening patrol pause.")
		return
	print("Cottage preview passed: %d codes, %d footprints, clear cross-room patrols, and deterministic reloads." %
		[picker.item_count, footprints.size()])
	quit()


func _check_geometry(cottage: Node3D, layout: Dictionary) -> bool:
	if cottage.get_node("Markers").get_child_count() != layout.items.size() + layout.patrol.size() + 2:
		_fail("Expected loot, patrol, and exit markers plus the patrol route.")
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

	return _check_kitchen(cottage, layout, space) and _check_patrol(cottage, layout, space)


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


func _check_patrol(cottage: Node3D, layout: Dictionary, space: PhysicsDirectSpaceState3D) -> bool:
	var patrol: CottagePatrol = cottage.get("patrol")
	if patrol.points.size() < 2 or not patrol.points[0].is_equal_approx(patrol.points[-1]) \
			or patrol.stops.size() != layout.patrol.size():
		_fail("The patrol should form a closed loop with one stop per waypoint.")
		return false
	var visited := {}
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.34, 1.66, 0.34)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = KitchenSet.BODY
	for index in range(1, patrol.points.size()):
		var previous := patrol.points[index - 1]
		var next := patrol.points[index]
		for point: Vector2 in [previous, previous.lerp(next, 0.5), next]:
			query.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, 0.88, point.y))
			if not space.intersect_shape(query, 1).is_empty():
				_fail("Guard-width patrol blocked in cottage %s at %s." % [layout.code, point])
				return false
		for room: Dictionary in layout.rooms:
			if Rect2(room.x, room.y, room.w, room.h).has_point(next):
				visited[room.id] = true
	if visited.size() != layout.rooms.size():
		_fail("The guard's route should visit every room.")
		return false
	print("Cottage %s passed the patrol clearance and room coverage checks." % layout.code)
	return true


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
