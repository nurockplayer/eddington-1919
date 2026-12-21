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
		course.s.fuel = 0
		play(course, "enter*3", "lamp-sighted")
		check(course.sighted() and not course.answered(), "Signal appears at the flag")
		var odd: bool = seed_value == 1919
		play(course, "enter left enter*2 right*2 enter" if odd else "enter*2 right enter left*2 enter", "lamp-alongside")
		check(course.answered(), "Reached the fishing boat without coal")
		play(course, "tab", "lamp-retreat")
		check(not course.answered(), "Going back also undoes the response")
		play(course, "t", "lamp-redrawn")
		check(not course.sighted(), "Redrawing hides the light")
		var before := course.s.duplicate(true)
		play(course, "enter*4 left enter*2 right*2 enter*3" if odd else "enter*5 right enter left*2 enter*3", "lamp-port")
		check(course.answered() and course.s.choice == "port", "Greeting survives arrival")
		course.s = before
		play(course, "enter*4 right enter*2 left enter*2 left enter" if odd else "enter*3 left enter*3 right enter*2 right enter", "lamp-bypass")
		check(not course.answered() and course.s.choice == "port", "Passing by still reaches port")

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
