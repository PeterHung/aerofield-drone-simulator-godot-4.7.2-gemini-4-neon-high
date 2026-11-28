class_name FlightInput
extends RefCounted
## Unified keyboard, standard gamepad, and touch virtual-stick controller
## with strict neutral-control gate across pause / focus / dialog transitions.

const Spec = preload("res://scripts/core/training_spec.gd")
const DEADZONE := 0.16
const EXPO := 1.35
const PRECISION_SCALE := 0.35

var needs_neutral: bool = true
var active_device: int = -1
var previous_buttons: Dictionary = {}
var left_stick: Vector2 = Vector2.ZERO
var right_stick: Vector2 = Vector2.ZERO
var status_text: String = "鍵盤可用 · 可連接遊戲手把"


func reset() -> void:
	needs_neutral = true
	left_stick = Vector2.ZERO
	right_stick = Vector2.ZERO


static func apply_curve(value: float) -> float:
	if not is_finite(value) or absf(value) <= DEADZONE:
		return 0.0
	var normalized := (minf(1.0, absf(value)) - DEADZONE) / (1.0 - DEADZONE)
	return signf(value) * pow(normalized, EXPO)


static func key_axis(positive: Array[int], negative: Array[int]) -> float:
	var pos := false
	var neg := false
	for k in positive:
		pos = pos or Input.is_physical_key_pressed(k)
	for k in negative:
		neg = neg or Input.is_physical_key_pressed(k)
	return float(pos) - float(neg)


func poll(blocked: bool = false) -> Dictionary:
	var pads := Input.get_connected_joypads()
	var known: Array[int] = []
	for pad in pads:
		if Input.is_joy_known(pad):
			known.append(pad)

	var next_device: int = active_device if active_device in known else (-1 if known.is_empty() else known[0])
	var disconnected := active_device != -1 and next_device != active_device
	if next_device != active_device:
		active_device = next_device
		previous_buttons.clear()
		reset()

	var axes := {
		"forward": key_axis([KEY_UP], [KEY_DOWN]),
		"right": key_axis([KEY_RIGHT], [KEY_LEFT]),
		"throttle": key_axis([KEY_W], [KEY_S]),
		"yaw": key_axis([KEY_E, KEY_D], [KEY_Q, KEY_A]),
	}

	var buttons := {}
	var pad_axes := Spec.zero_input()
	if active_device != -1:
		pad_axes = {
			"yaw": apply_curve(Input.get_joy_axis(active_device, JOY_AXIS_LEFT_X)),
			"throttle": -apply_curve(Input.get_joy_axis(active_device, JOY_AXIS_LEFT_Y)),
			"right": apply_curve(Input.get_joy_axis(active_device, JOY_AXIS_RIGHT_X)),
			"forward": -apply_curve(Input.get_joy_axis(active_device, JOY_AXIS_RIGHT_Y)),
		}
		for btn in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_START, JOY_BUTTON_LEFT_SHOULDER]:
			buttons[btn] = Input.is_joy_button_pressed(active_device, btn)

	var precision: bool = Input.is_physical_key_pressed(KEY_SHIFT) or buttons.get(JOY_BUTTON_LEFT_SHOULDER, false)

	for key in axes:
		var stick_val := 0.0
		match key:
			"yaw":
				stick_val = left_stick.x
			"throttle":
				stick_val = -left_stick.y
			"right":
				stick_val = right_stick.x
			"forward":
				stick_val = -right_stick.y
		axes[key] = clampf(axes[key] + pad_axes[key] + stick_val, -1.0, 1.0)

	var is_neutral := (
		not precision
		and not Input.is_physical_key_pressed(KEY_ENTER)
		and not Input.is_physical_key_pressed(KEY_SPACE)
		and not Input.is_physical_key_pressed(KEY_P)
		and not Input.is_physical_key_pressed(KEY_R)
	)
	for val in axes.values():
		is_neutral = is_neutral and is_zero_approx(val)
	for val in buttons.values():
		is_neutral = is_neutral and not val

	if blocked:
		needs_neutral = true
	elif is_neutral:
		needs_neutral = false

	var enabled := not blocked and not needs_neutral
	var out_axes := axes if enabled else Spec.zero_input()
	var result := {
		"input": out_axes,
		"primary": false,
		"pause": false,
		"emergency": false,
		"disconnected": disconnected,
		"precision": precision and enabled,
	}

	if enabled:
		result.primary = buttons.get(JOY_BUTTON_A, false) and not previous_buttons.get(JOY_BUTTON_A, false)
		result.pause = buttons.get(JOY_BUTTON_START, false) and not previous_buttons.get(JOY_BUTTON_START, false)
		result.emergency = buttons.get(JOY_BUTTON_X, false) and not previous_buttons.get(JOY_BUTTON_X, false)
		if precision:
			for key in result.input:
				result.input[key] *= PRECISION_SCALE

	previous_buttons = buttons
	if active_device != -1:
		status_text = "手把已連接 · " + Input.get_joy_name(active_device)
	elif not pads.is_empty():
		status_text = "手把沒有標準映射 · 請用鍵盤"
	else:
		status_text = "鍵盤可用 · 可連接遊戲手把"
	if needs_neutral:
		status_text = "請放開按鍵並將搖桿置中"
	return result
