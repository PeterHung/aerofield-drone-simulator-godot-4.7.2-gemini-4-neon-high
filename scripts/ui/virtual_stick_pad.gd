class_name VirtualStickPad
extends Control
## Dual-mode mouse and multi-touch analog stick pad.

signal moved(value: Vector2)

var value: Vector2 = Vector2.ZERO
var caption: String = ""
var _pointer_id: int = -2


func _ready() -> void:
	custom_minimum_size = Vector2(134, 152)
	mouse_filter = Control.MOUSE_FILTER_STOP


func release() -> void:
	_pointer_id = -2
	value = Vector2.ZERO
	moved.emit(value)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _pointer_id == -2:
			_pointer_id = event.index
			move_pointer(event.position)
		elif not event.pressed and event.index == _pointer_id:
			release()
		accept_event()
	elif event is InputEventScreenDrag and event.index == _pointer_id:
		move_pointer(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _pointer_id == -2:
			_pointer_id = -1
			move_pointer(event.position)
		elif not event.pressed and _pointer_id == -1:
			release()
		accept_event()
	elif event is InputEventMouseMotion and _pointer_id == -1:
		move_pointer(event.position)
		accept_event()


func move_pointer(pos: Vector2) -> void:
	value = ((pos - Vector2(size.x * 0.5, 66.0)) / 48.0).limit_length(1.0)
	moved.emit(value)
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, 66.0)
	draw_circle(center, 58.0, Color(0.08, 0.16, 0.19, 0.76))
	draw_arc(center, 48.0, 0.0, TAU, 64, Color(0.82, 0.91, 0.89, 0.42), 1.5, true)
	draw_arc(center, 8.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.16), 1.0, true)
	draw_line(center - Vector2(40.0, 0.0), center + Vector2(40.0, 0.0), Color(1.0, 1.0, 1.0, 0.16))
	draw_line(center - Vector2(0.0, 40.0), center + Vector2(0.0, 40.0), Color(1.0, 1.0, 1.0, 0.16))
	draw_circle(center + value * 48.0, 18.0, Color("ea773d"))
	draw_string(get_theme_default_font(), Vector2(8.0, 142.0), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, 13, Color("e7efeb"))
