extends Node

const Run := preload("run.gd")
const CloudSky := preload("sky.gd")
const FIELD := preload("res://v3/acts/act3_principe/act3.tscn")
# A ridge excursion never visits the bench. Keep its textures out of the handoff.
const ROOM_PATH := "res://v3/acts/act4_darkroom/scenes/darkroom_room.tscn"
const Plate := preload("res://scripts/plate_render.gd")
const Audio := preload("res://scripts/v2/audio_director.gd")
const REPORTS := ["暫緩判斷，請與索布拉爾核對", "較支持完整偏折", "較支持一半偏折"]
const CLAIMS := ["ambiguous", "favors_e", "favors_half"]
enum Phase { CAMP, DRIVE, WATCH, TRAY, DESK, LOUPE, WIRE, END }

var phase := Phase.CAMP
var night: Run
var sky: CloudSky
var lens: Camera3D
var close_up: Camera3D
var room: Node3D
var audio: Audio
var age := 0.0
var overview := false
var paused := false
var message := ""
var message_left := 0.0
var negatives: Array[Texture2D] = []
var oxford: Texture2D
var index := 0
var bath := 0.0
var dial := 0.0
var blink := false
var claim := 0
var accepted := false
var speed := 1.0
var seed_number := 1919


func _ready() -> void:
	get_window().title = "愛丁頓觀測隊  ·  雲隙"
	audio = Audio.new()
	add_child(audio)
	_begin()


func _new_run() -> Run:
	return Run.new(seed_number)


func _begin() -> void:
	night = _new_run()
	negatives.clear()
	index = 0
	claim = 0
	overview = false
	if room:
		room.free()
	var field := FIELD.instantiate()
	field.set_script(CloudSky)
	sky = field
	sky.night = night
	sky.playing = false
	add_child(sky)
	sky.get_node("Soundscape/CinemaCaptions").hide()
	var rig := sky.get_node("Stage/PrincipeRig") as Node3D
	close_up = Camera3D.new()
	rig.add_child(close_up)
	close_up.position = Vector3(-0.42, 1.66, 0.62)
	close_up.look_at(rig.to_global(Vector3(0.23, 1.25, 0.20)))
	close_up.fov = 38.5
	close_up.near = 0.02
	close_up.far = 24000.0
	lens = Camera3D.new()
	sky.add_child(lens)
	lens.position = sky.get_node("Stage/Contact").global_position
	lens.cull_mask = 0
	lens.far = 24000.0
	_change(Phase.CAMP)
	audio.set_mood("title")


func _change(next: Phase) -> void:
	phase = next
	age = 0.0
	message_left = 0.0
	blink = false
	$Glass/Instruments.queue_redraw()


func _hint(text: String) -> void:
	message = text
	message_left = 3.0


func _process(delta: float) -> void:
	if paused:
		return
	age += delta
	message_left -= delta
	match phase:
		Phase.CAMP:
			sky.seek(-150.0 + fmod(age, 40.0))
		Phase.DRIVE:
			sky.seek(-85.0 + minf(age, 60.0))
		Phase.WATCH:
			_watch(delta)
		Phase.TRAY:
			if Input.is_key_pressed(KEY_SPACE):
				develop(delta)
	$Glass/Instruments.queue_redraw()


func _pace(last: float) -> float:
	return 6.0 if Input.is_key_pressed(KEY_SHIFT) and not night.sim.is_exposing() \
		and last > 4.0 and last < Run.END - 5.0 else 1.0


func _watch(delta: float) -> void:
	var last := night.clock
	speed = _pace(last)
	night.advance(delta * speed)
	var t := night.clock
	if last < 0.0 and t >= 0.0:
		sky.get_node("Soundscape").cue(&"c2")
		audio.play_sfx("diamond_ring")
	if last < night.gust - 4.0 and night.gust > 0.0 and t >= night.gust - 4.0:
		audio.play_sfx("gear_slip")
		_hint("一陣風帶偏了追蹤鏡。用左右鍵把刻線調回中央。")
	if last < Run.END and t >= Run.END:
		sky.show_shutter(false)
		sky.get_node("Soundscape").cue(&"c3")
		overview = true
		sky.get_node("Stage/Wide").make_current()
	sky.seek(t)
	var sun: Vector3 = sky.sky_material.get_shader_parameter("sun_direction")
	lens.look_at(lens.position + sun)
	lens.fov = lerpf(9.0, 2.35, smoothstep(-11.0, -3.0, t))
	lens.rotate_object_local(Vector3.UP, night.sim.drive_error * 0.002)
	if t >= Run.END + 5.0:
		_darkroom()


func _shutter() -> void:
	if night.clock < 0.0:
		_hint("等最後一點日光熄滅。")
		return
	if night.clock < night.loaded_at or night.clock >= Run.END or night.sim.plates.size() == Run.LIMIT:
		return
	night.shutter()
	var opened := night.sim.is_exposing()
	sky.show_shutter(opened)
	audio.play_sfx("shutter_open" if opened else "shutter_close")
	if not opened:
		audio.play_sfx("plate_slide")
		_hint(night.diagnosis(night.sim.plates.back()))


func _darkroom() -> void:
	sky.free()
	audio.set_mood("darkroom")
	if night.sim.plates.is_empty():
		_telegram()
		return
	for p in night.sim.plates:
		negatives.append(Plate.render(night.sim, p))
	oxford = Plate.render(night.sim, null)
	bath = 0.0
	_change(Phase.TRAY)


func develop(delta: float) -> void:
	if bath < 1.0:
		bath = minf(1.0, bath + delta / 3.5)
		if bath == 1.0:
			audio.play_sfx("settle")


func _desk() -> void:
	if not room:
		room = (load(ROOM_PATH) as PackedScene).instantiate()
		add_child(room)
		var bench := room.get_node("BenchMount/Bench")
		bench.process_mode = Node.PROCESS_MODE_DISABLED
		bench.get_node("Caption").hide()
	_set_plate(index)
	_change(Phase.DESK)


func _set_plate(i: int) -> void:
	index = posmod(i, negatives.size())
	var glass = room.get_node("BenchMount/Bench")._plate
	for face in [glass.glass_face, glass.emulsion_face]:
		face.set_shader_parameter("negative", negatives[index])
	audio.play_sfx("plate_slide")
	message_left = 0.0


func _telegram() -> void:
	audio.play_sfx("paper_flip")
	_change(Phase.WIRE)


func _send() -> void:
	var result := night.sim.evidence_class()
	accepted = claim == 0 if result == "none" else CLAIMS[claim] == result
	audio.play_morse_burst()
	audio.set_mood("epilogue")
	_change(Phase.END)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key: Key = event.keycode
	if not event.pressed:
		if key == KEY_SPACE:
			blink = false
		return
	if event.echo and (phase != Phase.LOUPE or key not in [KEY_LEFT, KEY_RIGHT]):
		return
	if key == KEY_ESCAPE:
		paused = not paused
		blink = false
		$Glass/Instruments.queue_redraw()
		return
	if paused:
		if key == KEY_Q:
			get_tree().quit()
		return
	var direction := int(key == KEY_RIGHT) - int(key == KEY_LEFT)
	var enter := key == KEY_ENTER or key == KEY_KP_ENTER
	if direction and phase in [Phase.DRIVE, Phase.WATCH]:
		night.trim(direction)
		audio.play_sfx("brass_tick")
		message_left = 0.0
		return
	match phase:
		Phase.CAMP:
			if enter:
				_change(Phase.DRIVE)
				close_up.make_current()
				audio.set_mood("principe_prep")
				audio.play_sfx("plate_slide")
		Phase.DRIVE:
			if enter:
				if not night.aligned():
					_hint("短刻線在中心的右邊就按左鍵，反之亦然。")
					return
				_change(Phase.WATCH)
				audio.set_mood("totality_hush")
				lens.make_current()
				_watch(0.0)
		Phase.WATCH:
			if key == KEY_SPACE:
				_shutter()
			elif key == KEY_TAB and night.clock < Run.END:
				overview = not overview
				(sky.get_node("Stage/Wide") if overview else lens).make_current()
			elif enter and night.sim.plates.size() == Run.LIMIT and night.clock < Run.END - 5.0:
				_watch(Run.END - 5.0 - night.clock)
		Phase.TRAY:
			if key == KEY_SPACE and bath < 1.0:
				audio.play_sfx("slosh")
			elif enter and bath >= 1.0:
				if index + 1 < negatives.size():
					index += 1
					bath = 0.0
					audio.play_sfx("plate_slide")
				else:
					index = 0
					_desk()
		Phase.DESK:
			if direction:
				_set_plate(index + direction)
			elif enter:
				var p: Dictionary = night.sim.plates[index]
				if p.usable:
					dial = p.reading
					_change(Phase.LOUPE)
					audio.play_sfx("blink")
				else:
					_hint("可辨星點不足五顆，無法定位。")
			elif key == KEY_T:
				_telegram()
		Phase.LOUPE:
			if key == KEY_SPACE:
				blink = true
				audio.play_sfx("blink")
			elif direction:
				dial = clampf(dial + direction * (0.02 if event.shift_pressed else 0.1), -5.0, 8.0)
				audio.play_sfx("brass_tick", -9.0)
				message_left = 0.0
			elif key == KEY_TAB:
				_desk()
			elif enter:
				if night.record(index, dial):
					_desk()
					audio.play_sfx("settle")
					_hint("已記錄。可再量一張，或按 T 擬電報。")
				else:
					_hint("星點仍在跳動。向%s微調。" % ("右" if dial < night.sim.reading_for_value(night.sim.plates[index].value) else "左"))
		Phase.WIRE:
			if direction:
				claim = posmod(claim + direction, REPORTS.size())
				audio.play_sfx("brass_tick")
			elif key == KEY_TAB and room:
				_desk()
			elif enter:
				_send()
		Phase.END:
			if key in [KEY_R, KEY_N]:
				if key == KEY_N:
					seed_number += 1
				_begin()
