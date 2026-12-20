class_name GameInput
extends RefCounted
## Registers the game's input actions at startup (keyboard + gamepad).

static var _done := false


static func setup() -> void:
	if _done:
		return
	_done = true
	_keys("accelerate", [KEY_W, KEY_UP])
	_buttons("accelerate", [JOY_BUTTON_A])
	_axis("accelerate", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_keys("brake", [KEY_S, KEY_DOWN])
	_buttons("brake", [JOY_BUTTON_X])
	_axis("brake", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_keys("steer_left", [KEY_A, KEY_LEFT])
	_buttons("steer_left", [JOY_BUTTON_DPAD_LEFT])
	_axis("steer_left", JOY_AXIS_LEFT_X, -1.0)
	_keys("steer_right", [KEY_D, KEY_RIGHT])
	_buttons("steer_right", [JOY_BUTTON_DPAD_RIGHT])
	_axis("steer_right", JOY_AXIS_LEFT_X, 1.0)
	_keys("drift", [KEY_SPACE, KEY_SHIFT])
	_buttons("drift", [JOY_BUTTON_RIGHT_SHOULDER])
	_keys("item", [KEY_E, KEY_CTRL])
	_buttons("item", [JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER])
	_keys("nitro", [KEY_Q, KEY_F])
	_buttons("nitro", [JOY_BUTTON_Y])
	_keys("pause", [KEY_ESCAPE, KEY_P])
	_buttons("pause", [JOY_BUTTON_START])
	_keys("to_menu", [KEY_M, KEY_BACKSPACE])
	_buttons("to_menu", [JOY_BUTTON_BACK])
	_keys("next_track", [KEY_N])
	_buttons("next_track", [JOY_BUTTON_Y])
	# Split-screen: player 1 on WASD and the first pad, player 2 on the arrows,
	# the right-hand keys and the second pad.
	var sets := [
		[0, {"accelerate": [KEY_W], "brake": [KEY_S], "steer_left": [KEY_A], "steer_right": [KEY_D],
			"drift": [KEY_SPACE], "item": [KEY_E], "nitro": [KEY_Q]}],
		[1, {"accelerate": [KEY_UP], "brake": [KEY_DOWN], "steer_left": [KEY_LEFT], "steer_right": [KEY_RIGHT],
			"drift": [KEY_SHIFT], "item": [KEY_CTRL, KEY_ENTER], "nitro": [KEY_KP_0, KEY_SLASH]}],
	]
	for s: Array in sets:
		var dev: int = s[0]
		var keys: Dictionary = s[1]
		var p := "p%d_" % (dev + 1)
		for a: String in keys:
			_keys(p + a, keys[a])
		_pad(p + "accelerate", dev, [JOY_BUTTON_A], JOY_AXIS_TRIGGER_RIGHT, 1.0)
		_pad(p + "brake", dev, [JOY_BUTTON_X], JOY_AXIS_TRIGGER_LEFT, 1.0)
		_pad(p + "steer_left", dev, [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
		_pad(p + "steer_right", dev, [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
		_pad(p + "drift", dev, [JOY_BUTTON_RIGHT_SHOULDER], -1, 0.0)
		_pad(p + "item", dev, [JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER], -1, 0.0)
		_pad(p + "nitro", dev, [JOY_BUTTON_Y], -1, 0.0)


## Gamepad buttons (and optionally one axis) for a single pad.
static func _pad(action: String, device: int, buttons: Array, axis: int, value: float) -> void:
	_ensure(action)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.device = device
		e.button_index = b
		InputMap.action_add_event(action, e)
	if axis >= 0:
		var m := InputEventJoypadMotion.new()
		m.device = device
		m.axis = axis
		m.axis_value = value
		InputMap.action_add_event(action, m)


static func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)


static func _keys(action: String, keys: Array) -> void:
	_ensure(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)


static func _buttons(action: String, buttons: Array) -> void:
	_ensure(action)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)


static func _axis(action: String, axis: int, value: float) -> void:
	_ensure(action)
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	InputMap.action_add_event(action, e)
