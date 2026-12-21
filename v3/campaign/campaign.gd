extends "res://v3/expedition/expedition.gd"
## The same book travels from Cambridge to the lantern. The model is saved,
## never the scene tree. Film, optical crops and the projection are rebuilt.

const FieldBook := preload("field_book.gd")
const Album := preload("album.gd")
const TASKS := ["cambridge", "voyage", "island", "laboratory", "variables", "signals", "hearing"]
const ACTS := ["劍橋", "大西洋", "普林西比", "暗房與歸途", "倫敦"]
const LABELS := ["營地", "追蹤鏡", "日全食", "顯影", "比較儀", "測微器", "電報", "尾聲"]
const VERSION := 1
var activity
var segment := ""
var facts := {}
var times := [0.0, 0.0, 0.0, 0.0, 0.0]
var journal := false
var help := 0
var example := ""
var dialog := ""
var loading := false
var since_save := 0.0
var dirty := false
var idle := 0.0
var io_error := false
var pointer_at := Vector2(-100, -100)


func _ready() -> void:
	save_path = "user://campaign-1919-v1.dat"
	GameSettings.load_settings()
	super._ready()
	if saved.get("version") != VERSION:
		saved.clear()
	get_window().title = "愛丁頓觀測隊　·　遠征全紀錄"


func _smoke() -> void:
	for id in TASKS:
		var model = load("res://v3/campaign/%s.gd" % id)
		if not model or not model.can_instantiate() or model.new(1919, {}).title().is_empty():
			get_tree().quit(1)
			return
	for resource in Album.PLATES:
		if not load(Album.PRINT_PATH % resource) is Texture2D:
			get_tree().quit(1)
			return
	print("PACKAGE_SMOKE campaign: all 7 activities and 19 relief prints")
	await super._smoke()


func _paused_command(key: Key) -> void:
	match key:
		KEY_LEFT, KEY_RIGHT:
			var old: float = GameSettings.volumes.Master
			GameSettings.set_volume("Master", snappedf(old + (0.1 if key == KEY_RIGHT else -0.1), 0.1))
		KEY_TAB:
			GameSettings.toggle_reduced_motion()
		KEY_SPACE:
			GameSettings.toggle_totality_pace()
		KEY_ENTER:
			GameSettings.toggle_fullscreen()
		_:
			super._paused_command(key)
	$Glass/Instruments.queue_redraw()


func _pace(t: float) -> float:
	if (book as FieldBook).sharing():
		return 0.5 if GameSettings.slower_totality else 1.0
	var rate := super._pace(t)
	return 0.5 if GameSettings.slower_totality and rate == 1.0 else rate


func _dome() -> void:
	super._dome()
	set_piece.environment.tonemap_exposure *= 1.38


func _new_run() -> Run:
	var logbook := FieldBook.new(seed_number)
	logbook.deep = near_star
	logbook.fit(facts)
	book = logbook
	return logbook


func _island(_resume := false) -> void:
	super._island(false)
	var wide := sky.get_node("Stage/Wide") as Camera3D
	wide.position = Vector3(-0.39, 1.54, 1.08)
	wide.look_at(wide.get_parent().to_global(Vector3(0.03, 1.22, -1.02)))
	wide.fov = 54.0
	wide.make_current()
	sky.seek(-150.0)


func act() -> int:
	if chapter <= Chapter.TRACE:
		return 0
	if chapter == Chapter.VOYAGE:
		return 1
	if chapter == Chapter.ISLAND:
		return 2 if phase <= Phase.WATCH else 3
	return 4


func label() -> String:
	if activity:
		return activity.title()
	if chapter == Chapter.ISLAND:
		return LABELS[phase]
	return ["觀測簿", "一個問號", "一把分規", "", "幻燈與答辯", "問號旁的日期"][chapter]


func _open(id: String) -> void:
	segment = id
	if id in TASKS:
		activity = load("res://v3/campaign/%s.gd" % id).new(seed_number, facts)
	else:
		activity = Album.new(id, facts)
	help = 0
	held.clear()
	age = 0.0
	blink = false
	message_left = 0.0
	if not loading:
		audio.play_sfx("paper_flip")
	if id == "winter":
		audio._crossfade_music("departure_motif.ogg", -15.0, false, 1.6)
	elif id == "hearth":
		audio._crossfade_music("coda_resolution.ogg", -13.0, false, 1.2)


func _finish() -> void:
	facts.merge(activity.evidence(), true)
	var prev := segment
	activity = null
	segment = ""
	help = 0
	held.clear()
	age = 0.0
	match prev:
		"invitation": _open("cambridge")
		"cambridge":
			assisted = facts.cambridge_tool == "overlay"
			_voyage()
			_open("passage")
		"passage": _open("voyage")
		"voyage": audio.play_sfx("settle")
		"shore": audio.play_sfx("dialogue_next")
		"island":
			(book as FieldBook).fit(facts)
			_drive_ready()
		"rain":
			if facts.glass == 0:
				if facts.empty == 0:
					_retry(false)
				else:
					_open("oxford")
		"oxford": _open("laboratory")
		"laboratory":
			if negatives.is_empty():
				_open("winter")
			else:
				audio.play_sfx("settle")
		"winter": _open("variables")
		"variables": _open("signals")
		"signals": super._telegram()
		"brazil": _open("hearing")
		"hearing": super._command(KEY_ENTER)
		"hearth": super._command(KEY_ENTER)
	_save()


func _drive_ready() -> void:
	(book.sim as FieldBook.Storm).guarded = shield
	super._on_island(KEY_ENTER, 0, true)


func _retry(new_weather: bool) -> void:
	if new_weather:
		seed_number += 1
	if is_instance_valid(room):
		room.free()
	if is_instance_valid(tray):
		tray.free()
	if is_instance_valid(sky):
		sky.free()
	for k in ["glimpse", "standards", "variables_promise", "variables_period", "variables_minutes", "glass", "empty", "reading", "hearing", "agrees", "headline", "revision", "dispatch", "erratum"]:
		facts.erase(k)
	_island()


func _darkroom() -> void:
	super._darkroom()
	if not loading:
		facts.glass = negatives.size()
		facts.glimpse = (book as FieldBook).glimpse
		_open("rain")
		_save()


func _desk() -> void:
	super._desk()
	if not loading and not facts.has("standards"):
		_open("oxford")


func _telegram() -> void:
	if loading or negatives.is_empty() or facts.has("dispatch"):
		super._telegram()
	elif book.sim.plates.any(func(p): return p.usable and not p.read):
		dialog = "unread"
	else:
		_correspondence()


func _correspondence() -> void:
	_open("signals" if facts.has("variables_promise") else "winter")


func _send() -> void:
	facts.reading = book.sim.combined()
	super._send()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var ui := $Glass/Instruments as Control
		var zoom := minf(ui.size.x / 1600.0, ui.size.y / 900.0)
		pointer_at = (event.position - (ui.size - Vector2(1600, 900) * zoom) * 0.5) / zoom
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var target_control := pointer_target()
			if not target_control.is_empty():
				mouse = true
				pad = false
				clicked = KEY_NONE
				idle = 0.0
				dirty = true
				var move_weight: bool = segment == "island" and target_control.changes.has("positions") and activity.s.step < 4
				if move_weight:
					activity.record_move()
				activity.s.merge(target_control.changes, true)
				if move_weight:
					activity.record_move()
				if target_control.key != KEY_NONE:
					_command(target_control.key)
				else:
					if help == 2:
						example = preload("annotations.gd").explain(segment, activity)
					audio.play_sfx("brass_tick", -11)
				ui.queue_redraw()
				get_viewport().set_input_as_handled()
				return
	super._input(event)


func pointer_target() -> Dictionary:
	if not activity or paused or journal or dialog != "":
		return {}
	if not (activity is Album and activity.enlarged) and (pointer_at.y < 130 or pointer_at.y > 744):
		return {}
	return preload("pointer.gd").hit(segment, activity, pointer_at)


func vertical_choices() -> bool:
	return activity and (activity is Album or (segment == "voyage" and activity.mode() == "choice")
		or (segment == "hearing" and activity.s.step == 7 and activity.s.projected))


func _knock(index: int) -> void:
	audio.play_sfx("dialogue_next", -2.0, [0.91, 1.05, 0.81][index])


func _hand_over(key: Key) -> bool:
	var visit := book as FieldBook
	if visit.sharing():
		if key in [KEY_H, KEY_SPACE]:
			visit.take_back()
			_return_lens()
			_save()
		return true
	if key != KEY_H:
		return false
	if visit.offer_lens():
		message_left = 0.0
		lens.make_current()
		_knock(0)
		_save()
	elif visit.sim.is_exposing():
		_hint("擋板還開著，得先收片。")
	return true


func _return_lens() -> void:
	if overview:
		sky.get_node("Stage/Wide").make_current()
	var visit := book as FieldBook
	match visit.glimpse:
		"seen":
			audio.play_sfx("settle", -11, 1.27)
			_hint("基特　「借我支鉛筆，趁我還記得。」")
		"cloud":
			_hint("基特　「只剩雲了。換你，快。」")
		"cut":
			_hint("基特鬆了手。你重新握住目鏡。")


func _watch(delta: float) -> void:
	var visit := book as FieldBook
	var before := visit.clock
	var shared := visit.sharing()
	super._watch(delta)
	if phase != Phase.WATCH or loading:
		return
	if shared:
		for i in [1, 2]:
			var beat: float = visit.handoff + i * 0.31
			if before < beat and visit.clock >= beat:
				_knock(i)
		if not visit.sharing():
			_return_lens()
			_save()
	if visit.clock >= visit.END - 5 and visit.clock < visit.END and floori(visit.clock) != floori(before):
		audio.play_sfx("brass_tick", -9.0, 0.78 + (visit.clock - visit.END + 5.0) * 0.10)


func _command(key: Key) -> void:
	idle = 0.0
	if dialog != "":
		if key == KEY_TAB:
			dialog = ""
		elif key == KEY_ENTER:
			var confirmed := dialog
			dialog = ""
			if confirmed == "unread":
				_correspondence()
			else:
				_start()
			_save()
		return
	if journal or (key in [KEY_R, KEY_J] and chapter not in [Chapter.DOME, Chapter.CODA]):
		if key in [KEY_R, KEY_J, KEY_TAB, KEY_ENTER]:
			journal = not journal
			held.clear()
			audio.play_sfx("paper_flip")
			_save()
		return
	if activity:
		if vertical_choices() and key in [KEY_UP, KEY_DOWN]:
			key = KEY_LEFT if key == KEY_UP else KEY_RIGHT
		if key == KEY_H and segment in TASKS:
			if segment == "cambridge" and activity.s.stage == activity.ORIENT:
				activity.s.bet = true
			help = (help + 1) % 3
			if help == 2:
				example = preload("annotations.gd").explain(segment, activity)
			return
		if not activity.controls().any(func(item): return item[0] == key):
			return
		var before: String = activity.title()
		var previous_note: String = activity.objective()
		var old_step: int = activity.s.get("step", -1)
		var stamp: bool = segment == "signals" and activity.s.stage == "read" and key == KEY_SPACE
		if activity.press(key):
			_finish()
			return
		dirty = true
		if activity is Album and key == KEY_SPACE:
			audio.play_sfx("paper_flip")
			return
		if activity.title() != before or activity.objective() != previous_note or activity.s.get("step", -1) != old_step:
			help = 0
			age = 0
			_save()
			audio.play_sfx("paper_flip")
		else:
			if help == 2:
				example = preload("annotations.gd").explain(segment, activity)
			if stamp:
				audio.play_morse_burst(activity.MORSE[activity.s.wheel])
			else:
				audio.play_sfx("choice_select" if key == KEY_ENTER else "brass_tick", -13, 1.08 if key == KEY_RIGHT else 0.95)
		return
	if chapter == Chapter.ISLAND and phase == Phase.WATCH and _hand_over(key):
		return
	match chapter:
		Chapter.DOME:
			if key == KEY_R and not saved.is_empty():
				_resume()
				return
			if key == KEY_ENTER or key == KEY_SPACE:
				if not saved.is_empty():
					dialog = "new"
				else:
					_start()
		Chapter.TRACE:
			if key == KEY_ENTER and seen and traced == target:
				_open("invitation")
			else:
				super._command(key)
		Chapter.VOYAGE:
			super._command(key)
			if chapter == Chapter.ISLAND:
				_open("shore")
		Chapter.ISLAND:
			if phase == Phase.CAMP and key == KEY_ENTER:
				if facts.has("island_kit"):
					_drive_ready()
				else:
					_open("island")
			else:
				super._command(key)
		Chapter.HALL:
			if key == KEY_ENTER and not question and not facts.has("hearing"):
				_open("brazil")
			elif key == KEY_ENTER and question:
				facts.agrees = accepted and answer == reason()
				_open("hearth")
			else:
				super._command(key)
		Chapter.CODA:
			if key in [KEY_R, KEY_N]:
				_retry(key == KEY_N)
			elif key == KEY_ENTER:
				_dome()
	dirty = true
	if key in [KEY_ENTER, KEY_T, KEY_TAB, KEY_SPACE, KEY_R, KEY_N]:
		_save()


func _start() -> void:
	facts = {}
	times = [0.0, 0.0, 0.0, 0.0, 0.0]
	seed_number = 1919
	near_star = false
	assisted = false
	traced = 0
	seen = false
	target = 1 + posmod(seed_number, 2)
	book = null
	night = null
	negatives.clear()
	super._command(KEY_ENTER)


func _process(delta: float) -> void:
	if paused or closing:
		return
	if journal or dialog != "":
		return
	idle += delta
	if chapter not in [Chapter.DOME, Chapter.CODA] and (idle < 120 or phase == Phase.WATCH):
		times[act()] += delta
	if activity:
		age += delta
		fading = maxf(fading - delta, 0.0)
		$Glass/Instruments.queue_redraw()
	else:
		var spring: bool = chapter == Chapter.ISLAND and phase == Phase.WATCH and (book.sim as FieldBook.Storm).spring
		super._process(delta)
		if chapter == Chapter.ISLAND and phase == Phase.WATCH:
			var visit := book as FieldBook
			if visit.sharing() and not GameSettings.reduced_motion:
				var passed := visit.clock - visit.handoff
				var focus := smoothstep(0.0, 0.95, minf(passed, visit.TURN - passed))
				lens.fov = lerpf(lens.fov, 1.57, focus)
		if spring and not (book.sim as FieldBook.Storm).spring:
			_hint("備用發條抵住了這一陣風。下一陣風得自己調回來。")
	since_save += delta
	if since_save > 1.5 and (dirty or phase in [Phase.WATCH, Phase.TRAY]):
		_save()


func _quit_game() -> void:
	_save()
	await super._quit_game()


func _checkpoint(_desk_ready: bool) -> void:
	# The shorter expedition saves mid-transition. Wait for the new activity
	# or physical apparatus to be in place before committing this checkpoint.
	dirty = true


func _save() -> void:
	if loading or chapter == Chapter.DOME:
		return
	since_save = 0.0
	dirty = false
	var data := {"version": VERSION, "chapter": chapter, "phase": phase, "label": label(), "act": act(),
		"seed": seed_number, "deep": near_star, "plates": [], "desk": phase == Phase.DESK,
		"facts": facts, "segment": segment, "task": activity.s if activity else {},
		"times": times, "traced": traced, "seen": seen, "shield": shield, "lookout": lookout, "station": station,
		"assisted": assisted, "pass": pass_index, "age": age, "index": index, "dial": dial,
		"claim": claim, "reply": reply, "answer": answer, "question": question, "overview": overview}
	if book:
		var storm := book.sim as FieldBook.Storm
		data.merge({"clock": book.clock, "gust": book.gust, "loaded": book.loaded_at, "inner": book.deep,
			"handoff": (book as FieldBook).handoff, "glimpse": (book as FieldBook).glimpse,
			"spring": storm.spring, "drive": storm.drive_error, "open": storm._open, "plates": storm.plates}, true)
	if is_instance_valid(tray):
		data.wet = tray.wet
		data.tilt = tray.tilt
	saved = data.duplicate(true)
	var temp := save_path + ".writing"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	io_error = true
	if file:
		file.store_var(saved)
		file.flush()
		var ok := file.get_error() == OK
		file.close()
		if ok:
			io_error = DirAccess.rename_absolute(temp, save_path) != OK
	if io_error:
		_hint("無法寫入觀測簿。這一局仍可繼續。")


func _resume() -> void:
	loading = true
	var data := saved.duplicate(true)
	seed_number = data.seed
	near_star = data.deep
	facts = data.facts
	times = data.times
	assisted = data.assisted
	if data.chapter == Chapter.TRACE:
		super._command(KEY_ENTER)
		target = 1 + posmod(seed_number, 2)
		traced = data.traced
	elif data.chapter == Chapter.VOYAGE:
		_voyage()
	else:
		_island()
		book.deep = data.inner
		book.clock = data.clock
		book.gust = data.gust
		book.loaded_at = data.loaded
		(book as FieldBook).handoff = data.get("handoff", -1.0)
		(book as FieldBook).glimpse = data.get("glimpse", "none")
		var storm := book.sim as FieldBook.Storm
		storm.plates = data.plates
		storm._open = data.open
		storm.drive_error = data.drive
		storm.spring = data.spring
		shield = data.shield
		lookout = data.get("lookout", not shield)
		station = data.station
		claim = data.claim
		if data.chapter >= Chapter.HALL or data.phase >= Phase.TRAY:
			_darkroom()
			if data.chapter >= Chapter.HALL:
				if is_instance_valid(tray):
					tray.free()
				_send()
				chapter = data.chapter
				question = data.question
				answer = data.answer
				reply = data.reply
				index = data.index
				_slide()
				_project()
				if chapter == Chapter.CODA:
					_change(Phase.END)
			elif data.phase == Phase.TRAY:
				index = data.index
				tray.immerse(negatives[index])
				tray.wet = data.wet
				tray.tilt = data.tilt
				tray.rock(0, 0.0)
				bath = minf(tray.wet.x, tray.wet.y)
			elif not negatives.is_empty():
				tray.free()
				index = data.index
				_desk()
				if data.phase == Phase.LOUPE:
					_loupe(data["pass"])
					dial = data.dial
					machine.turn_drum(roundi(dial * 50) - machine.setting_steps)
				elif data.phase == Phase.WIRE:
					super._telegram()
		elif data.phase == Phase.CAMP:
			[sky.get_node("Stage/Wide"), sky.get_node("Stage/SeaGlance"), close_up][station].make_current()
		else:
			_drive_ready()
			if data.phase == Phase.WATCH:
				_change(Phase.WATCH)
				audio.set_mood("totality_hush")
				overview = data.overview
				(sky.get_node("Stage/Wide") if overview and not (book as FieldBook).sharing() else lens).make_current()
				sky.show_shutter(storm.is_exposing())
				_watch(0.0)
				last_tick = floori(storm._open.clear) if storm.is_exposing() else 0
	if data.segment != "":
		_open(data.segment)
		activity.s = data.task
	age = data.age
	seen = data.seen
	held.clear()
	loading = false
	dirty = false
