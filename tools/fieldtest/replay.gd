extends "res://tools/fieldtest/record.gd"
## Reproduce the four play sessions in a single Godot process. Include attempts
## that fail, and check every recorded page for large label collisions.

var checked := 0
var bad := 0
const Pointer := preload("res://v3/campaign/pointer.gd")


func check(ok: bool, why: String) -> void:
	if not ok:
		bad += 1
		printerr("FAIL: ", why)


func sample(task, name: String) -> void:
	checked += 1
	file_name = name
	entries.clear()
	texts.clear()
	labels.clear()
	var before: Dictionary = task.s.duplicate(true)
	task.render(self, 0.9)
	check(task.s == before, "Rendering changed " + name)


func play(task, keys: String, name: String) -> void:
	for word in keys.split(" ", false):
		var parts := word.split("*")
		for j in (int(parts[1]) if parts.size() == 2 else 1):
			task.press(KEYS[parts[0]])
	sample(task, name)


# Exhaust the reachable cells in the late tide, including mirrored charts.
# Crossing a whitecap never requires coal. The dry path must use steam.
func final_tide(v, stock: int) -> void:
	var course = preload("res://v3/campaign/voyage.gd").new(v.s.seed, {})
	course.s = v.s.duplicate(true)
	course.s.fuel = stock
	if stock > 0:
		play(course, "enter", "burn-two")
	else:
		play(course, "enter", "carry-wet")
	course._advance()
	check(course.s.fuel == maxi(stock - 2, 0), "Closed quay supplies no extra fuel")
	check(course.s.squalls == 1, "Count the wave at the box once")
	sample(course, "late-chart")
	var arrivals := {}
	# State = lane, coal remaining, any wave. Waving through with the
	# automatic deduction is enough to prove the zero-coal passage.
	var active := {Vector3i(course.s.row, course.s.fuel, 0): true}
	for x in 10:
		var following := {}
		for here: Vector3i in active:
			for steam in [false, true]:
				for rudder in [-1, 0, 1]:
					var step: Dictionary = course.course(x, here.x, here.y, rudder, steam)
					if not step.ok:
						continue
					var hit := maxi(here.z, int(step.tile == "!"))
					following[Vector3i(step.row, step.fuel, hit)] = true
					if step.tile == "@":
						arrivals[Vector2i(step.fuel, hit)] = true
		active = following
	check(arrivals.has(Vector2i(0, 1)), "A stormy passage without fuel")
	check(not arrivals.has(Vector2i(course.s.fuel, 0)), "No free dry arrival")
	check(arrivals.has(Vector2i(0, 0)) == (stock == 3), "One coal buys a dry passage")
	var keys := "enter right enter left enter"
	if stock == 3:
		keys += " right space enter left*2 enter right enter enter enter left enter right enter"
	else:
		keys += " right enter enter left enter enter enter left enter right enter"
	if course.s.mirror:
		keys = keys.replace("left", "swap").replace("right", "left").replace("swap", "right")
	play(course, keys, "beyond-the-pennants")
	check(course.s.page == 9 and course.s.fuel == 0, "Reach the landing without stranding the ship")
	check(course.evidence().crossing.contains("燒煤") == (stock == 3), "The wake records the route taken")


func paint() -> void:
	var a := preload("res://v3/campaign/cambridge.gd").new(1919, {})
	a.s.erase("before")
	a.s.erase("bet")
	play(a,"right enter","cambridge-wrong")
	var first: String = a.s.feedback
	play(a,"t left*6 enter","cambridge-near")
	check(a.s.feedback != first and a._trend() == 1 and a._matched() == 0, "Close is different from far")
	play(a,"right enter","cambridge-away")
	check(a._trend() == -1, "Retreating cannot say closer")
	play(a,"left*2 enter","cambridge-done")
	check(a.s.done and a._matched() == 13, "All stars locked")
	play(a,"enter","cambridge-flip")

	var b := preload("res://v3/campaign/island.gd").new(1919, {})
	for field in ["last", "tried", "prior", "brace"]:
		b.s.erase(field)
	play(b,"right enter","island-lamp")
	check(not b.s.remark.is_empty() and b.s.step == 0, "Test lamp keeps the instrument editable")
	play(b,"space right left*4 tab right*2 enter","island-second")
	play(b,"right*3 t left space right*3 space right*2 enter","island-third")
	check(b.s.step == 2, "Second balance")
	play(b,"right*5 space left space space left*2 enter","island-fourth")
	var checkpoint: Dictionary = b.s.duplicate(true)
	play(b,"space space left enter","mirror-help")
	check(b.s.step == 4 and b.s.brace == "near", "Close weights help set the mirror")
	b.s = checkpoint
	play(b,"right tab left*2 enter","sandbag-help")
	check(b.s.step == 4 and b.s.brace == "wide", "Wide weights help brace the plates")

	var v := preload("res://v3/campaign/voyage.gd").new(1919, {})
	play(v,"enter","wrong-fix")
	play(v,"right*6 space left*6 enter","close-fix")
	play(v,"right*2 tab left enter enter*5","reef")
	check(v.s.page == 1 and v.s.x == 4 and v.s.fuel == 3, "Reef blocks the ship")
	play(v,"left enter right enter","squall")
	check(v.s.squalls == 1 and v.s.fuel == 2, "Dry cargo after a wave")
	play(v,"tab","undo-wave")
	check(v.s.squalls == 0 and v.s.fuel == 3, "Undo restores coal and waves")
	play(v,"enter right enter","save-coal")
	check(v.s.damp == 1 and v.s.fuel == 3, "Saving coal wets the packing")
	play(v,"tab enter enter right enter","port-offer")
	check(v.s.damp == 0 and v.s.choice == "port", "Dry packing and berth")
	play(v,"tab right enter enter","lisbon")
	check(v.s.pilot, "Carry the pilot chart forward")
	check(v.s.page == 2 and v.s.fuel == 3, "Resupplied after port")
	play(v,"enter*2 left enter right enter*5 enter enter","unbalanced")
	check(v.s.page == 3 and not v.s.notice.is_empty(), "Keep an unbalanced ship in port")
	play(v,"space left*2 space space right space space right*3 space space left space enter","madeira")
	check(v.s.page == 4, "Reach the third axis")

	for seed_value in [1919, 1920]:
		var course := preload("res://v3/campaign/voyage.gd").new(seed_value, {})
		course.s.page = 6
		course._open()
		course.s.paths = [[], [], []]
		course.s.damp = 1
		course.s.fuel = 0
		play(course, "enter*3", "lamp-sighted")
		check(course.sighted() and not course.answered(), "Signal appears at the flag")
		var odd: bool = seed_value == 1919
		play(course, "enter left enter*2 right*2 enter" if odd else "enter*2 right enter left*2 enter", "lamp-alongside")
		check(course.mode() == "pilotage" and not course.answered(), "Sighted but not yet rescued")
		if course.mode() != "pilotage":
			continue
		var lit := Pointer.hit("voyage", course, course.pilot_frame(1).get_center())
		check(lit.changes.narrows.aim == 1 and course.s.narrows.aim == 0, "Point the lamp without committing")
		play(course, "enter*4", "full-skiff")
		check(course.s.narrows.water == 3 and course.s.narrows.beat == 3, "Full boat waits for the player to bail")
		play(course, "space enter", "bail")
		check(course.s.narrows.water == 2, "One beat to bail a bucket")
		var tow := preload("res://v3/campaign/voyage.gd").new(seed_value, {})
		tow.s = course.s.duplicate(true)
		for i in 80:
			if tow.s.get("choice", "") == "late":
				break
			tow.press(preload("res://v3/campaign/solve_voyage.gd").next_key(tow))
		check(tow.s.choice == "late" and tow.waves_taken() >= 2 and not tow.dry_line(), "A rough passage needs the tow line")
		sample(tow, "rough-berth")
		check(tow._options()[0].effect.contains("兩秒"), "The short knot cannot open a wet case")
		play(course, "t", "pilotage-reset")
		play(course, "tab", "lamp-retreat")
		check(not course.answered(), "Going back also undoes the response")
		play(course, "t", "lamp-redrawn")
		check(not course.sighted(), "Redrawing hides the light")
		var before := course.s.duplicate(true)
		play(course, "enter*4 left enter*2 right*2 enter" if odd else "enter*5 right enter left*2 enter", "lamp-port")
		var stroke := "space enter left enter space enter right enter right enter space enter left enter enter"
		play(course, stroke if odd else stroke.replace("left", "swap").replace("right", "left").replace("swap", "right"), "lamp-home")
		check(course.s.narrows.row == course.HOME and course.s.narrows.bumps == 0, "Eight dry pulls")
		play(course, "space*2 enter", "lamp-missed")
		check(not course.s.narrows.home and course.s.narrows.flash == 0, "Incorrect signal can be retried")
		play(course, "space*3 enter", "lamp-reunion")
		check(course.s.narrows.home and not course.answered(), "See the reunion before leaving")
		play(course, "enter*3", "late-berth")
		check(course.ferried() and course.s.choice == "late" and course._options().size() == 1, "Rescue costs a port call")
		check(Pointer.hit("voyage", course, course.choice_frame(1).get_center()).is_empty(), "Absent berth is not clickable")
		check(course.dry_line() and course.waves_taken() == 0 and course._options()[0].effect.contains("一秒"), "A dry passage earns a useful rope")
		var alternate := course.s.duplicate(true)
		play(course, "tab t", "leave-narrows")
		check(not course.dry_line() and not course.answered(), "A redrawn voyage cannot keep the rope")
		course.s = alternate
		final_tide(course, 3)
		final_tide(course, 0)
		play(course, "enter", "knot")
		check(course.evidence().harbour == "brothers" and course.evidence().damp == 2 and course.evidence().wet_case, "Without fuel the rescued boat carries a wet case")
		course.s = before
		play(course, "enter*4 right enter*2 left enter*2 left enter" if odd else "enter*3 left enter*3 right enter*2 right enter", "lamp-bypass")
		check(not course.answered() and course.s.choice == "port", "Passing by still reaches port")
		check(course.s.fuel == 1, "The tender opposite the lantern is worth one coal in either direction")
		play(course, "enter", "dry-in-port")
		check(course.evidence().harbour == "quay" and course.evidence().damp == 0, "Going direct gives time to dry the paper")

	var hearing := preload("res://v3/campaign/hearing.gd")
	for reading in [{"n":0},{"n":2,"value":1.76,"sigma":0.19}]:
		var h = hearing.new(1919, {"reading":reading})
		for field in ["asked", "reply", "replies"]:
			h.s.erase(field)
		play(h,"right space enter","one-pin")
		play(h,"right*3 space tab enter","ambiguous")
		check(h.s.asked and h._issue()[0] == "loose", "Challenge a non-exclusive explanation")
		play(h,"space right space left*4 space right space enter","hearing-success")
		check(h.s.projected and h.s.step == 0, "Evidence remains projected")
		play(h,"enter","hearing-next")
		var driver := preload("res://v3/campaign/solve_hearing.gd")
		for i in 230:
			if h.s.step == 8:
				break
			if h.s.step == 7 and h.s.pins.is_empty():
				play(h,"space right space enter","challenge-%d" % h.s.round)
				check(h.s.asked and not h.s.projected, "Mismatched evidence leads to a follow-up")
				play(h,"space left space","unclip")
			if h.s.step == 7 and h.s.projected:
				sample(h,"reply-A")
				var hit := Pointer.hit("hearing",h,Vector2(1170,578))
				check(hit.get("key") == KEY_RIGHT, "Second response can be clicked")
				play(h,"right","reply-B")
			h.press(driver.next_key(h))
		check(h.s.step == 8 and h.s.replies == [1,1,1], "Three answers remembered")
		sample(h,"last-exhibit")
	print("Playtest replay: %d screens, %d layout warnings, %d failures" % [checked, issues, bad])
	quit(int(bad > 0 or issues > 0))
