extends Control

signal item_repositioned
signal pickup_released(index: int, destination: Rect2i)

const Backpack := preload("res://raid_backpack.gd")
const INK := Color("#20271e")
const EDGE := Color("#aa936d")
const EMPTY := Color("#353d30")
const PACKED := Color("#586044")
const PLACEMENT := Color("#d4e3a5")
const BLOCKED := Color("#d58c73")
const NO_POINTER := -2
const MOUSE_POINTER := -1
const DRAG_THRESHOLD := 7.0
const PARCHMENT := Color("#f3e5c9")

var _backpack: Backpack
var _icons: Array[Texture2D]
var _footprints: Array[Vector2i]
var pickup_index := -1
var pickup_cancel_area := Rect2()
var _opened_for_pickup := false
var selected_item := -1
var move_preview := Rect2i():
	set(value):
		move_preview = value
		queue_redraw()
var _backdrop := StyleBoxFlat.new()
var _pointer_id := NO_POINTER
var _pointer_start := Vector2.ZERO
var _grab_offset := Vector2.ZERO
var _left_thumb := false
var _pointer_preview := Rect2i()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(cancel_pointer_drag)
	visibility_changed.connect(func() -> void:
		if not visible:
			cancel_pointer_drag())
	_backdrop.bg_color = INK
	_backdrop.border_color = EDGE
	_backdrop.set_border_width_all(1)
	_backdrop.set_corner_radius_all(6)


func show_contents(backpack: Backpack, icons: Array[Texture2D], footprints: Array[Vector2i]) -> void:
	cancel_pointer_drag()
	_backpack = backpack
	_icons = icons
	_footprints = footprints


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_pointer_drag()


func pointer_active() -> bool:
	return _pointer_id != NO_POINTER


func placement_hint() -> String:
	if not _pointer_preview.has_area():
		return "Drag to an open slot"
	if pickup_index >= 0:
		if _backpack.can_add_at(pickup_index, _pointer_preview):
			return "Release to pack"
		if _inside_grid(_pointer_preview):
			return "Blocked slot · release will clatter"
		return "Drag onto the backpack"
	return "Release to place" if _backpack.can_move_item(selected_item, _pointer_preview) else "That slot is blocked"


func cancel_pointer_drag() -> void:
	var close_pack := _opened_for_pickup
	_opened_for_pickup = false
	_pointer_id = NO_POINTER
	_pointer_preview = Rect2i()
	pickup_index = -1
	pickup_cancel_area = Rect2()
	if close_pack:
		hide()
	queue_redraw()


func begin_pickup(index: int, pointer: int, position: Vector2, cancel_area: Rect2) -> bool:
	if pointer_active() or move_preview.has_area() or index < 0 or index >= _footprints.size():
		return false
	pickup_index = index
	pickup_cancel_area = cancel_area
	var grid := _grid_area()
	var local := get_global_transform().affine_inverse() * position
	var cell := grid.size.x / Backpack.SIZE.x
	_start_pointer(pointer, local, Vector2(_footprints[index]) * cell * 0.5)
	return true


func handle_pointer(event: InputEvent) -> bool:
	if (not visible and not pointer_active()) or move_preview.has_area() \
			or event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			return _begin_pointer(event.index, event.position)
		if _pointer_id == event.index:
			_end_pointer(event.position, event.canceled)
			return true
	elif event is InputEventScreenDrag and _pointer_id == event.index:
		_update_pointer(event.position)
		return true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			return _begin_pointer(MOUSE_POINTER, event.position)
		if _pointer_id == MOUSE_POINTER:
			_end_pointer(event.position, false)
			return true
	elif event is InputEventMouseMotion and _pointer_id == MOUSE_POINTER:
		_update_pointer(event.position)
		return true
	return false


func _begin_pointer(id: int, position: Vector2) -> bool:
	if not visible or pointer_active() or _backpack == null:
		return false
	var grid := _grid_area()
	var local := get_global_transform().affine_inverse() * position
	if not grid.has_point(local):
		return false
	var cell := grid.size.x / Backpack.SIZE.x
	var at := Vector2i(((local - grid.position) / cell).floor())
	for item: int in _backpack.placements:
		var slot := _backpack.placements[item]
		if slot.has_point(at):
			selected_item = item
			_start_pointer(id, local, local - (grid.position + Vector2(slot.position) * cell))
			return true
	return false


func _start_pointer(id: int, local: Vector2, offset: Vector2) -> void:
	_pointer_id = id
	_pointer_start = local
	_grab_offset = offset
	_left_thumb = local.x < size.x * 0.5
	queue_redraw()


func _update_pointer(position: Vector2) -> void:
	var local := get_global_transform().affine_inverse() * position
	if not _pointer_preview.has_area() and local.distance_squared_to(_pointer_start) < DRAG_THRESHOLD * DRAG_THRESHOLD:
		return
	var grid := _grid_area()
	var cell := grid.size.x / Backpack.SIZE.x
	if pickup_index >= 0 and not visible:
		_opened_for_pickup = true
		show()
	var footprint := _footprints[pickup_index] if pickup_index >= 0 else _backpack.placements[selected_item].size
	var top_left := local - _grab_offset
	if _pointer_id != MOUSE_POINTER:
		var pad := cell * 0.55
		var side := pad if _left_thumb else -footprint.x * cell - pad
		top_left = local + Vector2(side, -footprint.y * cell - pad)
	_pointer_preview = Rect2i(Vector2i(((top_left - grid.position) / cell).round()), footprint)
	queue_redraw()


func _end_pointer(position: Vector2, canceled: bool) -> void:
	if not canceled:
		_update_pointer(position)
		if pickup_index >= 0:
			if not _pointer_preview.has_area() or (_inside_grid(_pointer_preview) and not pickup_cancel_area.has_point(position)):
				pickup_released.emit(pickup_index, _pointer_preview)
		elif _pointer_preview.has_area() and _backpack.move_item(selected_item, _pointer_preview):
			item_repositioned.emit()
	cancel_pointer_drag()


func _inside_grid(destination: Rect2i) -> bool:
	return Rect2i(Vector2i.ZERO, Backpack.SIZE).encloses(destination)


func _grid_area() -> Rect2:
	var cell := floorf(minf(39.0, minf(size.x * 0.36 / Backpack.SIZE.x, size.y * 0.48 / Backpack.SIZE.y)))
	var grid := Vector2(Backpack.SIZE) * cell
	var at := ((size - grid) * 0.5 + Vector2.DOWN * 13.0).floor()
	return Rect2(at, grid)


func _draw() -> void:
	if _backpack == null:
		return
	var grid := _grid_area()
	var cell := grid.size.x / Backpack.SIZE.x
	if cell < 1.0:
		return
	var at := grid.position
	draw_style_box(_backdrop, Rect2(at - Vector2(12, 37), grid.size + Vector2(24, 49)))
	var capacity := Backpack.SIZE.x * Backpack.SIZE.y
	var caption := "Backpack  %d/%d" % [_backpack.used_cells(), capacity]
	draw_string(get_theme_default_font(), at + Vector2(0, -14), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PARCHMENT)
	for row in Backpack.SIZE.y:
		for column in Backpack.SIZE.x:
			draw_rect(Rect2(at + Vector2(column, row) * cell, Vector2.ONE * cell).grow(-1.0), EMPTY)
	var destination := _pointer_preview if _pointer_preview.has_area() else move_preview
	var preview_item := pickup_index if pickup_index >= 0 else selected_item
	for id: int in _backpack.placements:
		var slot := _backpack.placements[id]
		var bounds := Rect2(at + Vector2(slot.position) * cell, Vector2(slot.size) * cell)
		if id == preview_item and destination.has_area():
			draw_rect(bounds.grow(-1.0), EDGE, false, 1.0)
			continue
		_draw_item(id, bounds)
		if id == selected_item:
			draw_rect(bounds.grow(-1.0), EDGE, false, 2.0)
	if destination.has_area():
		var preview := Rect2(at + Vector2(destination.position) * cell, Vector2(destination.size) * cell)
		var fits := _backpack.can_add_at(preview_item, destination) if pickup_index >= 0 \
			else _backpack.can_move_item(preview_item, destination)
		var stroke := PLACEMENT if fits else BLOCKED
		_draw_item(preview_item, preview)
		draw_rect(preview.grow(-1.0), stroke, false, 2.0)


func _draw_item(id: int, bounds: Rect2) -> void:
	draw_rect(bounds.grow(-1.0), PACKED)
	if _icons[id] != null:
		var picture := Rect2(bounds.position + bounds.size * 0.05, bounds.size * 0.90)
		draw_texture_rect(_icons[id], picture, false)
