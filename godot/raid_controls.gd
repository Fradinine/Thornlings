extends Control

signal interact_requested(action_id: String)
signal retry_requested
signal new_raid_requested
signal appearance_requested

const STICK_RADIUS := 53.0
const PARCHMENT := Color("#f3e5c9")
const INK := Color("#20271e")
const ACCENT := Color("#c7d09c")

var movement := Vector2.ZERO
var stick_finger := -1
var touch_visible := false
var _stick_origin := Vector2.ZERO
var _status: Label
var _message: Label
var _controls_hint: Label
var _action_buttons: Array[Button] = []
var _action_ids := PackedStringArray()
var _retry: Button
var _new_raid: Button
var _appearance: Button
var _alert: ProgressBar
var _footsteps: Label
var _cover: Label
var _guard_awareness: Label
var _scout_screen := Vector2.ZERO
var _scout_marker := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_visible = DisplayServer.is_touchscreen_available()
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
	_controls_hint.text = "WASD / arrows · E or numbers\nController · Left stick, D-pad, A / Cross"
	_controls_hint.visible = not touch_visible
	_retry = _button("Retry", retry_requested.emit)
	_new_raid = _button("New raid", new_raid_requested.emit)
	_appearance = _button("Goggled scout", appearance_requested.emit)
	_appearance.tooltip_text = "Change Thornling appearance"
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
	for action in actions:
		ids.append(action.id)
	if ids == _action_ids:
		return

	var previous_index := _action_buttons.find(get_viewport().gui_get_focus_owner())
	var previous_id := _action_ids[previous_index] if previous_index >= 0 else ""
	for button in _action_buttons:
		remove_child(button)
		button.queue_free()
	_action_buttons.clear()
	_action_ids = ids
	for index in actions.size():
		var action := actions[index]
		var id: String = action.id
		var caption := "%d  %s" % [index + 1, action.label]
		_action_buttons.append(_button(caption, func() -> void: interact_requested.emit(id)))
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
	if _footsteps.position.x > size.x - 246 and not _action_buttons.is_empty():
		var top := _action_buttons[0].position.y
		_footsteps.position.y = minf(_footsteps.position.y, top - _footsteps.size.y - 8.0)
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


func _layout() -> void:
	_retry.position = Vector2(size.x - 226, 18)
	_retry.size = Vector2(91, 45)
	_new_raid.position = Vector2(size.x - 125, 18)
	_new_raid.size = Vector2(108, 45)
	_appearance.position = Vector2(size.x - 424, 18)
	_appearance.size = Vector2(188, 45)
	for index in _action_buttons.size():
		var button := _action_buttons[index]
		button.position = Vector2(size.x - 246, size.y - 22 - 50 * (_action_buttons.size() - index))
		button.size = Vector2(225, 45)
	_message.position = Vector2(21, 91)
	_controls_hint.position = Vector2(21, size.y - 50)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_gamepad_action(event.button_index)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index := int(event.physical_keycode) - int(KEY_1)
		if index >= 0 and index < _action_buttons.size():
			_action_buttons[index].pressed.emit()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.canceled or not event.pressed:
			if event.index == stick_finger:
				clear_touch()
				get_viewport().set_input_as_handled()
			return
		touch_visible = true
		_controls_hint.hide()
		queue_redraw()
		for button in _controls_in_order():
			if button.get_global_rect().has_point(event.position):
				if not button.disabled:
					button.pressed.emit()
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
			elif not _action_buttons.is_empty():
				_action_buttons[0].pressed.emit()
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
