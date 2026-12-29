extends "res://v3/cloudbreak/cloudbreak.gd"

const Book := preload("logbook.gd")
const DevelopingTray := preload("tray.gd")
const Dome := preload("res://v3/acts/act1_cambridge/act1_dome.tscn")
# The short ridge route only needs the island and the return to Cambridge.
const CABIN_PATH := "res://v3/acts/act2_voyage/scenes/voyage_cabin.tscn"
const HALL_PATH := "res://v3/acts/act5_london/scenes/burlington_hall.tscn"
const Catalogue := preload("res://v3/astronomy/star_catalogue.gd")
const PAD := {JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_B: KEY_TAB, JOY_BUTTON_X: KEY_SPACE,
	JOY_BUTTON_Y: KEY_T, JOY_BUTTON_LEFT_SHOULDER: KEY_SHIFT, JOY_BUTTON_RIGHT_SHOULDER: KEY_H,
	JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT,
	JOY_BUTTON_START: KEY_ESCAPE, JOY_BUTTON_DPAD_UP: KEY_R, JOY_BUTTON_DPAD_DOWN: KEY_N}
enum Chapter { DOME, TRACE, VOYAGE, ISLAND, HALL, CODA }
var chapter := Chapter.DOME
var set_piece
var book: Book
var tray: DevelopingTray
var traced := 0
var target := 0
var seen := false
var near_star := false
var station := 0
var shield := false
var lookout := true
var pass_index := 0
var assisted := false
var reply := 0
var answer := 0
var question := 0
var pad := false
var mouse := false
var clicked := KEY_NONE
var hovered := KEY_NONE
var loupe_pair: Array[Texture2D] = []
var crop_at := Vector2.ZERO
var held := {}
var fading := 0.0
var saved := {}
var save_path := "user://expedition-1919-v1.dat"
var last_tick := 0
var machine
var closing := false
var accept_close := true


# Each 3D set already starts its own ambience. Keep the second mixer for
# instrument sounds, the sea passage and the telegram, without doubling beds.
class Score extends "res://scripts/v2/audio_director.gd":
	# Both mixers synthesize the same rain and effects. On a ridge transfer
	# reuse the PCM from the previous set instead of blocking the first frame.
	func _synth_rain_loop() -> AudioStreamWAV:
		if get_tree().has_meta("ridge_samples"): return get_tree().get_meta("ridge_samples").rain
		return super._synth_rain_loop()

	func _build_foley_bank() -> void:
		if not get_tree().has_meta("ridge_samples"):
			super._build_foley_bank()
			return
		_foley_bank = get_tree().get_meta("ridge_samples").foley
		get_tree().remove_meta("ridge_samples")

	func set_mood(mood: String, fade_s: float = 1.6) -> void:
		match mood:
			"interlude":
				_crossfade_music("departure_promise.ogg", -10.5, false, fade_s)
			"epilogue":
				_crossfade_music("coda_resolution.ogg", -10.0, false, fade_s)
			"title", "cambridge":
				_crossfade_music("", -80.0, false, fade_s)
			"darkroom":
				_fade_bed("insects", -22, 0.6)
			"bench", "wire":
				_fade_bed("insects", -80, 0.6)


func _ready() -> void:
	get_window().title = "愛丁頓觀測隊　·　1919"
	accept_close = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	audio = Score.new()
	add_child(audio)
	if not OS.get_environment("EDD_EXPEDITION_SAVE").is_empty():
		save_path = OS.get_environment("EDD_EXPEDITION_SAVE")
	if FileAccess.file_exists(save_path):
		var file := FileAccess.open(save_path, FileAccess.READ)
		var data = file.get_var() if file else null
		if data is Dictionary and data.has_all(["seed", "deep", "plates", "desk"]):
			saved = data
	_dome()
	if "--package-smoke" in OS.get_cmdline_user_args():
		_smoke.call_deferred()


func _smoke() -> void:
	for key in [KEY_ENTER, KEY_ESCAPE, KEY_T]:
		await get_tree().process_frame
		if key == KEY_T:
			if chapter != Chapter.TRACE or not paused:
				get_tree().quit(1)
				return
			print("PACKAGE_SMOKE expedition Cambridge ledger and pause")
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		get_viewport().push_input(event, true)
		event.pressed = false
		get_viewport().push_input(event, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_quit_game()


func _exit_tree() -> void:
	get_tree().auto_accept_quit = accept_close


func _quit_game() -> void:
	if closing:
		return
	closing = true
	# A stalled device or a retained playback must never veto closing.
	# Dummy can take two seconds per mix in the slow-driver regression.
	var deadline := Time.get_ticks_msec() + (3000 if AudioServer.get_driver_name() == "Dummy" else 1000)
	set_process(false)
	set_process_input(false)
	# stop() hands playback retirement to the mixer. Scene time can advance
	# past a whole fade before the Dummy driver mixes even once.
	var playbacks: Array[int] = []
	for player: AudioStreamPlayer in find_children("*", "AudioStreamPlayer", true, false):
		if player.has_stream_playback():
			playbacks.append(player.get_stream_playback().get_instance_id())
		player.stop()
	for id in playbacks:
		while is_instance_id_valid(id) and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
	get_tree().quit()


func _stage(scene: PackedScene, next: Chapter) -> void:
	if is_instance_valid(set_piece):
		set_piece.free()
	set_piece = scene.instantiate()
	add_child(set_piece)
	set_piece.set_process_unhandled_input(false)
	var hud = set_piece.get_node_or_null("HUD")
	if hud:
		hud.hide()
	var captions = set_piece.get_node_or_null("Soundscape/CinemaCaptions")
	if captions:
		captions.hide()
	chapter = next
	fading = 0.46
	_change(Phase.CAMP)


func _dome() -> void:
	_stage(Dome, Chapter.DOME)
	audio.set_mood("cambridge")
	target = 1 + posmod(seed_number, 2)
	traced = 0
	seen = false


func _voyage() -> void:
	_stage(load(CABIN_PATH), Chapter.VOYAGE)
	audio.set_mood("interlude")
	audio.play_sfx("paper_flip")
	_dividers()


func _dividers() -> void:
	var points := Catalogue.eclipse_stars_by_proximity(Catalogue.load_catalogue())
	var point := points[0] if near_star else points[-1]
	var star: Vector3 = set_piece._chart_position(point.ra_deg, point.dec_deg)
	var sun: Dictionary = Catalogue.load_catalogue().sun
	var center: Vector3 = set_piece._chart_position(sun.ra_deg, sun.dec_deg)
	var rim: Vector3 = center + center.direction_to(star) * sun.angular_radius_arcsec * 0.05 / 3600.0
	set_piece._place_dividers(rim, star)


func _new_run() -> Run:
	book = Book.new(seed_number)
	book.deep = near_star
	return book


func _island(resume := false) -> void:
	if is_instance_valid(set_piece):
		set_piece.free()
	if resume:
		near_star = saved.deep
		seed_number = saved.seed
	chapter = Chapter.ISLAND
	station = 0
	shield = false
	lookout = true
	held.clear()
	super._begin()
	audio.set_mood("principe_prep")
	fading = 0.46
	if resume and not saved.plates.is_empty():
		book.sim.plates = saved.plates.duplicate(true)
		var at_desk: bool = saved.desk
		_darkroom()
		if at_desk:
			tray.free()
			_desk()
	else:
		_checkpoint(false)


func _checkpoint(desk: bool) -> void:
	saved = {"seed": seed_number, "deep": book.deep, "plates": book.sim.plates.duplicate(true), "desk": desk}
	if not _write_save():
		_hint("無法寫入觀測簿。這一局仍可繼續。")


func _write_save() -> bool:
	var temp := save_path + ".writing"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	# Match store_var's length-prefixed payload.
	var payload := var_to_bytes(saved)
	file.store_32(payload.size())
	file.store_buffer(payload)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and _commit_save(temp, payload.size() + 4)


func _commit_save(temp: String, expected_size: int) -> bool:
	# A full disk can leave a short file even when flush reported OK.
	var written := FileAccess.open(temp, FileAccess.READ)
	if not written:
		return false
	var size := written.get_length()
	written.close()
	if size != expected_size:
		return false
	return DirAccess.rename_absolute(temp, save_path) == OK


func _process(delta: float) -> void:
	if paused:
		return
	age += delta
	fading = maxf(0.0, fading - delta)
	message_left -= delta
	if chapter == Chapter.ISLAND:
		match phase:
			Phase.CAMP:
				sky.seek(-150.0 + minf(age, 55.0))
			Phase.DRIVE:
				sky.seek(-85.0 + minf(age, 60.0))
			Phase.WATCH:
				var old_gust := book.gust
				var before := book.sim.drive_error
				_watch(delta)
				if phase == Phase.WATCH:
					var t := book.clock
					if book.gust != old_gust and shield:
						shield = false
						book.sim.drive_error = before
						_hint("基特壓住了機座。接下來的陣風得靠你自己了。")
					if book.sim.is_exposing():
						var tick := floori(book.sim._open.clear)
						if tick > last_tick:
							last_tick = tick
							audio.play_sfx("brass_tick", -14, 1.25 if tick >= goal() else 0.83)
					if t < Run.END:
						lens.fov = lerpf(1.63, 2.71, smoothstep(2.0, 10.0, t)) if t >= -3.0 else lerpf(9.0, 1.63, smoothstep(-11, -3, t))
			Phase.TRAY:
				var movement := int(held.has(KEY_RIGHT)) - int(held.has(KEY_LEFT))
				if held.has(KEY_SPACE):
					movement = -1 if tray.wet.x < 1.0 else 1
				var done := bath >= 1.0
				tray.rock(0 if done else movement, delta)
				bath = minf(tray.wet.x, tray.wet.y)
				if not done and bath >= 1.0:
					audio.play_sfx("settle")
	elif chapter == Chapter.HALL:
		_project()
	$Glass/Instruments.queue_redraw()


func _pace(t: float) -> float:
	if t < 5.0 or t >= Run.END - 6 or book.sim.is_exposing() or book.sim.plates.size() >= Run.LIMIT:
		return 1.0
	# Give the photographer time to react before each opening and after a gust.
	if book.cover(t) < 0.76 or book.cover(t + 4.0) < 0.76 or book.gust > t:
		return 1.0
	return 8.0 if held.has(KEY_SHIFT) else 3.0


func goal() -> float:
	return 7.3 if book.deep else 5.0


func _shutter() -> void:
	if book.clock < 0 or book.clock >= Run.END or book.sim.plates.size() >= Run.LIMIT or book.clock < book.loaded_at:
		return
	book.shutter()
	var opened := book.sim.is_exposing()
	sky.show_shutter(opened)
	last_tick = 0
	audio.play_sfx("shutter_open" if opened else "shutter_close")
	if not opened:
		audio.play_sfx("plate_slide")
		_hint("第 %d 張已封存。等到暗房才知道拍到了什麼。" % book.sim.plates.size())


func _darkroom() -> void:
	super._darkroom()
	fading = 0.62
	if phase == Phase.TRAY:
		tray = DevelopingTray.new()
		add_child(tray)
		tray.immerse(negatives[0])
		_checkpoint(false)


func _desk() -> void:
	audio.set_mood("bench")
	super._desk()
	var bench := room.get_node("BenchMount/Bench")
	if machine != bench._machine:
		machine = bench._machine
		# Retain the physical drum and lever, disconnect the fixed W-plate exercise.
		machine.thrown.disconnect(bench._optics._on_thrown)
		machine.drum_clicked.disconnect(bench._optics._on_drum_clicked)
		var reference := bench.get_node("Attachments/ComparatorBase/Comparator/Carriage/OxfordSlot/Oxford")
		for face in [reference.glass_face, reference.emulsion_face]:
			face.set_shader_parameter("negative", oxford)
	_bench_view("Bench")
	machine.set_blink_armed(true)
	if machine.blink_state:
		machine.throw()
	machine.turn_drum(-machine.setting_steps)
	_checkpoint(true)


func _bench_view(pose: String) -> void:
	var rig := room.get_node("BenchMount/Bench/Rig")
	var camera := rig.get_node("Camera3D") as Camera3D
	var mark := rig.get_node("Poses/" + pose) as Marker3D
	camera.transform = mark.transform
	camera.fov = mark.get_meta("fov")


func _loupe(which: int) -> void:
	var p: Dictionary = book.sim.plates[index]
	pass_index = which
	# Reconstruct the small optical field from the actual glass. Cubic filtering
	# keeps the grain while avoiding a visible grid at high magnification.
	var shift := book.sim.star_offsets[book.star(p, which)] * Plate.SUN_PX
	crop_at = (Vector2.ONE * (Plate.SIZE * 0.5 - 22) + shift).floor()
	loupe_pair.clear()
	for texture in [negatives[index], oxford]:
		var detail: Image = texture.get_image().get_region(Rect2i(Vector2i(crop_at), Vector2i(44, 44)))
		detail.resize(704, 704, Image.INTERPOLATE_CUBIC)
		loupe_pair.append(ImageTexture.create_from_image(detail))
	dial = book.displacement(p, which, p.samples.get(which, 0.0))
	seen = false
	if machine.blink_state:
		machine.throw()
	machine.turn_drum(roundi(dial * 50.0) - machine.setting_steps)
	_bench_view("Drum")
	_change(Phase.LOUPE)
	audio.play_sfx("blink")


func _measure() -> void:
	if not seen or blink:
		_hint("按住空白鍵看牛津片，再放開。留意星影跳動的距離。")
		return
	var p: Dictionary = book.sim.plates[index]
	book.measure(p, pass_index, dial)
	if pass_index == 0:
		_loupe(1)
		_hint("第一顆記好了。換另一顆，別沿用剛才的刻度。")
	else:
		_desk()
		audio.play_sfx("settle")
		_hint(book.diagnosis(p) if book.inconsistent(p) else "兩顆星已入簿。再比對另一張，或按 T 擬電報。")


func _send() -> void:
	var result := book.verdict()
	accepted = claim == 0 if result == "none" else CLAIMS[claim] == result
	if is_instance_valid(room):
		room.free()
	audio.set_mood("wire")
	audio.play_morse_burst()
	audio.set_mood("epilogue")
	_stage(load(HALL_PATH), Chapter.HALL)
	answer = 0
	question = 0
	index = 0
	for p in book.sim.plates:
		if p.read:
			index = p.index
			break
	_slide()
	_project()


func _slide() -> void:
	if negatives.is_empty():
		set_piece._slide.hide()
		age = 6.0
		set_piece._hand.hide()
		return
	var texture := negatives[index]
	set_piece._projection.set_shader_parameter("negative", texture)
	for child in set_piece._slide.get_children():
		if child is MeshInstance3D and child.mesh is QuadMesh:
			child.material_override.albedo_texture = texture
	audio.play_sfx("plate_slide")


func _project() -> void:
	var camera := set_piece.get_node("Seat") as Camera3D
	var t := 6.0 if GameSettings.reduced_motion or question else age
	if not negatives.is_empty():
		set_piece._show_slide_change(t)
	var wide := smoothstep(1.35, 2.5, t)
	var closer := smoothstep(3.4, 5.6, t)
	camera.position = Vector3(0.49, 1.58, 5.99).lerp(Vector3(0.31, 1.64, 6.24), wide)
	var aim := Vector3(0.015, 1.46, 5.22).lerp(set_piece.WIDE_AIM, wide)
	camera.look_at(aim.lerp(Vector3(-0.75, 2.78, -5.94), closer))
	camera.fov = 50.0 - wide * 4.0 - closer * 19.5


func reason() -> int:
	var plates := book.sim.included_usable()
	if plates.size() < 2:
		return 0
	if book.verdict() == "ambiguous":
		return 1
	return 2


func _input(event: InputEvent) -> void:
	var key: Key
	if event is InputEventMouseMotion:
		if event.relative.length_squared() > 0.0:
			mouse = true
			pad = false
			hovered = $Glass/Instruments.hit(event.position)
			$Glass/Instruments.queue_redraw()
		return
	if event is InputEventMouseButton:
		mouse = true
		pad = false
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				clicked = $Glass/Instruments.hit(event.position)
			key = clicked
			if not event.pressed:
				clicked = KEY_NONE
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			key = KEY_LEFT if event.button_index == MOUSE_BUTTON_WHEEL_UP else KEY_RIGHT
		else:
			return
	elif event is InputEventJoypadButton:
		if event.pressed:
			mouse = false
			pad = true
		key = PAD.get(event.button_index, KEY_NONE)
	elif event is InputEventKey:
		if event.pressed:
			mouse = false
			pad = false
		key = event.keycode
		if key == KEY_KP_ENTER:
			key = KEY_ENTER
		if event.echo and (phase != Phase.LOUPE or key not in [KEY_LEFT, KEY_RIGHT]):
			return
	else:
		return
	if key == KEY_NONE:
		return
	$Glass/Instruments.queue_redraw()
	get_viewport().set_input_as_handled()
	if not event.pressed:
		held.erase(key)
		if key == KEY_SPACE and blink:
			blink = false
			if phase == Phase.LOUPE:
				machine.throw()
		return
	if key == KEY_ESCAPE:
		_set_paused(not paused)
		return
	if paused:
		_paused_command(key)
		return
	held[key] = true
	_command(key)


func _set_paused(value: bool) -> void:
	paused = value
	held.clear()
	if blink and phase == Phase.LOUPE:
		machine.throw()
	blink = false
	if is_instance_valid(set_piece):
		set_piece.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	$Glass/Instruments.queue_redraw()


func _paused_command(key: Key) -> void:
	if key == KEY_Q or key == KEY_T:
		_quit_game()
	elif key == KEY_H:
		assisted = not assisted
		$Glass/Instruments.queue_redraw()


func _command(key: Key) -> void:
	var direction := int(key == KEY_RIGHT) - int(key == KEY_LEFT)
	var enter := key == KEY_ENTER
	match chapter:
		Chapter.DOME:
			if key == KEY_R and not saved.is_empty():
				_island(true)
			elif enter or key == KEY_SPACE:
				set_piece.show_pose("ArmLength")
				audio.play_sfx("paper_flip")
				chapter = Chapter.TRACE
				age = 0
		Chapter.TRACE:
			if key == KEY_SPACE:
				seen = true
				blink = true
				audio.play_sfx("blink")
			elif direction:
				traced = posmod(traced + direction, 3)
				audio.play_sfx("brass_tick")
			elif enter:
				if seen and traced == target:
					blink = false
					_voyage()
				else:
					_hint("按住、放開空白鍵。找出在兩張描圖上位置不同的星。")
		Chapter.VOYAGE:
			if direction:
				near_star = not near_star
				_dividers()
				audio.play_sfx("brass_tick")
			elif enter:
				_island()
		Chapter.ISLAND:
			_on_island(key, direction, enter)
		Chapter.HALL:
			if not question:
				if direction and negatives.size() > 1:
					index = posmod(index + direction, negatives.size())
					_slide()
				elif enter:
					question = 1
					_project()
					audio.play_sfx("dialogue_next")
			elif direction:
				answer = posmod(answer + direction, 3)
				audio.play_sfx("brass_tick")
			elif key == KEY_TAB:
				question = 0
				age = 6
			elif enter:
				reply = answer
				chapter = Chapter.CODA
				age = 0
				audio.play_sfx("paper_flip")
				_change(Phase.END)
		Chapter.CODA:
			if key in [KEY_R, KEY_N]:
				if key == KEY_N:
					seed_number += 1
				_island()
			elif enter:
				_dome()


func _on_island(key: Key, direction: int, enter: bool) -> void:
	if direction and phase in [Phase.DRIVE, Phase.WATCH]:
		book.trim(direction)
		audio.play_sfx("brass_tick")
		message_left = 0.0
		return
	match phase:
		Phase.CAMP:
			if direction:
				station = posmod(station + direction, 3)
				[sky.get_node("Stage/Wide"), sky.get_node("Stage/SeaGlance"), close_up][station].make_current()
				audio.play_sfx("dialogue_next")
			elif key == KEY_SPACE:
				shield = not shield
				lookout = not shield
				audio.play_sfx("choice_select")
			elif enter:
				_change(Phase.DRIVE)
				close_up.make_current()
				audio.play_sfx("plate_slide")
		Phase.DRIVE:
			if enter and book.aligned():
				_change(Phase.WATCH)
				audio.set_mood("totality_hush")
				lens.make_current()
				_watch(0.0)
			elif enter:
				_hint("把指針移到最長的中線。")
		Phase.WATCH:
			if key == KEY_SPACE:
				_shutter()
			elif key == KEY_TAB and book.clock < Run.END:
				overview = not overview
				(sky.get_node("Stage/Wide") if overview else lens).make_current()
			elif key == KEY_T and not book.sim.is_exposing() and book.sim.plates.size() < Run.LIMIT:
				book.deep = not book.deep
				audio.play_sfx("plate_slide")
			elif enter and book.sim.plates.size() == Run.LIMIT and book.clock < Run.END - 5:
				_watch(Run.END - 5 - book.clock)
		Phase.TRAY:
			if (direction or key == KEY_SPACE) and bath < 1.0:
				audio.play_sfx("slosh")
			elif enter and bath >= 1.0:
				if index + 1 < negatives.size():
					index += 1
					bath = 0.0
					tray.immerse(negatives[index])
					audio.play_sfx("plate_slide")
				else:
					tray.free()
					index = 0
					_desk()
					fading = 0.42
		Phase.DESK:
			if direction:
				_set_plate(index + direction)
			elif enter:
				if book.sim.plates[index].usable:
					_loupe(0)
				else:
					_hint(book.diagnosis(book.sim.plates[index]))
			elif key == KEY_T:
				_telegram()
		Phase.LOUPE:
			if key == KEY_SPACE:
				if not blink:
					blink = true
					seen = true
					machine.throw()
					audio.play_sfx("blink")
			elif direction:
				dial = clampf(dial + direction * (0.02 if held.has(KEY_SHIFT) else 0.1), -3.0, 6.0)
				machine.turn_drum(roundi(dial * 50) - machine.setting_steps)
				audio.play_sfx("brass_tick", -12)
				message_left = 0.0
			elif key == KEY_H:
				assisted = not assisted
			elif key == KEY_TAB:
				_desk()
			elif enter:
				_measure()
		Phase.WIRE:
			if direction:
				claim = posmod(claim + direction, REPORTS.size())
				audio.play_sfx("brass_tick")
			elif key == KEY_TAB and is_instance_valid(room):
				_desk()
			elif enter:
				_send()
