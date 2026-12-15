extends Node3D

const CottageKitchen := preload("res://cottage_kitchen.gd")
const CottagePatrol := preload("res://cottage_patrol.gd")
const KitchenSet := preload("res://kitchen_set.gd")
const Characters := preload("res://raid_characters.gd")
const PATROL_SPEED := 0.64
const COTTAGE_PATH := "res://fixtures/cottage-682-100.json"
const VARIANTS_PATH := "res://fixtures/cottage-variants.json"
const FLOOR_COLOR := Color(0.44, 0.34, 0.22)
const WALL_COLOR := Color(0.31, 0.25, 0.17)
const BASKET_COLOR := Color(0.69, 0.48, 0.24)
const LOOT_COLOR := Color(0.93, 0.74, 0.31)
const PATROL_COLOR := Color(0.73, 0.35, 0.29)
const EXIT_COLOR := Color(0.46, 0.74, 0.46)
const ROOM_COLORS := {
	"main": Color("#9b845e"),
	"kitchen": Color("#bf9267"),
	"pantry": Color("#7e8980"),
	"bed": Color("#9c7e76"),
}

@onready var _map_picker: OptionButton = $Overlay/Controls/Actions/MapCode
@onready var _roll_button: Button = $Overlay/Controls/Actions/RollLayout
@export var show_inspection := true

var layout: Dictionary
var kitchen: CottageKitchen
var patrol := CottagePatrol.new()
var loot_markers: Array[MeshInstance3D] = []
var _layouts: Array[Dictionary] = []
var _guard: Characters
var _guard_heading := Vector2.RIGHT
var _patrol_index := 1
var _patrol_pause := 0.0
var _patrol_age := 0.0


func _ready() -> void:
	var base: Variant = _read_json(COTTAGE_PATH)
	if not base is Dictionary:
		return
	_layouts.append(base)
	var variants: Variant = _read_json(VARIANTS_PATH)
	if variants is Array:
		for generated_layout: Dictionary in variants:
			_layouts.append(generated_layout)
	for available_layout in _layouts:
		_map_picker.add_item(available_layout.code)
	_roll_button.disabled = _layouts.size() < 2
	_map_picker.item_selected.connect(show_layout)
	_roll_button.pressed.connect(_roll_layout)
	_guard = Characters.new()
	add_child(_guard)
	_guard.load_sheet("guard", Characters.GUARD_HEIGHT)
	show_layout(_initial_layout_index())


func _initial_layout_index() -> int:
	return 0


func _read_json(path: String) -> Variant:
	var json := JSON.new()
	if not FileAccess.file_exists(path):
		push_error("Unable to open cottage fixture: %s" % path)
		return null
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("Invalid cottage fixture %s at line %s: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data


func _roll_layout() -> void:
	if _layouts.size() > 1:
		show_layout((_map_picker.selected + randi_range(1, _layouts.size() - 1)) % _layouts.size())


func show_layout(index: int) -> void:
	if index < 0 or index >= _layouts.size():
		return
	_map_picker.select(index)
	layout = _layouts[index]
	loot_markers.clear()
	for group: Node3D in [$Geometry, $Markers]:
		for child in group.get_children():
			group.remove_child(child)
			child.queue_free()
	if is_instance_valid(kitchen):
		remove_child(kitchen)
		kitchen.queue_free()
	kitchen = CottageKitchen.new()
	kitchen.name = "KitchenFurniture"
	add_child(kitchen)
	kitchen.furnish(layout)

	var width := float(layout.width)
	var depth := float(layout.depth)
	var center := Vector3(width / 2.0, 0.0, depth / 2.0)
	_add_box($Geometry, center - Vector3(0, 0.12, 0), Vector3(width, 0.24, depth), FLOOR_COLOR, true)

	for room: Dictionary in layout.rooms:
		var room_center := Vector3(room.x + room.w * 0.5, 0.009, room.y + room.h * 0.5)
		_add_box($Geometry, room_center, Vector3(room.w - 0.04, 0.018, room.h - 0.04),
			ROOM_COLORS.get(room.kind, FLOOR_COLOR))
		if not show_inspection:
			continue
		var label := Label3D.new()
		label.text = room.name
		label.font_size = 30
		label.pixel_size = 0.0115
		label.outline_size = 7
		label.modulate = Color("#f4e6c8")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = room_center + Vector3.UP * 0.44
		if room.kind == "kitchen":
			label.position.z -= room.h * 0.26
		$Geometry.add_child(label)

	for wall: Array in layout.walls:
		var far_wall := is_equal_approx(float(wall[0]), width) or is_zero_approx(float(wall[1]))
		var visible_height := 0.90 if show_inspection or far_wall else 0.21
		_add_box($Geometry, Vector3(wall[0], visible_height * 0.5, wall[1]),
			Vector3(wall[2], visible_height, wall[3]), WALL_COLOR, true, 0.90)
	for basket: Dictionary in layout.hidingSpots:
		var position_on_floor := Vector3(basket.x, 0.27, basket.z)
		var size := Vector3(basket.width, 0.54, basket.depth)
		_add_box($Geometry, position_on_floor, size, BASKET_COLOR, true)

	for item: Array in layout.items:
		loot_markers.append(_add_loot_marker(item))
	_add_marker(layout.exit, EXIT_COLOR, 0.42)

	var camera: Camera3D = $Camera3D
	camera.position = center + Vector3(9, 12, 9)
	camera.look_at(center)
	camera.size = maxf(width, depth) * 1.15
	_start_patrol(camera)


func _start_patrol(camera: Camera3D) -> void:
	_guard.visible = patrol.build(layout, kitchen)
	if not _guard.visible:
		return
	if show_inspection:
		for index in patrol.stops:
			var stop := patrol.points[index]
			_add_marker([stop.x, stop.y], PATROL_COLOR, 0.14)
		_draw_patrol_route()
	var first := patrol.points[0]
	_guard.position = Vector3(first.x, 0.018, first.y)
	_guard_heading = first.direction_to(patrol.points[1])
	_patrol_index = 1
	_patrol_pause = 0.65
	_patrol_age = 0.0
	_guard.pose(_guard_heading, &"idle", 0.0, camera)


func _physics_process(delta: float) -> void:
	if _guard == null or patrol.points.size() < 2:
		return
	var camera: Camera3D = $Camera3D
	if _patrol_pause > 0.0:
		_patrol_pause = maxf(0.0, _patrol_pause - delta)
		_guard.pose(_guard_heading, &"idle", 0.0, camera)
		return
	var current := Vector2(_guard.position.x, _guard.position.z)
	var destination := patrol.points[_patrol_index]
	_guard_heading = current.direction_to(destination)
	var step := current.move_toward(destination, PATROL_SPEED * delta)
	_guard.position = Vector3(step.x, _guard.position.y, step.y)
	_patrol_age += delta
	_guard.pose(_guard_heading, &"walk", _patrol_age, camera)
	if step.is_equal_approx(destination):
		if patrol.stops.has(_patrol_index):
			_patrol_pause = 0.65
		_patrol_index = _patrol_index + 1 if _patrol_index < patrol.points.size() - 1 else 1


func _draw_patrol_route() -> void:
	var trail := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = PATROL_COLOR.lightened(0.13)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for index in range(1, patrol.points.size()):
		var start := patrol.points[index - 1]
		var end := patrol.points[index]
		var side := start.direction_to(end).orthogonal() * 0.022
		for point: Vector2 in [start + side, start - side, end + side, end + side, start - side, end - side]:
			trail.surface_add_vertex(Vector3(point.x, 0.025, point.y))
	trail.surface_end()
	var route := MeshInstance3D.new()
	route.mesh = trail
	route.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	$Markers.add_child(route)


func _add_loot_marker(item: Array) -> MeshInstance3D:
	return _add_marker(item, LOOT_COLOR, 0.22 if show_inspection else 0.08)


func _add_marker(point: Array, color: Color, width: float) -> MeshInstance3D:
	var height := 0.12 if show_inspection else minf(width * 0.36, 0.022)
	if not show_inspection and color == EXIT_COLOR:
		height = 0.008
	return _add_box($Markers, Vector3(point[0], height * 0.5 + 0.018, point[1]),
		Vector3(width, height, width), color)


func _add_box(parent: Node3D, position_in_cottage: Vector3, size: Vector3, color: Color,
		solid := false, collision_height := -1.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var box := MeshInstance3D.new()
	box.mesh = mesh
	box.material_override = material
	box.position = position_in_cottage
	parent.add_child(box)

	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = KitchenSet.SOLID
		var shape := BoxShape3D.new()
		shape.size = size
		if collision_height > 0.0:
			body.position.y = (collision_height - size.y) * 0.5
			shape.size.y = collision_height
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		box.add_child(body)
	return box
