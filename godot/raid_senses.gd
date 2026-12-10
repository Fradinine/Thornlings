extends Node3D

const RANGE := 1.35
const HALF_ANGLE := PI * 56.0 / 180.0
const HEARING_RANGE := 4.2
const FOOTSTEP_SPACING := 0.27
const SIGHT_SAMPLES := 29
const VISION_GRADE := preload("res://scout_vision.gdshader")

var _vision_material: ShaderMaterial
var _vision_open := true
var _scout_visible := true
var _origin := Vector3.INF
var _heading := Vector2.INF
var _listener: AudioListener3D
var _footsteps: AudioStreamPlayer3D
var _clatter: AudioStreamPlayer3D
var _impact: AudioStreamPlayer3D
var _step_distance := 0.0
var _step_pulse := 0.0
var _audio_enabled := true


func setup(scout: Node3D) -> void:
	_audio_enabled = AudioServer.get_driver_name() != "Dummy"
	var filter := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	filter.mesh = quad
	filter.extra_cull_margin = 50.0
	filter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vision_material = ShaderMaterial.new()
	_vision_material.shader = VISION_GRADE
	_vision_material.render_priority = -40
	_vision_material.set_shader_parameter("half_angle", HALF_ANGLE)
	_vision_material.set_shader_parameter("sight_range", RANGE)
	var distances := PackedFloat32Array()
	distances.resize(SIGHT_SAMPLES)
	distances.fill(RANGE)
	_vision_material.set_shader_parameter("sight_distances", distances)
	filter.material_override = _vision_material
	add_child(filter)

	_listener = AudioListener3D.new()
	scout.add_child(_listener)
	_listener.position.y = 0.085
	_listener.make_current()
	_footsteps = _player(_short_sound(false), -3.5)
	_clatter = _player(_short_sound(true), -6.5)
	_impact = _player(_short_sound(false), 0.0)
	_impact.pitch_scale = 0.68


func orient_listener(camera_basis: Basis) -> void:
	_listener.global_basis = camera_basis


func faces_point(origin: Vector3, heading: Vector2, target: Vector3) -> bool:
	var flat := Vector2(target.x - origin.x, target.z - origin.z)
	return flat.length_squared() <= RANGE * RANGE and (
		flat.length_squared() <= 0.0025 or heading.dot(flat.normalized()) >= cos(HALF_ANGLE))


func show_vision(point: Vector3, heading: Vector2, mask: int, eyes_open: bool, scout_visible: bool) -> void:
	var eyes_changed := eyes_open != _vision_open
	if eyes_changed:
		_vision_open = eyes_open
		_vision_material.set_shader_parameter("eyes_open", eyes_open)
	if scout_visible != _scout_visible:
		_scout_visible = scout_visible
		_vision_material.set_shader_parameter("scout_visible", scout_visible)
	if not eyes_changed and point.distance_squared_to(_origin) < 0.000016 and heading == _heading:
		return
	_origin = point
	_heading = heading
	_vision_material.set_shader_parameter("scout_origin", point)
	_vision_material.set_shader_parameter("scout_heading", heading)
	if not eyes_open:
		return
	var eye := point + Vector3.UP * 0.083
	var space := get_world_3d().direct_space_state
	var distances := PackedFloat32Array()
	for sample in SIGHT_SAMPLES:
		var angle := lerpf(-HALF_ANGLE, HALF_ANGLE, float(sample) / (SIGHT_SAMPLES - 1))
		var flat := heading.rotated(angle)
		var end := eye + Vector3(flat.x, 0, flat.y) * RANGE
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, end, mask))
		distances.append(RANGE if hit.is_empty() else eye.distance_to(hit.position))
	_vision_material.set_shader_parameter("sight_distances", distances)


func update_footsteps(distance: float, at: Vector3, delta: float) -> void:
	if distance <= 0.0005:
		silence_footsteps()
		return
	_step_pulse = maxf(0.0, _step_pulse - delta)
	_step_distance += distance
	if _step_distance >= FOOTSTEP_SPACING:
		_step_distance = fmod(_step_distance, FOOTSTEP_SPACING)
		_step_pulse = 0.34
		_footsteps.global_position = at + Vector3.UP * 0.03
		if _audio_enabled:
			_footsteps.play()


func silence_footsteps() -> void:
	_step_pulse = 0.0
	_step_distance = 0.0
	if _footsteps.playing:
		_footsteps.stop()


func footstep_notification(scout_position: Vector3, guard_position: Vector3) -> bool:
	return _step_pulse > 0.0 and scout_position.distance_to(guard_position) <= HEARING_RANGE


func reset_audio() -> void:
	silence_footsteps()
	if _clatter.playing:
		_clatter.stop()
	if _impact.playing:
		_impact.stop()


func clatter(at: Vector3) -> void:
	_clatter.global_position = at
	if _audio_enabled:
		_clatter.play()


func stomp(at: Vector3) -> void:
	_impact.global_position = at
	if _audio_enabled:
		_impact.play()


func _player(stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume
	player.unit_size = 2.1
	player.max_distance = HEARING_RANGE
	add_child(player)
	return player


func _short_sound(rattle: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var samples := int(wav.mix_rate * (0.29 if rattle else 0.14))
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 742 if rattle else 423
	for index in samples:
		var t := float(index) / wav.mix_rate
		var grit := rng.randf_range(-1.0, 1.0)
		var sample: float
		if rattle:
			var decay := exp(-maxf(0.0, t - 0.058) * 19.0) if t >= 0.058 else exp(-32.0 * t)
			sample = (sin(TAU * 740.0 * t) * 0.42 + sin(TAU * 1180.0 * t) * 0.22 + grit * 0.20) * decay
		else:
			sample = (sin(TAU * (88.0 - 210.0 * t) * t) * 0.56 + grit * 0.15) * exp(-31.0 * t)
		data.encode_s16(index * 2, int(sample * minf(1.0, t * 1200.0) * 28000.0))
	wav.data = data
	return wav
