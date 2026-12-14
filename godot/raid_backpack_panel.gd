extends Control

signal item_repositioned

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


func show_contents(backpack: Backpack, icons: Array[Texture2D]) -> void:
	_backpack = backpack
	_icons = icons
	cancel_pointer_drag()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_pointer_drag()


func pointer_active() -> bool:
	return _pointer_id != NO_POINTER


func placement_hint() -> String:
	if not _pointer_preview.has_area():
		return "Drag to an open slot"
	return "Release to place" if _backpack.can_move_item(selected_item, _pointer_preview) else "That slot is blocked"


func cancel_pointer_drag() -> void:
	_pointer_id = NO_POINTER
	_pointer_preview = Rect2i()
	queue_redraw()


func handle_pointer(event: InputEvent) -> bool:
	if not visible or move_preview.has_area() or event.device == InputEvent.DEVICE_ID_EMULATION:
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
	if pointer_active() or _backpack == null:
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
			_pointer_id = id
			_pointer_start = local
			_grab_offset = local - (grid.position + Vector2(slot.position) * cell)
			_left_thumb = local.x < size.x * 0.5
			queue_redraw()
			return true
	return false


func _update_pointer(position: Vector2) -> void:
	var local := get_global_transform().affine_inverse() * position
	if not _pointer_preview.has_area() and local.distance_squared_to(_pointer_start) < DRAG_THRESHOLD * DRAG_THRESHOLD:
		return
	var grid := _grid_area()
	var cell := grid.size.x / Backpack.SIZE.x
	var footprint := _backpack.placements[selected_item].size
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
		if _pointer_preview.has_area() and _backpack.move_item(selected_item, _pointer_preview):
			item_repositioned.emit()
	cancel_pointer_drag()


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
	for id: int in _backpack.placements:
		var slot := _backpack.placements[id]
		var bounds := Rect2(at + Vector2(slot.position) * cell, Vector2(slot.size) * cell)
		if id == selected_item and destination.has_area():
			draw_rect(bounds.grow(-1.0), EDGE, false, 1.0)
			continue
		_draw_item(id, bounds)
		if id == selected_item:
			draw_rect(bounds.grow(-1.0), EDGE, false, 2.0)
	if destination.has_area():
		var preview := Rect2(at + Vector2(destination.position) * cell, Vector2(destination.size) * cell)
		var stroke := PLACEMENT if _backpack.can_move_item(selected_item, destination) else BLOCKED
		_draw_item(selected_item, preview)
		draw_rect(preview.grow(-1.0), stroke, false, 2.0)


func _draw_item(id: int, bounds: Rect2) -> void:
	draw_rect(bounds.grow(-1.0), PACKED)
	if _icons[id] != null:
		var picture := Rect2(bounds.position + bounds.size * 0.05, bounds.size * 0.90)
		draw_texture_rect(_icons[id], picture, false)
