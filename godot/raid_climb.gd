extends RefCounted

const KitchenSet := preload("res://kitchen_set.gd")
const SPEED := 0.96
const REACH := 0.125
const HOLD_TIME := 0.115
const SURFACE_REACH := 0.055

var active: bool:
	get:
		return not _path.is_empty()
var heading := Vector2.ZERO
var _key := -1
var _blocked_link := -1
var _held := 0.0
var _path: Array[Vector3] = []
var _origin := Vector3.ZERO


static func kitchen_links() -> Array[Dictionary]:
	return [
		{"from": Vector3(7.79, 0, 5.445), "over": Vector3(7.91, 0.47, 5.445),
			"to": Vector3(8.14, KitchenSet.SEAT, 5.445), "direction": Vector2.RIGHT},
		{"from": Vector3(8.34, KitchenSet.SEAT, 5.445), "over": Vector3(8.66, 0.79, 5.445),
			"to": Vector3(8.87, KitchenSet.WORKTOP, 5.445), "direction": Vector2.RIGHT},
		{"from": Vector3(11.33, 0, 6.68), "over": Vector3(11.33, 0.79, 6.39),
			"to": Vector3(11.33, KitchenSet.WORKTOP, 6.15), "direction": Vector2.UP},
	]


static func near_on_surface(at: Vector3, point: Vector3, radius: float) -> bool:
	return absf(point.y - at.y) <= SURFACE_REACH \
		and Vector2(point.x - at.x, point.z - at.z).length_squared() <= radius * radius


func reset() -> void:
	_key = -1
	_blocked_link = -1
	_held = 0.0
	_path.clear()


func try_start(scout: CharacterBody3D, links: Array[Dictionary], input: Vector2, delta: float) -> bool:
	if input.length() < 0.32:
		reset()
		return false
	var desired := input.normalized()
	for index in links.size():
		var link := links[index]
		if index == _blocked_link:
			if not near_on_surface(scout.position, link.from, REACH + 0.05) \
					and not near_on_surface(scout.position, link.to, REACH + 0.05):
				_blocked_link = -1
			continue
		for reverse in [false, true]:
			var entry: Vector3 = link.to if reverse else link.from
			var direction: Vector2 = -link.direction if reverse else link.direction
			if not near_on_surface(scout.position, entry, REACH) or desired.dot(direction) < 0.62:
				continue
			var key := index * 2 + int(reverse)
			if _key != key:
				_key = key
				_held = 0.0
			_held += delta
			scout.velocity = Vector3.ZERO
			if _held >= HOLD_TIME:
				_origin = scout.position
				_path.assign([entry, link.over, link.from if reverse else link.to])
				_blocked_link = index
				heading = direction
			return true
	_key = -1
	_held = 0.0
	return false


func advance(scout: CharacterBody3D, delta: float) -> void:
	var goal: Vector3 = _path.front()
	var motion := scout.position.move_toward(goal, SPEED * delta) - scout.position
	if scout.test_move(scout.global_transform, motion):
		scout.position = _origin
		_path.clear()
		return
	scout.position += motion
	if scout.position.distance_squared_to(goal) < 0.000001:
		scout.position = goal
		_path.pop_front()