extends RefCounted

const SIZE := Vector2i(4, 3)

var placements: Dictionary[int, Rect2i] = {}


func add_item(id: int, footprint: Vector2i) -> bool:
	if placements.has(id) or footprint.x <= 0 or footprint.y <= 0:
		return false
	for row in range(SIZE.y - footprint.y + 1):
		for column in range(SIZE.x - footprint.x + 1):
			var slot := Rect2i(Vector2i(column, row), footprint)
			if _is_free(slot):
				placements[id] = slot
				return true
	return false


func used_cells() -> int:
	var cells := 0
	for slot: Rect2i in placements.values():
		cells += slot.get_area()
	return cells


func _is_free(slot: Rect2i) -> bool:
	for packed: Rect2i in placements.values():
		if slot.intersects(packed):
			return false
	return true
