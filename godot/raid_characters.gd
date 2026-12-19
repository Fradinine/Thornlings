extends Node3D

const SCOUT_HEIGHT := 0.11
const GUARD_HEIGHT := 1.70
const GUARD_EYE := 1.58
const SCOUTS := [
	["Goggled scout", "goggled", SCOUT_HEIGHT],
	["Mushroom cap", "mushroom", 0.118],
	["Bark and antlers", "bark", 0.145],
	["Red-tipped crest", "crest", 0.123],
	["Flower crown", "flower", 0.081],
	["Charcoal leaves", "charcoal", 0.113],
]
const CELL := 224
const FEET := 210
const PAINTED_HEIGHT := 182
const ACTION_CELL := Vector2i(320, CELL)
const ART := "res://art/characters/%s.png"
const POWDER_CLOUD_TIME := 0.72

var sprite: AnimatedSprite3D
var model_height := SCOUT_HEIGHT
var sheet_name := ""
var _front := true
var _right := true
var _library: Dictionary = {}
var _powder_cloud: Node3D


func _ready() -> void:
	sprite = AnimatedSprite3D.new()
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = 0.16
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sprite)


func load_sheet(id: String, height: float) -> void:
	model_height = height
	if sheet_name == id:
		return
	if not _library.has(id):
		var texture := load(ART % id) as Texture2D
		if texture == null:
			push_error("Could not load the character sheet %s" % id)
			return
		var frames := SpriteFrames.new()
		frames.remove_animation(&"default")
		if id in ["goggled", "guard"]:
			for index in 2:
				var row := index * 4
				var facing := "front" if index == 0 else "back"
				_add(frames, texture, "idle_" + facing, [row], 1.0)
				_add(frames, texture, "walk_" + facing, [row + 1, row, row + 2, row], 7.5)
				_add(frames, texture, "look_" + facing, [row + 3], 1.0)
			if id == "goggled":
				_add(frames, texture, "climb", [8, 9, 10, 11], 7.0)
			else:
				for action in ["grab", "stomp"]:
					_add(frames, load(ART % ("guard_" + action)) as Texture2D, action, range(8), 8.0, ACTION_CELL)
		else:
			_add(frames, texture, "idle_front", [0], 1.0)
			_add(frames, texture, "walk_front", [0, 1], 5.0)
			_add(frames, texture, "idle_back", [2], 1.0)
			_add(frames, texture, "walk_back", [2, 3], 5.0)
		_library[id] = frames
	sheet_name = id
	sprite.sprite_frames = _library[id]
	sprite.animation = &"idle_front"


func pose(heading: Vector2, action: StringName, time: float, camera: Camera3D,
		frame_override := -1, topple := 0.0) -> void:
	var basis := camera.global_basis
	var direction := Vector3(heading.x, 0, heading.y)
	var front_component := direction.dot(basis.z)
	var right_component := direction.dot(basis.x)
	if absf(front_component) > 0.11:
		_front = front_component > 0
	if absf(right_component) > 0.11:
		_right = right_component > 0
	sprite.flip_h = not _right
	var facing := "front" if _front else "back"
	var verb := "look" if action == &"crouch" else String(action)
	var clip := StringName("%s_%s" % [verb, facing])
	var frames := sprite.sprite_frames
	if frames.has_animation(action):
		clip = action
	elif not frames.has_animation(clip):
		clip = StringName(("walk_" if action == &"climb" else "idle_") + facing)

	# Align the painted foot row to the 3D actor's position under the tilted camera.
	sprite.pixel_size = model_height * basis.y.y / PAINTED_HEIGHT
	var upright := global_position + basis.y * ((FEET - CELL * 0.5) * sprite.pixel_size)
	if topple > 0.0:
		var floor_pose := global_position + Vector3.UP * 0.14 - basis.x * 0.24
		sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		sprite.global_basis = basis.rotated(basis.z, deg_to_rad(84.0) * topple)
		sprite.global_position = upright.lerp(floor_pose, topple)
	else:
		if sprite.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
			sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sprite.global_basis = Basis.IDENTITY
		sprite.global_position = upright
	sprite.animation = clip
	var count := frames.get_frame_count(clip)
	sprite.frame = clampi(frame_override, 0, count - 1) if frame_override >= 0 \
		else floori(time * frames.get_animation_speed(clip)) % count


func pose_quilt_reaction(heading: Vector2, camera: Camera3D, topple: float,
		time_from_contact: float, rise: float) -> void:
	if rise > 0.38:
		# The last few poses plant the hands, tuck the knees, then stand up.
		var frame := clampi(ceili((1.0 - rise) * 4.8), 0, 3)
		pose(heading, &"grab", 0.0, camera, frame, topple)
		return
	# Reuse the painted weight shifts as a flinch, an arm throw, and a buckling knee.
	var frame := 0
	if time_from_contact >= 0.23:
		frame = 1
	elif time_from_contact >= 0.11:
		frame = 3
	elif time_from_contact >= 0.0:
		frame = 2
	elif time_from_contact > -0.10:
		frame = 1
	pose(heading, &"stomp", 0.0, camera, frame, topple)


func pose_powder_reaction(heading: Vector2, camera: Camera3D, elapsed: float, slump: float) -> void:
	pose(heading, &"grab", 0.0, camera, roundi(slump * 3.0))
	if elapsed >= POWDER_CLOUD_TIME:
		hide_powder_cloud()
		return
	if _powder_cloud == null:
		_make_powder_cloud()
	var lifetime := elapsed / POWDER_CLOUD_TIME
	_powder_cloud.position = Vector3.UP * (0.36 + 0.46 * lifetime) + camera.global_basis.z * 0.34
	_powder_cloud.show()
	for index in _powder_cloud.get_child_count():
		var puff := _powder_cloud.get_child(index) as Sprite3D
		var angle := index * TAU / _powder_cloud.get_child_count() + lifetime * 0.6
		var spread := 0.08 + 0.20 * lifetime
		puff.position = camera.global_basis.x * cos(angle) * spread \
			+ camera.global_basis.y * sin(angle) * spread * 0.65
		puff.pixel_size = lerpf(0.0019, 0.0056, lifetime)
		puff.modulate.a = 0.85 * (1.0 - smoothstep(0.28, 1.0, lifetime))


func hide_powder_cloud() -> void:
	if _powder_cloud != null:
		_powder_cloud.hide()


func _make_powder_cloud() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.44, 1.0])
	gradient.colors = PackedColorArray([Color("#e8d6ff"), Color(0.72, 0.57, 0.88, 0.75), Color(0.60, 0.46, 0.79, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_powder_cloud = Node3D.new()
	add_child(_powder_cloud)
	for index in 6:
		var puff := Sprite3D.new()
		puff.texture = texture
		puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_powder_cloud.add_child(puff)


func _add(frames: SpriteFrames, sheet: Texture2D, animation: StringName, cells: Array, fps: float,
		cell_size := Vector2i(CELL, CELL)) -> void:
	frames.add_animation(animation)
	frames.set_animation_speed(animation, fps)
	for index: int in cells:
		var tile := AtlasTexture.new()
		tile.atlas = sheet
		tile.filter_clip = true
		tile.region = Rect2((index % 4) * cell_size.x, floori(index / 4.0) * cell_size.y, cell_size.x, cell_size.y)
		frames.add_frame(animation, tile)
