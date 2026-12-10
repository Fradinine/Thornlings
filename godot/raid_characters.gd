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

var sprite: AnimatedSprite3D
var model_height := SCOUT_HEIGHT
var sheet_name := ""
var _front := true
var _right := true
var _library: Dictionary = {}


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


func pose(heading: Vector2, action: StringName, time: float, camera: Camera3D, frame_override := -1) -> void:
	if sprite.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.global_basis = Basis.IDENTITY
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
	sprite.global_position = global_position + basis.y * ((FEET - CELL * 0.5) * sprite.pixel_size)
	sprite.animation = clip
	var count := frames.get_frame_count(clip)
	sprite.frame = clampi(frame_override, 0, count - 1) if frame_override >= 0 \
		else floori(time * frames.get_animation_speed(clip)) % count


func pose_down(camera: Camera3D) -> void:
	if sprite.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
		return
	pose(Vector2.LEFT, &"idle", 0.0, camera)
	sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sprite.global_basis = camera.global_basis.rotated(camera.global_basis.z, PI * 0.48)
	sprite.global_position = global_position + Vector3.UP * 0.12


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
