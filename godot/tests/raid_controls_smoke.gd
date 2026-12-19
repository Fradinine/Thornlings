extends SceneTree

const RaidControls := preload("res://raid_controls.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_check_controls")


func _check_controls() -> void:
	var hud := RaidControls.new()
	root.add_child(hud)
	await process_frame
	var viewport := Rect2(Vector2.ZERO, hud.size)
	_expect(hud._controls_hint.visible and viewport.encloses(hud._controls_hint.get_rect()),
		"Keyboard help fits on screen before any actions appear.")
	hud.show_footsteps(Vector2(hud.size.x * 0.5, 25), true)
	var footstep_center := hud._footsteps.get_rect().get_center()
	hud.show_guard_awareness(footstep_center + Vector2(-32, 28), "Spotted")
	_expect(hud._footsteps.visible and hud._guard_awareness.visible and
		not hud._footsteps.get_rect().intersects(hud._guard_awareness.get_rect()),
		"Footstep and pursuit captions are legible together.")
	var received: Array[String] = []
	hud.interact_requested.connect(func(id: String) -> void: received.append(id))
	var actions: Array[Dictionary] = [
		{"id": "hide", "label": "Hide in basket"},
		{"id": "loot", "label": "Take crumb"},
	]
	hud.show_raid(682, 0, 0, 1, 0.0, actions, "")
	var digit := InputEventKey.new()
	digit.physical_keycode = KEY_2
	digit.pressed = true
	root.push_input(digit, true)
	_expect(hud.input_mode == RaidControls.InputMode.KEYBOARD_MOUSE and received == ["loot"],
		"Keyboard selects and numbers the right-side actions.")
	var first := hud._action_buttons[0]
	var desktop_height := first.size.y
	_expect(hud._controls_hint.text.contains("WASD") and hud._controls_hint.position.x > hud.size.x * 0.5,
		"Keyboard instructions sit beside the action buttons.")

	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 0.12
	root.push_input(motion, true)
	_expect(hud.input_mode == RaidControls.InputMode.KEYBOARD_MOUSE, "Stick drift leaves the keyboard HUD in place.")
	motion.axis_value = 0.8
	root.push_input(motion, true)
	_expect(hud.input_mode == RaidControls.InputMode.CONTROLLER and hud._controls_hint.text.contains("A / Cross")
		and first.text == "Hide in basket", "The left stick reveals controller prompts.")
	var dpad := InputEventJoypadButton.new()
	dpad.button_index = JOY_BUTTON_DPAD_DOWN
	dpad.pressed = true
	root.push_input(dpad, true)
	_expect(root.gui_get_focus_owner() == first, "D-pad focus still selects the first contextual action.")

	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.position = first.get_global_rect().get_center()
	touch.pressed = true
	root.push_input(touch, true)
	_expect(hud.input_mode == RaidControls.InputMode.TOUCH and received == ["loot", "hide"],
		"The first tap uses the visible button even when the layout changes.")
	_expect(first == hud._action_buttons[0] and first.size.y > desktop_height
		and first.position.x > hud.size.x * 0.5 and not hud._controls_hint.visible,
		"Touch enlarges the same right-side buttons and hides desktop and gamepad hints.")
	var emulated_mouse := InputEventMouseMotion.new()
	emulated_mouse.device = InputEvent.DEVICE_ID_EMULATION
	emulated_mouse.relative = Vector2(20, 3)
	root.push_input(emulated_mouse, true)
	_expect(hud.input_mode == RaidControls.InputMode.TOUCH, "An emulated mouse event cannot disrupt touch mode.")

	var click := InputEventMouseButton.new()
	click.position = first.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	await process_frame
	_expect(hud.input_mode == RaidControls.InputMode.KEYBOARD_MOUSE and received == ["loot", "hide", "hide"],
		"The first desktop click can use the touch button and restore keyboard prompts.")
	if failures == 0:
		print("Adaptive HUD passed: keyboard, controller, touch, drift, pointer emulation, and actions during switches.")
	quit(0 if failures == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)
