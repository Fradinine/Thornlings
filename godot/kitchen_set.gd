extends Node3D

const BODY := 1
const SIGHT := 2
const SOLID := BODY | SIGHT
const OAK := Color("#976033")
const LIGHT_OAK := Color("#c28c52")
const DARK_OAK := Color("#61422c")
const PLASTER := Color("#d5b47e")
const GREEN := Color("#77883d")
const CLOTH := Color("#ad5550")
const CERAMIC := Color("#e9cc93")
const TABLE := Rect2(8.72, 4.94, 1.68, 1.02)
const CHAIR := Rect2(7.97, 5.20, 0.46, 0.49)
const COUNTER := Rect2(10.92, 4.72, 0.79, 1.61)
const BOARD := Rect2(10.28, 5.30, 0.77, 0.35)
const WORKTOP := 0.74
const SEAT := 0.43
const SUGAR_SPOTS: Array[Vector3] = [
	Vector3(9.85, WORKTOP, 5.67),
	Vector3(11.49, WORKTOP, 6.17),
	Vector3(11.48, WORKTOP, 4.86),
]
const MUG := Vector3(11.25, WORKTOP, 5.04)
const BASKET := Vector3(12.54, 0, 7.48)
const QUILT_DROP := Vector3(9.24, 0, 6.66)
const QUILT_PULL := Vector3(8.82, 0, 6.24)
const QUILT_FLOOR := QUILT_DROP + Vector3.UP * 0.028
const CAMERA_FADE := preload("res://camera_fade.gdshader")


class CameraOccluder:
	var visual: MeshInstance3D
	var local_from_world: Transform3D
	var bounds: AABB
	var opaque: StandardMaterial3D
	var fade: ShaderMaterial
	var opacity := 1.0

	func _init(mesh: MeshInstance3D) -> void:
		visual = mesh
		local_from_world = mesh.global_transform.affine_inverse()
		bounds = mesh.get_aabb()
		opaque = mesh.material_override

	func set_opacity(value: float) -> void:
		if is_equal_approx(value, opacity):
			return
		opacity = value
		if opacity >= 1.0:
			visual.material_override = opaque
			return
		if fade == null:
			fade = ShaderMaterial.new()
			fade.shader = CAMERA_FADE
			fade.set_shader_parameter("surface_color", opaque.albedo_color)
		fade.set_shader_parameter("opacity", opacity)
		visual.material_override = fade

var floor_area: Rect2
var kitchen_area: Rect2
var entrance: Vector3
var exit: Vector3
var human_obstacles: Array[Rect2] = []
var noise_objects: Array[Dictionary] = []
var hanging_quilt: Node3D
var fallen_quilt: Node3D
var _materials: Dictionary = {}
var _first_occluder := 0
var _camera_occluders: Array[CameraOccluder] = []
var _falling_quilt_occluders: Array[CameraOccluder] = []


func furnish(layout: Dictionary) -> void:
	for room: Dictionary in layout.rooms:
		if room.kind == "kitchen":
			kitchen_area = Rect2(room.x, room.y, room.w, room.h)
			break
	for door: Dictionary in layout.doors:
		if door.a == 0 and door.b == 1:
			entrance = Vector3(door.x, 0, door.y + 0.5)
			break
	exit = entrance - Vector3(0.48, 0, 0)
	floor_area = kitchen_area.merge(Rect2(exit.x - 0.35, exit.z - 0.45, 0.9, 0.90))
	_build_room(layout)
	_build_furniture()
	_build_hiding_spots()
	_build_noise_objects()
	_build_quilt()
	# Capture the final visual transforms, including rotated cloth and scaled rims.
	for child in get_children().slice(_first_occluder):
		if child is MeshInstance3D and not child.is_in_group(&"ground_markers"):
			_camera_occluders.append(CameraOccluder.new(child))
	for patch in hanging_quilt.get_children():
		_camera_occluders.append(CameraOccluder.new(patch))
	for patch in fallen_quilt.get_children():
		var occluder := CameraOccluder.new(patch)
		_falling_quilt_occluders.append(occluder)
		_camera_occluders.append(occluder)


func pose_quilt_drop(guard_at: Vector3, release: float, settle: float) -> void:
	var contact := QUILT_DROP.lerp(guard_at, 0.55) + Vector3.UP * 0.67
	fallen_quilt.position = hanging_quilt.position.lerp(contact, release).lerp(QUILT_FLOOR, settle)
	fallen_quilt.rotation = Vector3(
		lerpf(-0.34 * release, -PI * 0.5, settle),
		-0.22 * sin(PI * release) * (1.0 - settle),
		0.15 * sin(PI * release) * (1.0 - settle))
	for occluder in _falling_quilt_occluders:
		occluder.local_from_world = occluder.visual.global_transform.affine_inverse()


func update_camera_occlusion(camera: Camera3D, feet: Vector3, height: float,
		scout_visible: bool, delta: float) -> void:
	var basis := camera.global_basis
	var ray_offset := basis.z * basis.z.dot(camera.global_position - feet)
	var projected_height := height * basis.y.y
	var torso := feet + basis.y * projected_height * 0.52
	var shoulder := basis.x * height * 0.19
	var samples := [
		feet + basis.y * projected_height * 0.12,
		torso, torso - shoulder, torso + shoulder,
		feet + basis.y * projected_height * 0.92,
	]
	for occluder in _camera_occluders:
		var obscures_scout := false
		if scout_visible and occluder.visual.is_visible_in_tree():
			var local_offset := occluder.local_from_world.basis * ray_offset
			for sample: Vector3 in samples:
				var local_point := occluder.local_from_world * sample
				if occluder.bounds.intersects_segment(local_point + local_offset, local_point) != null:
					obscures_scout = true
					break
		var target := 0.16 if obscures_scout else 1.0
		var speed := 13.0 if obscures_scout else 5.0
		occluder.set_opacity(move_toward(occluder.opacity, target, speed * delta))


func under_furniture(point: Vector3) -> bool:
	var horizontal := Vector2(point.x, point.z)
	return (point.y < WORKTOP - 0.16 and TABLE.has_point(horizontal)) \
		or (point.y < SEAT - 0.14 and CHAIR.has_point(horizontal))


func supports(point: Vector3) -> bool:
	var horizontal := Vector2(point.x, point.z)
	if is_equal_approx(point.y, 0.0):
		var in_kitchen := kitchen_area.grow(-0.035).has_point(horizontal)
		var in_entry := absf(point.z - entrance.z) < 0.40 and point.x > floor_area.position.x
		return floor_area.has_point(horizontal) and (in_kitchen or in_entry)
	return supports_raised(point)


static func supports_raised(point: Vector3) -> bool:
	var horizontal := Vector2(point.x, point.z)
	if is_equal_approx(point.y, SEAT):
		return CHAIR.grow(-0.018).has_point(horizontal)
	if is_equal_approx(point.y, WORKTOP):
		return TABLE.grow(-0.018).has_point(horizontal) or COUNTER.grow(-0.018).has_point(horizontal) \
			or BOARD.grow(-0.018).has_point(horizontal)
	return false


func _build_room(layout: Dictionary) -> void:
	var stones := [Color("#ac9375"), Color("#c0a484"), Color("#b39b7f"), Color("#baa186")]
	box(self, Vector3(10, -0.115, 5.5), Vector3(6.23, 0.20, 5.23), DARK_OAK)
	for column in range(12):
		for row in range(10):
			var stone := Vector3(7.25 + column * 0.5, -0.025, 3.25 + row * 0.5)
			box(self, stone, Vector3(0.488, 0.05, 0.488), stones[(column * 3 + row * 7 + row / 3) % stones.size()])
	box(self, exit - Vector3(0, 0.055, 0), Vector3(0.98, 0.11, 0.89), LIGHT_OAK)
	box(self, exit + Vector3(0, 0.004, 0), Vector3(0.46, 0.009, 0.50), Color("#678171"))
	_first_occluder = get_child_count()
	for wall: Array in layout.walls:
		var rect := Rect2(float(wall[0]) - float(wall[2]) * 0.5, float(wall[1]) - float(wall[3]) * 0.5,
			wall[2], wall[3]).intersection(kitchen_area.grow(0.08))
		if not rect.has_area():
			continue
		var center := rect.get_center()
		var far_wall := is_equal_approx(float(wall[0]), kitchen_area.end.x) \
			or is_equal_approx(float(wall[1]), kitchen_area.position.y)
		var height := 1.48 if far_wall else 0.17
		box(self, Vector3(center.x, height * 0.5, center.y), Vector3(rect.size.x, height, rect.size.y), PLASTER)
		box(self, Vector3(center.x, height, center.y), Vector3(rect.size.x + 0.03, 0.07, rect.size.y + 0.03), OAK)
		_collider(Vector3(center.x, 1.10, center.y), Vector3(rect.size.x, 2.20, rect.size.y), SOLID)
		if far_wall:
			_wall_post(rect.position, height)
			_wall_post(rect.end, height)

	# A crossbeam, window and stone hearth establish the human scale without obscuring the floor.
	box(self, Vector3(9.10, 0.99, 3.09), Vector3(0.96, 0.82, 0.05), DARK_OAK)
	box(self, Vector3(9.10, 1.00, 3.124), Vector3(0.83, 0.69, 0.02), Color("#efd9a0"))
	for x in [8.96, 9.24]:
		box(self, Vector3(x, 1.00, 3.146), Vector3(0.025, 0.70, 0.024), OAK)
	box(self, Vector3(9.10, 0.93, 3.15), Vector3(0.85, 0.026, 0.025), OAK)
	box(self, Vector3(9.10, 0.58, 3.19), Vector3(1.04, 0.09, 0.25), OAK)
	var hearth := Rect2(12.34, 3.58, 0.59, 1.13)
	_block(hearth, 0.49, Color("#746151"))
	box(self, Vector3(12.67, 0.53, 4.14), Vector3(0.62, 0.085, 1.22), DARK_OAK)
	box(self, Vector3(12.33, 0.27, 4.14), Vector3(0.045, 0.32, 0.70), Color("#3d3125"))
	box(self, Vector3(12.30, 0.13, 4.14), Vector3(0.036, 0.16, 0.35), Color("#f4a459"))
	var door := Vector3(entrance.x, 0.64, entrance.z - 0.47)
	box(self, door, Vector3(0.075, 1.28, 0.095), DARK_OAK)
	box(self, door + Vector3(0, 0, 0.94), Vector3(0.075, 1.28, 0.095), DARK_OAK)


func _build_furniture() -> void:
	_surface(TABLE, WORKTOP, 0.07, LIGHT_OAK, 4)
	_legs(TABLE, WORKTOP - 0.07, 0.105)
	_surface(CHAIR, SEAT, 0.047, LIGHT_OAK, 3)
	_legs(CHAIR, SEAT - 0.047, 0.055)
	for z in [5.23, 5.66]:
		box(self, Vector3(7.99, 0.62, z), Vector3(0.048, 0.43, 0.057), OAK)
	for y in [0.14, 0.28, 0.68, 0.81]:
		box(self, Vector3(7.98, y, 5.445), Vector3(0.056, 0.047, 0.43), LIGHT_OAK)

	_block(COUNTER.grow(-0.025), WORKTOP - 0.068, OAK)
	_surface(COUNTER, WORKTOP, 0.068, LIGHT_OAK, 3)
	for z in [5.0, 5.53, 6.03]:
		box(self, Vector3(11.71, 0.35, z), Vector3(0.039, 0.50, 0.43), DARK_OAK)
		box(self, Vector3(11.74, 0.46, z), Vector3(0.043, 0.06, 0.11), CERAMIC)
	var bridge := Rect2(TABLE.end.x, BOARD.position.y, COUNTER.position.x - TABLE.end.x, BOARD.size.y)
	_surface(bridge, WORKTOP, 0.029, Color("#e1b574"), 1)
	_fabric(Vector3(8.39, SEAT + 0.01, 5.45), Vector3(8.73, WORKTOP, 5.45), 0.24, CLOTH)
	_fabric(Vector3(11.33, 0.11, 6.55), Vector3(11.33, WORKTOP, 6.29), 0.29, Color("#8c9f69"))
	box(self, Vector3(8.79, WORKTOP + 0.004, 5.45), Vector3(0.16, 0.008, 0.24), CLOTH)
	box(self, Vector3(11.33, WORKTOP + 0.004, 6.22), Vector3(0.29, 0.008, 0.16), Color("#8c9f69"))
	_pot(Vector3(9.48, WORKTOP, 5.03), 0.096, 0.18, Color("#936449"))
	for i in range(6):
		var angle := i * TAU / 6.0
		var leaf := Vector3(9.48 + sin(angle) * 0.09, WORKTOP + 0.20 + float(i % 2) * 0.035, 5.03 + cos(angle) * 0.08)
		orb(self, leaf, Vector3(0.13, 0.055, 0.075), GREEN).rotation.y = angle
	_pot(Vector3(11.46, WORKTOP, 5.85), 0.10, 0.18, Color("#a96649"))
	_pot(Vector3(11.49, WORKTOP, 5.47), 0.063, 0.11, CERAMIC)
	human_obstacles.append_array([TABLE, CHAIR, COUNTER, BOARD])


func _build_hiding_spots() -> void:
	_vessel(MUG, 0.080, 0.109, CERAMIC, 24, 0.011)
	_ring(MUG + Vector3(0, 0.109, 0), 0.075, 0.083, 0.009, Color("#916144"))
	_ring(MUG + Vector3(0, 0.033, 0), 0.079, 0.081, 0.016, GREEN)
	var handle := _ring(MUG + Vector3(-0.080, 0.065, 0), 0.030, 0.043, 0.015, CERAMIC)
	handle.rotation.z = PI / 2.0
	_collider(MUG + Vector3(0, 0.05, 0), Vector3(0.15, 0.10, 0.15), BODY)

	_vessel(BASKET, 0.275, 0.34, Color("#ad7943"), 28, 0.035)
	for row in range(7):
		_ring(BASKET + Vector3(0, 0.032 + 0.047 * row, 0), 0.264, 0.282, 0.017, OAK)
	_ring(BASKET + Vector3(0, 0.342, 0), 0.247, 0.293, 0.028, LIGHT_OAK)
	_collider(BASKET + Vector3(0, 0.163, 0), Vector3(0.46, 0.32, 0.46), BODY)
	human_obstacles.append(Rect2(BASKET.x - 0.28, BASKET.z - 0.28, 0.56, 0.56))


func _build_noise_objects() -> void:
	_noise_object("Loose spoon", Vector3(7.97, 0, 6.43), 0.17, "spoon")
	_noise_object("Stacked saucers", Vector3(9.91, 0, 6.83), 0.18, "plates")
	_noise_object("Tin lid", Vector3(10.95, 0, 7.04), 0.17, "lid")
	_noise_object("Loose spoon", Vector3(12.18, 0, 5.13), 0.17, "spoon")
	_noise_object("Stacked saucers", Vector3(9.20, WORKTOP, 5.75), 0.16, "plates")
	_noise_object("Tin lid", Vector3(11.19, WORKTOP, 5.91), 0.15, "lid")


func _build_quilt() -> void:
	hanging_quilt = Node3D.new()
	hanging_quilt.position = QUILT_DROP + Vector3.UP * 0.93
	add_child(hanging_quilt)
	fallen_quilt = Node3D.new()
	fallen_quilt.position = QUILT_FLOOR
	fallen_quilt.rotation.x = -PI * 0.5
	add_child(fallen_quilt)
	fallen_quilt.hide()
	var cloth_colors := [Color("#a65b4f"), Color("#ddab67"), Color("#72846c")]
	for quilt in [hanging_quilt, fallen_quilt]:
		box(quilt, Vector3.ZERO, Vector3(0.80, 0.57, 0.016), Color("#654139"))
		for x in 4:
			for y in 3:
				var patch := Vector3((x - 1.5) * 0.189, (y - 1.0) * 0.174, 0.0)
				box(quilt, patch, Vector3(0.183, 0.168, 0.022), cloth_colors[(x + y) % 3])
	var upper_knot := Vector3(0, 0.28, -0.025)
	var lower_knot := QUILT_PULL + Vector3.UP * 0.09 - hanging_quilt.position
	var cord := box(hanging_quilt, (upper_knot + lower_knot) * 0.5,
		Vector3(0.012, 0.012, upper_knot.distance_to(lower_knot)), Color("#aa8d60"))
	cord.look_at(hanging_quilt.to_global(upper_knot))
	box(hanging_quilt, Vector3(0, 0.57, 0), Vector3(0.016, 0.58, 0.016), Color("#695039"))
	var loop := _ring(QUILT_PULL + Vector3.UP * 0.015, 0.039, 0.065, 0.014, Color("#d2a660"))
	loop.add_to_group(&"ground_markers")
	box(self, QUILT_PULL + Vector3.UP * 0.057, Vector3(0.023, 0.10, 0.024), CLOTH)


func _noise_object(label: String, point: Vector3, radius: float, kind: String) -> void:
	var mark := Color("#a9583a")
	var bounds := Vector3(0.19, 0.08, 0.19)
	if kind == "spoon":
		bounds = Vector3(0.12, 0.038, 0.16)
	_collider(point + Vector3.UP * bounds.y * 0.5, bounds, BODY)
	var warning := _ring(point + Vector3.UP * 0.012, radius - 0.009, radius, 0.006, mark)
	warning.add_to_group(&"ground_markers")
	match kind:
		"spoon":
			var silver := Color("#b9c4c6")
			box(self, point + Vector3(0.025, 0.025, 0.04), Vector3(0.034, 0.025, 0.17), silver).rotation.y = 0.7
			orb(self, point + Vector3(-0.04, 0.03, -0.04), Vector3(0.089, 0.038, 0.127), silver).rotation.y = 0.7
		"plates":
			for layer in 3:
				var center := point + Vector3(0.016 * layer, 0.021 + 0.025 * layer, 0)
				_vessel(center, 0.104 - 0.009 * layer, 0.022, CERAMIC, 18, 0.012)
				_ring(center + Vector3.UP * 0.021, 0.085 - 0.009 * layer, 0.094 - 0.009 * layer, 0.007, mark)
		"lid":
			var lid := Color("#758b91")
			_vessel(point, 0.116, 0.035, lid, 18, 0.019)
			orb(self, point + Vector3.UP * 0.047, Vector3(0.075, 0.030, 0.038), lid.lightened(0.18))
	noise_objects.append({"label": label, "point": point, "radius": radius})


func _wall_post(point: Vector2, height: float) -> void:
	box(self, Vector3(point.x, height * 0.5, point.y), Vector3(0.15, height, 0.15), OAK)


func _block(area: Rect2, height: float, color: Color) -> void:
	var center := area.get_center()
	box(self, Vector3(center.x, height * 0.5, center.y), Vector3(area.size.x, height, area.size.y), color, SOLID)
	human_obstacles.append(area)


func _surface(area: Rect2, height: float, thickness: float, color: Color, planks: int) -> void:
	var center := area.get_center()
	_collider(Vector3(center.x, height - thickness * 0.5, center.y),
		Vector3(area.size.x, thickness, area.size.y), SOLID)
	var depth := area.size.y / planks
	for row in range(planks):
		box(self, Vector3(center.x, height - thickness * 0.5, area.position.y + (row + 0.5) * depth),
			Vector3(area.size.x, thickness, depth - 0.006), color.darkened(0.033 * (row % 3)))


func _legs(area: Rect2, height: float, width: float) -> void:
	for x in [area.position.x + width * 0.61, area.end.x - width * 0.61]:
		for z in [area.position.y + width * 0.61, area.end.y - width * 0.61]:
			box(self, Vector3(x, height * 0.5, z), Vector3(width, height, width), OAK, SOLID)


func _fabric(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var direction := (b - a).normalized()
	var across := direction.cross(Vector3.UP).normalized()
	for i in range(5):
		var center := (a + b) * 0.5 + across * (float(i - 2) * width * 0.2)
		var strip := box(self, center, Vector3(width * 0.204, 0.013, a.distance_to(b)), color.darkened(float(i % 2) * 0.15))
		strip.look_at(center + direction)


func _pot(point: Vector3, radius: float, height: float, color: Color) -> void:
	_vessel(point, radius, height, color, 14, 0.012)
	_ring(point + Vector3(0, height, 0), radius - 0.011, radius + 0.005, 0.011, color.lightened(0.12))


func _vessel(point: Vector3, radius: float, height: float, color: Color, segments: int, wall: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius - wall * 0.5
	mesh.bottom_radius = radius - wall * 0.5
	mesh.height = wall
	mesh.radial_segments = segments
	_mesh(self, point + Vector3.UP * wall * 0.5, mesh, color.darkened(0.18))
	var middle := point + Vector3.UP * (height * 0.5)
	_ring(middle, radius - wall, radius, height, color)


func _ring(point: Vector3, inner: float, outer: float, height: float, color: Color) -> MeshInstance3D:
	# Flatten a torus so the interior stays open and reads from the isometric camera.
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 20
	mesh.ring_segments = 8
	var rim := _mesh(self, point, mesh, color)
	rim.scale.y = height / (outer - inner)
	return rim


func _collider(point: Vector3, size: Vector3, layers: int) -> void:
	var body := StaticBody3D.new()
	body.position = point
	body.collision_layer = layers
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


func box(parent: Node3D, point: Vector3, size: Vector3, color: Color, layers := 0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	if layers != 0:
		_collider(point, size, layers)
	return _mesh(parent, point, mesh, color)


func orb(parent: Node3D, point: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 10
	mesh.rings = 5
	var instance := _mesh(parent, point, mesh, color)
	instance.scale = size
	return instance


func _mesh(parent: Node3D, point: Vector3, mesh: Mesh, color: Color) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.position = point
	visual.mesh = mesh
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.95
		_materials[color] = material
	visual.material_override = _materials[color]
	parent.add_child(visual)
	return visual
