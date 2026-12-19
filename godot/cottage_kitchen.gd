extends Node3D

const KitchenSet := preload("res://kitchen_set.gd")
const RaidClimb := preload("res://raid_climb.gd")
const FLOOR_HEIGHT := 0.018
const TEMPLATE_ROOM := Rect2(7, 3, 6, 5)
const TEMPLATE_PATROL := Vector3(8.82, 0, 6.82)

var kitchen_area: Rect2
var entrance: Vector3
var mirrored := false
var climbs: Array[Dictionary] = []


func furnish(layout: Dictionary) -> void:
	var main_id := -1
	var kitchen_id := -1
	for room: Dictionary in layout.rooms:
		match room.kind:
			"main":
				main_id = int(room.id)
			"kitchen":
				kitchen_id = int(room.id)
				kitchen_area = Rect2(room.x, room.y, room.w, room.h)

	for door: Dictionary in layout.doors:
		var joins_kitchen: bool = (door.a == main_id and door.b == kitchen_id) \
			or (door.a == kitchen_id and door.b == main_id)
		if joins_kitchen and door.v:
			entrance = Vector3(door.x, 0, door.y + 0.5)
			mirrored = is_equal_approx(entrance.x, kitchen_area.end.x)
			_build_fitted_furniture()
			_fit_climbs()
			return
	push_error("The cottage kitchen needs a doorway on either side of its room.")


func fitted_point(point: Vector3) -> Vector3:
	var offset := (Vector2(point.x, point.z) - TEMPLATE_ROOM.position) / TEMPLATE_ROOM.size
	if mirrored:
		offset.x = 1.0 - offset.x
	var floor_point := kitchen_area.position + offset * kitchen_area.size
	return Vector3(floor_point.x, point.y, floor_point.y)


func fitted_area(area: Rect2) -> Rect2:
	var first := fitted_point(Vector3(area.position.x, 0, area.position.y))
	var last := fitted_point(Vector3(area.end.x, 0, area.end.y))
	return Rect2(Vector2(first.x, first.z), Vector2(last.x - first.x, last.z - first.z)).abs()


func supports_raised(point: Vector3) -> bool:
	var offset := (Vector2(point.x, point.z) - kitchen_area.position) / kitchen_area.size
	if mirrored:
		offset.x = 1.0 - offset.x
	var template := TEMPLATE_ROOM.position + offset * TEMPLATE_ROOM.size
	return KitchenSet.supports_raised(Vector3(template.x, point.y, template.y))


func _fit_climbs() -> void:
	for link in RaidClimb.kitchen_links():
		var start := fitted_point(link.from)
		var finish := fitted_point(link.to)
		if is_zero_approx(start.y):
			start.y = FLOOR_HEIGHT
		var direction := Vector2(finish.x - start.x, finish.z - start.z).normalized()
		climbs.append({"from": start, "over": fitted_point(link.over), "to": finish, "direction": direction})


func patrol_position(point: Vector2) -> Vector2:
	if not kitchen_area.has_point(point):
		return point
	var lane := fitted_point(TEMPLATE_PATROL)
	return Vector2(lane.x, lane.z)


func _build_fitted_furniture() -> void:
	var furniture := KitchenSet.new()
	add_child(furniture)
	var table := fitted_area(KitchenSet.TABLE)
	var chair := fitted_area(KitchenSet.CHAIR)
	var counter := fitted_area(KitchenSet.COUNTER)
	var bridge := fitted_area(Rect2(KitchenSet.TABLE.end.x, KitchenSet.BOARD.position.y,
		KitchenSet.COUNTER.position.x - KitchenSet.TABLE.end.x, KitchenSet.BOARD.size.y))
	furniture._surface(table, KitchenSet.WORKTOP, 0.07, KitchenSet.LIGHT_OAK, 4)
	furniture._legs(table, KitchenSet.WORKTOP - 0.07, 0.105)
	furniture._surface(chair, KitchenSet.SEAT, 0.047, KitchenSet.LIGHT_OAK, 3)
	furniture._legs(chair, KitchenSet.SEAT - 0.047, 0.055)
	for z in [5.23, 5.66]:
		furniture.box(furniture, fitted_point(Vector3(7.99, 0.62, z)), Vector3(0.048, 0.43, 0.057), KitchenSet.OAK)
	for y in [0.14, 0.28, 0.68, 0.81]:
		furniture.box(furniture, fitted_point(Vector3(7.98, y, 5.445)),
			Vector3(0.056, 0.047, chair.size.y - 0.06), KitchenSet.LIGHT_OAK)

	furniture._block(counter.grow(-0.025), KitchenSet.WORKTOP - 0.068, KitchenSet.OAK)
	furniture._surface(counter, KitchenSet.WORKTOP, 0.068, KitchenSet.LIGHT_OAK, 3)
	var bridge_center := bridge.get_center()
	var bridge_height := KitchenSet.WORKTOP - 0.0145
	furniture.box(furniture, Vector3(bridge_center.x, bridge_height, bridge_center.y),
		Vector3(bridge.size.x, 0.029, bridge.size.y), Color("#e1b574"))
	# Overlap the supports with collision while keeping the painted boards flush.
	var bridge_support := fitted_area(KitchenSet.BOARD)
	var support_center := bridge_support.get_center()
	furniture._collider(Vector3(support_center.x, bridge_height, support_center.y),
		Vector3(bridge_support.size.x, 0.029, bridge_support.size.y), KitchenSet.SOLID)
	furniture._fabric(fitted_point(Vector3(8.39, KitchenSet.SEAT + 0.01, 5.45)),
		fitted_point(Vector3(8.73, KitchenSet.WORKTOP, 5.45)), 0.24, KitchenSet.CLOTH)
	furniture._fabric(fitted_point(Vector3(11.33, 0.11, 6.55)),
		fitted_point(Vector3(11.33, KitchenSet.WORKTOP, 6.29)), 0.29, Color("#8c9f69"))
	furniture._pot(fitted_point(Vector3(9.48, KitchenSet.WORKTOP, 5.03)), 0.096, 0.18, Color("#936449"))
	furniture._vessel(fitted_point(KitchenSet.MUG), 0.080, 0.109, KitchenSet.CERAMIC, 24, 0.011)
