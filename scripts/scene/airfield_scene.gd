class_name AirfieldScene
extends Node3D
## Procedural Godot 4.7.2 native 3D training airfield, quadcopter model,
## 3D route guides, animated windsock, and 4-mode camera controller.
## Training logic lives strictly in FlightEngine.

const Spec = preload("res://scripts/core/training_spec.gd")

var engine: FlightEngine
var camera: Camera3D
var drone: Node3D
var drone_shadow: MeshInstance3D
var rotors: Array[Node3D] = []
var rotor_discs: Array[MeshInstance3D] = []
var strobe_mesh: MeshInstance3D
var field_root: Node3D
var route_root: Node3D
var target_root: Node3D
var target_ring: MeshInstance3D
var windsock: Node3D
var windsock_cloth: Node3D

var camera_mode: String = "observer"
var show_route: bool = true

var _last_signature: String = ""
var _last_level: String = ""
var _font: FontVariation
var _mat_cache: Dictionary = {}
var _strobe_mat_on: StandardMaterial3D
var _strobe_mat_off: StandardMaterial3D
var _anim_time: float = 0.0


func _ready() -> void:
	_font = FontVariation.new()
	_font.base_font = preload("res://assets/fonts/NotoSansTC.ttf")
	_font.variation_opentype = {2003265652: 550.0}

	_setup_sky_and_lighting()

	camera = Camera3D.new()
	camera.fov = 48.0
	camera.near = 0.08
	camera.far = 480.0
	camera.current = true
	add_child(camera)

	_build_static_environment()

	field_root = Node3D.new()
	add_child(field_root)
	route_root = Node3D.new()
	add_child(route_root)
	target_root = Node3D.new()
	add_child(target_root)

	_build_drone()
	if engine != null:
		rebuild_field()
		update_view(1.0)


func _setup_sky_and_lighting() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("74add4")
	sky_mat.sky_horizon_color = Color("cfe5ef")
	sky_mat.sky_energy_multiplier = 0.92
	sky_mat.ground_bottom_color = Color("4a6136")
	sky_mat.ground_horizon_color = Color("9fb8a4")
	sky_mat.ground_energy_multiplier = 0.72
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c2d8dd")
	env.ambient_light_energy = 0.30
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 0.92
	env.fog_enabled = false
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0d4")
	sun.light_energy = 0.72
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 190.0
	add_child(sun)


func _get_material(
	color: Color,
	unshaded: bool = false,
	roughness: float = 0.85,
	metallic: float = 0.0,
	transparent: bool = false
) -> StandardMaterial3D:
	var key := "%s_%s_%.2f_%.2f_%s" % [color.to_html(true), str(unshaded), roughness, metallic, str(transparent)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = mat
	return mat


func _add_mesh(
	parent: Node3D,
	shape: Mesh,
	color: Color,
	pos: Vector3 = Vector3.ZERO,
	unshaded: bool = false,
	roughness: float = 0.85,
	metallic: float = 0.0,
	transparent: bool = false
) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh = shape
	inst.material_override = _get_material(color, unshaded, roughness, metallic, transparent)
	inst.position = pos
	parent.add_child(inst)
	return inst


func _add_box(parent: Node3D, dims: Vector3, color: Color, pos: Vector3, roughness: float = 0.85) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dims
	return _add_mesh(parent, shape, color, pos, false, roughness)


func _add_cylinder(
	parent: Node3D,
	radius: float,
	height: float,
	color: Color,
	pos: Vector3,
	top_radius: float = -1.0,
	radial_segments: int = 24
) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = radius if top_radius < 0.0 else top_radius
	shape.height = height
	shape.radial_segments = radial_segments
	return _add_mesh(parent, shape, color, pos)


func _add_line(parent: Node3D, a: Vector3, b: Vector3, width: float, color: Color, unshaded: bool = false) -> void:
	var length := a.distance_to(b)
	if length < 0.001:
		return
	var shape := CylinderMesh.new()
	shape.top_radius = width * 0.5
	shape.bottom_radius = width * 0.5
	shape.height = length
	shape.radial_segments = 6
	var inst := _add_mesh(parent, shape, color, (a + b) * 0.5, unshaded)
	inst.quaternion = Quaternion(Vector3.UP, (b - a).normalized())


func _add_ring(parent: Node3D, pos: Vector3, radius: float, width: float, color: Color, unshaded: bool = false) -> MeshInstance3D:
	var shape := TorusMesh.new()
	shape.inner_radius = maxf(0.01, radius - width * 0.5)
	shape.outer_radius = radius + width * 0.5
	shape.rings = 72
	shape.ring_segments = 8
	return _add_mesh(parent, shape, color, pos, unshaded)


func _add_label3d(parent: Node3D, text: String, pos: Vector3, color: Color, font_size: int = 44) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font = _font
	lbl.font_size = font_size
	lbl.pixel_size = 0.018
	lbl.modulate = color
	lbl.outline_size = 5
	lbl.outline_modulate = Color(0.08, 0.16, 0.15, 0.85)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = pos
	parent.add_child(lbl)
	return lbl


func _build_static_environment() -> void:
	# Main turf ground (rich natural grass contrast so white field markings pop clearly)
	_add_box(self, Vector3(440.0, 0.4, 380.0), Color("4c6334"), Vector3(0.0, -0.22, 75.0), 0.96)
	for i in range(26):
		var stripe_col := Color("5d753e") if i % 2 == 0 else Color("536b37")
		_add_box(self, Vector3(9.0, 0.014, 92.0), stripe_col, Vector3(-112.5 + i * 9.0, -0.01, 40.0), 0.96)

	# Pilot concrete apron & curb behind safety line
	_add_box(self, Vector3(230.0, 0.08, 6.5), Color("97927d"), Vector3(0.0, 0.0, -5.2), 0.92)
	_add_box(self, Vector3(230.0, 0.1, 0.18), Color("d5d0be"), Vector3(0.0, 0.05, -2.0), 0.88)

	# Perimeter trees
	var seeded := RandomNumberGenerator.new()
	seeded.seed = 48261
	for i in range(66):
		var tx := -142.0 + i * 4.4
		var tz := 74.0 + seeded.randf_range(0.0, 16.0)
		_build_tree(Vector3(tx, 0.0, tz), seeded.randf_range(0.85, 1.5), seeded)
	for i in range(11):
		_build_tree(Vector3(-122.0 + seeded.randf_range(-8.0, 8.0), 0.0, 6.0 + i * 5.2), 1.18, seeded)
		_build_tree(Vector3(124.0 + seeded.randf_range(-6.0, 6.0), 0.0, 12.0 + i * 5.5), 1.1, seeded)

	# Side fences
	for side in [-1.0, 1.0]:
		for i in range(19):
			_add_box(self, Vector3(0.12, 1.15, 0.12), Color("e0ddd0"), Vector3(side * 116.0, 0.57, i * 4.0))
		_add_box(self, Vector3(0.1, 0.09, 72.0), Color("d6d6c7"), Vector3(side * 116.0, 0.72, 36.0))

	# Hangar with signage
	_add_box(self, Vector3(16.0, 5.6, 10.5), Color("d7dbd3"), Vector3(48.0, 2.8, 65.0))
	_add_box(self, Vector3(17.0, 0.48, 11.4), Color("364f52"), Vector3(48.0, 5.75, 65.0), 0.7)
	_add_box(self, Vector3(9.4, 4.3, 0.12), Color("4a6264"), Vector3(48.0, 2.2, 59.7))
	_add_box(self, Vector3(16.05, 0.22, 0.16), Color("ea773d"), Vector3(48.0, 5.2, 59.7))
	_add_label3d(self, "AEROFIELD", Vector3(48.0, 4.75, 59.3), Color("f4f1e4"), 26)

	# Spectator shelters
	for i in range(4):
		_add_box(self, Vector3(4.0, 1.9, 2.0), Color("e6e0cf"), Vector3(-38.0 - i * 5.2, 0.95, 62.0))
		_add_box(self, Vector3(4.4, 0.16, 2.35), Color("384f53"), Vector3(-38.0 - i * 5.2, 1.96, 62.0))

	# Windsock mast & animated cloth
	windsock = Node3D.new()
	windsock.position = Vector3(-26.0, 0.0, 36.0)
	add_child(windsock)
	_add_cylinder(windsock, 0.068, 6.2, Color("d4dbd8"), Vector3(0.0, 3.1, 0.0))
	windsock_cloth = Node3D.new()
	windsock_cloth.position = Vector3(0.0, 5.85, 0.0)
	windsock.add_child(windsock_cloth)
	for i in range(5):
		var col := Color("ea783d") if i % 2 == 0 else Color("f6ebd2")
		var piece := _add_cylinder(
			windsock_cloth,
			0.30 - i * 0.038,
			0.39,
			col,
			Vector3(-0.22 - i * 0.36, 0.0, 0.0),
			0.27 - i * 0.038,
			16
		)
		piece.rotation.z = PI * 0.5


func _build_tree(pos: Vector3, scale_factor: float, seeded: RandomNumberGenerator) -> void:
	var tree := Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * scale_factor
	add_child(tree)
	_add_cylinder(tree, 0.17, 2.8, Color("66513a"), Vector3(0.0, 1.4, 0.0), 0.12, 10)
	for i in range(3):
		var canopy := SphereMesh.new()
		canopy.radius = 1.42 - i * 0.14
		canopy.height = 2.35
		canopy.radial_segments = 12
		canopy.rings = 6
		var col := Color("466940") if i % 2 == 0 else Color("567a48")
		_add_mesh(tree, canopy, col, Vector3(seeded.randf_range(-0.55, 0.55), 2.45 + i * 0.58, seeded.randf_range(-0.4, 0.4)), false, 0.95)


func _build_drone() -> void:
	drone = Node3D.new()
	add_child(drone)

	# Central fuselage & canopy
	_add_box(drone, Vector3(0.82, 0.24, 0.94), Color("eceae0"), Vector3(0.0, 0.4, 0.0), 0.55)
	_add_box(drone, Vector3(0.52, 0.13, 0.58), Color("22383e"), Vector3(0.0, 0.58, -0.06), 0.45)
	# High-visibility orange nose bumper
	_add_box(drone, Vector3(0.62, 0.20, 0.16), Color("ea773d"), Vector3(0.0, 0.43, 0.48), 0.45)

	# Gimbal camera lens
	var lens := _add_cylinder(drone, 0.105, 0.16, Color("162930"), Vector3(0.0, 0.25, 0.48), 0.095, 16)
	lens.rotation.x = PI * 0.5

	# Status strobe on top
	_strobe_mat_on = _get_material(Color("52f2a2"), true)
	_strobe_mat_off = _get_material(Color("344d52"), false)
	var strobe_shape := SphereMesh.new()
	strobe_shape.radius = 0.065
	strobe_shape.height = 0.13
	strobe_mesh = MeshInstance3D.new()
	strobe_mesh.mesh = strobe_shape
	strobe_mesh.material_override = _strobe_mat_off
	strobe_mesh.position = Vector3(0.0, 0.68, -0.06)
	drone.add_child(strobe_mesh)

	# 4 Arms, motors, nav LEDs, blades & translucent rotor-blur discs
	rotors.clear()
	rotor_discs.clear()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_line(drone, Vector3(sx * 0.24, 0.43, sz * 0.26), Vector3(sx * 1.06, 0.43, sz * 0.94), 0.13, Color("243a40"))
			var pod_col := Color("ea773d") if sz > 0.0 else Color("2f4a50")
			_add_cylinder(drone, 0.16, 0.23, pod_col, Vector3(sx * 1.06, 0.50, sz * 0.94), 0.15, 16)

			# Nav LED under motor pod (front bright amber/green, rear crimson)
			var led_col := Color("62f5a6") if sz > 0.0 else Color("ff5c5c")
			var led := SphereMesh.new()
			led.radius = 0.055
			led.height = 0.11
			_add_mesh(drone, led, led_col, Vector3(sx * 1.06, 0.37, sz * 0.94), true)

			var rotor := Node3D.new()
			rotor.position = Vector3(sx * 1.06, 0.65, sz * 0.94)
			drone.add_child(rotor)
			_add_box(rotor, Vector3(0.98, 0.024, 0.08), Color("22363c"), Vector3.ZERO, 0.4)
			_add_box(rotor, Vector3(0.08, 0.024, 0.98), Color("324a4f"), Vector3.ZERO, 0.4)
			rotors.append(rotor)

			var disc_shape := CylinderMesh.new()
			disc_shape.top_radius = 0.52
			disc_shape.bottom_radius = 0.52
			disc_shape.height = 0.012
			disc_shape.radial_segments = 24
			var disc := _add_mesh(drone, disc_shape, Color(0.92, 0.96, 0.98, 0.18), Vector3(sx * 1.06, 0.655, sz * 0.94), true, 0.9, 0.0, true)
			disc.visible = false
			rotor_discs.append(disc)

	# Skid landing gear matching Spec.LIMITS.gear_width & gear_length
	for gx in [-0.6, 0.6]:
		_add_line(drone, Vector3(gx, 0.10, -0.525), Vector3(gx, 0.10, 0.525), 0.072, Color("243a40"))
		for gz in [-0.35, 0.35]:
			_add_line(drone, Vector3(gx, 0.10, gz), Vector3(gx * 0.65, 0.40, gz), 0.048, Color("243a40"))

	# Altitude-responsive ground shadow
	var shadow_shape := CylinderMesh.new()
	shadow_shape.top_radius = 1.25
	shadow_shape.bottom_radius = 1.25
	shadow_shape.height = 0.008
	shadow_shape.radial_segments = 24
	drone_shadow = _add_mesh(self, shadow_shape, Color(0.14, 0.2, 0.12, 0.36), Spec.to_scene_pos(Spec.HOME) + Vector3.UP * 0.014, true, 1.0, 0.0, true)


func _clear_children(node: Node3D) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func rebuild_field() -> void:
	_clear_children(field_root)
	var g := Spec.field_geometry(engine.config.level)

	# Figure-8 concentric circles
	for side in ["left", "right"]:
		for radius in [g.inner_radius, g.radius, g.outer_radius]:
			_add_ring(field_root, Spec.to_scene_pos(g[side]) + Vector3.UP * 0.04, radius, 0.13, Color("f4f8eb"), true)

	# Home pad H
	_add_ring(field_root, Spec.to_scene_pos(Spec.HOME) + Vector3.UP * 0.036, 1.5, 0.13, Color("fffaf0"), true)
	var home_lbl := _add_label3d(field_root, "H", Spec.to_scene_pos(Spec.HOME) + Vector3.UP * 0.075, Color("ffffff"), 58)
	home_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	home_lbl.rotation_degrees.x = -90.0

	# P1-P7 safety cones with reflective white collars
	for key in g.points:
		var p := Spec.to_scene_pos(g.points[key])
		_add_cylinder(field_root, 0.24, 0.58, Color("ea6a28"), p + Vector3.UP * 0.29, 0.03, 16)
		_add_cylinder(field_root, 0.15, 0.13, Color("fff5e0"), p + Vector3.UP * 0.34, 0.11, 16)
		_add_label3d(field_root, String(key), p + Vector3.UP * 1.02, Color("ffffff"), 28)

	# Training zone perimeter
	var corners: Array[Vector3] = [
		Vector3(-g.half_length, 0.035, Spec.HOME.z),
		Vector3(-g.half_length, 0.035, Spec.HOME.z + g.depth),
		Vector3(g.half_length, 0.035, Spec.HOME.z + g.depth),
		Vector3(g.half_length, 0.035, Spec.HOME.z),
	]
	for i in range(4):
		_add_line(field_root, corners[i], corners[(i + 1) % 4], 0.10, Color("dce6cf"), true)

	# Pilot safety line (Z = 0)
	_add_line(field_root, Vector3(-g.half_length, 0.04, 0.0), Vector3(g.half_length, 0.04, 0.0), 0.18, Color("e65a24"), true)
	_add_label3d(field_root, "飛手安全線", Vector3(0.0, 0.65, -1.0), Color("ffffff"), 32)

	_last_level = engine.config.level
	_last_signature = ""


func _rebuild_route() -> void:
	_clear_children(route_root)
	_clear_children(target_root)
	target_ring = null
	if not show_route or engine.config.mode != "guided":
		return

	var route_steps := engine.steps
	if route_steps.is_empty() and engine.module().code not in ["A", "G"]:
		route_steps = Spec.build_steps(engine.module().code, engine.config.level, engine.config.wind_from)

	var first := maxi(0, engine.step_index - 1)
	for i in range(first, route_steps.size()):
		var item: Dictionary = route_steps[i]
		var a := Spec.to_scene_pos(item.get("from", Spec.HOME)) + Vector3.UP * 0.12
		var b := Spec.to_scene_pos(item.p) + Vector3.UP * 0.12
		_add_line(route_root, a, b, 0.042, Color("f0a85b"), true)

	var current := engine.current_step()
	if not current.is_empty():
		var p := Spec.to_scene_pos(current.p)
		target_ring = _add_ring(target_root, p + Vector3.UP * 0.06, current.radius, 0.07, Color("ff7638"), true)
		_add_line(target_root, Vector3(p.x, 0.08, p.z), p + Vector3.UP * 0.1, 0.026, Color("f8bb74"), true)
		_add_label3d(target_root, "目標 %.1f m" % current.p.y, p + Vector3.UP * 1.32, Color("fff6dd"), 23)


func update_view(dt: float) -> void:
	if engine == null or drone == null:
		return
	_anim_time += dt

	if _last_level != engine.config.level:
		rebuild_field()

	var sig := "%s:%d:%d:%s:%s:%s" % [
		engine.module().code,
		engine.step_index,
		engine.steps.size(),
		engine.phase,
		str(show_route),
		engine.config.mode,
	]
	if sig != _last_signature:
		_last_signature = sig
		_rebuild_route()

	var f := engine.flight
	var p := Spec.to_scene_pos(f.p)
	drone.position = p
	drone.rotation = Vector3(f.pitch, -deg_to_rad(f.yaw), -f.roll)
	drone.visible = camera_mode != "fpv"

	var spinning: bool = f.armed and not engine.paused and engine.phase in ["active", "declaration", "awaitingEnd"]
	for i in range(rotors.size()):
		if spinning:
			rotors[i].rotation.y += dt * 38.0 * (1.0 if i % 2 == 0 else -1.0)
		if i < rotor_discs.size():
			rotor_discs[i].visible = spinning

	if strobe_mesh != null:
		var strobe_on := spinning and fposmod(_anim_time, 0.8) < 0.18
		strobe_mesh.material_override = _strobe_mat_on if strobe_on else _strobe_mat_off

	if target_ring != null:
		var pulse := 1.0 + sin(_anim_time * 4.2) * 0.03
		target_ring.scale = Vector3(pulse, 1.0, pulse)

	if drone_shadow != null:
		drone_shadow.position = Vector3(p.x, 0.014, p.z)
		drone_shadow.scale = Vector3.ONE * maxf(0.28, 1.0 - f.p.y / 35.0)

	if windsock != null and windsock_cloth != null:
		windsock.rotation.y = PI if engine.config.wind_from == 90 else 0.0
		windsock_cloth.rotation.z = sin(_anim_time * 2.4) * 0.07

	var forward := Vector3(-sin(deg_to_rad(f.yaw)), 0.0, cos(deg_to_rad(f.yaw)))
	var cam_pos: Vector3
	var look_target: Vector3
	match camera_mode:
		"follow":
			cam_pos = p - forward * 9.0 + Vector3.UP * 4.0
			look_target = p + Vector3.UP * 0.4
		"fpv":
			cam_pos = p + forward * 0.65 + Vector3.UP * 0.42
			look_target = cam_pos + forward * 10.0 + Vector3(0.0, -sin(f.pitch) * 10.0, 0.0)
		"top":
			cam_pos = Vector3(0.0, Spec.LEVELS[engine.config.level].length * 0.78, 15.0)
			look_target = Vector3(0.0, 0.0, 15.1)
		_:
			cam_pos = Vector3(0.0, 9.5, -23.0)
			look_target = Vector3(p.x * 0.32, maxf(2.2, p.y * 0.65), 14.0 + p.z * 0.18)

	var blend := 1.0 if camera_mode in ["fpv", "top"] else minf(1.0, dt * 4.5)
	camera.position = camera.position.lerp(cam_pos, blend)
	camera.look_at(look_target, Vector3.UP)
