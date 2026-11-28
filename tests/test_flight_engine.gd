extends SceneTree
## Comprehensive AC 107-005D Basic Level flight engine & physics test suite.

const Spec = preload("res://scripts/core/training_spec.gd")
const EngineScript = preload("res://scripts/core/flight_engine.gd")
const InputScript = preload("res://scripts/input/flight_input.gd")

var assertions: int = 0
var cases: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func expect(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)


func started(code: String = "B", options: Dictionary = Spec.DEFAULT_CONFIG) -> FlightEngine:
	var sim := EngineScript.new(options)
	sim.module_index = "ABCDEFG".find(code)
	sim.start_module()
	sim.confirm_start()
	sim.arm()
	return sim


func at(p: Vector3, yaw: float = 0.0) -> Dictionary:
	var f := Spec.fresh_flight()
	f.p = p
	f.yaw = yaw
	f.armed = true
	return f


func hover(sim: FlightEngine, seconds: float) -> void:
	for i in range(ceili(seconds * 120.0)):
		sim.tick(Spec.zero_input(), 1.0 / 120.0)


func fly(code: String, options: Dictionary, existing: FlightEngine = null, automatic: bool = false) -> FlightEngine:
	var sim: FlightEngine = started(code, options) if existing == null else existing
	if existing != null:
		sim.start_module()
		sim.confirm_start()
		sim.arm()
	sim.emergency_at = (24.0 if options.wind_from == 90 else 44.0) if automatic else 10000.0
	for frame in range(120 * 900):
		if sim.phase not in ["active", "declaration"]:
			break
		if sim.phase == "declaration":
			sim.confirm_start()
			continue
		if code == "F" and not automatic and sim.emergency_origin == null and absf(sim.flight.p.x) > 25.0:
			sim.trigger_emergency()
			continue
		var item := sim.current_step()
		var f := sim.flight
		var rad := deg_to_rad(f.yaw)
		var desired: float = item.get("yaw", f.yaw)
		var delta := Spec.angle_diff(desired, f.yaw)
		var dist := Spec.horiz_distance(item.p, f.p)
		var height: float = (-0.1 if dist < 0.3 else 1.5) if item.kind == "land" else item.p.y
		var wx := clampf((item.p.x - f.p.x) * 0.9 - f.v.x * 0.4, -0.85, 0.85)
		var wz := clampf((item.p.z - f.p.z) * 0.9 - f.v.z * 0.4, -0.85, 0.85)
		if item.get("continuous", false):
			var ang := deg_to_rad(item.get("yaw", 0.0))
			var dir := Vector2(item.p.x - f.p.x + sin(ang) * 0.8, item.p.z - f.p.z + cos(ang) * 0.8).normalized()
			wx = clampf((dir.x * 1.2 - f.v.x) * 1.6, -1.0, 1.0)
			wz = clampf((dir.y * 1.2 - f.v.z) * 1.6, -1.0, 1.0)
		var throttle_lim := 0.22 if item.kind == "land" else 0.65
		var inp := {
			"right": clampf(wx * cos(rad) - wz * sin(rad), -1.0, 1.0),
			"forward": clampf(wz * cos(rad) + wx * sin(rad), -1.0, 1.0),
			"throttle": clampf((height - f.p.y) * 0.8 - f.v.y * 0.2, -throttle_lim, throttle_lim),
			"yaw": clampf(delta / 25.0, -1.0, 1.0),
		}
		sim.tick(inp, 1.0 / 120.0)
	var ctx := "%s/%s/%s/%s/%d" % [options.mode, options.level, options.assist, code, options.wind_from]
	expect(sim.phase == "awaitingEnd", "physical flight " + ctx + " failed: " + sim.phase + " step " + str(sim.step_index) + " " + str(sim.results))
	sim.confirm_end()
	expect(sim.results.has(code) and sim.results[code].grade == "S", "physical completion " + ctx)
	return sim


func run() -> void:
	# 1. Oral declaration gates arming & pause blocks confirmation
	var sim := EngineScript.new()
	sim.module_index = 1
	sim.start_module()
	sim.arm()
	expect(not sim.flight.armed and sim.phase == "declaration", "oral confirmation gates arming")
	sim.paused = true
	sim.confirm_start()
	expect(sim.phase == "declaration", "paused confirmation blocked")
	sim.paused = false
	sim.confirm_start()
	sim.arm()
	expect(sim.flight.armed, "arming after confirmation")
	cases += 1

	# 2. A & G inspection checklists, 360 walkaround, 8-way stick test, and exam timer exclusion
	for code in ["A", "G"]:
		sim = EngineScript.new()
		sim.module_index = "ABCDEFG".find(code)
		sim.start_module()
		sim.tick(Spec.zero_input(), 10.0)
		expect(is_zero_approx(sim.total_elapsed) and sim.session_elapsed >= 9.99, "AC 107-005D exam 30m timer excludes " + code)
		sim.check_next(1)
		expect(sim.checked == 0, "inspection order " + code)
		var list := Spec.checklist_for(code)
		var walk_count := 0
		for item in list:
			if item.title.begins_with("逆時針"):
				walk_count += 1
		expect(walk_count == 5, "360 degree inspection " + code)
		for i in range(list.size()):
			if code == "A" and i == 10:
				sim.check_next(i)
				expect(sim.checked == 10, "eight controls required")
				for ctrl in Spec.CONTROL_CHECKS:
					var inp := Spec.zero_input()
					inp[ctrl.axis] = float(ctrl.sign)
					sim.tick(inp, 0.02)
				expect(sim.controls_mask == 255 and not sim.flight.armed, "eight actual controls with motors stopped")
			sim.check_next(i)
		expect(sim.phase == "awaitingEnd" and not sim.results.has(code), "end oral confirmation " + code)
		sim.confirm_end()
		expect(sim.results[code].grade == "S", "inspection completion " + code)
		cases += 1

	# 3. AC 107-005D Basic Level module geometry & step structures across I/II/III
	expect(Spec.MODULES[3].title == "側面懸停及前進、後退", "official D title")
	expect(Spec.MODULES[4].title == "高度保持五邊飛行", "official E title")
	for level in ["I", "II", "III"]:
		var g := Spec.field_geometry(level)
		expect(is_equal_approx(Spec.horiz_distance(g.points.P3, g.points.P7), Spec.LEVELS[level].backward), "sideways backward distance " + level)
		var b := Spec.build_steps("B", level)
		var holds := 0
		var rotates := 0
		for item in b:
			if item.kind == "hold":
				holds += 1
				expect(item.seconds == 5.0 and item.p == Vector3(0.0, 1.5, 4.0), "B target low altitude " + level)
			if item.get("clockwise", false):
				rotates += 1
		expect(holds == 5 and rotates == 4, "B five holds and four clockwise rotations " + level)

		var d := Spec.build_steps("D", level)
		var timed_holds := 0
		for item in d:
			if item.kind == "hold" and item.seconds == 5.0:
				timed_holds += 1
		expect(timed_holds == 8, "D eight timed holds " + level)

		var c := Spec.build_steps("C", level)
		expect(c[2].p.x < 0.0 and c[65].p.is_equal_approx(g.points.P4 + Vector3.UP * 1.5), "C left circle first " + level)
		expect(c[66].p.x > 0.0 and c[129].p.is_equal_approx(g.points.P4 + Vector3.UP * 1.5), "C right circle second " + level)

		for wind in [90, 270]:
			var e := Spec.build_steps("E", level, wind)
			# AC 107-005D E step 2 & 3: H outward 5s hover + rotate into wind
			expect(e[0].kind == "hold" and e[0].seconds == 5.0 and is_equal_approx(e[0].yaw, 0.0), "E starts with H outward 5s hover " + level)
			expect(e[1].kind == "rotate" and is_equal_approx(e[1].yaw, float(wind)), "E rotates into wind " + level)
			var climb_count := 0
			var descent_count := 0
			var legs := {}
			for item in e:
				if item.has("leg"):
					legs[item.leg] = true
				if item.has("flight_path"):
					if item.flight_path == "climb":
						climb_count += 1
					else:
						descent_count += 1
					var f := at(item.p, item.yaw)
					var a := deg_to_rad(item.yaw)
					f.v = Vector3(sin(a), 0.4 if item.flight_path == "climb" else -0.4, cos(a))
					expect(EngineScript.evaluate(f, item).complete, "slope reachable " + level)
					f.v.y = 0.0
					expect(not EngineScript.evaluate(f, item).complete, "slope rejects level flight " + level)
					f.v = Vector3(0.0, 1.0, 0.0)
					expect(not EngineScript.evaluate(f, item).complete, "slope rejects vertical-only flight " + level)
			expect(climb_count > 0 and descent_count > 0 and legs.size() == 5, "five complete slope legs " + level)
			cases += 1
		cases += 1

	# 4. Hover grace, altitude limits, pause freeze
	sim = started()
	sim.flight = at(Vector3(0.0, 18.0, 4.0))
	hover(sim, 5.1)
	expect(sim.step_index == 0 and sim.stable_for == 0.0, "18m does not count as low hover")

	sim = started()
	sim.flight = at(Vector3(0.0, 1.5, 4.0), 50.0)
	sim.stable_for = 4.0
	hover(sim, 3.0)
	expect(sim.stable_for == 4.0, "brief correction preserves earned time")
	sim.flight.yaw = 0.0
	hover(sim, 1.1)
	expect(sim.step_index == 1, "valid hover completes after correction")

	var old_time := sim.elapsed
	var old_flight := sim.flight.duplicate(true)
	sim.paused = true
	sim.tick({"forward": 1.0, "right": 1.0, "throttle": 1.0, "yaw": 1.0}, 1.0)
	expect(sim.elapsed == old_time and sim.flight == old_flight, "pause freezes physics and clock")
	cases += 1

	# 5. Deviation tracking and JSON export metadata
	sim = started()
	sim.flight = at(Vector3(3.0, 3.0, 4.0), 90.0)
	hover(sim, 90.0)
	expect(sim.phase == "active" and sim.faults > 45.0 and sim.step_index == 0, "long deviation remains recoverable")
	expect(sim.deviation_seconds.height > 0.0 and sim.deviation_seconds.heading > 0.0, "classified deviations")
	expect(sim.faults < sim.deviation_seconds.height + sim.deviation_seconds.heading + sim.deviation_seconds.position, "total faults counted once")
	var exported: Dictionary = JSON.parse_string(JSON.stringify(sim.export_data()))
	expect(exported.assessment == "practice-completion" and exported.rating_level == "無人多旋翼機基本級" and exported.annotation == "定位模式", "JSON contains Basic Level metadata")
	cases += 1

	# 6. Safety boundaries & major faults
	sim = started()
	sim.step_index = 1
	sim.flight = at(Vector3(0.0, 1.5, 4.0))
	var rev := Spec.zero_input()
	rev.yaw = -1.0
	for i in range(30):
		sim.tick(rev, 1.0 / 120.0)
	expect(sim.phase == "result" and sim.results.B.grade == "U", "wrong turn direction fails")
	cases += 1

	for fault in ["behind", "bounds", "height", "cone", "early_land", "hard_land"]:
		sim = started()
		match fault:
			"behind":
				sim.flight = at(Vector3(0.0, 1.5, -0.1))
			"bounds":
				sim.flight = at(Vector3(60.0, 1.5, 4.0))
			"height":
				sim.flight = at(Vector3(0.0, 36.0, 4.0))
			"cone":
				sim.flight = at(Spec.field_geometry("I").points.P1 + Vector3.UP * 0.2)
			"early_land":
				sim.flight = at(Vector3(0.0, 0.001, 4.0))
				sim.flight.v.y = -0.5
			"hard_land":
				sim.flight = at(Vector3(0.0, 0.001, 4.0))
				sim.flight.v.y = -2.0
		sim.tick(Spec.zero_input(), 0.01)
		expect(sim.phase == "result" and sim.results.B.grade == "U", "safety boundary " + fault)
		cases += 1

	# 7. Landing gear footprint check
	for yaw in [0, 45, 90, 180, 270]:
		var f := at(Vector3(0.1, 0.0, 4.0), float(yaw))
		expect(EngineScript.footprint_inside(f, Spec.HOME, 1.5), "gear footprint centered " + str(yaw))
		f.p.x = 1.2
		expect(not EngineScript.footprint_inside(f, Spec.HOME, 1.5), "gear over line " + str(yaw))
		cases += 1

	# 8. Emergency return (2025/2026 rules: nearest inner circle, no 5s hold, any heading)
	for side in ["left", "right"]:
		sim = started("F")
		sim.flight = at(Vector3(-25.0 if side == "left" else 25.0, 20.0, 20.0), 90.0)
		var origin: Vector3 = sim.flight.p
		sim.trigger_emergency()
		expect(sim.phase == "declaration" and sim.emergency_origin == origin and sim.emergency_side == side, "emergency picks nearest inner circle " + side)
		expect(not sim.steps.back().has("yaw") and sim.steps[2].seconds == 0.0, "emergency landing allows any heading and skips 5s hover")
		hover(sim, 15.0)
		expect(sim.phase == "declaration", "30s emergency response margin " + side)
		sim.confirm_start()
		expect(sim.phase == "active", "emergency oral confirmation " + side)
		cases += 1

	sim = started("F")
	sim.flight = at(Vector3(25.0, 20.0, 20.0))
	sim.trigger_emergency()
	sim.flight.p.x += 3.0
	sim.tick(Spec.zero_input(), 0.01)
	expect(sim.phase == "result" and sim.results.F.grade == "U", "emergency drift fails")
	cases += 1

	sim = started("F")
	sim.flight = at(Vector3(25.0, 20.0, 20.0))
	sim.trigger_emergency()
	hover(sim, 30.2)
	expect(sim.phase == "result" and sim.results.F.grade == "U", "emergency confirmation timeout")
	cases += 1

	# 9. Coordinate system, deadzone, low-altitude descent clamp, wind drift
	var fl := at(Vector3(0.0, 1.5, 4.0))
	EngineScript.advance(fl, {"forward": 1.0, "right": 0.0, "yaw": 0.0, "throttle": 0.0}, Spec.DEFAULT_CONFIG, 1.0 / 120.0, 0.0)
	expect(fl.v.z > 0.0 and is_zero_approx(fl.v.x), "yaw zero forward coordinate")
	fl = at(Vector3(0.0, 1.5, 4.0), 90.0)
	EngineScript.advance(fl, {"forward": 1.0, "right": 0.0, "yaw": 0.0, "throttle": 0.0}, Spec.DEFAULT_CONFIG, 1.0 / 120.0, 0.0)
	expect(fl.v.x > 0.0 and absf(fl.v.z) < 0.00001, "yaw 90 forward coordinate")
	expect(Spec.to_scene_pos(Vector3(1, 2, 3)) == Vector3(-1, 2, 3), "single render coordinate conversion")
	expect(InputScript.apply_curve(0.1) == 0.0 and is_equal_approx(InputScript.apply_curve(1.0), 1.0) and is_equal_approx(InputScript.apply_curve(-1.0), -1.0), "gamepad deadzone")
	var dn := Spec.zero_input()
	dn.throttle = -1.0
	fl = at(Vector3(0.0, 1.5, 4.0))
	for i in range(120):
		EngineScript.advance(fl, dn, Spec.DEFAULT_CONFIG, 1.0 / 120.0, float(i) / 120.0)
	expect(fl.v.y >= -0.65 - 0.0001, "low-altitude descent limit")
	var att_cfg := Spec.DEFAULT_CONFIG.duplicate()
	att_cfg.assist = "attitude"
	fl = at(Vector3(0.0, 1.5, 4.0))
	for i in range(120):
		EngineScript.advance(fl, Spec.zero_input(), att_cfg, 1.0 / 120.0, float(i) / 120.0)
	expect(fl.p.x > 0.05, "attitude mode retains wind drift")
	cases += 1

	# 10. Physical flight integration across modes, levels, assist, and winds
	for mode in ["guided", "mock"]:
		for code in ["B", "C", "D", "E", "F"]:
			var cfg := Spec.DEFAULT_CONFIG.duplicate()
			cfg.mode = mode
			fly(code, cfg)
			cases += 1

	for level in ["I", "II", "III"]:
		for code in ["B", "C", "D", "E", "F"]:
			var cfg := Spec.DEFAULT_CONFIG.duplicate()
			cfg.level = level
			cfg.assist = "attitude"
			cfg.mode = "mock"
			fly(code, cfg)
			cases += 1

	for level in ["I", "II", "III"]:
		var cfg := Spec.DEFAULT_CONFIG.duplicate()
		cfg.level = level
		cfg.wind_from = 90
		fly("E", cfg)
		cases += 1

	for wind in [90, 270]:
		var cfg := Spec.DEFAULT_CONFIG.duplicate()
		cfg.wind_from = wind
		fly("F", cfg, null, true)
		cases += 1

	# 11. Complete 7-module A-G sessions with continuity check
	for mode in ["guided", "mock"]:
		var cfg := Spec.DEFAULT_CONFIG.duplicate()
		cfg.mode = mode
		sim = EngineScript.new(cfg)
		for code in ["A", "B", "C", "D", "E", "F", "G"]:
			expect(sim.module().code == code, "full session order " + code)
			if code in ["A", "G"]:
				sim.start_module()
				for i in range(Spec.checklist_for(code).size()):
					if code == "A" and i == 10:
						for ctrl in Spec.CONTROL_CHECKS:
							var ci := Spec.zero_input()
							ci[ctrl.axis] = float(ctrl.sign)
							sim.tick(ci, 0.02)
					sim.check_next(i)
				sim.confirm_end()
			else:
				fly(code, cfg, sim)
			var before := sim.flight.duplicate(true)
			sim.next_module()
			if code in ["C", "D", "E", "F"]:
				expect(sim.flight == before, "aircraft continuity after " + code)
		expect(sim.phase == "complete" and sim.passed(), "full seven-subject completion " + mode)
		cases += 1

	print("ENGINE RESULT: %d cases, %d assertions, %d failures" % [cases, assertions, failures.size()])
	quit(0 if failures.is_empty() else 1)
