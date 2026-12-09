extends Node3D

const COTTAGE_PATH := "res://fixtures/cottage-682-100.json"
const FLOOR_COLOR := Color(0.44, 0.34, 0.22)
const WALL_COLOR := Color(0.31, 0.25, 0.17)
const BASKET_COLOR := Color(0.69, 0.48, 0.24)
const LOOT_COLOR := Color(0.93, 0.74, 0.31)
const PATROL_COLOR := Color(0.73, 0.35, 0.29)
const EXIT_COLOR := Color(0.46, 0.74, 0.46)

var layout: Dictionary


func _ready() -> void:
	var file := FileAccess.open(COTTAGE_PATH, FileAccess.READ)
	if file == null:
		push_error("Unable to open cottage fixture: %s" % COTTAGE_PATH)
		return

	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		push_error("Invalid cottage fixture: %s at line %s" % [json.get_error_message(), json.get_error_line()])
		return
	layout = json.data

	var width := float(layout.width)
	var depth := float(layout.depth)
	var center := Vector3(width / 2.0, 0.0, depth / 2.0)
	_add_box($Geometry, center - Vector3(0, 0.12, 0), Vector3(width, 0.24, depth), FLOOR_COLOR, true)

	for wall: Array in layout.walls:
		_add_box($Geometry, Vector3(wall[0], 0.45, wall[1]), Vector3(wall[2], 0.9, wall[3]), WALL_COLOR, true)
	for basket: Dictionary in layout.hidingSpots:
		var position_on_floor := Vector3(basket.x, 0.27, basket.z)
		var size := Vector3(basket.width, 0.54, basket.depth)
		_add_box($Geometry, position_on_floor, size, BASKET_COLOR, true)

	for item: Array in layout.items:
		_add_marker(item, LOOT_COLOR, 0.22)
	for waypoint: Array in layout.patrol:
		_add_marker(waypoint, PATROL_COLOR, 0.14)
	_add_marker(layout.exit, EXIT_COLOR, 0.42)

	var camera: Camera3D = $Camera3D
	camera.position = center + Vector3(9, 12, 9)
	camera.look_at(center)
	camera.size = maxf(width, depth) * 1.15


func _add_marker(point: Array, color: Color, width: float) -> void:
	_add_box($Markers, Vector3(point[0], 0.06, point[1]), Vector3(width, 0.12, width), color)


func _add_box(parent: Node3D, position_in_cottage: Vector3, size: Vector3, color: Color, solid := false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material

	var box := MeshInstance3D.new()
	box.mesh = mesh
	box.position = position_in_cottage
	parent.add_child(box)

	if solid:
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		box.add_child(body)
