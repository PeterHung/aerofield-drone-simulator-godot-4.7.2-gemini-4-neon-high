extends Control
## AEROFIELD workstation orchestrator (Godot 4.7.2).
## Connects FlightEngine, FlightInput, AirfieldScene, MinimapPanel,
## VirtualStickPad, FlightAudio, dialogs, auto-save, and fullscreen field view.

const Spec = preload("res://scripts/core/training_spec.gd")
const EngineScript = preload("res://scripts/core/flight_engine.gd")
const InputScript = preload("res://scripts/input/flight_input.gd")
const WorldScript = preload("res://scripts/scene/airfield_scene.gd")
const MapScript = preload("res://scripts/ui/minimap_panel.gd")
const StickScript = preload("res://scripts/ui/virtual_stick_pad.gd")
const AudioScript = preload("res://scripts/audio/flight_audio.gd")
const ThemeLib = preload("res://scripts/ui/hud_theme.gd")

var sim: FlightEngine = EngineScript.new()
var controls: FlightInput = InputScript.new()
var world: AirfieldScene
var audio: FlightAudio
var map: MinimapPanel

var header: HBoxContainer
var sidebar: PanelContainer
var footer: PanelContainer
var field_view: SubViewport
var main_margin: MarginContainer
var field_card: PanelContainer

var mode_option: OptionButton
var level_option: OptionButton
var assist_option: OptionButton
var wind_option: OptionButton
var module_buttons: Array[Button] = []

var title_label: Label
var english_label: Label
var prompt_label: Label
var detail_label: Label
var hint_label: Label
var progress_label: Label
var control_status_label: Label
var time_label: Label
var live_badge_label: Label
var stats: Array[Label] = []
var module_progress: ProgressBar

var primary_button: Button
var pause_button: Button
var repeat_button: Button
var skip_button: Button
var emergency_button: Button
var camera_buttons: Array[Button] = []
var route_button: CheckButton
var map_button: CheckButton

var paused_overlay: PanelContainer
var paused_label: Label
var field_prompt: Label
var left_stick: VirtualStickPad
var right_stick: VirtualStickPad

var results_dialog: AcceptDialog
var results_text: RichTextLabel
var audio_dialog: AcceptDialog
var sound_checks: Array[CheckButton] = []
var sound_status: Label
var export_dialog: FileDialog
var reset_dialog: ConfirmationDialog
var help_dialog: AcceptDialog

var fullscreen_field: bool = false
var previous_window_mode: int = DisplayServer.WINDOW_MODE_WINDOWED
var focused: bool = true
var popup_count: int = 0
var auto_save_enabled: bool = true

var _ui_age: float = 0.0
var _last_voice_token: String = ""
var _last_saved_sig: String = ""


func _ready() -> void:
	name = "AerofieldApp"
	theme = ThemeLib.build_theme()
	_build_ui()
	audio = AudioScript.new()
	add_child(audio)
	Input.joy_connection_changed.connect(_on_joy_changed)
	resized.connect(_on_resized)
	_on_resized()
	refresh_ui()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title("AEROFIELD · Godot 4.7 無人機飛行訓練")


func _make_label(parent: Node, text: String, font_size: int = 14, color: Color = ThemeLib.INK) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl


func _make_button(parent: Node, text: String, action: Callable, accent: bool = false) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size.y = 36
	if accent:
		btn.add_theme_stylebox_override("normal", ThemeLib.box(ThemeLib.ORANGE, ThemeLib.ORANGE, 7, 13, 8))
		btn.add_theme_stylebox_override("hover", ThemeLib.box(ThemeLib.ORANGE_HOVER, ThemeLib.ORANGE_HOVER, 7, 13, 8))
		btn.add_theme_stylebox_override("pressed", ThemeLib.box(ThemeLib.ORANGE_PRESS, ThemeLib.ORANGE_PRESS, 7, 13, 8))
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	parent.add_child(btn)
	btn.pressed.connect(action)
	return btn


func _make_option(parent: Node, caption: String, items: Array[String]) -> OptionButton:
	_make_label(parent, caption, 11, ThemeLib.MUTED)
	var opt := OptionButton.new()
	opt.custom_minimum_size.y = 32
	opt.size_flags_horizontal = SIZE_EXPAND_FILL
	for entry in items:
		opt.add_item(entry)
	opt.get_popup().about_to_popup.connect(_on_popup_opened)
	opt.get_popup().popup_hide.connect(_on_popup_closed)
	parent.add_child(opt)
	return opt


func _make_check(parent: Node, text: String, action: Callable) -> CheckButton:
	var chk := CheckButton.new()
	chk.text = text
	chk.focus_mode = Control.FOCUS_NONE
	chk.toggled.connect(action)
	parent.add_child(chk)
	return chk


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = ThemeLib.BG
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)

	main_margin = MarginContainer.new()
	main_margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for edge in ["left", "top", "right", "bottom"]:
		main_margin.add_theme_constant_override("margin_" + edge, 18)
	add_child(main_margin)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 14)
	main_margin.add_child(root_col)

	# Header Bar
	header = HBoxContainer.new()
	header.custom_minimum_size.y = 52
	header.add_theme_constant_override("separation", 14)
	root_col.add_child(header)

	var logo := PanelContainer.new()
	logo.add_theme_stylebox_override("panel", ThemeLib.box(ThemeLib.NAVY, Color(0, 0, 0, 0), 10, 10, 6))
	header.add_child(logo)
	_make_label(logo, " A ", 24, ThemeLib.ORANGE)

	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = SIZE_EXPAND_FILL
	brand.add_theme_constant_override("separation", 0)
	header.add_child(brand)
	_make_label(brand, "AEROFIELD", 23, ThemeLib.INK)
	_make_label(brand, "無人機術科飛行訓練工作站  /  GODOT 4.7.2 · v2.0.2", 11, ThemeLib.MUTED)

	time_label = _make_label(header, "剩餘 30:00", 13, ThemeLib.MUTED)
	_make_button(header, "訓練紀錄", _show_results)
	_make_button(header, "聲音", _show_audio)
	_make_button(header, "操作說明", _show_help)

	# Main Content Split
	var content := HBoxContainer.new()
	content.size_flags_vertical = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	root_col.add_child(content)

	# Left Sidebar
	sidebar = PanelContainer.new()
	sidebar.custom_minimum_size.x = 286
	sidebar.add_theme_stylebox_override("panel", ThemeLib.box(Color.WHITE, Color("e0e6de"), 12, 16, 14))
	content.add_child(sidebar)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sidebar.add_child(scroll)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	scroll.add_child(left_col)

	_make_label(left_col, "訓練科目", 17)
	_make_label(left_col, "循序練習 A–G 七科，建立穩定節奏。", 11, ThemeLib.MUTED)

	module_buttons.clear()
	for i in range(7):
		var item := Spec.MODULES[i]
		var btn := _make_button(left_col, "%s   %s" % [item.code, item.title], _choose.bind(i))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size.y = 40
		btn.add_theme_font_size_override("font_size", 13)
		module_buttons.append(btn)

	left_col.add_child(HSeparator.new())
	_make_label(left_col, "訓練設定", 15)

	mode_option = _make_option(left_col, "練習方式", ["導引練習", "獨立練習 · 依序七科"])
	level_option = _make_option(left_col, "考場級別", ["I 級 · 80 × 20 m", "II 級 · 120 × 30 m", "III 級 · 160 × 40 m"])
	assist_option = _make_option(left_col, "飛行模式", ["定位模式（註記）· 自動煞停", "姿態模式（一般測驗）· 保留風漂"])
	wind_option = _make_option(left_col, "來風方向", ["左側來風 · 270°", "右側來風 · 90°"])

	mode_option.item_selected.connect(_on_setting_changed)
	level_option.item_selected.connect(_on_setting_changed)
	assist_option.item_selected.connect(_on_setting_changed)
	wind_option.item_selected.connect(_on_setting_changed)

	var reset_btn := _make_button(left_col, "開始新訓練", _request_reset)
	reset_btn.custom_minimum_size.y = 34

	var disclaimer := _make_label(left_col, "S 表示練習完成；容差屬模擬設定，供練習參考。", 11, ThemeLib.MUTED)
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Right Workstation Area
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	content.add_child(right_col)

	# 3D Viewport Card
	field_card = PanelContainer.new()
	field_card.size_flags_vertical = SIZE_EXPAND_FILL
	field_card.add_theme_stylebox_override("panel", ThemeLib.box(Color("d2e1d7"), Color("d4ded6"), 12, 0, 0))
	right_col.add_child(field_card)

	var layer := Control.new()
	layer.custom_minimum_size = Vector2(560, 310)
	field_card.add_child(layer)

	var vp_container := SubViewportContainer.new()
	vp_container.stretch = true
	vp_container.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vp_container.mouse_filter = MOUSE_FILTER_IGNORE
	layer.add_child(vp_container)

	field_view = SubViewport.new()
	field_view.size = Vector2i(1024, 560)
	field_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	field_view.msaa_3d = Viewport.MSAA_2X
	vp_container.add_child(field_view)

	world = WorldScript.new()
	world.engine = sim
	field_view.add_child(world)

	# HUD Overlay inside 3D Viewport
	var overlay := MarginContainer.new()
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for edge in ["left", "top", "right", "bottom"]:
		overlay.add_theme_constant_override("margin_" + edge, 14)
	overlay.mouse_filter = MOUSE_FILTER_PASS
	layer.add_child(overlay)

	var overlay_col := VBoxContainer.new()
	overlay_col.mouse_filter = MOUSE_FILTER_PASS
	overlay_col.add_theme_constant_override("separation", 10)
	overlay.add_child(overlay_col)

	var scene_top := HBoxContainer.new()
	scene_top.add_theme_constant_override("separation", 8)
	overlay_col.add_child(scene_top)

	var live_pill := PanelContainer.new()
	live_pill.add_theme_stylebox_override("panel", ThemeLib.box(ThemeLib.NAVY, Color(0, 0, 0, 0), 6, 10, 6))
	scene_top.add_child(live_pill)
	live_badge_label = _make_label(live_pill, "LIVE  /  即時考場", 11, Color("f1f4e9"))

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	scene_top.add_child(top_spacer)

	camera_buttons.clear()
	for entry in [["目視", "observer"], ["跟隨", "follow"], ["FPV", "fpv"], ["俯視", "top"]]:
		var cb := _make_button(scene_top, entry[0], _set_camera.bind(entry[1]))
		cb.custom_minimum_size.y = 32
		cb.add_theme_font_size_override("font_size", 12)
		camera_buttons.append(cb)
	var fs_btn := _make_button(scene_top, "全螢幕", _toggle_field)
	fs_btn.custom_minimum_size.y = 32
	fs_btn.add_theme_font_size_override("font_size", 12)

	var mid_row := HBoxContainer.new()
	mid_row.size_flags_vertical = SIZE_EXPAND_FILL
	mid_row.mouse_filter = MOUSE_FILTER_IGNORE
	overlay_col.add_child(mid_row)

	var mid_spacer := Control.new()
	mid_spacer.mouse_filter = MOUSE_FILTER_IGNORE
	mid_spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	mid_row.add_child(mid_spacer)

	map = MapScript.new()
	map.engine = sim
	map.size_flags_vertical = SIZE_SHRINK_BEGIN
	mid_row.add_child(map)

	var sticks_row := HBoxContainer.new()
	sticks_row.mouse_filter = MOUSE_FILTER_IGNORE
	overlay_col.add_child(sticks_row)

	left_stick = StickScript.new()
	left_stick.caption = "高度 / 轉向"
	left_stick.visible = false
	left_stick.moved.connect(func(v: Vector2) -> void: controls.left_stick = v)
	sticks_row.add_child(left_stick)

	var stick_spacer := Control.new()
	stick_spacer.mouse_filter = MOUSE_FILTER_IGNORE
	stick_spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	sticks_row.add_child(stick_spacer)

	right_stick = StickScript.new()
	right_stick.caption = "前後 / 平移"
	right_stick.visible = false
	right_stick.moved.connect(func(v: Vector2) -> void: controls.right_stick = v)
	sticks_row.add_child(right_stick)

	field_prompt = _make_label(overlay_col, "", 14, Color("fff7e6"))
	field_prompt.visible = false
	field_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Telemetry Strip
	var telemetry := PanelContainer.new()
	telemetry.add_theme_stylebox_override("panel", ThemeLib.box(Color(0.09, 0.18, 0.20, 0.94), Color(1, 1, 1, 0.12), 8, 14, 10))
	overlay_col.add_child(telemetry)

	var telem_row := HBoxContainer.new()
	telem_row.add_theme_constant_override("separation", 14)
	telemetry.add_child(telem_row)

	stats.clear()
	for caption in ["高度 m", "水平速度 m/s", "升降 m/s", "航向 °", "電量 %", "訓練時間"]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 0)
		telem_row.add_child(cell)
		_make_label(cell, caption, 10, Color("a9c1b7"))
		stats.append(_make_label(cell, "0.0", 21, Color("f3f6e8")))

	pause_button = _make_button(telem_row, "暫停  P", _toggle_pause)

	# Pause Overlay
	paused_overlay = PanelContainer.new()
	paused_overlay.set_anchors_and_offsets_preset(PRESET_CENTER)
	paused_overlay.position = Vector2(-145, -58)
	paused_overlay.custom_minimum_size = Vector2(290, 116)
	paused_overlay.add_theme_stylebox_override("panel", ThemeLib.box(Color(0.09, 0.17, 0.19, 0.96), ThemeLib.ORANGE, 12, 20, 16))
	paused_overlay.visible = false
	layer.add_child(paused_overlay)

	var paused_col := VBoxContainer.new()
	paused_col.add_theme_constant_override("separation", 8)
	paused_overlay.add_child(paused_col)
	paused_label = _make_label(paused_col, "訓練已暫停", 20, Color.WHITE)
	paused_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var paused_hint := _make_label(paused_col, "放開按鍵後，按 P 或繼續按鈕", 11, Color("bbcfc2"))
	paused_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_button(paused_col, "繼續訓練", _toggle_pause, true)

	# Bottom Guidance Footer
	footer = PanelContainer.new()
	footer.add_theme_stylebox_override("panel", ThemeLib.box(Color.WHITE, Color("e0e6de"), 12, 18, 14))
	right_col.add_child(footer)

	var footer_col := VBoxContainer.new()
	footer_col.add_theme_constant_override("separation", 6)
	footer.add_child(footer_col)

	var heading_row := HBoxContainer.new()
	footer_col.add_child(heading_row)
	title_label = _make_label(heading_row, "", 19)
	title_label.size_flags_horizontal = SIZE_EXPAND_FILL
	english_label = _make_label(heading_row, "", 10, ThemeLib.MUTED)

	prompt_label = _make_label(footer_col, "", 15, ThemeLib.INK)
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label = _make_label(footer_col, "", 12, ThemeLib.MUTED)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label = _make_label(footer_col, "", 12, Color("be5e2e"))
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 10)
	footer_col.add_child(progress_row)
	progress_label = _make_label(progress_row, "", 11, ThemeLib.MUTED)
	module_progress = ProgressBar.new()
	module_progress.size_flags_horizontal = SIZE_EXPAND_FILL
	module_progress.size_flags_vertical = SIZE_SHRINK_CENTER
	module_progress.custom_minimum_size.y = 7
	module_progress.show_percentage = false
	module_progress.add_theme_stylebox_override("background", ThemeLib.box(Color("eef2e9"), Color(0, 0, 0, 0), 3, 0, 0))
	module_progress.add_theme_stylebox_override("fill", ThemeLib.box(ThemeLib.ORANGE, Color(0, 0, 0, 0), 3, 0, 0))
	progress_row.add_child(module_progress)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	footer_col.add_child(actions)

	primary_button = _make_button(actions, "開始科目  Enter", _primary, true)
	emergency_button = _make_button(actions, "緊急返航  R", _emergency)
	repeat_button = _make_button(actions, "重練", _repeat)
	skip_button = _make_button(actions, "略過", _skip)

	var action_spacer := Control.new()
	action_spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(action_spacer)

	route_button = _make_check(actions, "航線", _on_route_changed)
	route_button.button_pressed = true
	map_button = _make_check(actions, "俯視圖", func(v: bool) -> void: map.visible = v)
	map_button.button_pressed = true
	_make_check(actions, "搖桿", _on_sticks_changed)

	control_status_label = _make_label(
		right_col,
		"鍵盤可用 · ↑↓←→ 移動  /  W S 高度  /  Q E 轉向  /  Shift 微調",
		11,
		ThemeLib.MUTED
	)

	_build_dialogs()


func _build_dialogs() -> void:
	results_dialog = AcceptDialog.new()
	results_dialog.title = "AEROFIELD · 訓練紀錄"
	results_dialog.min_size = Vector2i(740, 480)
	add_child(results_dialog)
	var res_col := VBoxContainer.new()
	results_dialog.add_child(res_col)
	results_text = RichTextLabel.new()
	results_text.bbcode_enabled = true
	results_text.custom_minimum_size = Vector2(700, 360)
	results_text.size_flags_vertical = SIZE_EXPAND_FILL
	results_text.add_theme_color_override("default_color", ThemeLib.INK)
	res_col.add_child(results_text)
	_make_button(res_col, "匯出 JSON 訓練紀錄", _export_records)
	_watch_dialog(results_dialog)

	audio_dialog = AcceptDialog.new()
	audio_dialog.title = "聲音設定"
	audio_dialog.min_size = Vector2i(460, 300)
	add_child(audio_dialog)
	var sound_col := VBoxContainer.new()
	sound_col.add_theme_constant_override("separation", 12)
	audio_dialog.add_child(sound_col)
	sound_checks.append(_make_check(sound_col, "中文語音提示", _on_voice_toggled))
	sound_checks.append(_make_check(sound_col, "飛行與操作音效", func(v: bool) -> void:
		audio.effects_enabled = v
		audio.beep()
	))
	sound_checks.append(_make_check(sound_col, "背景音樂", func(v: bool) -> void: audio.music_enabled = v))
	sound_status = _make_label(sound_col, "", 12, ThemeLib.MUTED)
	_make_button(sound_col, "全部關閉", _mute_all)
	_watch_dialog(audio_dialog)

	help_dialog = AcceptDialog.new()
	help_dialog.title = "操作說明"
	help_dialog.min_size = Vector2i(670, 470)
	add_child(help_dialog)
	var help_text := _make_label(
		help_dialog,
		"Enter：開始／口令確認／檢查確認／下一科\n"
		+ "Space：啟動馬達　　P：暫停／繼續　　F11／Esc：考場全螢幕／返回\n"
		+ "W／S：上升／下降　　Q／E（A／D）：機頭左轉／右轉\n"
		+ "↑／↓：依機頭方向前進／後退　　←／→：左右平移\n"
		+ "Shift（按住）：35% 慢速微調　　R：F 科緊急口令／口誦確認\n\n"
		+ "標準手把：左搖桿高度與轉向，右搖桿移動。\n"
		+ "A／×：確認　X／□：緊急口令　Start：暫停　LB／L1：微調\n"
		+ "重新連接、返回視窗或關閉對話框後，須先放開按鍵並置中。\n\n"
		+ "勾選「搖桿」可使用滑鼠或多點觸控雙搖桿。\n"
		+ "獨立練習：依序七科、鎖定目視視角、停用引導與跳科。\n"
		+ "S：練習完成　U：中止　N：略過；僅供練習參考，不代表正式鑑評成績。\n"
		+ "訓練結果自動儲存在本機，並支援匯出 JSON。",
		14
	)
	help_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_text.custom_minimum_size = Vector2(620, 390)
	_watch_dialog(help_dialog)

	export_dialog = FileDialog.new()
	export_dialog.title = "儲存訓練紀錄"
	export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	export_dialog.filters = PackedStringArray(["*.json ; JSON 訓練紀錄"])
	export_dialog.min_size = Vector2i(800, 500)
	export_dialog.file_selected.connect(_save_export)
	add_child(export_dialog)
	_watch_dialog(export_dialog)

	reset_dialog = ConfirmationDialog.new()
	reset_dialog.title = "開始新訓練"
	reset_dialog.dialog_text = "目前紀錄已自動存到本機。開始新訓練將重設畫面上的科目與進度。"
	reset_dialog.confirmed.connect(_reset_session)
	add_child(reset_dialog)
	_watch_dialog(reset_dialog)


func _watch_dialog(dialog: Window) -> void:
	dialog.about_to_popup.connect(_on_popup_opened)
	dialog.visibility_changed.connect(_on_dialog_visibility.bind(dialog))


func _on_popup_opened() -> void:
	popup_count += 1
	controls.reset()
	if sim.phase in ["active", "declaration", "checklist", "awaitingEnd"]:
		sim.paused = true
	if audio != null:
		audio.stop_voice()


func _on_popup_closed() -> void:
	popup_count = maxi(0, popup_count - 1)
	controls.reset()
	if left_stick != null:
		left_stick.release()
		right_stick.release()
	refresh_ui()


func _on_dialog_visibility(dialog: Window) -> void:
	if not dialog.visible:
		_on_popup_closed()


func _physics_process(dt: float) -> void:
	var polled := controls.poll(not focused or popup_count > 0)
	if polled.disconnected and sim.phase in ["active", "declaration", "checklist", "awaitingEnd"]:
		sim.paused = true
	if polled.pause:
		_toggle_pause()
	if polled.primary:
		_primary()
	if polled.emergency:
		_emergency()
	sim.tick(polled.input, dt)


func _process(dt: float) -> void:
	if world != null:
		world.update_view(dt)
	if audio != null:
		audio.update_flight(sim)
	_ui_age += dt
	if _ui_age >= 0.08:
		_ui_age = 0.0
		refresh_ui()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and popup_count == 0 and focused:
		var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if controls.needs_neutral and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_R]:
			return
		match key:
			KEY_ENTER, KEY_KP_ENTER:
				_primary()
				get_viewport().set_input_as_handled()
			KEY_SPACE:
				sim.arm()
				get_viewport().set_input_as_handled()
			KEY_P:
				_toggle_pause()
				get_viewport().set_input_as_handled()
			KEY_R:
				_emergency()
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if fullscreen_field:
					_toggle_field()
			KEY_F11:
				_toggle_field()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
		controls.reset()
		if sim.phase in ["active", "declaration", "checklist", "awaitingEnd"]:
			sim.paused = true
		if audio != null:
			audio.set_focused(false)
		if left_stick != null:
			left_stick.release()
			right_stick.release()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true
		controls.reset()
		if audio != null:
			audio.set_focused(true)


func _on_joy_changed(_device: int, connected: bool) -> void:
	controls.reset()
	if not connected and sim.phase in ["active", "declaration", "awaitingEnd", "checklist"]:
		sim.paused = true


func _primary() -> void:
	if not focused or popup_count > 0:
		return
	sim.primary()
	audio.beep()
	refresh_ui()


func _toggle_pause() -> void:
	if popup_count > 0 or sim.phase not in ["active", "declaration", "checklist", "awaitingEnd"]:
		return
	sim.paused = not sim.paused
	controls.reset()
	left_stick.release()
	right_stick.release()
	audio.stop_voice()
	audio.speak("訓練已暫停" if sim.paused else "繼續訓練")
	refresh_ui()


func _emergency() -> void:
	if sim.emergency_origin != null and sim.phase == "declaration":
		sim.confirm_start()
	else:
		sim.trigger_emergency()
	audio.beep(440.0)
	refresh_ui()


func _choose(index: int) -> void:
	sim.choose(index)
	controls.reset()
	refresh_ui()


func _skip() -> void:
	sim.skip()
	refresh_ui()


func _repeat() -> void:
	sim.repeat()
	controls.reset()
	refresh_ui()


func _on_setting_changed(_index: int) -> void:
	if sim.phase != "briefing" or sim.session_elapsed > 0.0:
		return
	sim.config = {
		"mode": "guided" if mode_option.selected == 0 else "mock",
		"level": ["I", "II", "III"][level_option.selected],
		"assist": "position" if assist_option.selected == 0 else "attitude",
		"wind_from": 270 if wind_option.selected == 0 else 90,
	}
	if sim.config.mode == "mock":
		sim.module_index = 0
		world.camera_mode = "observer"
	refresh_ui()


func _set_camera(mode: String) -> void:
	if sim.config.mode == "guided":
		world.camera_mode = mode
	refresh_ui()


func _on_route_changed(value: bool) -> void:
	world.show_route = value
	map.show_route = value


func _on_sticks_changed(value: bool) -> void:
	left_stick.visible = value
	right_stick.visible = value
	left_stick.release()
	right_stick.release()
	controls.reset()


func _toggle_field() -> void:
	if not fullscreen_field and DisplayServer.get_name() != "headless":
		previous_window_mode = DisplayServer.window_get_mode()
	fullscreen_field = not fullscreen_field
	header.visible = not fullscreen_field
	sidebar.visible = not fullscreen_field
	footer.visible = not fullscreen_field
	control_status_label.visible = not fullscreen_field
	field_prompt.visible = fullscreen_field
	for edge in ["left", "top", "right", "bottom"]:
		main_margin.add_theme_constant_override("margin_" + edge, 0 if fullscreen_field else 18)
	field_card.add_theme_stylebox_override(
		"panel",
		ThemeLib.box(
			Color("d2e1d7"),
			Color(0, 0, 0, 0) if fullscreen_field else Color("d4ded6"),
			0 if fullscreen_field else 12,
			0,
			0
		)
	)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen_field else previous_window_mode
		)


func _on_resized() -> void:
	if sidebar != null:
		sidebar.custom_minimum_size.x = 256 if size.x < 1250.0 else 286
	if english_label != null:
		english_label.visible = size.x >= 1250.0
	if map != null:
		map.custom_minimum_size = Vector2(180, 144) if size.x < 1250.0 else Vector2(224, 174)


func refresh_ui() -> void:
	if title_label == null:
		return
	var mod := sim.module()
	var is_mock: bool = sim.config.mode == "mock"
	var locked := sim.phase not in ["briefing", "result", "complete"]

	for i in range(7):
		var code: String = Spec.MODULES[i].code
		var grade: String = sim.results[code].grade if sim.results.has(code) else ""
		module_buttons[i].text = "%s   %s%s" % [code, Spec.MODULES[i].title, "   " + grade if not grade.is_empty() else ""]
		module_buttons[i].disabled = is_mock or locked
		var is_cur := i == sim.module_index
		module_buttons[i].add_theme_stylebox_override(
			"normal",
			ThemeLib.box(ThemeLib.SURFACE_ALT if is_cur else Color.WHITE, ThemeLib.ORANGE if is_cur else Color("e3e9e0"), 7, 10, 7)
		)
		module_buttons[i].add_theme_stylebox_override(
			"disabled",
			ThemeLib.box(ThemeLib.SURFACE_ALT if is_cur else Color("f6f7f2"), ThemeLib.ORANGE if is_cur else Color("e3e9e0"), 7, 10, 7)
		)

	title_label.text = "%s  /  %s" % [mod.code, mod.title]
	english_label.text = mod.english
	prompt_label.text = sim.instruction()
	detail_label.text = ""

	if sim.phase == "checklist":
		var list := Spec.checklist_for(mod.code)
		if sim.checked < list.size():
			prompt_label.text = list[sim.checked].title
			detail_label.text = list[sim.checked].detail
			if mod.code == "A" and sim.checked == 10:
				var parts: Array[String] = []
				for i in range(8):
					var mark := "✓ " if (sim.controls_mask & (1 << i)) != 0 else "○ "
					parts.append(mark + Spec.CONTROL_CHECKS[i].title)
				detail_label.text = "  ".join(parts)

	hint_label.text = sim.correction_hint() if sim.phase in ["active", "awaitingEnd"] else sim.notice
	hint_label.visible = not hint_label.text.is_empty()
	detail_label.visible = not detail_label.text.is_empty()

	var total_steps := Spec.checklist_for(mod.code).size() if mod.code in ["A", "G"] else sim.steps.size()
	var done_steps := sim.checked if mod.code in ["A", "G"] else sim.step_index
	progress_label.text = "步驟 %d / %d" % [mini(done_steps + 1, total_steps), total_steps] if total_steps > 0 else "準備就緒"
	var cur := sim.current_step()
	if not cur.is_empty() and cur.kind == "hold" and cur.seconds > 0.0:
		progress_label.text += "   ·   有效停懸 %.1f / %.0f 秒" % [sim.stable_for, cur.seconds]
	module_progress.value = 100.0 * float(done_steps) / float(total_steps) if total_steps > 0 else 0.0

	# Telemetry values
	stats[0].text = "%.1f" % sim.flight.p.y
	stats[1].text = "%.1f" % Vector2(sim.flight.v.x, sim.flight.v.z).length()
	stats[2].text = "%+.1f" % sim.flight.v.y
	stats[3].text = "%03d" % int(sim.flight.yaw)
	stats[4].text = "%d" % int(sim.flight.battery)
	stats[5].text = EngineScript.format_time(sim.elapsed)
	time_label.text = "飛行時限 " + EngineScript.format_time(maxf(0.0, 1800.0 - sim.total_elapsed))

	var assist_str := "定位" if sim.config.assist == "position" else "姿態"
	live_badge_label.text = "LIVE  /  %s級 · %s · 風%d°" % [sim.config.level, assist_str, int(sim.config.wind_from)]

	var primary_labels := {
		"briefing": "開始科目  Enter",
		"declaration": "已口誦 · 確認  Enter",
		"checklist": "完成檢查 · 確認  Enter",
		"active": "啟動馬達  Space",
		"awaitingEnd": "已口誦結束 · 確認",
		"result": "下一科  Enter",
		"complete": "訓練已結束",
	}
	primary_button.text = primary_labels[sim.phase]
	primary_button.disabled = (
		sim.paused
		or sim.phase == "complete"
		or (sim.phase == "active" and sim.flight.armed)
		or (sim.phase == "awaitingEnd" and not sim.end_ready)
	)
	pause_button.text = "繼續  P" if sim.paused else "暫停  P"
	pause_button.disabled = sim.phase not in ["active", "declaration", "checklist", "awaitingEnd"]
	paused_overlay.visible = sim.paused and popup_count == 0
	paused_label.text = "訓練已暫停"

	emergency_button.visible = mod.code == "F" and sim.phase in ["active", "declaration"]
	emergency_button.text = "口誦確認  R" if sim.emergency_origin != null else "緊急返航  R"
	emergency_button.disabled = sim.paused or (sim.emergency_origin == null and (not sim.flight.armed or sim.flight.p.y < 1.0))

	repeat_button.visible = not is_mock and sim.phase == "result"
	skip_button.visible = not is_mock and sim.phase in ["briefing", "declaration", "active", "checklist", "awaitingEnd"]

	for opt in [mode_option, level_option, assist_option, wind_option]:
		opt.disabled = sim.phase != "briefing" or sim.session_elapsed > 0.0

	var cam_modes := ["observer", "follow", "fpv", "top"]
	for i in range(camera_buttons.size()):
		camera_buttons[i].disabled = is_mock
		camera_buttons[i].modulate = Color("fff1df") if world.camera_mode == cam_modes[i] else Color.WHITE

	route_button.disabled = is_mock
	map_button.disabled = is_mock
	map.visible = map_button.button_pressed and not is_mock
	world.show_route = route_button.button_pressed and not is_mock
	map.show_route = world.show_route
	map.queue_redraw()

	control_status_label.text = controls.status_text + "   ·   ↑↓←→ 移動  /  W S 高度  /  Q E 轉向  /  Shift 微調"
	field_prompt.text = prompt_label.text

	var voice_token := "%s:%s:%d:%d:%s" % [mod.code, sim.phase, sim.step_index, sim.checked, str(sim.paused)]
	if voice_token != _last_voice_token and audio != null:
		if not sim.paused:
			audio.speak(prompt_label.text)
			if not _last_voice_token.is_empty():
				audio.beep(720.0 if sim.phase != "result" else 880.0)
		_last_voice_token = voice_token

	var sig := JSON.stringify(sim.results)
	if auto_save_enabled and sig != _last_saved_sig and not sim.results.is_empty():
		_last_saved_sig = sig
		_save_record("user://last_training.json")


func _show_results() -> void:
	var note := "定位模式" if sim.config.assist == "position" else "一般測驗"
	var txt := (
		"[font_size=21]本次訓練紀錄（無人多旋翼機基本級）[/font_size]\n"
		+ "級別 %s   ·   測驗註記：%s   ·   飛行測驗累計 %s（不含前後檢查，上限 30:00）\n"
		+ "S 練習完成 / U 中止 / N 略過\n\n"
	) % [sim.config.level, note, EngineScript.format_time(sim.total_elapsed)]
	for item in Spec.MODULES:
		txt += "[b]%s  %s[/b]\n" % [item.code, item.title]
		if sim.results.has(item.code):
			var r: Dictionary = sim.results[item.code]
			txt += "%s   ·   %s   ·   需修正 %.1f 秒\n%s\n" % [r.grade, EngineScript.format_time(r.duration), r.faults, r.reason]
			for key in r.deviation_seconds:
				if r.deviation_seconds[key] > 0.05:
					txt += "%s %.1f 秒   " % [Spec.DEVIATION_LABELS[key], r.deviation_seconds[key]]
			txt += "\n\n"
		else:
			txt += "尚未完成\n\n"
	txt += "紀錄自動儲存於本機 last_training.json；可另匯出保存。"
	results_text.text = txt
	results_dialog.popup_centered()


func _show_audio() -> void:
	audio.refresh_voices()
	sound_status.text = audio.voice_status + "\n重新開啟程式時，聲音皆預設關閉。"
	audio_dialog.popup_centered()


func _show_help() -> void:
	help_dialog.popup_centered()


func _mute_all() -> void:
	audio.mute_all()
	for chk in sound_checks:
		chk.set_pressed_no_signal(false)


func _export_records() -> void:
	var filename := "AEROFIELD-" + Time.get_date_string_from_system() + ".json"
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(
			JSON.stringify(sim.export_data(), "\t").to_utf8_buffer(),
			filename,
			"application/json"
		)
		return
	export_dialog.current_file = filename
	export_dialog.popup_centered()


func _save_record(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(sim.export_data(), "\t"))
	file.close()
	return OK


func _save_export(path: String) -> void:
	var err := _save_record(path)
	sim.notice = "紀錄已儲存：" + path if err == OK else "儲存失敗：" + error_string(err)
	refresh_ui()


func _request_reset() -> void:
	reset_dialog.popup_centered()


func _reset_session() -> void:
	if auto_save_enabled and not sim.results.is_empty():
		var stamp := str(Time.get_unix_time_from_system()).replace(".", "-")
		_save_record("user://training-" + stamp + ".json")
	sim = EngineScript.new(sim.config)
	world.engine = sim
	map.engine = sim
	controls.reset()
	_last_saved_sig = ""
	mode_option.disabled = false
	level_option.disabled = false
	assist_option.disabled = false
	wind_option.disabled = false
	refresh_ui()


func _on_voice_toggled(value: bool) -> void:
	audio.voice_enabled = value
	audio.stop_voice()
	if value:
		audio.speak(sim.instruction())
