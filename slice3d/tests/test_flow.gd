extends SceneTree
## Lead-owned acceptance for the T6 input and flow layer. The test only sends input events to the
## real entry scene and reads public state. It never calls a mutating prop method.

const BENCH := "res://slice3d/scenes/bench.tscn"
const FIXTURE := "res://slice3d/assets/plates/principe_oxford.json"
const PAD := 0

class W extends RefCounted:
	var ok := false
	var bench: Node
	var rig: Node
	var camera: Camera3D
	var machine
	var eyepiece
	var ledger
	var plate
	var oxford
	var stage: Node3D
	var measured: Array = []

var _checks := 0
var _failures := 0
var _mouse := Vector2.ZERO
var _eclipse_steps := 0


func _initialize() -> void:
	Input.use_accumulated_input = false
	Engine.time_scale = 3.0
	_run.call_deferred()


func _run() -> void:
	TranslationServer.set_locale("en")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var star: Dictionary = data.star_a
	var axis := Vector2(star.radial_axis_xy[0], star.radial_axis_xy[1])
	var i := int(star.index)
	var ref := Vector2(data.reference_centroids_px[i][0], data.reference_centroids_px[i][1])
	var ecl := Vector2(data.eclipse_centroids_px[i][0], data.eclipse_centroids_px[i][1])
	# Oracle only: the graduation where Star A is centred on the eclipse plate (Oxford is 0).
	_eclipse_steps = roundi((ecl - ref).dot(axis) / float(data.calibration.graduation_px))

	await _case_cold_start()
	var keys := await _journey_buttons("keyboard", _mode_keyboard())
	var mouse := await _journey_mouse()
	var pad := await _journey_buttons("gamepad", _mode_pad())
	_check(keys != "" and keys == mouse and mouse == pad,
		"case 5: inked reading identical across journeys (keyboard %s | mouse %s | pad %s)" % [
			keys.replace("\n", " / "), mouse.replace("\n", " / "), pad.replace("\n", " / ")])
	_check(keys.contains("1.75") and mouse.contains("1.75") and pad.contains("1.75"),
		"case 5: inked text contains 1.75 (got '%s')" % keys.replace("\n", " / "))
	await _case_back_out("keyboard", _mode_keyboard())
	await _case_back_out("mouse", {})
	await _case_back_out("gamepad", _mode_pad())
	await _case_unturned_throw()
	await _case_eyepiece_picks()
	print("flow suite: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


# ---------------------------------------------------------------- cases

func _case_cold_start() -> void:
	var w := await _spawn("case 1")
	await _wait(0.5)
	_check(root.find_children("*", "Control", true, false).is_empty(),
		"case 1: the scene tree has no Control node")
	var layers := root.find_children("*", "CanvasLayer", true, false)
	_check(layers.size() <= 1, "case 1: at most one caption CanvasLayer (%d)" % layers.size())
	for layer in layers:
		for child in layer.find_children("*", "", true, false):
			_check(child is Node2D, "case 1: caption layer holds only Node2D text draw (%s)" % child)
	if w.ok:
		_check(_pose(w) == "Bench", "case 1: cold start is at the Bench pose (got '%s')" % _pose(w))
		var box := w.bench.get_node_or_null("PlateBox/Rest") as Marker3D
		_check(box != null and w.plate.global_position.is_equal_approx(box.global_position),
			"case 1: Príncipe starts inside the open plate box")
		_check(not w.bench.has_node("Attachments/OpalTray") and not _stage_lit(w)
			and is_zero_approx(float(w.plate.glass_face.get_shader_parameter("backlight"))),
			"E1: the stage and boxed plate start unlit and the bench has no tray")
		_check(not w.oxford.is_visible_in_tree() and not w.stage.is_ancestor_of(w.plate),
			"case 1: neither plate occupies the comparator stage at rest")
		_check(_entry(w).is_empty() and w.measured.is_empty(), "case 1: zero ledger entries at start")
		var focus := w.camera.attributes as CameraAttributesPractical
		_check(focus != null and not focus.dof_blur_near_enabled and not focus.dof_blur_far_enabled,
			"case 1: depth of field is off at rest")
	await _drop(w)


func _journey_buttons(label: String, m: Dictionary) -> String:
	var case_n := "case 2" if label == "keyboard" else "case 4"
	var w := await _spawn(case_n)
	if not w.ok:
		await _drop(w)
		return ""
	await _buttons_to_eyepiece(w, m, case_n)
	await _turn_presses(w, m, _eclipse_steps, case_n + " " + label + " eclipse centre")
	_check(w.machine.blink_armed, "%s %s: centring Star A arms the lever" % [case_n, label])
	var thrown := await _drive(w, m.fwd, m.use, func() -> bool: return w.machine.blink_state, 10)
	_check(thrown, "%s %s: focus the lever + use blinks to Oxford" % [case_n, label])
	_check(_shows_oxford(w), "%s %s: the eyepiece shows the Oxford plate after the blink" % [case_n, label])
	await _turn_presses(w, m, 0, case_n + " " + label + " Oxford re-centre")
	return await _finish_journey(w, case_n + " " + label)


func _journey_mouse() -> String:
	var w := await _spawn("case 3")
	if not w.ok:
		await _drop(w)
		return ""
	_expect_caption(w, "Lift the glass plate.")
	var edge = _pick_px(w, w.plate.get_node_or_null("EdgePick"), "case 3: plate edge")
	if edge != null:
		await _click(edge)
		await _wait(0.8)
	_expect_caption(w, "Seat the plate on the comparator stage.")
	_check(not _stage_lit(w), "E2: lifting the plate leaves the stage dark")
	var stage_px = _pick_px(w, w.stage.get_node_or_null("Pick"), "case 3: stage")
	if stage_px != null:
		await _click(stage_px)
	_check(await _until(func() -> bool: return _stage_lit(w), 0.5)
		and w.plate.get_parent() == w.stage and w.plate.transform.is_equal_approx(Transform3D.IDENTITY)
		and float(w.plate.glass_face.get_shader_parameter("backlight")) > 0.0,
		"E2: the glass is seated and backlit when the stage lights within half a second")
	_check(await _until(func() -> bool: return _pose(w) == "Drum", 3.0) and w.stage.is_ancestor_of(w.plate),
		"case 3 mouse: click plate edge then stage seats the plate and reaches the Drum pose")
	_expect_caption(w, "Look through the eyepiece.")
	var eye = _pick_px(w, w.machine.get_node_or_null("Eyepiece/Pick"), "case 3: eyepiece")
	if eye != null:
		await _click(eye)
	_check(await _until(func() -> bool: return _pose(w) == "Eyepiece", 3.0),
		"case 3 mouse: clicking the eyepiece reaches the Eyepiece pose")
	var reticle := w.eyepiece.get_node("Reticle") as MeshInstance3D
	var field := reticle.material_override as ShaderMaterial
	_check(field.get_shader_parameter("negative") == w.plate.get_density_texture(),
		"E3: the eyepiece starts on the Príncipe plate")
	_expect_caption(w, "Turn the drum to move Star A halfway between the two fine lines.")
	await _mouse_turn(w, _eclipse_steps, "wheel", "case 3 mouse wheel")
	_check(w.machine.blink_armed, "case 3 mouse: wheel-centring Star A arms the lever")
	_expect_caption(w, "Throw the lever to switch plates.")
	_check(await _mouse_lever(w), "case 3 mouse: drag or click on the lever blinks to Oxford")
	_check(_shows_oxford(w), "case 3 mouse: the eyepiece shows the Oxford plate after the blink")
	_expect_caption(w, "Turn the drum to move Star A on the Oxford plate halfway between the two fine lines.")
	await _mouse_turn(w, 0, "drag", "case 3 mouse drag")
	var ink := await _finish_journey(w, "case 3 mouse")
	_check(ink.contains("1.75″") and w.measured.size() == 1
		and w.measured[0][0] == 0 and w.measured[0][1] == _eclipse_steps,
		"E3: the exact Oxford division inks 1.75″")
	return ink


func _case_back_out(label: String, m: Dictionary) -> void:
	var w := await _spawn("case 6")
	if not w.ok:
		await _drop(w)
		return
	var kb := _mode_keyboard()
	await _buttons_to_eyepiece(w, kb, "case 6 setup")
	await _turn_presses(w, kb, _eclipse_steps, "case 6 setup centre")
	var setting: int = w.machine.setting_steps
	_check(setting != 0, "case 6 %s: setup left a non-zero drum setting" % label)
	await _back(w, m)
	_check(await _until(func() -> bool: return _pose(w) == "Drum", 3.0),
		"case 6 %s: back from Eyepiece lands on the Drum pose (got '%s')" % [label, _pose(w)])
	await _wait(1.0)
	_check(_pose(w) == "Drum" and w.machine.setting_steps == setting,
		"case 6 %s: exactly one pose back and the drum setting is preserved (pose '%s', %d vs %d)" % [
			label, _pose(w), w.machine.setting_steps, setting])
	await _back(w, m)
	_check(await _until(func() -> bool: return _pose(w) == "Bench", 3.0),
		"case 6 %s: back from Drum lands on the Bench pose (got '%s')" % [label, _pose(w)])
	await _wait(1.0)
	_check(_pose(w) == "Bench" and w.machine.setting_steps == setting,
		"case 6 %s: second back stops at Bench with the setting preserved" % label)
	await _drop(w)


func _case_unturned_throw() -> void:
	var w := await _spawn("case 7")
	if not w.ok:
		await _drop(w)
		return
	var m := _mode_keyboard()
	await _buttons_to_eyepiece(w, m, "case 7 setup")
	# Plate 1 not yet centred: the lever must not throw.
	for k in range(6):
		await m.fwd.call()
		await m.use.call()
		await _wait(0.3)
	_check(not w.machine.blink_state and w.measured.is_empty() and _entry(w).is_empty(),
		"case 7: lever use before centring Star A neither blinks nor creates an entry")
	await _turn_presses(w, m, _eclipse_steps, "case 7 eclipse centre")
	_check(await _drive(w, m.fwd, m.use, func() -> bool: return w.machine.blink_state, 10),
		"case 7: armed lever blinks")
	# Plate 2 not re-centred: throwing again must not write.
	for k in range(6):
		await m.fwd.call()
		await m.use.call()
		await _wait(0.3)
	await _wait(1.5)
	_check(w.machine.setting_steps == _eclipse_steps and w.measured.is_empty() and _entry(w).is_empty()
		and _pose(w) != "Ledger",
		"case 7: throwing without re-centring on Oxford creates no ledger entry (setting %d, pose '%s')" % [
			w.machine.setting_steps, _pose(w)])
	await _drop(w)


func _case_eyepiece_picks() -> void:
	var w := await _spawn("case 8")
	if not w.ok:
		await _drop(w)
		return
	await _buttons_to_eyepiece(w, _mode_keyboard(), "case 8 setup")
	var before: int = w.machine.setting_steps
	var drum = _drum_px(w, "case 8")
	if drum != null:
		await _move(drum)
		await _wheel(true)
		await _wheel(false)
		await _wheel(true)
	_check(w.machine.setting_steps != before and _pose(w) == "Eyepiece",
		"case 8: at the Eyepiece pose a wheel over the projected drum edge turns the drum")
	await _mouse_turn(w, _eclipse_steps, "wheel", "case 8 wheel")
	_check(await _mouse_lever(w) and _pose(w) == "Eyepiece",
		"case 8: at the Eyepiece pose a click or drag at the projected lever throws it")
	await _drop(w)


# ---------------------------------------------------------------- scene and observation

func _spawn(label: String) -> W:
	var w := W.new()
	var packed := load(BENCH) as PackedScene
	_check(packed != null, "%s: entry scene loads" % label)
	if packed == null:
		return w
	w.bench = packed.instantiate()
	root.add_child(w.bench)
	await process_frame
	await physics_frame
	await physics_frame
	w.rig = w.bench.get_node_or_null("Rig")
	w.camera = w.bench.get_node_or_null("Rig/Camera3D")
	for n in w.bench.find_children("*", "Node", true, false):
		if n.has_method("turn_drum") and w.machine == null:
			w.machine = n
		elif n.has_signal("comparison_measured") and w.eyepiece == null:
			w.eyepiece = n
		elif n.has_method("write_reading") and w.ledger == null:
			w.ledger = n
		elif n.has_method("pick_up"):
			if int(n.get("plate_kind")) == 0 and w.plate == null:
				w.plate = n
			elif int(n.get("plate_kind")) == 1 and w.oxford == null:
				w.oxford = n
	w.stage = w.machine.get_node_or_null("Carriage/Stage") if w.machine != null else null
	var found := {"rig/camera": w.camera != null, "comparator": w.machine != null,
		"eyepiece (comparison_measured)": w.eyepiece != null, "ledger (write_reading)": w.ledger != null,
		"comparator stage": w.stage != null, "Principe plate": w.plate != null,
		"Oxford plate": w.oxford != null}
	w.ok = true
	for key in found:
		_check(found[key], "%s: bench.tscn contains the integrated %s" % [label, key])
		w.ok = w.ok and found[key]
	if w.ok:
		w.eyepiece.comparison_measured.connect(
			func(a, b, c) -> void: w.measured.append([a, b, c]))
	return w


func _drop(w: W) -> void:
	if w.bench != null:
		w.bench.free()
	await process_frame


func _pose(w: W) -> String:
	var poses := w.rig.get_node_or_null("Poses")
	if poses == null:
		return ""
	for p in poses.get_children():
		if w.camera.transform.is_equal_approx((p as Node3D).transform):
			return String(p.name)
	return ""


func _entry(w: W) -> PackedStringArray:
	var layout = w.ledger.get_node_or_null("PageMask/Layout")
	return layout.entry if layout != null else PackedStringArray()


func _stage_lit(w: W) -> bool:
	var window := w.machine.get_node_or_null("Carriage/Stage/OpalSheet") as MeshInstance3D
	return window != null and window.material_override.get_shader_parameter("lit") == true


func _expect_caption(w: W, expected: String) -> void:
	var hint = w.bench.get_node("Caption/Hint")
	_check(hint._hint >= 0 and hint._hints[hint._hint] == expected, "E4: caption is " + expected)


func _shows_oxford(w: W) -> bool:
	var reticle := w.eyepiece.get_node_or_null("Reticle") as MeshInstance3D
	if reticle == null:
		return false
	var material := reticle.material_override as ShaderMaterial
	return material != null and material.get_shader_parameter("negative") == w.oxford.get_density_texture()


func _finish_journey(w: W, label: String) -> String:
	_check(await _until(func() -> bool: return _pose(w) == "Ledger", 4.0),
		"%s: the second centre moves the camera to the Ledger pose (got '%s')" % [label, _pose(w)])
	await _wait(2.0)
	_check(w.measured.size() == 1,
		"%s: exactly one comparison reading is measured (%d)" % [label, w.measured.size()])
	var lines := _entry(w)
	_check(lines.size() > 0, "%s: exactly one ledger entry is inked (%d lines)" % [label, lines.size()])
	var text := "\n".join(lines)
	await _drop(w)
	return text


# ---------------------------------------------------------------- button journeys

func _mode_keyboard() -> Dictionary:
	return {
		"fwd": func() -> void: await _key(KEY_TAB),
		"bwd": func() -> void: await _key(KEY_TAB, true),
		"use": func() -> void: await _key(KEY_ENTER),
		"right": func() -> void: await _key(KEY_RIGHT),
		"left": func() -> void: await _key(KEY_LEFT),
		"back": func() -> void: await _key(KEY_ESCAPE),
	}


func _mode_pad() -> Dictionary:
	return {
		"fwd": func() -> void: await _pad(JOY_BUTTON_DPAD_DOWN),
		"bwd": func() -> void: await _pad(JOY_BUTTON_DPAD_UP),
		"use": func() -> void: await _pad(JOY_BUTTON_A),
		"right": func() -> void: await _pad(JOY_BUTTON_DPAD_RIGHT),
		"left": func() -> void: await _pad(JOY_BUTTON_DPAD_LEFT),
		"back": func() -> void: await _pad(JOY_BUTTON_B),
	}


func _buttons_to_eyepiece(w: W, m: Dictionary, label: String) -> void:
	var seated := await _drive(w, m.fwd, m.use,
		func() -> bool: return _pose(w) == "Drum" and w.stage.is_ancestor_of(w.plate), 12)
	_check(seated, "%s: focus + use seats the Principe plate and the camera reaches Drum (pose '%s')" % [label, _pose(w)])
	var looked := await _drive(w, m.bwd, m.use, func() -> bool: return _pose(w) == "Eyepiece", 12)
	_check(looked, "%s: focus + use on the eyepiece reaches the Eyepiece pose (pose '%s')" % [label, _pose(w)])


## Move focus, use, and wait for the goal, repeating up to cap times.
func _drive(w: W, nav: Callable, use: Callable, goal: Callable, cap: int) -> bool:
	for k in range(cap):
		if goal.call():
			return true
		await nav.call()
		await use.call()
		if await _until(goal, 1.6):
			return true
	return goal.call()


## One press = one graduation. The first press teaches which arrow is positive.
func _turn_presses(w: W, m: Dictionary, target: int, label: String) -> void:
	var sign := 0
	for k in range(400):
		var before: int = w.machine.setting_steps
		if before == target:
			return
		var want := signi(target - before)
		var right := want * (sign if sign != 0 else 1) > 0
		if right:
			await m.right.call()
		else:
			await m.left.call()
		var delta: int = w.machine.setting_steps - before
		if absi(delta) != 1:
			_check(false, "%s: one press turns the drum exactly one graduation (moved %d)" % [label, delta])
			return
		if sign == 0:
			sign = delta if right else -delta
		elif delta != want:
			_check(false, "%s: the two arrows turn opposite ways (moved %d, wanted %d)" % [label, delta, want])
			return
	_check(false, "%s: drum reaches %d" % [label, target])


func _back(w: W, m: Dictionary) -> void:
	if m.is_empty():
		await _click(Vector2(8, 8), MOUSE_BUTTON_RIGHT)
	else:
		await m.back.call()


# ---------------------------------------------------------------- mouse helpers

func _mouse_turn(w: W, target: int, kind: String, label: String) -> void:
	var pt = _drum_px(w, label)
	if pt == null:
		return
	var axes: Array = [Vector2.ZERO] if kind == "wheel" else [Vector2.DOWN, Vector2.RIGHT]
	var axis: Vector2 = axes[0]
	var s := 0
	for guard in range(300):
		var before: int = w.machine.setting_steps
		if before == target:
			return
		if s == 0:
			for ax in axes:
				for dir in [1, -1]:
					await _gesture(pt, kind, ax, dir)
					if s == 0 and w.machine.setting_steps != before:
						axis = ax
						s = signi(w.machine.setting_steps - before) * dir
				if s != 0:
					break
			if s == 0:
				_check(false, "%s: the gesture turns the drum" % label)
				return
		else:
			await _gesture(pt, kind, axis, signi(target - before) * s)
	_check(w.machine.setting_steps == target, "%s: drum reaches %d (at %d)" % [label, target, w.machine.setting_steps])


func _gesture(pt: Vector2, kind: String, axis: Vector2, dir: int) -> void:
	if kind == "wheel":
		await _move(pt)
		await _wheel(dir > 0)
	else:
		await _drag(pt, axis * 24.0 * dir)


func _mouse_lever(w: W) -> bool:
	var lever: Node3D = w.machine.get_node_or_null("BlinkLever")
	var pt = _pick_px(w, w.machine.get_node_or_null("BlinkLever/Pick"), "lever",
		[lever.to_global(Vector3(0, 0.081, 0.014))] if lever != null else [])
	if pt == null:
		return false
	for vec in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
		await _drag(pt, vec * 80.0)
		await _wait(0.4)
		if w.machine.blink_state:
			return true
	await _click(pt)
	await _wait(0.4)
	return w.machine.blink_state


func _drum_px(w: W, label: String):
	var drum: Node3D = w.machine.get_node_or_null("Drum")
	return _pick_px(w, w.machine.get_node_or_null("Drum/Pick"), label + " drum edge",
		[drum.global_position + Vector3(0.062, 0.023, 0.024)] if drum != null else [])


## Screen point for a pick Area3D: its shape centre, else a given world point, whichever a real
## ray from the camera through that pixel actually hits.
func _pick_px(w: W, area: Node, label: String, extra: Array = []):
	if area == null:
		_check(false, "%s: pick area exists" % label)
		return null
	var candidates: Array = []
	for c in area.get_children():
		if c is CollisionShape3D:
			candidates.append(c.global_position)
	candidates.append_array(extra)
	var size := w.camera.get_viewport().get_visible_rect().size
	for point in candidates:
		if w.camera.is_position_behind(point):
			continue
		var px := w.camera.unproject_position(point)
		if not Rect2(Vector2.ZERO, size).has_point(px):
			continue
		var origin := w.camera.project_ray_origin(px)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + w.camera.project_ray_normal(px) * 5.0)
		query.collide_with_areas = true
		if w.camera.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == area:
			return px
	_check(false, "%s: a visible, ray-pickable screen point exists in pose '%s'" % [label, _pose(w)])
	return null


# ---------------------------------------------------------------- input and time

func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Mouse positions come from Camera3D.unproject_position, i.e. viewport pixels. Input.parse_input_event
## treats them as window pixels (64x64 headless window, stretched viewport), so mouse events go to the
## root viewport in its own coordinates instead.
func _send_mouse(e: InputEvent) -> void:
	root.push_input(e, true)


func _step() -> void:
	await physics_frame
	await process_frame


func _key(code: Key, shift := false) -> void:
	if shift:
		await _key_event(KEY_SHIFT, true, false)
	await _key_event(code, true, shift)
	await _key_event(code, false, shift)
	if shift:
		await _key_event(KEY_SHIFT, false, false)


func _key_event(code: Key, pressed: bool, shift: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	e.shift_pressed = shift or (code == KEY_SHIFT and pressed)
	_send(e)
	await _step()


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = PAD
		e.button_index = button
		e.pressed = pressed
		_send(e)
		await _step()


func _move(p: Vector2, mask := 0) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.relative = p - _mouse
	e.button_mask = mask
	_mouse = p
	_send_mouse(e)
	await _step()


func _button(p: Vector2, index: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.button_index = index
	e.pressed = pressed
	e.button_mask = (1 << (index - 1)) if pressed else 0
	_send_mouse(e)
	await _step()


func _click(p: Vector2, index := MOUSE_BUTTON_LEFT) -> void:
	await _move(p)
	await _button(p, index, true)
	await _button(p, index, false)


func _wheel(up: bool) -> void:
	var index := MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	await _button(_mouse, index, true)
	await _button(_mouse, index, false)


func _drag(p: Vector2, delta: Vector2) -> void:
	await _move(p)
	await _button(p, MOUSE_BUTTON_LEFT, true)
	for k in range(1, 5):
		await _move(p + delta * (k / 4.0), MOUSE_BUTTON_MASK_LEFT)
	await _button(p + delta, MOUSE_BUTTON_LEFT, false)


## Waits game seconds (frame deltas), never wall-clock.
func _wait(seconds: float) -> void:
	var t := 0.0
	var guard := 0
	while t < seconds and guard < 6000:
		await process_frame
		t += root.get_process_delta_time()
		guard += 1


func _until(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	var guard := 0
	while guard < 6000:
		if cond.call():
			return true
		if t >= seconds:
			return false
		await process_frame
		t += root.get_process_delta_time()
		guard += 1
	return false


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
