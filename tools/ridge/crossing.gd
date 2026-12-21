extends SceneTree
## Keyboard-only traversal through the actual scene. The same replay can
## capture frames with EDD_RIDGE_CAPTURE and a graphical Godot on a Mac.
var pressed := {}
var route := "high"
var out := ""
var proofs := {}
var shot := ""
var ticks := 0
var entered := false
var next := 0
var failed := false
var paused_once := false
var missed := false
var wait_ticks := 0
var post := 0
var intervals: Array[float] = []
var last := 0
var attempts := 0
var before := PackedByteArray()
var ledger := ""

func _initialize() -> void:
	route = OS.get_environment("EDD_ROUTE")
	out = OS.get_environment("EDD_RIDGE_CAPTURE")
	_enter.call_deferred()

func _enter() -> void:
	change_scene_to_file("res://v3/campaign/campaign.tscn")
	await scene_changed
	ledger = current_scene.save_path
	if FileAccess.file_exists(ledger): before = FileAccess.get_file_as_bytes(ledger)
	stroke(KEY_G)
	await scene_changed
	entered = true
	print("Ridge started ",route)

func key(k: Key, down: bool) -> void:
	if pressed.has(k)==down: return
	if down: pressed[k] = true
	else: pressed.erase(k)
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func stroke(k: Key) -> void:
	key(k,true)
	key(k,false)

func frame(id: String) -> void:
	if out=="" or proofs.has(id) or shot!="": return
	shot = id
	proofs[id] = true
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png(out+"/"+id+".png")
	if error != OK: fail("capture "+id)
	shot = ""

func fail(msg: String) -> void:
	if failed: return
	failed = true
	printerr("FAIL: ",msg)
	quit(1)

func _physics_process(_dt: float) -> bool:
	if failed or not entered or current_scene==null: return false
	ticks+=1
	if current_scene.name == "Campaign":
		if post==0:
			if not current_scene.excursion or current_scene.chapter!=current_scene.Chapter.ISLAND:
				fail("No standalone handoff")
				return false
			if current_scene.book.sim.spring != (route=="high") or not current_scene.book.rack:
				fail("Wrong equipment")
			if current_scene.book.damp_case != (route=="wet") or current_scene.book.dry_line != (route=="wet"):
				fail("Wrong moisture")
			print("Observation ready ",current_scene.facts)
			frame("09-observe")
		post+=1
		if post==1 and current_scene.facts.kit_word != int(route=="wet"): fail("promise ignored")
		if post==8: stroke(KEY_ENTER)
		if post==22:
			if current_scene.phase!=current_scene.Phase.DRIVE: fail("No drive")
			current_scene.set_process(false)
			for i in 6: stroke(KEY_LEFT)
			stroke(KEY_ENTER)
			if current_scene.phase!=current_scene.Phase.WATCH:
				fail("no eclipse")
				return false
			current_scene._process(38.0)
			frame("10-totality")
		if post==30:
			for i in 4:
				stroke(KEY_SPACE)
				current_scene._process(6.5)
				stroke(KEY_SPACE)
				current_scene._process(3.6)
			if not current_scene.book.stowed():
				fail("four exposures")
				return false
			stroke(KEY_ENTER)
			current_scene._process(8.3)
			stroke(KEY_ENTER)
			current_scene._process(5.0)
			if current_scene.segment!="postcard":
				fail("no postcard")
				return false
			stroke(KEY_ENTER)
			frame("11-prints")
		if post==38:
			stroke(KEY_ENTER)
			stroke(KEY_ENTER)
			if current_scene.chapter!=current_scene.Chapter.DOME or current_scene.excursion: fail("return")
			if FileAccess.file_exists(ledger) and before!=FileAccess.get_file_as_bytes(ledger): fail("journal modified")
			if intervals.size():
				intervals.sort()
				print("Frame ms median ",intervals[intervals.size()/2]," p95 ",intervals[roundi(intervals.size()*0.95)])
			print("Ridge PASS ",route," checkpoints ",next," actual inputs; ticks=",ticks)
			entered = false
			current_scene._quit_game()
			# Accelerated playback must still give the Dummy audio thread real time to drain.
			OS.delay_msec(340)
		return false
	var r = current_scene
	var p: Vector3 = r.body.position
	var d: float = -p.z
	if ticks%240==0: print(ticks," ",p," ",r.checkpoint," gate ",r.bridge," ",r.falls," ",r.line)
	if ticks>4200 or r.falls>attempts+1:
		fail("stuck "+str(p)+" step "+str(r.checkpoint)+" falls "+str(r.falls))
		return false
	if ticks==10 and r.pause: stroke(KEY_ESCAPE)
	if ticks==12:
		stroke(KEY_ESCAPE)
		paused_once = r.pause
	if ticks==17:
		if not paused_once or not r.pause: fail("pause")
		stroke(KEY_ESCAPE)
	if ticks<28: return false
	if ticks==28: frame("01-approach")
	if r.aligning:
		key(KEY_W,not r.aligned and r.offset.y>0.012)
		key(KEY_D,not r.aligned and r.offset.x< -0.012)
		key(KEY_S,false)
		frame("08-sight")
		if r.aligned:
			stroke(KEY_SPACE if route=="wet" else KEY_E)
		elif r.offset.length()<0.035: stroke(KEY_E)
		return false
	if r.leaving:
		key(KEY_W,false)
		if r.rig_time>1.5: frame("08-delivery")
		return false
	if r.checkpoint>next:
		next = r.checkpoint
		print("Peg ",next," ",p)
	if route=="low" and r.falls==0 and d<14:
		key(KEY_W,d<8.1)
		key(KEY_S,d>=8.1 and d<8.9)
		return false
	key(KEY_S,false)
	var x := 0.0
	if d>=29.4 and d<50: x=3.42 if route=="high" else -3.6
	if d>=62.4 and d<67.3 and r.gate>0.01: x=-1.59
	if d>=105: x=-1.41
	var onward := d<110.4
	if d>64.98 and d<67.3:
		onward = r.gate<0.01 and absf(p.x)<0.46
		if r.near_wheel() and r.bridge<3:
			frame("06-capstan")
			if absf(r.drum)>0.72 and not missed:
				stroke(KEY_E)
				missed = true
			elif absf(r.drum)<0.22 and wait_ticks<=0:
				stroke(KEY_E)
				wait_ticks=26
	if route=="low" and d>=86 and d<97 and r.falls==1:
		attempts = 1
		if d>90: onward=false
	if d>=39.2 and d<44.1 and route=="wet" and not r.wet:
		onward = d<40.7
	key(KEY_SHIFT,route!="high" and d>=38.2 and d<44.6 and (route=="low" or r.wet))
	key(KEY_W,onward)
	key(KEY_A,p.x>x+0.21)
	key(KEY_D,p.x<x-0.21)
	if (d>7.0 and d<7.68) or (d>38.3 and d<38.94 and route=="high") or (d>43.92 and d<44.55 and route=="high"):
		if r.body.is_on_floor(): stroke(KEY_SPACE)
	if d>8.38 and d<9.6: frame("02-leap")
	if d>15.1: frame("03-stone")
	if d>30: frame("04-fork")
	if d>37: frame("05-crossing")
	if d>95.1: frame("07-run")
	if r.near_lip() and r.stepping<=0 and r.body.is_on_floor(): stroke(KEY_E)
	if route=="high" and r.body.position.distance_to(r.CRATES)<1.4 and not r.spring: stroke(KEY_E)
	if d>109.8 and not r.leaving:
		key(KEY_W,false)
		stroke(KEY_E)
	wait_ticks -= 1
	return false

func _process(_dt: float) -> bool:
	if out!="" and entered:
		var now := Time.get_ticks_usec()
		if last>0 and shot=="" and ticks>48 and post==0: intervals.append((now-last)/1000.0)
		last = now
	return false
