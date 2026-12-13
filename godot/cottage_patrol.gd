extends RefCounted

const KitchenSet := preload("res://kitchen_set.gd")
const CottageKitchen := preload("res://cottage_kitchen.gd")
const CELL_SIZE := 0.25
const GUARD_CLEARANCE := 0.18

var points := PackedVector2Array()
var stops := PackedInt32Array()
var _grid := AStarGrid2D.new()
var _rooms: Array[Rect2] = []


func build(layout: Dictionary, kitchen: CottageKitchen) -> bool:
	points.clear()
	stops.clear()
	_rooms.clear()
	for room: Dictionary in layout.rooms:
		_rooms.append(Rect2(room.x, room.y, room.w, room.h))
	var obstacles: Array[Rect2] = []
	for solid: Array in layout.solids:
		var size := Vector2(solid[2], solid[3])
		var center := Vector2(solid[0], solid[1])
		obstacles.append(Rect2(center - size * 0.5, size).grow(GUARD_CLEARANCE))
	for footprint: Rect2 in [KitchenSet.CHAIR, KitchenSet.TABLE, KitchenSet.BOARD, KitchenSet.COUNTER]:
		obstacles.append(kitchen.fitted_area(footprint).grow(GUARD_CLEARANCE))

	var dimensions := Vector2(layout.width, layout.depth)
	var bounds := Rect2(Vector2.ZERO, dimensions).grow(-GUARD_CLEARANCE)
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i(dimensions / CELL_SIZE))
	_grid.cell_size = Vector2.ONE * CELL_SIZE
	_grid.offset = Vector2.ONE * (CELL_SIZE * 0.5)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_grid.fill_solid_region(_grid.region, false)
	for x in _grid.region.size.x:
		for z in _grid.region.size.y:
			var cell := Vector2i(x, z)
			var center := _grid.get_point_position(cell)
			var blocked := not bounds.has_point(center)
			for obstacle in obstacles:
				if obstacle.has_point(center):
					blocked = true
					break
			_grid.set_point_solid(cell, blocked)

	var goals: Array[Vector2i] = []
	for waypoint: Array in layout.patrol:
		var point := kitchen.patrol_position(Vector2(waypoint[0], waypoint[1]))
		var goal := _nearest_open_cell(point)
		if not _grid.region.has_point(goal):
			return false
		goals.append(goal)
	if goals.size() < 2:
		return false

	var circuit := PackedVector2Array()
	var pauses := PackedInt32Array()
	for index in goals.size():
		var next := goals[(index + 1) % goals.size()]
		var leg := _grid.get_point_path(goals[index], next)
		if leg.is_empty():
			return false
		circuit.append_array(leg if circuit.is_empty() else leg.slice(1))
		pauses.append(circuit.size() - 1)
	points = circuit
	stops = pauses
	return points.size() > 1


func route_between(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start := _nearest_open_cell(from, true)
	var goal := _nearest_open_cell(to, true)
	if not _grid.region.has_point(start) or not _grid.region.has_point(goal):
		return PackedVector2Array()
	return _grid.get_point_path(start, goal)


func is_open_point(point: Vector2) -> bool:
	var cell := Vector2i((point / CELL_SIZE).floor())
	return _grid.region.has_point(cell) and not _grid.is_point_solid(cell)


func open_point_in(area: Rect2, preferred: Vector2, avoid: PackedVector2Array) -> Vector2:
	var closest := Vector2.INF
	var best_distance := INF
	for x in _grid.region.size.x:
		for z in _grid.region.size.y:
			var cell := Vector2i(x, z)
			if _grid.is_point_solid(cell):
				continue
			var point := _grid.get_point_position(cell)
			var distance := point.distance_squared_to(preferred)
			if distance >= best_distance or not area.has_point(point):
				continue
			var clear := true
			for reserved in avoid:
				if point.distance_squared_to(reserved) < 0.48 * 0.48:
					clear = false
					break
			if clear:
				closest = point
				best_distance = distance
	return closest


func _nearest_open_cell(point: Vector2, keep_room := false) -> Vector2i:
	var bounds := Rect2()
	if keep_room:
		for room in _rooms:
			if room.has_point(point):
				bounds = room
				break
	var best := INF
	var closest := Vector2i(-1, -1)
	for x in _grid.region.size.x:
		for z in _grid.region.size.y:
			var cell := Vector2i(x, z)
			if _grid.is_point_solid(cell):
				continue
			var center := _grid.get_point_position(cell)
			if bounds.has_area() and not bounds.has_point(center):
				continue
			var distance := point.distance_squared_to(center)
			if distance < best:
				closest = cell
				best = distance
	return closest
