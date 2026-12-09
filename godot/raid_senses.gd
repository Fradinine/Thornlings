extends Node3D

const RANGE := 1.35
const HALF_ANGLE := PI * 56.0 / 180.0
const HEARING_RANGE := 4.2
const FOOTSTEP_SPACING := 0.27
const CONE_SEGMENTS := 28
const CONE_COLOR := Color(0.42, 0.66, 0.27, 0.38)

var _cone: MeshInstance3D
var _fan := ImmediateMesh.new()
var _origin := Vector3.INF
var _heading := Vector2.INF
var _listener: AudioListener3D
var _footsteps: AudioStreamPlayer3D
var _clatter: AudioStreamPlayer3D
var _step_distance := 0.0
var _step_pulse := 0.0
var _audio_enabled := true


func setup(scout: Node3D) -> void:
	_audio_enabled = AudioServer.get_driver_name() != "Dummy"
	_cone = MeshInstance3D.new()
	_cone.mesh = _fan
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = CONE_COLOR
	_cone.material_override = material
	add_child(_cone)

	_listener = AudioListener3D.new()
	scout.add_child(_listener)
	_listener.position.y = 0.085
	_listener.make_current()
	_footsteps = _player(_short_sound(false), -3.5)
	_clatter = _player(_short_sound(true), -6.5)


func orient_listener(camera_basis: Basis) -> void:
	_listener.global_basis = camera_basis


func show_cone(point: Vector3, heading: Vector2, mask: int, supports: Callable, enabled: bool) -> void:
	_cone.visible = enabled
	if not enabled or (point.distance_squared_to(_origin) < 0.000064 and heading == _heading):
		return
	_origin = point
	_heading = heading
	var board_height := Vector3.UP * 0.018
	var eye := point + Vector3.UP * 0.083
	var space := get_world_3d().direct_space_state
	var endpoints := PackedVector3Array()
	for step in CONE_SEGMENTS + 1:
		var angle := lerpf(-HALF_ANGLE, HALF_ANGLE, float(step) / CONE_SEGMENTS)
		var flat := heading.rotated(angle)
		var direction := Vector3(flat.x, 0, flat.y)
		var query := PhysicsRayQueryParameters3D.create(eye, eye + direction * RANGE, mask)
		var hit := space.intersect_ray(query)
		var reach := RANGE if hit.is_empty() else eye.distance_to(hit.position)
		# Stop the floor overlay at the end of this walkable surface.
		for sample in range(1, ceili(reach / 0.10) + 1):
			if not supports.call(point + direction * minf(reach, sample * 0.10)):
				reach = (sample - 1) * 0.10
				break
		endpoints.append(point + direction * maxf(0.0, reach - 0.008) + board_height)
	_fan.clear_surfaces()
	_fan.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in CONE_SEGMENTS:
		_fan.surface_add_vertex(point + board_height)
		_fan.surface_add_vertex(endpoints[index])
		_fan.surface_add_vertex(endpoints[index + 1])
	_fan.surface_end()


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


func clatter(at: Vector3) -> void:
	_clatter.global_position = at
	if _audio_enabled:
		_clatter.play()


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
