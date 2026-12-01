extends SceneTree
## Headless checks for the v3 Sundy totality scene (docs/design/V3_SUNDY_SPEC.md
## "Done (worker)"): runs res://scenes/v3/sundy_totality.tscn from B0 to B6 on
## seed 77 and a clear-gap seed with the deterministic autoplay player, driving
## the scene clock directly (manual stepping), and checks beat order, the
## protected look-up, held look-ups, the receipt against the sim samples, the
## stored Kit's-page line, and the lighting and camera beats.

const Autoplay := preload("res://scripts/v3/sundy_autoplay.gd")
const Receipt := preload("res://scripts/v3/sundy_receipt.gd")
const EclipseSim := preload("res://scripts/eclipse_sim.gd")
const Cfg := preload("res://scripts/v3/sundy_config.gd")

const DT := 1.0 / 30.0
const CLEAR_GAP_SEED := 12   # late thinning depth 0.04; cloud over the Sun drops to ~0.05
const SAVE := "user://test_v3_sundy.cfg"

var passed := 0
var failed := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_thick_cloud_moon_opacity()
	await _run_seed(77, 1, false)
	await _run_seed(CLEAR_GAP_SEED, 0, true)
	print("v3 sundy suite: %d checks, %d failures" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _check_thick_cloud_moon_opacity() -> void:
	var sim := EclipseSim.new(77)
	var density := sim.cloud_over_sun(3.0)
	_check(density >= 0.9, "thick cloud covers the Sun during totality (density %.2f)" % density)
	# The headless renderer cannot sample pixels. Evaluate the actual shader's
	# blend weight at the centre of the disc, where moon_disc and night are 1.
	var shader := preload("res://shaders/v3/sundy_sky.gdshader")
	var weight := shader.code.get_slice("col = mix(col, moon_paper, ", 1).get_slice(");", 0)
	var opacity := Expression.new()
	var parsed := opacity.parse(weight, ["moon_disc", "moon_visible", "transmittance"])
	assert(parsed == OK, opacity.get_error_text())
	var alpha: float = opacity.execute([1.0, 1.0, 1.0 - density])
	_check(alpha <= 0.1, "thick cloud hides the lunar disc during totality (opacity %.2f)" % alpha)


func _check_kneeling_heights(ctl) -> void:
	for fig in ctl._figures:
		if not fig.id.begins_with("worker_"):
			continue
		var standing: Texture2D = fig._textures["look"]
		var kneeling: Texture2D = fig._textures["kneel"]
		var kneeling_height := kneeling.get_image().get_used_rect().size.y
		var native_scale: float = fig.height_px / standing.get_height()
		var before := kneeling_height * native_scale
		fig.set_pose("kneel")
		var after: float = kneeling_height * fig._sprite.scale.y
		var ratio := after / before
		_check(fig._sprite.texture == kneeling and ratio >= 1.25 and ratio <= 1.30,
			"%s kneeling head height is 1.25–1.30× native (got %.3f)" % [fig.id, ratio])
		print("%s: kneeling head height %.1f -> %.1f layer px (%.2fx), standing %.1f layer px" %
			[fig.id, before, after, ratio, standing.get_image().get_used_rect().size.y * native_scale])
		fig.set_pose("work")


func _expected_kind(p) -> String:
	if p == null:
		return "empty"
	if p.sunlit:
		return "smear"
	if int(p.stars) == 0:
		return "empty"
	if float(p.trail) >= 0.35:
		return "smear"
	return "clear_stars" if p.quality == "good" else "thin_cloud"


func _run_seed(s_seed: int, choice: int, expect_clear: bool) -> void:
	var tag := "seed %d: " % s_seed
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var ctl = (load("res://scenes/v3/sundy_totality.tscn") as PackedScene).instantiate()
	ctl.run_seed = s_seed
	ctl.manual = true
	ctl.save_path = SAVE
	root.add_child(ctl)
	await process_frame
	_check(ctl.sim.run_seed == s_seed, tag + "scene builds its EclipseSim from the seed")
	_check(ctl._layers.size() == 3, tag + "far / mid / near layers are built (got %d)" % ctl._layers.size())
	_check(ctl._figures.size() == 5, tag + "five figures stand in the camp")
	if s_seed == 77:
		_check_kneeling_heights(ctl)
	_check(ctl._layers.all(func(l): return l.sprite.texture.get_height() == 1684), tag + "HD batch-2 layers are in use")
	_check(ctl.birds_circling.size() == 2 and ctl.birds_circling.all(func(p): return p.emitting),
		tag + "a flock circles each tree before T-30")
	_check(ctl.birds_burst.size() == 2 and not ctl.birds_burst.any(func(p): return p.emitting),
		tag + "burst flocks wait for third contact")
	# No layer edge enters the viewport at any camera shot, nor while held
	# look-up blends in, at 16:9 and at the square headless default window.
	for win: Vector2i in [Vector2i(1600, 1600), Vector2i(1920, 1080)]:
		root.size = win
		await process_frame
		var vp: Vector2 = ctl._viewport_size()
		for shot: String in Cfg.SHOTS:
			for la: float in [0.0, 0.5, 1.0]:
				ctl.look_amount = la
				ctl._camera_to(shot, 0.01)
				ctl._step_camera(0.02)
				var edges: Array = ctl.layers_with_visible_edge()
				_check(edges.is_empty(), tag + "no layer edge in view at shot %s, look %.1f, view %s (%s)" % [shot, la, vp, str(edges)])
	ctl.look_amount = 0.0
	ctl._cam = Cfg.SHOTS.camp.duplicate()
	ctl._camera_to("camp", 0.01)

	var bot := Autoplay.new()
	bot.kit_choice = choice
	var steps := 0
	var prev_beat: int = ctl.beat
	var dark_60 := -1.0
	var dark_10 := -1.0
	var ink_60 := Color()
	var ink_10 := Color()
	var lock_far_leads := false
	var b3_clock_paused := true
	var b3_looking := 0
	var b3_wide := false
	var b3_night := 0.0
	var hold_checked := false
	var hold_clock_ran := false
	var open_hold_checked := false
	var open_hold_inert := false
	var open_hold_sampled := false
	var was_looking := false
	var settle_checked := false
	var settle_blocked := false
	var settle_released := false
	var strip_frac := 1.0
	var strip_visible_in_work := false
	var cheer_at_1s := 0
	var corona_at_1s := -1.0
	var dark_at_1_5s := -1.0
	var exit_lit_west_first := false
	var edge_violation := ""
	var workers_working_t10 := false
	var birds_settled_after_30 := false
	var burst_at_contact := false
	var b5_light_done := false
	var c3_minus_half: float = EclipseSim.TOTALITY_S - 0.5 * ctl.totality_speed()
	var c3_corona_visible := false
	while ctl.beat != ctl.Beat.RECEIPT or ctl.kit_page_line < 0:
		var prev_clock: float = ctl.eclipse_clock
		bot.tick(ctl, DT)
		ctl.step(DT)
		steps += 1
		if steps > 30 * 60 * 8:
			_check(false, tag + "scene stalled in beat %d" % ctl.beat)
			break
		var b: int = ctl.beat
		if b == ctl.Beat.PARTIAL:
			if prev_clock < -60.0 and ctl.eclipse_clock >= -60.0:
				dark_60 = ctl.dark_at("mid", Vector2(0.4, 0.75))
				ink_60 = ctl.ink_at(dark_60)
			if prev_clock < -10.0 and ctl.eclipse_clock >= -10.0:
				dark_10 = ctl.dark_at("mid", Vector2(0.4, 0.75))
				ink_10 = ctl.ink_at(dark_10)
				workers_working_t10 = ctl._figures.filter(func(f): return f.id.begins_with("worker") and f.pose == "work").size() == 3
				birds_settled_after_30 = ctl.birds_settled and not ctl.birds_circling.any(func(p): return p.emitting)
		elif b == ctl.Beat.LOCK:
			if ctl.beat_time > 1.0 and ctl.beat_time < 2.5:
				var far_x: float = ctl.umbra_center(0.0, 2.22)
				var near_x: float = ctl.umbra_center(1.1, 2.22)
				if far_x > near_x + 0.2 and ctl.dark_at("far", Vector2(0.2, 0.6)) > ctl.dark_at("near", Vector2(0.2, 0.6)):
					lock_far_leads = true
		elif b == ctl.Beat.LOOKUP:
			if ctl.t_game != 0.0:
				b3_clock_paused = false
			if ctl.beat_time >= 3.0 and ctl.beat_time < 3.0 + DT:
				b3_looking = ctl._figures.filter(func(f): return f.pose == "look").size()
				b3_wide = is_equal_approx(ctl._cam.zoom, Cfg.SHOTS.wide.zoom)
				b3_night = ctl.light.night
		elif b == ctl.Beat.WORK:
			if absf(ctl.t_game - c3_minus_half) < 0.001:
				var floor_strength: Variant = ctl._sky_mat.get_shader_parameter("corona_floor")
				c3_corona_visible = floor_strength != null and float(floor_strength) >= 0.6
			strip_frac = ctl.strip.strip_height() / ctl.get_viewport().get_visible_rect().size.y
			strip_visible_in_work = strip_visible_in_work or ctl.strip.visible
			if ctl.look_hold and not ctl.sim.is_exposing() and not hold_checked:
				hold_checked = true
				var plates_before: int = ctl.sim.plates.size()
				var t0: float = ctl.t_game
				ctl.press_shutter()
				ctl.press_holder()
				_check(not ctl.sim.is_exposing() and ctl.sim.plates.size() == plates_before and ctl.change_left == 0.0,
					tag + "shutter and holder are inert while looking up (shutter closed)")
				ctl.step(DT)
				hold_clock_ran = ctl.t_game > t0
			if ctl.look_hold and ctl.sim.is_exposing() and not open_hold_checked:
				open_hold_checked = true
				var plates_before: int = ctl.sim.plates.size()
				var err0: float = ctl.sim.drive_error
				var n0: int = (ctl.holder_samples[ctl.holder] as Array).size()
				var t0: float = ctl.t_game
				ctl.press_shutter()
				ctl.press_holder()
				ctl.trim(1.0, 0.5)
				open_hold_inert = ctl.sim.is_exposing() and ctl.sim.plates.size() == plates_before \
					and ctl.sim.drive_error == err0 and ctl.change_left == 0.0
				for i in 15:
					ctl.step(DT)
				open_hold_sampled = ctl.t_game > t0 and (ctl.holder_samples[ctl.holder] as Array).size() > n0 \
					and ctl.sim.is_exposing()
			if was_looking and not ctl.look_hold and not settle_checked:
				settle_checked = true
				settle_blocked = not ctl.hands_free() and not ctl.can_toggle_shutter() and not ctl.can_change_holder()
				var err1: float = ctl.sim.drive_error
				ctl.trim(1.0, 0.1)
				settle_blocked = settle_blocked and ctl.sim.drive_error == err1
				for i in int(0.6 / DT) + 2:
					ctl.step(DT)
				settle_released = ctl.hands_free()
			was_looking = ctl.look_hold
		elif b == ctl.Beat.CONTACT:
			if ctl.exit_s >= 0.1 and not burst_at_contact:
				burst_at_contact = ctl.birds_burst.all(func(p): return p.emitting)
			if ctl.exit_s >= 1.0 and cheer_at_1s == 0:
				cheer_at_1s = ctl._figures.filter(func(f): return f.pose == "cheer" or f.pose == "kneel").size()
				corona_at_1s = ctl.light.night
			if ctl.exit_s >= 1.5 and dark_at_1_5s < 0.0:
				dark_at_1_5s = ctl.dark_at("mid", Vector2(0.1, 0.7))
			if ctl.exit_s >= 4.5 and not b5_light_done:
				b5_light_done = true
				exit_lit_west_first = ctl.dark_at("mid", Vector2(0.1, 0.7)) + 0.12 < ctl.dark_at("mid", Vector2(0.9, 0.7))
		if edge_violation == "":
			var edges: Array = ctl.layers_with_visible_edge()
			if not edges.is_empty():
				edge_violation = "%s at beat %d t=%.1f" % [str(edges), b, ctl.beat_time]
		if b != prev_beat:
			prev_beat = b
		if steps % 600 == 0:
			await process_frame

	# Beat order B0 -> B6, each once.
	_check(ctl.beat_log == [0, 1, 2, 3, 4, 5, 6], tag + "beats run B0..B6 in order (got %s)" % str(ctl.beat_log))
	# B1: light visibly changes before totality.
	_check(dark_60 >= 0.0 and dark_10 > dark_60 + 0.2, tag + "camp darkens between T-60 and T-10 (%.2f -> %.2f)" % [dark_60, dark_10])
	_check(not ink_60.is_equal_approx(ink_10), tag + "ink shifts towards indigo between T-60 and T-10")
	# B2: moon shadow reaches the far layer before the near layer.
	_check(lock_far_leads, tag + "moon shadow sweeps far layer before near layer")
	# B3: protected look-up.
	_check(b3_clock_paused, tag + "totality clock stays paused during the protected look-up")
	_check(b3_looking >= 2, tag + ">=2 figures look up at T0+3 (got %d)" % b3_looking)
	_check(b3_wide, tag + "camera has pulled out to the wide at T0+3")
	_check(b3_night >= 1.0, tag + "corona at full visibility at T0+3")
	_check(c3_corona_visible, tag + "corona stays visible through cloud at C3 - 0.5 s")
	var looks: Array = ctl.look_log
	_check(looks.size() >= 2, tag + "protected look-up and a held look-up are logged (got %d)" % looks.size())
	if looks.size() >= 2:
		var first: Dictionary = looks[0]
		_check(first.protected and first.start_t == 0.0 and first.end_t == 0.0,
			tag + "first look-up pauses the totality clock")
		_check(first.real_s >= 6.0 and first.real_s <= 8.0 + DT, tag + "protected look-up lasts 6-8 s (got %.2f)" % first.real_s)
		for i in range(1, looks.size()):
			var later: Dictionary = looks[i]
			_check(not later.protected and later.end_t > later.start_t,
				tag + "later look-up %d keeps the totality clock running (%.1f -> %.1f)" % [i, later.start_t, later.end_t])
		_check(first.plates_after == first.plates and first.samples_after == first.samples and not first.exposing,
			tag + "nothing is exposed during the protected look-up")
		var open_looks := looks.filter(func(l): return l.exposing)
		_check(open_looks.size() >= 1, tag + "autoplay looks up once with the shutter open")
		for l: Dictionary in open_looks:
			_check(l.samples_after > l.samples, tag + "an open exposure keeps sampling the sim during a look-up")
	_check(hold_checked and hold_clock_ran, tag + "the clock runs while Look Up is held")
	_check(open_hold_checked and open_hold_inert, tag + "shutter, holder and drive trim are inert during a look-up")
	_check(open_hold_sampled, tag + "exposure and clock run on while looking up with the shutter open")
	_check(settle_checked and settle_blocked, tag + "controls stay inert during the 0.6 s settle after a look-up")
	_check(settle_released, tag + "controls respond again after the settle")
	# B4 work view.
	_check(strip_visible_in_work and strip_frac <= 0.25, tag + "instrument strip <= 25%% of height (%.3f)" % strip_frac)
	_check(edge_violation == "", tag + "no layer edge enters the viewport during the run at %s (%s)" % [ctl._viewport_size(), edge_violation])
	_check(workers_working_t10, tag + "workers keep working through B1")
	_check(birds_settled_after_30, tag + "birds settle into the trees at T-30")
	_check(burst_at_contact, tag + "birds burst out at third contact")
	_check(ctl._figures.filter(func(f): return f.id == "eddington" and f.pose == "relief").size() == 1,
		tag + "Eddington shows relief at the receipt")
	# B5 third contact.
	_check(cheer_at_1s >= 3, tag + ">=3 figures cheer or kneel within 1 s of third contact (got %d)" % cheer_at_1s)
	_check(corona_at_1s > 0.2 and corona_at_1s < 0.8, tag + "corona is partway through its fade at C3+1 s")
	_check(dark_at_1_5s >= 0.8, tag + "the west is still mostly dark at C3+1.5 s")
	_check(exit_lit_west_first, tag + "daylight washes back from the west side first")
	_check(ctl.last_closed and not ctl.sim.is_exposing(), tag + "last shutter closed before the receipt")

	# B6 receipt matches the sim's per-holder samples.
	_check(ctl._receipt_panel.is_visible_in_tree() and not ctl._callout.is_visible_in_tree(),
		tag + "the receipt opens without dialogue behind it")
	var rec: Array = ctl.receipt
	_check(rec.size() == ctl.holder + 1, tag + "one receipt row per loaded holder (%d rows, holder %d)" % [rec.size(), ctl.holder + 1])
	var exposed_rows := 0
	for e: Dictionary in rec:
		var h: int = e.holder - 1
		var plate = ctl.sim.plates[ctl.holder_plates[h]] if ctl.holder_plates.has(h) else null
		_check(e.kind == _expected_kind(plate), tag + "holder %d receipt says %s, sim implies %s" % [e.holder, e.kind, _expected_kind(plate)])
		if plate == null:
			_check(not e.exposed and e.stars == 0, tag + "holder %d unexposed and empty" % e.holder)
			continue
		exposed_rows += 1
		var clear := 0.0
		var cloudy := 0.0
		var dur := 0.0
		for s: Array in ctl.holder_samples[h]:
			clear += (1.0 - float(s[2])) * float(s[1])
			cloudy += float(s[2]) * float(s[1])
			dur += float(s[1])
			var d_check: float = ctl.sim.cloud_over_sun(float(s[0]) + float(s[1]) * 0.5)
			if not is_equal_approx(d_check, float(s[2])):
				_check(false, tag + "sample density reproduces from the sim at t=%.2f" % s[0])
		_check(absf(clear - float(plate.clear)) < 1e-4 and absf(cloudy - float(plate.cloudy)) < 1e-4 and absf(dur - float(plate.duration)) < 1e-4,
			tag + "holder %d plate equals the sum of its cloud samples" % e.holder)
		_check(e.stars == int(plate.stars) and is_equal_approx(e.seconds, float(plate.duration)),
			tag + "holder %d receipt shows the plate's stars and seconds" % e.holder)
	_check(exposed_rows == ctl.sim.plates.size() and exposed_rows >= 2, tag + "every exposure has a receipt row (%d)" % exposed_rows)
	if expect_clear:
		_check(rec.any(func(e): return e.kind == "clear_stars"), tag + "clear-gap seed yields a clear-stars plate (%s)" % str(rec.map(func(e): return e.kind)))
	print("%sreceipt %s; bot %s" % [tag, str(rec.map(func(e): return "%d:%s/%d" % [e.holder, e.kind, e.stars])), str(bot.events)])

	# Kit's-page line is stored.
	_check(ctl.kit_page_line == choice, tag + "Kit's-page choice kept on the scene")
	var cfg := ConfigFile.new()
	_check(cfg.load(SAVE) == OK and int(cfg.get_value("kit_page", "kit_page_line", -1)) == choice,
		tag + "Kit's-page choice stored under kit_page_line")
	_check(bool(cfg.get_value("run", "rehearsed", false)), tag + "rehearsal marked done for skip on later plays")
	_check(ctl.dark_at("mid", Vector2(0.9, 0.7)) > 0.05, tag + "daylight is still returning as the receipt opens")
	ctl.step(10.0 - ctl.exit_s - ctl.beat_time + DT)
	_check(is_zero_approx(ctl.dark_at("mid", Vector2(0.9, 0.7))), tag + "daylight has returned by C3+10 s")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	ctl.queue_free()
	await process_frame
	await process_frame
