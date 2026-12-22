extends SceneTree

const CONTROLLER := "res://v3/acts/act3_play/eclipse_capture_controller.gd"
const SCENE := "res://v3/acts/act3_play/scenes/principe_play.tscn"

var failures := 0
var assertions := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not ResourceLoader.exists(CONTROLLER) or not ResourceLoader.exists(SCENE):
		_check(false, "the standalone eclipse scene and controller must exist")
		quit(1)
		return

	var controller: Variant = load(CONTROLLER)
	var clock: Variant = controller.new()
	var progress: Array[float] = []
	var transmission: Array[float] = []
	var shots: Array[Dictionary] = []
	var completions: Array = []
	clock.totality_progress_changed.connect(func(value: float) -> void: progress.append(value))
	clock.cloud_transmission_changed.connect(func(value: float) -> void: transmission.append(value))
	clock.plate_exposed.connect(func(plate: Dictionary) -> void: shots.append(plate))
	clock.act_completed.connect(func(plates: Array) -> void: completions.append(plates))
	clock.time_scale = 2.0
	clock.advance(1.0)
	_check(clock.elapsed == 0.0 and not clock.insert_plate(), "the bench waits for second contact")
	clock.begin_totality()
	_check(clock.insert_plate(), "slot the first holder")
	_check(not clock.start_exposure() and not clock.eject_plate(), "closed slide and unexposed plate interlock")
	_check(clock.open_slide() and clock.start_exposure(), "draw the slide and open the shutter")
	_check(not clock.close_slide(), "interlock protects the slide during exposure")
	clock.advance(10.0)
	_check(clock.stop_exposure() and not clock.eject_plate(), "exposure ends before the slide closes")
	_check(clock.close_slide() and clock.eject_plate(), "sheathe and crate the exposed plate")
	_check(shots.size() == 1 and shots[0].duration == 20.0 and shots[0].rating == "fogged",
		"20 seconds in early heavy cloud fogs plate 1")
	for number in range(2, 16):
		_check(clock.next_plate == number, "holders advance in order")
		_shoot(clock, 5.0, 0.0)
	_check(transmission[0] < clock.transmission_at(110.0)
		and clock.transmission_at(110.0) < clock.transmission_at(270.0),
		"early cloud, mid-totality thinning and strongest late transmission")
	clock.advance((270.0 - clock.elapsed) / clock.time_scale)
	_shoot(clock, 7.0, 2.0)
	_check(shots.size() == 16 and shots[15].number == 16 and shots[15].rating == "measurable"
		and shots[15].snr >= 4.0 and clock.crated_count == 16,
		"a settled 7-second exposure in the late window resolves stars on plate 16")
	_check(not clock.insert_plate() and not clock.completed, "wait for C3 after the last holder")
	clock.advance((301.5 - clock.elapsed) / clock.time_scale)
	_check(not clock.completed and completions.is_empty(), "still in totality at 301.5 seconds")
	clock.advance(1.0)
	clock.advance(1.0)
	_check(clock.elapsed == 302.0 and progress.back() == 1.0 and completions.size() == 1
		and completions[0].size() == 16, "third contact ends the act once at exactly 302 seconds")
	clock.free()

	var ending: Variant = controller.new()
	var ending_shots: Array[Dictionary] = []
	ending.plate_exposed.connect(func(plate: Dictionary) -> void: ending_shots.append(plate))
	ending.begin_totality()
	ending.advance(300.0)
	ending.insert_plate()
	ending.open_slide()
	ending.start_exposure()
	ending.advance(15.0)
	_check(ending_shots.size() == 1 and ending_shots[0].duration == 2.0
		and not ending_shots[0].measurable and not ending.stop_exposure(),
		"C3 truncates an open shutter to the actual two seconds")
	ending.free()

	var settled := _late_shot(controller, 2.0, 1)
	var unsettled := _late_shot(controller, 0.0, 1)
	var stepped := _late_shot(controller, 2.0, 70)
	_check(settled.snr > unsettled.snr, "waiting after drawing the slide improves SNR")
	_check(is_equal_approx(settled.snr, stepped.snr), "capture score is independent of frame size")

	var play: Variant = load(SCENE).instantiate()
	root.add_child(play)
	play.set_process(false)
	play.reduced_motion = true
	play.clock.begin_totality()
	play.clock.advance(2.5)
	play.clock.insert_plate()
	play.clock.open_slide()
	play.update_view(0.0)
	_check(is_equal_approx(play.watch_position_seconds(), 2.0)
		and is_equal_approx(play.slide.position.x, play.SLIDE_TRAVEL),
		"reduced motion steps the watch and snaps the slide")
	play.reduced_motion = false
	play.update_view(0.0)
	_check(is_equal_approx(play.watch_position_seconds(), 2.5), "standard motion sweeps the watch")
	play.free()

	print("Act 3 eclipse gameplay | %d passed, %d failed" % [assertions - failures, failures])
	quit(1 if failures else 0)


func _shoot(clock: Variant, duration: float, settle: float, steps := 1) -> void:
	_check(clock.insert_plate() and clock.open_slide(), "insert holder and draw slide")
	clock.advance(settle / clock.time_scale)
	_check(clock.start_exposure(), "release shutter")
	for i in steps:
		clock.advance(duration / (steps * clock.time_scale))
	_check(clock.stop_exposure() and clock.close_slide() and clock.eject_plate(), "close and crate")


func _late_shot(controller: Variant, settle: float, steps: int) -> Dictionary:
	var clock: Variant = controller.new()
	clock.begin_totality()
	clock.advance(272.0 - settle)
	_shoot(clock, 7.0, settle, steps)
	var plate: Dictionary = clock.plates[0]
	clock.free()
	return plate


func _check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error(message)
