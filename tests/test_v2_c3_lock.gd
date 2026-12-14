extends SceneTree

const Sim := preload("res://scripts/eclipse_sim.gd")
const Stage := preload("res://scripts/v2/sundy_stage.gd")
const Settings := preload("res://scripts/settings.gd")
const Camp := preload("res://scenes/v2/act2_principe.tscn")
const Darkroom := preload("res://scenes/v2/act3_darkroom.tscn")
const STEP := 0.21
const TRACES := ["zero", "gaps", "fractional close", "open at C3"]


class Meter extends Sim:
	var samples := PackedFloat64Array()
	var sampled_at := 0.0
	var locked := false
	var writes_after_lock := 0

	func _init(seed_number: int) -> void:
		super(seed_number)

	func cloud_over_sun(t: float) -> float:
		sampled_at = t
		return super(t)

	func accumulate_light(dt: float, density: float) -> void:
		samples.append(sampled_at)
		samples.append(density)
		samples.append(dt)
		writes_after_lock += int(locked)
		super(dt, density)

	func accumulate_drive(dt: float) -> void:
		writes_after_lock += int(locked)
		super(dt)

	func apply_live_drift_disturbance(adjustment: float) -> void:
		writes_after_lock += int(locked)
		super(adjustment)

	func open_shutter(t: float) -> void:
		writes_after_lock += int(locked)
		super(t)

	func close_shutter(sunlit := false) -> Dictionary:
		writes_after_lock += int(locked)
		return super(sunlit)


class Sink extends Node:
	signal finished(answers: Dictionary)
	var lines: Array

	func set_mood(_mood: String) -> void:
		pass

	func play_sfx(_sound: String, _volume := -4.0, _pitch := 1.0) -> void:
		pass

	func play(dialogue: Array) -> void:
		lines = dialogue


var _failures := 0
var _replay := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var baseline := args.size() == 2 and args[0] == "record-baseline"
	Settings.reduced_motion = true
	var receipts := []
	for seed_number in range(1, 65):
		var sim := Meter.new(seed_number)
		for slower in [false, true]:
			Settings.slower_totality = slower
			for trace: String in TRACES:
				_replay = "seed %d, %s, %s" % [seed_number, "slower" if slower else "normal", trace]
				receipts.append(_run_station(sim, trace, baseline))
				if _failures > 0:
					quit(1)
					return
			await process_frame
	if args.size() == 2:
		var file := FileAccess.open(args[1], FileAccess.WRITE)
		file.store_var(receipts)
	print("PASS v2 C3 %s: 64 seeds × 4 traces × 2 timings = %d replays" % ["baseline" if baseline else "lock", receipts.size()])
	quit()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL v2 C3 (%s): %s" % [_replay, message])


func _press(station: Control, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	station._input(event)


func _run_station(sim: Meter, trace: String, baseline: bool) -> Dictionary:
	sim.plates.clear()
	sim.samples = PackedFloat64Array()
	sim.locked = false
	sim.writes_after_lock = 0
	var sink := Sink.new()
	root.add_child(sink)
	var camp := Camp.instantiate()
	root.add_child(camp)
	camp.start_act(sim, sink, sink, true)
	sink.finished.emit({})
	camp._on_hotspot("coelostat")
	var station: Control = camp._station
	station._begin_totality()
	station.set_process(false)
	var stage: Stage = station._stage
	var totality_texture: Texture2D = stage.sky_material.get_shader_parameter("cloud_tex")
	var expected_plates := sim.gaps.size() if trace == "gaps" else int(trace != "zero")
	var events := []
	if not baseline:
		station.connect("c3_locked", func():
			sim.locked = true
			events.append("lock")
			_check(station._t_game == Sim.TOTALITY_S and not sim.is_exposing() and sim.plates.size() == expected_plates,
				"lock must publish the final closed plate record at C3")
			_check(stage._contact < 0.0 and stage.sky_material.get_shader_parameter("cloud_tex") == totality_texture,
				"presentation started before C3 lock finished appending the open plate")
			_press(station, KEY_SPACE)
			_press(station, KEY_R)
			station._trim(-1.0, STEP)
		)
	station.totality_finished.connect(func(finished_sim):
		events.append("debrief")
		_check(finished_sim == sim, "debrief must receive the original sim")
	)
	var completions := []
	camp.act_finished.connect(func(finished_sim, page): completions.append([finished_sim, page]))
	_play_trace(station, sim, trace, totality_texture, stage)
	var earlier_tweens := get_processed_tweens()
	station._process(STEP)
	_check(sim.plates.size() == expected_plates and not sim.is_exposing(), "trace must close every scheduled plate")
	_check(station._holder == (sim.gaps.size() - 1 if trace == "gaps" else 0), "trace must load each scheduled holder")
	if trace == "open at C3":
		_check(sim.plates.back().sunlit, "an open plate at C3 must be sunlit")
		var tail_at := sim.samples[-3]
		var tail_step := sim.samples[-1]
		_check(tail_step > 0.0 and tail_step < station.SAMPLE_S and tail_at < Sim.TOTALITY_S
			and is_equal_approx(tail_at + tail_step * 0.5, Sim.TOTALITY_S), "fractional C3 tail must be sampled at its pre-contact midpoint")
	elif expected_plates > 0:
		_check(sim.plates.all(func(plate): return not plate.sunlit), "manual closes must remain unsunlit")
	_check(stage._contact == 0.0 and stage.sky_material.get_shader_parameter("contact_cloud_mix") == 0.0, "contact presentation must start at C3")
	events.append("presentation")
	_press(station, KEY_SPACE)
	_press(station, KEY_R)
	station._process(STEP)
	var tweens := get_processed_tweens().filter(func(tween): return tween.is_valid() and not earlier_tweens.has(tween))
	_check(tweens.size() == 1, "one C3 presentation tween must start")
	for tween: Tween in tweens:
		tween.custom_step(0.25)
		_check(stage.sky_material.get_shader_parameter("contact_cloud_mix") == 1.0 and not events.has("debrief"),
			"contact clouds must finish blending by the first bead without starting debrief")
		tween.custom_step(station.FINALE_S)
	var debrief := sink.lines
	sink.finished.emit({"kit_page": 1})
	_check(completions == [[sim, 1]], "Act 2 must complete exactly once with the same sim and debrief choice")
	_check(events == (["presentation", "debrief"] if baseline else ["lock", "presentation", "debrief"]), "C3, presentation, and debrief must occur once in order")
	_check(sim.writes_after_lock == 0, "exposure and drive writes must stop at the lock")
	var plates := sim.plates.duplicate(true)
	var holder: int = station._holder
	camp.free()
	var readings := _read_darkroom(sim, sink)
	sink.free()
	return {"samples": sim.samples, "plates": plates, "readings": readings, "combined": sim.combined(),
		"holder": holder, "debrief": debrief}


func _play_trace(station: Control, sim: Meter, trace: String, totality_texture: Texture2D, stage: Stage) -> void:
	var game_step := STEP * Sim.TIME_SCALE * (0.5 if Settings.slower_totality else 1.0)
	var steps := ceili(Sim.TOTALITY_S / game_step)
	var opens: Array[float] = []
	var closes: Array[float] = []
	if trace == "gaps":
		for gap: Dictionary in sim.gaps:
			opens.append(gap.t)
			closes.append(gap.t + gap.d + 0.5)
	elif trace == "fractional close":
		opens.append(288.0)
		closes.append((steps - 1.5) * game_step)
	elif trace == "open at C3":
		opens.append(187.0)
	Input.action_press("st_look_up")
	station._process(STEP)
	_check(station._looking_up and stage.sky_material.get_shader_parameter("cloud_tex") == totality_texture and stage._contact < 0.0,
		"manual Look Up must stay available during totality without starting presentation")
	Input.action_release("st_look_up")
	for tick in range(1, steps):
		if not opens.is_empty() and station._t_game >= opens[0]:
			opens.pop_front()
			_press(station, KEY_SPACE)
		if not closes.is_empty() and station._t_game >= closes[0]:
			closes.pop_front()
			_press(station, KEY_SPACE)
			_check(station._phase == station.Phase.TOTALITY and stage.sky_material.get_shader_parameter("cloud_tex") == totality_texture and stage._contact < 0.0,
				"a manual close must leave the station live")
			if not opens.is_empty():
				_press(station, KEY_R)
		if tick == 1:
			station._process(STEP)
		elif tick < steps - 1:
			station._advance_totality(STEP)


func _read_darkroom(sim: Sim, sink: Sink) -> Array:
	var darkroom := Darkroom.instantiate()
	root.add_child(darkroom)
	darkroom.start_act(sim, sink, sink)
	sink.finished.emit({})
	var readings := []
	if sim.plates.any(func(plate): return plate.usable):
		darkroom._skip_develop()
		sink.finished.emit({})
		for i in sim.plates.size():
			darkroom._select_plate(i)
			darkroom._dial.value = 0.8 + i * 0.22
			darkroom._record_reading()
			if i % 2 == 1 and sim.plates[i].usable:
				darkroom._inclusions[i].button_pressed = false
				sink.finished.emit({})
			readings.append([sim.plates[i].reading, sim.plates[i].included, sim.measurement(sim.plates[i])])
	darkroom.free()
	return readings
