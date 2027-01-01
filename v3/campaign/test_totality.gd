extends SceneTree
## No shadow score for helping Kit. His six seconds use the same sky as a plate.
var failures := 0


func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", why)


func press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func press_pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func turn_click(play, panel, at: Vector2) -> Key:
	var key: Key = panel.hit(at)
	var ui := play.get_node("Glass/Instruments") as Control
	var zoom := minf(ui.size.x / 1600.0, ui.size.y / 900.0)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = (ui.size - Vector2(1600, 900) * zoom) * 0.5 + at * zoom
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)
	return key


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var Book = load("res://v3/campaign/field_book.gd")
	var watch = Book.new(1919)
	if not watch.has_method("offer_lens"):
		printerr("FAIL: no way to give Kit the eyepiece")
		quit(1)
		return
	check(not watch.offer_lens(), "No handoff outside totality")
	watch.advance(21.0)
	check(watch.offer_lens(), "Give Kit the first cloudy interval")
	watch.advance(2.0)
	watch.shutter()
	check(watch.sharing() and not watch.sim.is_exposing(), "Handoff excludes exposure")
	watch.advance(4.0)
	check(watch.glimpse == "cloud" and not watch.sharing(), "All six seconds obscured")
	check(watch.sim.plates.is_empty() and not watch.offer_lens(), "A single turn, no plate fabricated")
	for seed_value in [1919, 1920, 1923]:
		var fresh = Book.new(seed_value)
		var start: float = 0
		for gap in fresh.sim.gaps:
			if gap.depth < 0.35:
				start = gap.t + 1.0
				break
		var open_ticks := 0
		for i in 480:
			if fresh.cover((i + 0.5) / 8.0) < 0.38:
				open_ticks += 1
		check(open_ticks >= 8 * 11 and open_ticks < 8 * 18, "First opening cannot hold two full shots, a reload and the loan")
		fresh.advance(start - fresh.clock)
		check(fresh.offer_lens(), "Share in a clear spell")
		for i in 48:
			fresh.advance(0.125)
		check(fresh.glimpse == "seen" and is_equal_approx(fresh.clock, start + 6.0), "Kit saw the corona")
		check(fresh.sim.plates.is_empty(), "A memory is not a measurement")
		fresh.shutter()
		check(fresh.sim.is_exposing(), "Shutter returned")
	var interrupted = Book.new(1919)
	interrupted.advance(22.0)
	interrupted.shutter()
	check(not interrupted.offer_lens(), "Do not steal a live exposure")
	interrupted.advance(1.0)
	interrupted.shutter()
	interrupted.advance(5.0)
	check(interrupted.offer_lens(), "Offer after changing plates")
	interrupted.advance(2.5)
	interrupted.take_back()
	check(interrupted.glimpse == "cut" and not interrupted.sharing(), "Recover the eyepiece early")
	var late = Book.new(1919)
	late.advance(late.END - late.clock - 5)
	check(not late.offer_lens(), "Need six seconds before third contact")
	var letter = preload("album.gd")
	for pair in [[8, "shards"], [23, "shards"], [24, "most"], [47, "most"], [48, "whole"]]:
		var evidence := {"glimpse": "seen", "clear_looks": pair[0]}
		check(letter.new("rain", evidence).sight == pair[1], "Portions of the sketch")
	check(letter.new("rain", {"glimpse": "seen"}).sight == "seen", "Undated sketch in an older journal")
	var sliver = Book.new(1919, true)
	sliver.advance(43.1 - sliver.clock)
	sliver.offer_lens()
	sliver.advance(6.0)
	check(sliver.glimpse == "seen" and sliver.clear_looks() == 16, "Two seconds at the trailing edge")
	check(is_inf(sliver.last_wind()) and sliver.sim.gaps[3].t < 270.0, "Preserve the old fronts and gusts in a saved observation")
	var reloads := []
	for wet in [false, true]:
		var separate = Book.new(1919)
		separate.advance(23.0 - separate.clock)
		separate.fit({"island_kit": "rack", "wet_case": wet, "dry_line": true})
		separate.shutter()
		separate.advance(1.0)
		separate.shutter()
		check(is_equal_approx(separate.loaded_at - separate.clock, 3.5 if wet else 2.5), "The dry rope helps only a wet holder")
		var delay: float = separate.loaded_at - separate.clock
		check(not preload("totality.gd").sky_note(separate, true).contains("現在能拍"), "No open-shutter cue while changing")
		check(separate.offer_lens(), "Interrupt fitting the plate")
		separate.advance(2.25)
		check(is_equal_approx(separate.loaded_at - separate.clock, delay), "Work stops while Kit looks")
		if wet:
			separate.advance(3.75)
			check(is_equal_approx(separate.loaded_at - separate.clock, 3.5), "Dry line still saves one second after Kit looks")
		else:
			separate.take_back()
		separate.shutter()
		check(not separate.sim.is_exposing(), "Returning the lens does not install a fresh plate")
		separate.advance(delay)
		separate.shutter()
		check(separate.sim.is_exposing(), "No extra wait after early or full return")
		watch.fit({"island_kit": "rack", "wet_case": wet})
		watch.shutter()
		watch.advance(1.0)
		watch.shutter()
		reloads.append(watch.loaded_at - watch.clock)
		watch.advance(5.0)
	check(reloads == [2.5, 4.5], "A wet case costs two seconds with the same rack")
	var wind: float = watch.last_wind()
	watch.advance(wind - watch.clock - 1.0)
	watch.trim(-roundi(watch.sim.drive_error * 10.0))
	watch.shutter()
	watch.advance(2.0)
	check(is_equal_approx(watch.sim.drive_error, -0.5) and is_equal_approx(watch.sim._open.drive_trail, 0.124), "Only the second half of the frame trails")
	watch.trim(5)
	watch.advance(6.0)
	watch.shutter()
	check(watch.sim.plates.back().usable and watch.proof_notes().size() == 3, "Save a plate after the late gust")
	var loose = Book.new(1919)
	loose.advance(wind - loose.clock - 1.0)
	loose.trim(-roundi(loose.sim.drive_error * 10.0))
	loose.shutter()
	for i in 64:
		loose.advance(0.125)
	loose.shutter()
	var lost: Dictionary = loose.sim.plates.back()
	check(is_equal_approx(lost.clear, watch.sim.plates.back().clear) and lost.stars >= 5, "Same field and light as the rescued plate")
	check(lost.trail >= 0.55 and not lost.usable and loose.proof_notes()[0].contains("拖成線"), "An uncorrected late exposure streaks")
	check(loose.impressions()[0].wind and is_equal_approx(lost.trail, 0.964), "Wind affects only the overlapping time")
	print("Last opening, recovered / drifting: ", watch.sim.plates.back().trail, " / ", lost.trail)
	var recovery: Dictionary = watch.impressions().back()
	check(recovery.sigma == watch.sim.plates.back().sigma, "A print reports its own model error")
	check(recovery.sigma < loose.impressions()[0].sigma, "More smear widens the uncertainty at equal starlight")
	var notes = letter.new("rain", {})
	check(notes._condition(recovery).contains("拉長"), "A corrected but stretched image is not labelled sharp")
	var packed = Book.new(1919)
	packed.fit({"cargo":"spring"})
	packed.trim(-6)
	packed.advance(24.0 - packed.clock)
	for i in 4:
		packed.shutter()
		packed.advance(1.0)
		packed.shutter()
		packed.advance(4.25)
	var photos: Array = packed.sim.plates.duplicate(true)
	check(packed.stowed() and not packed.mark_contact(), "The stopwatch is independent of the holders")
	packed.advance(packed.END - packed.CONTACT_LEAD - packed.clock)
	check(packed.aligned() and packed.sim.spring and packed.gust == 0, "No late gusts after packing the drive")
	packed.advance(8.2)
	check(packed.mark_contact() and is_equal_approx(packed.contact, packed.END + 0.2), "Read both clocks")
	packed.advance(0.3)
	check(not packed.mark_contact() and packed.sim.plates == photos, "Cannot overwrite the mark or change sealed plates")
	var burning = Book.new(1919)
	burning.advance(burning.END - burning.clock - 4.5)
	burning.shutter()
	check(not burning.mark_contact(), "Do not hide an open shutter under a watch")
	burning.advance(5.0)
	check(burning.sim.plates[0].sunlit and burning.mark_contact(), "Third contact still burns a forgotten exposure")
	var hand = Book.new(1919)
	hand.advance(21.0)
	var play = preload("campaign.tscn").instantiate()
	root.add_child(play)
	play.set_process(false)
	play._island()
	var panel = preload("view.gd").new()
	panel.size = Vector2(1600, 900)
	panel.game = play
	play.chapter = play.Chapter.ISLAND
	play.phase = play.Phase.WATCH
	play.mouse = true
	play.book = hand
	await process_frame
	var card := Vector2(227, 671)
	check(turn_click(play, panel, card) == KEY_H and hand.sharing() and hand.glimpse == "none", "Click the card to lend the eyepiece")
	check(turn_click(play, panel, Vector2(800, 420)) == KEY_NONE and hand.sharing() and hand.glimpse == "none", "A stray click on the scene keeps Kit's turn")
	check(turn_click(play, panel, card) == KEY_NONE and hand.sharing() and hand.glimpse == "none", "A double click on the card keeps Kit's turn")
	var return_keys: Array = panel.buttons()
	check(return_keys[0][1] == "收回目鏡" and panel.hit(panel.button_frame(0, return_keys.size()).get_center()) == KEY_H, "The bottom button returns the eyepiece")
	hand.take_back()
	check(not hand.sharing() and hand.glimpse == "cut", "Taking the eyepiece back on purpose still works")
	var h_key = Book.new(1919)
	h_key.advance(21.0)
	play.book = h_key
	check(h_key.offer_lens(), "Start Kit's turn before H")
	press_key(KEY_H)
	check(not h_key.sharing() and h_key.glimpse == "cut", "H takes the eyepiece back")
	var space_key = Book.new(1919)
	space_key.advance(21.0)
	play.book = space_key
	check(space_key.offer_lens(), "Start Kit's turn before Space")
	press_key(KEY_SPACE)
	check(not space_key.sharing() and space_key.glimpse == "cut", "Space takes the eyepiece back")
	var pad_button = Book.new(1919)
	pad_button.advance(21.0)
	play.book = pad_button
	check(pad_button.offer_lens(), "Start Kit's turn before pad RB")
	press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(not pad_button.sharing() and pad_button.glimpse == "cut", "Pad RB takes the eyepiece back")
	var live = Book.new(1919)
	live.advance(21.0)
	play.book = live
	check(panel.hit(Vector2(800, 420)) == KEY_SPACE, "Clicking the scene opens the plate shutter")
	live.shutter()
	check(live.sim.is_exposing() and panel.hit(Vector2(800, 420)) == KEY_SPACE, "A second click shuts the shutter")
	live.shutter()
	check(not live.sim.is_exposing(), "Second click closed the shutter")
	var last_eight = Book.new(1919)
	last_eight.advance(last_eight.END - last_eight.clock - 5.0)
	play.book = last_eight
	check(last_eight.at_contact() and panel.hit(Vector2(1394, 219)) == KEY_ENTER, "The pocket watch still marks contact")
	check(last_eight.mark_contact() and panel.hit(Vector2(800, 420)) == KEY_NONE, "A second click after the mark does nothing")
	play.paused = true
	check(panel.hit(Vector2(800, 420)) == KEY_NONE and panel.hit(panel.button_frame(0, panel.buttons().size()).get_center()) == KEY_ESCAPE, "Paused page unchanged")
	play.paused = false
	play.journal = true
	check(panel.hit(Vector2(800, 420)) == KEY_NONE and panel.hit(panel.button_frame(0, panel.buttons().size()).get_center()) == KEY_R, "Notebook page unchanged")
	play.journal = false
	play.dialog = "new"
	check(panel.hit(Vector2(800, 420)) == KEY_NONE and panel.hit(panel.button_frame(0, panel.buttons().size()).get_center()) == KEY_TAB, "Dialog page unchanged")
	panel.free()
	play.free()
	print("Six seconds: %d failures" % failures)
	quit(int(failures > 0))
