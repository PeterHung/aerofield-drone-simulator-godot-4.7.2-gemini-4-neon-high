class_name MinimapPanel
extends Control
## Tactical 2D top-down radar showing field rings, P1-P7 cones, wind vector,
## planned route, flight breadcrumb trail, active target, and drone heading.

const Spec = preload("res://scripts/core/training_spec.gd")

var engine: FlightEngine
var show_route: bool = true
var _panel_style: StyleBoxFlat


func _ready() -> void:
	custom_minimum_size = Vector2(224, 174)
	mouse_filter = MOUSE_FILTER_IGNORE
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.075, 0.15, 0.18, 0.90)
	_panel_style.set_corner_radius_all(9)
	_panel_style.border_color = Color(1.0, 1.0, 1.0, 0.15)
	_panel_style.set_border_width_all(1)


func world_to_map(p: Vector3) -> Vector2:
	var g := Spec.field_geometry(engine.config.level)
	var px_per_m := minf((size.x - 30.0) / (g.half_length * 2.0 + 8.0), (size.y - 44.0) / (g.depth + 12.0))
	return Vector2(size.x * 0.5 + p.x * px_per_m, size.y - 20.0 - p.z * px_per_m)


func _draw() -> void:
	if engine == null:
		return
	var g := Spec.field_geometry(engine.config.level)
	var font := get_theme_default_font()

	draw_style_box(_panel_style, Rect2(Vector2.ZERO, size))
	draw_string(font, Vector2(12, 21), "考場俯視圖", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("c4d6ce"))

	var wind_label := "風 →" if engine.config.wind_from == 270 else "← 風"
	draw_string(font, Vector2(size.x - 56, 21), wind_label, HORIZONTAL_ALIGNMENT_RIGHT, 44, 11, Color("86d3c4"))

	var px_per_m := absf(world_to_map(Vector3(1.0, 0.0, 0.0)).x - world_to_map(Vector3.ZERO).x)

	# Figure-8 rings & Home pad
	for side in ["left", "right"]:
		for radius in [g.inner_radius, g.radius, g.outer_radius]:
			draw_arc(world_to_map(g[side]), radius * px_per_m, 0.0, TAU, 48, Color(0.72, 0.86, 0.74, 0.42), 1.0, true)
	draw_arc(world_to_map(Spec.HOME), 1.5 * px_per_m, 0.0, TAU, 24, Color("e9f3da"), 1.5, true)

	# Cones P1-P7
	for p in g.points.values():
		draw_circle(world_to_map(p), 2.0, Color("f08a4b"))

	# Pilot safety line
	draw_line(
		world_to_map(Vector3(-g.half_length, 0.0, 0.0)),
		world_to_map(Vector3(g.half_length, 0.0, 0.0)),
		Color("ed793f"),
		2.0,
		true
	)

	# Planned route & active waypoint
	if show_route and engine.config.mode == "guided":
		var route := engine.steps
		for i in range(1, route.size()):
			draw_line(world_to_map(route[i - 1].p), world_to_map(route[i].p), Color(1.0, 0.65, 0.35, 0.55), 1.2, true)
		var target := engine.current_step()
		if not target.is_empty():
			draw_circle(world_to_map(target.p), 4.2, Color("ff783e"))

	# Live flight trail
	if engine.trail.size() >= 2:
		var pts := PackedVector2Array()
		pts.resize(engine.trail.size())
		for i in range(engine.trail.size()):
			pts[i] = world_to_map(engine.trail[i])
		draw_polyline(pts, Color(0.36, 0.87, 0.85, 0.72), 1.5, true)

	# Drone heading chevron
	var pos := world_to_map(engine.flight.p)
	var a := deg_to_rad(engine.flight.yaw)
	var fwd := Vector2(sin(a), -cos(a))
	var right := Vector2(cos(a), sin(a))
	draw_colored_polygon(
		PackedVector2Array([pos + fwd * 7.5, pos - fwd * 4.2 - right * 4.2, pos - fwd * 4.2 + right * 4.2]),
		Color.WHITE
	)
