extends Control

signal interact_requested(action_id: String)
signal retry_requested
signal new_raid_requested
signal appearance_requested
signal pause_requested
signal controller_disconnected

const STICK_RADIUS := 53.0
const PARCHMENT := Color("#f3e5c9")
const INK := Color("#20271e")
const ACCENT := Color("#c7d09c")
const STICK_WAKE_THRESHOLD := 0.28
const STICK_CHANGE_THRESHOLD := 0.16

enum InputMode { KEYBOARD_MOUSE, CONTROLLER, TOUCH }

var allow_pause := false
var movement := Vector2.ZERO
var stick_finger := -1
var input_mode := InputMode.KEYBOARD_MOUSE
var _stick_origin := Vector2.ZERO
var _stick_axes: Dictionary = {}
var _active_controller := -1
var _status: Label
var _message: Label
var _controls_hint: Label
var _action_buttons: Array[Button] = []
var _action_ids := PackedStringArray()
var _action_labels := PackedStringArray()
var _retry: Button
var _new_raid: Button
var _appearance: Button
var _pause: Button
var _alert: ProgressBar
var _footsteps: Label
var _cover: Label
var _guard_awareness: Label
var _action_rail := Rect2()
var _scout_screen := Vector2.ZERO
var _scout_marker := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		input_mode = InputMode.TOUCH
	_status = _label(19)
	_status.position = Vector2(21, 14)
	_message = _label(17)
	_footsteps = _label(16)
	_footsteps.add_theme_stylebox_override("normal", _panel(INK))
	_footsteps.hide()
	_cover = _label(16)
	_cover.add_theme_color_override("font_color", ACCENT)
	_cover.hide()
	_guard_awareness = _label(17)
	_guard_awareness.add_theme_stylebox_override("normal", _panel(INK))
	_guard_awareness.hide()
	_controls_hint = _label(14)
	var hint_panel := _panel(Color(0.125, 0.153, 0.118, 0.94))
	hint_panel.content_margin_left = 12.0
	hint_panel.content_margin_right = 12.0
	hint_panel.content_margin_top = 8.0
	hint_panel.content_margin_bottom = 8.0
	_controls_hint.add_theme_stylebox_override("normal", hint_panel)
	_controls_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_retry = _button("Retry", retry_requested.emit)
	_new_raid = _button("New raid", new_raid_requested.emit)
	_appearance = _button("Goggled scout", appearance_requested.emit)
	_appearance.tooltip_text = "Change Thornling appearance"
	if allow_pause:
		_pause = _button("Pause", pause_requested.emit)
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_alert = ProgressBar.new()
	_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert.show_percentage = false
	_alert.max_value = 1.0
	_alert.add_theme_stylebox_override("background", _panel(INK))
	_alert.add_theme_stylebox_override("fill", _panel(Color("#d08b5b")))
	_alert.position = Vector2(21, 72)
	_alert.size = Vector2(143, 7)
	add_child(_alert)
	resized.connect(_layout)
	_layout()


func show_raid(seed_number: int, items: int, value: int, powder: int, alert: float,
		actions: Array[Dictionary], message: String) -> void:
	_status.text = "Kitchen raid  ·  %d\nLoot %d  ·  Value %d  ·  Powder %d" % [seed_number, items, value, powder]
	_alert.value = alert
	_message.text = message
	_show_actions(actions)


func _show_actions(actions: Array[Dictionary]) -> void:
	var ids := PackedStringArray()
	var labels := PackedStringArray()
	for action in actions:
		ids.append(action.id)
		labels.append(action.label)
	if ids == _action_ids and labels == _action_labels:
		return

	var previous_index := _action_buttons.find(get_viewport().gui_get_focus_owner())
	var previous_id := _action_ids[previous_index] if previous_index >= 0 else ""
	for button in _action_buttons:
		remove_child(button)
		button.queue_free()
	_action_buttons.clear()
	_action_ids = ids
	_action_labels = labels
	for index in actions.size():
		var action := actions[index]
		var id: String = action.id
		_action_buttons.append(_button(action.label, func() -> void: interact_requested.emit(id)))
	if not previous_id.is_empty() and _action_ids.has(previous_id):
		_action_buttons[_action_ids.find(previous_id)].grab_focus()
	_layout()


func show_appearance(label: String) -> void:
	_appearance.text = label + "  ›"


func clear_touch() -> void:
	stick_finger = -1
	_stick_origin = Vector2.ZERO
	movement = Vector2.ZERO
	queue_redraw()


func show_footsteps(projected: Vector2, playing: bool) -> void:
	var margin := Vector2(100, 82)
	var inner_view := Rect2(margin, size - margin * 2.0)
	_footsteps.visible = playing and not inner_view.has_point(projected)
	if not _footsteps.visible:
		return

	var center := size * 0.5
	var direction := center.direction_to(projected)
	var arrows := ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]
	var index := posmod(roundi(direction.angle() / (PI * 0.25)), arrows.size())
	_footsteps.text = "  Footsteps %s  " % arrows[index]
	_footsteps.reset_size()
	var rail := center - Vector2(82, 86)
	var travel := minf(rail.x / maxf(absf(direction.x), 0.001), rail.y / maxf(absf(direction.y), 0.001))
	_footsteps.position = center + direction * maxf(0.0, travel) - _footsteps.size * 0.5
	if _action_rail.intersects(Rect2(_footsteps.position, _footsteps.size)):
		_footsteps.position.y = _action_rail.position.y - _footsteps.size.y - 8.0
	if stick_finger >= 0:
		var radius := Vector2.ONE * STICK_RADIUS
		var joystick_rect := Rect2(_stick_origin - radius, radius * 2.0)
		if joystick_rect.intersects(Rect2(_footsteps.position, _footsteps.size)):
			_footsteps.position.y = maxf(8.0, joystick_rect.position.y - _footsteps.size.y - 6.0)


func show_scout_position(where: Vector2, show_marker: bool, cover: String) -> void:
	if show_marker != _scout_marker or (show_marker and where.distance_squared_to(_scout_screen) > 0.25):
		_scout_screen = where
		_scout_marker = show_marker
		queue_redraw()
	_cover.visible = not cover.is_empty()
	if _cover.visible:
		if _cover.text != cover:
			_cover.text = cover
			_cover.reset_size()
		_cover.position = where + Vector2(-_cover.size.x * 0.5, 10.0)


func show_guard_awareness(where: Vector2, caption: String) -> void:
	_guard_awareness.visible = not caption.is_empty() and Rect2(Vector2.ZERO, size).has_point(where)
	if not _guard_awareness.visible:
		return
	var text := "  %s  " % caption
	if _guard_awareness.text != text:
		_guard_awareness.text = text
		_guard_awareness.reset_size()
		_guard_awareness.add_theme_color_override("font_color", Color("#ffb587") if caption == "Spotted" else PARCHMENT)
	_guard_awareness.position = (where + Vector2(32.0, -_guard_awareness.size.y - 8.0)).clamp(
		Vector2(12.0, 72.0), size - _guard_awareness.size - Vector2(12.0, 12.0))
	if _action_rail.intersects(Rect2(_guard_awareness.position, _guard_awareness.size)):
		_guard_awareness.position.x = maxf(12.0, _action_rail.position.x - _guard_awareness.size.x - 8.0)
	var footsteps := _footsteps.get_rect()
	if _footsteps.visible and footsteps.intersects(_guard_awareness.get_rect()):
		var below := footsteps.end.y + 6.0
		var above := footsteps.position.y - _guard_awareness.size.y - 6.0
		_guard_awareness.position.y = below if below + _guard_awareness.size.y <= size.y - 12.0 else above


func _layout() -> void:
	var touch := input_mode == InputMode.TOUCH
	var margin := 22.0 if size.x >= 600.0 else 14.0
	var right := size.x - margin
	var width := minf(260.0 if touch else 232.0, size.x * 0.48)
	var gap := 8.0
	var left := right - width
	var utility_height := 52.0 if touch else 44.0
	var utility_bottom := margin + utility_height
	if touch or size.x < (880.0 if allow_pause else 640.0):
		_appearance.position = Vector2(left, margin)
		_appearance.size = Vector2(width, utility_height)
		if _pause != null:
			var pause_width := minf(82.0, width * 0.32)
			_appearance.size.x -= pause_width + gap
			_pause.position = Vector2(right - pause_width, margin)
			_pause.size = Vector2(pause_width, utility_height)
		var half := (width - gap) * 0.5
		_retry.position = Vector2(left, utility_bottom + gap)
		_retry.size = Vector2(half, utility_height)
		_new_raid.position = Vector2(left + half + gap, utility_bottom + gap)
		_new_raid.size = Vector2(half, utility_height)
		utility_bottom += gap + utility_height
	else:
		_new_raid.position = Vector2(right - 102.0, margin)
		_new_raid.size = Vector2(102.0, utility_height)
		_retry.position = Vector2(_new_raid.position.x - gap - 91.0, margin)
		_retry.size = Vector2(91.0, utility_height)
		_appearance.position = Vector2(_retry.position.x - gap - 188.0, margin)
		_appearance.size = Vector2(188.0, utility_height)
		if _pause != null:
			_pause.position = Vector2(_appearance.position.x - gap - 82.0, margin)
			_pause.size = Vector2(82.0, utility_height)
	if _pause != null:
		_pause.add_theme_font_size_override("font_size", 18 if touch else 16)
	for button in [_retry, _new_raid, _appearance]:
		button.add_theme_font_size_override("font_size", 18 if touch else 16)

	var bottom := size.y - margin
	_controls_hint.visible = not touch
	if _controls_hint.visible:
		_controls_hint.text = "Move   Left stick\nChoose   D-pad, then A / Cross" if input_mode == InputMode.CONTROLLER \
			else "Move   WASD / arrows\nUse   E, number keys, or click"
		_controls_hint.size.x = width
		_controls_hint.size.y = _controls_hint.get_minimum_size().y
		_controls_hint.position = Vector2(left, bottom - _controls_hint.size.y)
		bottom = _controls_hint.position.y - gap
	var count := _action_buttons.size()
	var height := 66.0 if touch else 46.0
	if count > 0:
		height = clampf((bottom - utility_bottom - gap * count) / count, 32.0, height)
	var top := bottom - count * (height + gap) + (gap if count > 0 else 0.0)
	for index in _action_buttons.size():
		var button := _action_buttons[index]
		button.text = _action_caption(index)
		button.position = Vector2(left, top + index * (height + gap))
		button.size = Vector2(width, height)
		button.add_theme_font_size_override("font_size", 20 if touch else 16)
	var rail_top := top if count > 0 else _controls_hint.position.y if _controls_hint.visible else size.y
	_action_rail = Rect2(left, rail_top, width, size.y - rail_top)
	_message.position = Vector2(21, 91)
	queue_redraw()


func _action_caption(index: int) -> String:
	var label := _action_labels[index]
	return "%d   %s" % [index + 1, label] if input_mode == InputMode.KEYBOARD_MOUSE else label


func _set_input_mode(mode: InputMode) -> void:
	if input_mode == mode:
		return
	input_mode = mode
	if mode != InputMode.TOUCH:
		clear_touch()
	_layout()


func _use_controller(device: int) -> void:
	_active_controller = device
	_set_input_mode(InputMode.CONTROLLER)


func track_pause_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_use_controller(event.device)
	elif event is InputEventScreenTouch:
		_set_input_mode(InputMode.TOUCH)
	else:
		_set_input_mode(InputMode.KEYBOARD_MOUSE)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	_stick_axes.erase(Vector2i(device, JOY_AXIS_LEFT_X))
	_stick_axes.erase(Vector2i(device, JOY_AXIS_LEFT_Y))
	if device == _active_controller:
		_active_controller = -1
		if input_mode == InputMode.CONTROLLER:
			controller_disconnected.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_use_controller(event.device)
		_gamepad_action(event.button_index)
		return
	if event is InputEventJoypadMotion:
		if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var axis := Vector2i(event.device, event.axis)
			var previous: float = _stick_axes.get(axis, 0.0)
			if absf(event.axis_value) <= 0.20:
				_stick_axes.erase(axis)
			elif absf(event.axis_value) >= STICK_WAKE_THRESHOLD \
					and absf(event.axis_value - previous) >= STICK_CHANGE_THRESHOLD:
				_stick_axes[axis] = event.axis_value
				_use_controller(event.device)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_set_input_mode(InputMode.KEYBOARD_MOUSE)
		var index := int(event.physical_keycode) - int(KEY_1)
		if index >= 0 and index < _action_buttons.size():
			_action_buttons[index].pressed.emit()
			get_viewport().set_input_as_handled()
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			# Let the button receive its release in the layout where the click started.
			if not event.pressed:
				_set_input_mode.call_deferred(InputMode.KEYBOARD_MOUSE)
		elif event.pressed:
			_set_input_mode(InputMode.KEYBOARD_MOUSE)
		return
	if event is InputEventMouseMotion and event.relative.length_squared() >= 9.0:
		_set_input_mode(InputMode.KEYBOARD_MOUSE)
		return
	if event is InputEventScreenTouch:
		if event.canceled or not event.pressed:
			if event.index == stick_finger:
				clear_touch()
				get_viewport().set_input_as_handled()
			return
		# Use the hitboxes the player saw, even if this tap changes the layout.
		var tapped: Button
		for button in _controls_in_order():
			if button.get_global_rect().has_point(event.position):
				tapped = button
				break
		_set_input_mode(InputMode.TOUCH)
		if tapped != null:
			if not tapped.disabled:
				tapped.pressed.emit()
			get_viewport().set_input_as_handled()
			return
		if stick_finger == -1 and event.position.x < size.x * 0.5:
			stick_finger = event.index
			_stick_origin = event.position
			_set_stick(event.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == stick_finger:
		_set_stick(event.position)
		get_viewport().set_input_as_handled()


func _controls_in_order() -> Array[Button]:
	var buttons := _action_buttons.duplicate()
	buttons.append_array([_retry, _new_raid, _appearance])
	if _pause != null:
		buttons.append(_pause)
	return buttons


func _gamepad_action(index: JoyButton) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var buttons := _controls_in_order()
	var current := buttons.find(focused)
	match index:
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			var direction := -1 if index == JOY_BUTTON_DPAD_UP else 1
			var start := current if current >= 0 else (-1 if direction > 0 else 0)
			buttons[posmod(start + direction, buttons.size())].grab_focus()
		JOY_BUTTON_A:
			if current >= 0:
				buttons[current].pressed.emit()
			else:
				# A new action can appear where the selected one just disappeared.
				buttons[0].grab_focus()
		_:
			return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		clear_touch()


func _set_stick(point: Vector2) -> void:
	var offset := (point - _stick_origin) / STICK_RADIUS
	var strength := clampf((offset.length() - 0.13) / 0.87, 0.0, 1.0)
	movement = offset.normalized() * strength
	queue_redraw()


func _draw() -> void:
	if _scout_marker:
		draw_set_transform(_scout_screen + Vector2(0, 2), 0, Vector2(1.0, 0.48))
		draw_arc(Vector2.ZERO, 10.0, 0, TAU, 28, INK, 4.5, true)
		draw_arc(Vector2.ZERO, 10.0, 0, TAU, 28, PARCHMENT, 2.0, true)
		draw_set_transform(Vector2.ZERO)
	if stick_finger >= 0:
		var center := _stick_origin
		draw_circle(center, STICK_RADIUS, Color(0.08, 0.13, 0.09, 0.69), true, -1.0, true)
		draw_arc(center, STICK_RADIUS, 0, TAU, 48, Color(0.78, 0.82, 0.61, 0.55), 2.5, true)
		draw_circle(center + movement * 33.0, 19, Color(0.78, 0.82, 0.61, 0.84), true, -1.0, true)


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", PARCHMENT)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	return label


func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_ALL
	button.clip_text = true
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", PARCHMENT)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_disabled_color", Color("#b0ae9d"))
	button.add_theme_stylebox_override("normal", _panel(Color("#3a4736")))
	button.add_theme_stylebox_override("hover", _panel(Color("#536144")))
	button.add_theme_stylebox_override("pressed", _panel(ACCENT))
	button.add_theme_stylebox_override("disabled", _panel(INK))
	var focus := _panel(Color.TRANSPARENT)
	focus.border_color = ACCENT
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(action)
	add_child(button)
	return button


func _panel(color: Color) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = color
	panel.set_corner_radius_all(7)
	return panel
