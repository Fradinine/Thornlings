extends Control

const Backpack := preload("res://raid_backpack.gd")
const INK := Color("#20271e")
const EDGE := Color("#aa936d")
const EMPTY := Color("#353d30")
const PACKED := Color("#586044")
const PLACEMENT := Color("#d4e3a5")
const PARCHMENT := Color("#f3e5c9")

var _backpack: Backpack
var _icons: Array[Texture2D]
var selected_item := -1
var move_preview := Rect2i():
	set(value):
		move_preview = value
		queue_redraw()
var _backdrop := StyleBoxFlat.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)
	_backdrop.bg_color = INK
	_backdrop.border_color = EDGE
	_backdrop.set_border_width_all(1)
	_backdrop.set_corner_radius_all(6)


func show_contents(backpack: Backpack, icons: Array[Texture2D]) -> void:
	_backpack = backpack
	_icons = icons
	queue_redraw()


func _draw() -> void:
	if _backpack == null:
		return
	var cell := floorf(minf(39.0, minf(size.x * 0.36 / Backpack.SIZE.x, size.y * 0.48 / Backpack.SIZE.y)))
	if cell < 1.0:
		return
	var grid := Vector2(Backpack.SIZE) * cell
	var at := ((size - grid) * 0.5 + Vector2.DOWN * 13.0).floor()
	draw_style_box(_backdrop, Rect2(at - Vector2(12, 37), grid + Vector2(24, 49)))
	var capacity := Backpack.SIZE.x * Backpack.SIZE.y
	var caption := "Backpack  %d/%d" % [_backpack.used_cells(), capacity]
	draw_string(get_theme_default_font(), at + Vector2(0, -14), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PARCHMENT)
	for row in Backpack.SIZE.y:
		for column in Backpack.SIZE.x:
			draw_rect(Rect2(at + Vector2(column, row) * cell, Vector2.ONE * cell).grow(-1.0), EMPTY)
	for id: int in _backpack.placements:
		var slot := _backpack.placements[id]
		var bounds := Rect2(at + Vector2(slot.position) * cell, Vector2(slot.size) * cell)
		if id == selected_item and move_preview.has_area():
			draw_rect(bounds.grow(-1.0), EDGE, false, 1.0)
			continue
		_draw_item(id, bounds)
		if id == selected_item:
			draw_rect(bounds.grow(-1.0), EDGE, false, 2.0)
	if move_preview.has_area():
		var preview := Rect2(at + Vector2(move_preview.position) * cell, Vector2(move_preview.size) * cell)
		_draw_item(selected_item, preview)
		draw_rect(preview.grow(-1.0), PLACEMENT, false, 2.0)


func _draw_item(id: int, bounds: Rect2) -> void:
	draw_rect(bounds.grow(-1.0), PACKED)
	if _icons[id] != null:
		var picture := Rect2(bounds.position + bounds.size * 0.05, bounds.size * 0.90)
		draw_texture_rect(_icons[id], picture, false)
