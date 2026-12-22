extends Control

signal opened
signal resumed
signal quit_requested
signal input_used(event: InputEvent)

const UserConfig := preload("res://user_config.gd")
const DISPLAY_PREFERENCES := "user://display.cfg"
const AUDIO_PREFERENCES := "user://audio.cfg"
const MASTER_BUS := 0
const STICK_MOVE_THRESHOLD := 0.55
const STICK_RESET_THRESHOLD := 0.25

var save_checkpoint: Callable
var clear_checkpoint_on_quit: Callable
var quit_without_save_detail := ""
var _heading: Label
var _detail: Label
var _controller_notice: Label
var _resume: Button
var _display_mode: Button
var _audio_mute: Button
var _quit: Button
var _quit_without_saving: Button
var _previous_focus: Control
var _confirming := false
var _restart_action: Callable
var _restart_label := ""
var _restart_detail := ""
var _pause_notice := ""
var _windowed_mode := Window.MODE_WINDOWED
var _windowed_size := Vector2i.ZERO
var _stick_directions: Dictionary[int, int] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_controller_connection_changed)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.07, 0.05, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 310
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#20271e")
	style.border_color = Color("#828c65")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	panel.add_child(rows)
	_heading = Label.new()
	_heading.add_theme_font_size_override("font_size", 25)
	rows.add_child(_heading)
	_detail = Label.new()
	_detail.add_theme_font_size_override("font_size", 16)
	rows.add_child(_detail)
	_controller_notice = Label.new()
	_controller_notice.add_theme_font_size_override("font_size", 16)
	_controller_notice.text = "Controller disconnected.\nReconnect or use another input."
	rows.add_child(_controller_notice)
	_controller_notice.hide()
	_resume = _add_button(rows, _back)
	if OS.has_feature("pc"):
		_display_mode = _add_button(rows, _toggle_fullscreen)
		_display_mode.tooltip_text = "Press F11 to switch display modes"
		# Read the size after the native window has settled on its new mode.
		get_window().size_changed.connect(_on_window_size_changed, CONNECT_DEFERRED)
		_remember_windowed_state()
		_restore_display_preference()
	_audio_mute = _add_button(rows, _toggle_audio_mute)
	_restore_audio_preference()
	_update_audio_label()
	_quit = _add_button(rows, _confirm_action)
	_quit_without_saving = _add_button(rows, _quit_game)
	_quit_without_saving.text = "Quit without saving"
	_quit_without_saving.hide()
	hide()


func _add_button(parent: VBoxContainer, action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = 48
	button.add_theme_font_size_override("font_size", 19)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func open(notice := "") -> void:
	if visible:
		return
	_pause_notice = notice
	_previous_focus = get_viewport().gui_get_focus_owner()
	opened.emit()
	get_tree().paused = true
	show()
	_show_confirmation(false)


func notify_controller_disconnected() -> void:
	open()
	_controller_notice.show()


func request_quit() -> void:
	open()
	if not _confirming or _restart_action.is_valid():
		_restart_action = Callable()
		_show_confirmation(true)


func request_restart(label: String, action: Callable, detail: String) -> void:
	if visible:
		return
	open()
	_restart_label = label
	_restart_detail = detail
	_restart_action = action
	_show_confirmation(true)


func _back() -> void:
	if _restart_action.is_valid():
		_show_confirmation(false)
	elif _confirming:
		_show_confirmation(false)
		return
	_controller_notice.hide()
	hide()
	get_tree().paused = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	resumed.emit()


func _confirm_action() -> void:
	if not _confirming:
		_show_confirmation(true)
		return
	if _restart_action.is_valid():
		if _restart_action.call():
			_back()
		else:
			_detail.text = "Could not clear your saved checkpoint.\nTry again or cancel."
		return
	if clear_checkpoint_on_quit.is_valid() and not clear_checkpoint_on_quit.call():
		_show_quit_failure("Could not clear the checkpoint.\nThe saved raid may return next time.",
			"Retry clearing checkpoint", "Quit anyway")
		return
	if save_checkpoint.is_valid() and not save_checkpoint.call():
		_show_quit_failure("Could not save the checkpoint.\nQuitting will discard your unsaved progress.",
			"Retry save", "Quit without saving")
		return
	_quit_game()


func _show_quit_failure(detail: String, retry_label: String, quit_label: String) -> void:
	_detail.text = detail
	_quit.text = retry_label
	_quit_without_saving.text = quit_label
	_quit_without_saving.show()
	_update_keyboard_focus()
	_quit.grab_focus()


func _quit_game() -> void:
	_save_display_preference()
	quit_requested.emit()


func _show_confirmation(confirming: bool) -> void:
	_confirming = confirming
	if not confirming:
		_restart_action = Callable()
	var restarting := _restart_action.is_valid()
	_heading.text = "Quit the game?" if confirming else "Raid paused"
	if restarting:
		_heading.text = _restart_label + "?"
		_detail.text = _restart_detail
	elif not confirming:
		_detail.text = _pause_notice
	elif clear_checkpoint_on_quit.is_valid():
		_detail.text = "Clear the captured raid's checkpoint\nbefore quitting."
	elif save_checkpoint.is_valid():
		_detail.text = "Resume at the exit with your secured loot.\nThe human starts a fresh patrol."
	else:
		_detail.text = quit_without_save_detail
	_detail.visible = not _detail.text.is_empty()
	_resume.text = "Cancel" if confirming else "Resume"
	_quit.text = "Save and quit" if save_checkpoint.is_valid() else "Quit to desktop"
	if restarting:
		_quit.text = _restart_label
	elif confirming and clear_checkpoint_on_quit.is_valid():
		_quit.text = "Clear checkpoint and quit"
	_quit_without_saving.hide()
	_audio_mute.visible = not confirming
	if _display_mode != null:
		_display_mode.visible = not confirming
		_update_display_label()
	_update_keyboard_focus()
	_resume.grab_focus()


func _fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


func _toggle_fullscreen() -> void:
	_set_fullscreen(not _fullscreen())
	_save_display_preference()


func _set_fullscreen(enabled: bool) -> void:
	var window := get_window()
	if enabled:
		_remember_windowed_state()
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = _windowed_mode
	_update_display_label()


func _restore_display_preference() -> void:
	if DisplayServer.get_name() == "headless" or _fullscreen():
		return
	var config := ConfigFile.new()
	if config.load(DISPLAY_PREFERENCES) != OK:
		return
	var saved_size: Variant = config.get_value("display", "windowed_size", Vector2i.ZERO)
	if saved_size is Vector2i and saved_size.x > 0 and saved_size.y > 0:
		_restore_windowed_size(saved_size)
	_remember_windowed_state()
	var maximized: Variant = config.get_value("display", "windowed_maximized", false)
	if maximized is bool and maximized:
		_windowed_mode = Window.MODE_MAXIMIZED
	var fullscreen: Variant = config.get_value("display", "fullscreen", false)
	if fullscreen is bool and fullscreen:
		get_window().mode = Window.MODE_FULLSCREEN
	elif _windowed_mode == Window.MODE_MAXIMIZED:
		get_window().mode = _windowed_mode
	_update_display_label()


func _restore_windowed_size(saved_size: Vector2i) -> void:
	var window := get_window()
	if window.mode != Window.MODE_WINDOWED:
		return
	var work_area := DisplayServer.screen_get_usable_rect(window.current_screen)
	var border := (window.get_size_with_decorations() - window.size).max(Vector2i.ZERO)
	var limit := work_area.size - border
	if limit.x <= 0 or limit.y <= 0:
		return
	window.size = saved_size.min(limit)
	var frame_position := window.get_position_with_decorations()
	var last_position := (work_area.end - window.get_size_with_decorations()).max(work_area.position)
	window.position += frame_position.clamp(work_area.position, last_position) - frame_position


func _remember_windowed_state() -> void:
	var window := get_window()
	if window.mode == Window.MODE_MAXIMIZED:
		_windowed_mode = Window.MODE_MAXIMIZED
	elif window.mode == Window.MODE_WINDOWED:
		_windowed_mode = Window.MODE_WINDOWED
		if window.size.x > 0 and window.size.y > 0:
			_windowed_size = window.size


func _on_window_size_changed() -> void:
	_remember_windowed_state()
	_update_display_label()


func _save_display_preference() -> void:
	if not OS.has_feature("pc") or DisplayServer.get_name() == "headless":
		return
	_remember_windowed_state()
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", _fullscreen())
	config.set_value("display", "windowed_size", _windowed_size)
	config.set_value("display", "windowed_maximized", _windowed_mode == Window.MODE_MAXIMIZED)
	var error := UserConfig.save(config, DISPLAY_PREFERENCES)
	if error != OK:
		push_warning("Could not save the display preference: %s" % error_string(error))


func _update_display_label() -> void:
	_display_mode.text = "Return to windowed" if _fullscreen() else "Enter fullscreen"


func _restore_audio_preference() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var config := ConfigFile.new()
	if config.load(AUDIO_PREFERENCES) == OK:
		var muted: Variant = config.get_value("audio", "muted", false)
		if muted is bool:
			AudioServer.set_bus_mute(MASTER_BUS, muted)


func _toggle_audio_mute() -> void:
	var muted := not AudioServer.is_bus_mute(MASTER_BUS)
	AudioServer.set_bus_mute(MASTER_BUS, muted)
	_update_audio_label()
	if DisplayServer.get_name() == "headless":
		return
	var config := ConfigFile.new()
	config.set_value("audio", "muted", muted)
	var error := UserConfig.save(config, AUDIO_PREFERENCES)
	if error != OK:
		push_warning("Could not save the audio preference: %s" % error_string(error))


func _update_audio_label() -> void:
	_audio_mute.text = "Unmute sound" if AudioServer.is_bus_mute(MASTER_BUS) else "Mute sound"


func _menu_buttons() -> Array[Button]:
	var buttons: Array[Button] = [_resume]
	if _display_mode != null and _display_mode.visible:
		buttons.append(_display_mode)
	if _audio_mute.visible:
		buttons.append(_audio_mute)
	buttons.append(_quit)
	if _quit_without_saving.visible:
		buttons.append(_quit_without_saving)
	return buttons


func _update_keyboard_focus() -> void:
	var buttons := _menu_buttons()
	for index in buttons.size():
		var button := buttons[index]
		var previous := button.get_path_to(buttons[posmod(index - 1, buttons.size())])
		var next := button.get_path_to(buttons[(index + 1) % buttons.size()])
		button.focus_neighbor_top = previous
		button.focus_neighbor_bottom = next
		button.focus_neighbor_left = NodePath(".")
		button.focus_neighbor_right = NodePath(".")
		button.focus_previous = previous
		button.focus_next = next


func _move_focus(direction: int) -> void:
	var buttons := _menu_buttons()
	var focused := buttons.find(get_viewport().gui_get_focus_owner())
	var next := posmod(focused + direction, buttons.size()) if focused >= 0 else 0
	buttons[next].grab_focus()


func _on_controller_connection_changed(device: int, _connected: bool) -> void:
	_stick_directions.erase(device)


func _controller_has_focus() -> bool:
	if not OS.has_feature("pc") or DisplayServer.get_name() == "headless":
		return true
	var window := get_window()
	return window.mode != Window.MODE_MINIMIZED and window.has_focus()


func _handle_stick(event: InputEventJoypadMotion) -> void:
	if visible:
		get_viewport().set_input_as_handled()
	var strength := absf(event.axis_value)
	if strength <= STICK_RESET_THRESHOLD:
		_stick_directions.erase(event.device)
		return
	if strength < STICK_MOVE_THRESHOLD:
		return
	var direction := 1 if event.axis_value > 0.0 else -1
	if _stick_directions.get(event.device, 0) == direction:
		return
	_stick_directions[event.device] = direction
	if visible and _controller_has_focus():
		input_used.emit(event)
		_move_focus(direction)


func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var pause_key: bool = event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE
		var fullscreen_key: bool = _display_mode != null and (event.physical_keycode == KEY_F11 or event.keycode == KEY_F11)
		if visible or pause_key or fullscreen_key:
			input_used.emit(event)
		if pause_key:
			if visible:
				_back()
			else:
				open()
		elif fullscreen_key:
			_toggle_fullscreen()
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
		_handle_stick(event)
	elif event is InputEventJoypadButton and event.pressed:
		if not _controller_has_focus():
			get_viewport().set_input_as_handled()
			return
		if visible or event.button_index == JOY_BUTTON_START:
			input_used.emit(event)
		if event.button_index == JOY_BUTTON_START and not visible:
			open()
		elif visible:
			match event.button_index:
				JOY_BUTTON_START, JOY_BUTTON_B:
					_back()
				JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP:
					_move_focus(1 if event.button_index == JOY_BUTTON_DPAD_DOWN else -1)
				JOY_BUTTON_A:
					var buttons := _menu_buttons()
					var focused := buttons.find(get_viewport().gui_get_focus_owner())
					buttons[maxi(0, focused)].pressed.emit()
				_:
					return
		else:
			return
		get_viewport().set_input_as_handled()
	elif visible and event is InputEventMouseButton and event.pressed:
		input_used.emit(event)
	elif visible and event is InputEventScreenTouch and event.pressed and not event.canceled:
		input_used.emit(event)
		for button in _menu_buttons():
			if button.get_global_rect().has_point(event.position):
				button.pressed.emit()
				break
		get_viewport().set_input_as_handled()