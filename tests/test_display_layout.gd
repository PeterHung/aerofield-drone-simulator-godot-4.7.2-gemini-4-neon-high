extends SceneTree
## Display layout regression: full-pixel coverage across aspect ratios & fullscreen field toggle.

var app
var assertions: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func frames(count: int = 10) -> void:
	for i in range(count):
		await process_frame


func expect(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)


func expect_coverage(ctrl: Control, caption: String) -> void:
	var rect := ctrl.get_global_rect()
	var xform := root.get_final_transform()
	var tl := xform * rect.position
	var br := xform * rect.end
	expect(tl.distance_to(Vector2.ZERO) < 1.5, caption + " top/left gap: " + str(tl))
	expect(br.distance_to(Vector2(root.size)) < 1.5, caption + " bottom/right gap: " + str(br) + " vs " + str(root.size))


func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	app.auto_save_enabled = false
	root.add_child(app)
	current_scene = app
	await frames()

	expect(root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND, "window expands to display aspect ratio")
	for res in [
		Vector2i(1440, 900),
		Vector2i(1920, 1080),
		Vector2i(2560, 1200),
		Vector2i(3440, 1440),
		Vector2i(1600, 1200),
		Vector2i(1080, 720),
	]:
		root.size = res
		await frames()
		expect_coverage(app, "workstation " + str(res))

	root.size = Vector2i(1920, 1080)
	await frames()
	app._toggle_field()
	await frames()
	expect_coverage(app.field_card, "fullscreen field")
	expect(app.stats[0].is_visible_in_tree() and app.pause_button.is_visible_in_tree(), "fullscreen retains telemetry and pause")
	app._toggle_field()
	await frames()
	expect(app.header.visible and app.sidebar.visible and app.footer.visible, "exiting fullscreen restores workstation panels")
	expect(app.main_margin.get_theme_constant("margin_left") == 18, "exiting fullscreen restores workstation margin")

	print("DISPLAY RESULT: %d assertions, %d failures" % [assertions, failures.size()])
	app.queue_free()
	await frames(4)
	quit(0 if failures.is_empty() else 1)
