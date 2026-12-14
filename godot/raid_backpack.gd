extends RefCounted

const SIZE := Vector2i(4, 3)

var placements: Dictionary[int, Rect2i] = {}


func add_item(id: int, footprint: Vector2i) -> bool:
	if id < 0 or placements.has(id) or footprint.x <= 0 or footprint.y <= 0:
		return false
	var slots := _open_slots(footprint)
	if slots.is_empty():
		return false
	placements[id] = slots[0]
	return true


func can_add_at(id: int, slot: Rect2i) -> bool:
	return id >= 0 and not placements.has(id) and slot.has_area() \
		and Rect2i(Vector2i.ZERO, SIZE).encloses(slot) and _is_free(slot, -1)


func add_at(id: int, slot: Rect2i) -> bool:
	if not can_add_at(id, slot):
		return false
	placements[id] = slot
	return true


func move_options(id: int) -> Array[Rect2i]:
	if not placements.has(id):
		return []
	var current := placements[id]
	var slots := _open_slots(current.size, id)
	slots.erase(current)
	return slots


func can_move_item(id: int, destination: Rect2i) -> bool:
	return placements.has(id) and destination.size == placements[id].size \
		and Rect2i(Vector2i.ZERO, SIZE).encloses(destination) and _is_free(destination, id)


func move_item(id: int, destination: Rect2i) -> bool:
	if not can_move_item(id, destination):
		return false
	placements[id] = destination
	return true


func _open_slots(footprint: Vector2i, excluded := -1) -> Array[Rect2i]:
	var slots: Array[Rect2i] = []
	for row in range(SIZE.y - footprint.y + 1):
		for column in range(SIZE.x - footprint.x + 1):
			var slot := Rect2i(Vector2i(column, row), footprint)
			if _is_free(slot, excluded):
				slots.append(slot)
	return slots


func used_cells() -> int:
	var cells := 0
	for slot: Rect2i in placements.values():
		cells += slot.get_area()
	return cells


func _is_free(slot: Rect2i, excluded: int) -> bool:
	for id: int in placements:
		if id != excluded and slot.intersects(placements[id]):
			return false
	return true
