extends Node3D

const Capture := preload("res://v3/acts/act3_play/eclipse_capture_controller.gd")
const Holder := preload("res://v3/acts/act3_play/assets/plate_holder.glb")
const Settings := preload("res://scripts/settings.gd")

const SLIDE_TRAVEL := 0.34
const SUN_DIRECTION := Vector3(-0.5463, 0.7009, 0.4584)

@export var reduced_motion := false

@onready var clock: Capture = $EclipseCaptureController
@onready var bench: Node3D = $Bench
@onready var receiver: Node3D = $Receiver
@onready var camera: Camera3D = $ObservationSeat
@onready var caption: Label = $Caption/Prompt
@onready var sweep: AnimationPlayer = $Bench/AnimationPlayer
@onready var shutter: Node3D = receiver.find_child("ShutterRelease", true, false)
@onready var sky: ShaderMaterial = $World.environment.sky.sky_material
@onready var sky_light: DirectionalLight3D = $SkyLight

var slide: Node3D
var _holders: Array[Node3D] = []
var _slides: Array[Node3D] = []
var _last_tick := 0
var _last_usec := 0
var _seconds_after_contact := 0.0
var _glancing := false
var _holding_shutter := false


func _ready() -> void:
	var settings := ConfigFile.new()
	settings.load(Settings.settings_path())
	reduced_motion = reduced_motion or bool(settings.get_value("ui", "reduced_motion",
		Settings.reduced_motion)) or "--reduced-motion" in OS.get_cmdline_user_args()
	for i in Capture.PLATE_COUNT:
		var holder := Holder.instantiate() as Node3D
		add_child(holder)
		holder.position = _rack_position(-0.32, i)
		_holders.append(holder)
		_slides.append(holder.find_child("DarkSlide", true, false))
		_inscription(holder, str(i + 1), Vector3(-0.129, 0.164, 0.0143), 0.014)
	_inscription(bench, "Unexposed", Vector3(-0.32, 0.99, 0.113), 0.021)
	_inscription(bench, "Exposed", Vector3(0.31, 0.99, 0.113), 0.021)
	sweep.play("Sweep")
	sweep.pause()
	_aim()
	clock.totality_progress_changed.connect(func(progress: float) -> void:
		if progress == 0.0:
			_last_usec = Time.get_ticks_usec())
	clock.cloud_transmission_changed.connect(_set_transmission)
	clock.plate_exposed.connect(func(_plate: Dictionary) -> void: $ReleaseSound.play())
	_set_transmission(clock.transmission_at(0.0))
	update_view(0.0)


func _process(delta: float) -> void:
	if clock.started:
		var now := Time.get_ticks_usec()
		var seconds := (now - _last_usec) / 1_000_000.0
		_last_usec = now
		if clock.completed:
			_seconds_after_contact += seconds
		else:
			clock.advance(seconds)
		var tick := floori(clock.elapsed)
		if tick != _last_tick:
			$ChronometerTick.play()
			_last_tick = tick
	update_view(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _glancing and not clock.completed:
			var point := bench.to_global(Vector3(-0.32, 1.10, 0.02))
			if clock.breech == Capture.Breech.SHEATHED:
				point = receiver.position
			var radius := get_viewport().get_visible_rect().size.y * 0.14
			if camera.unproject_position(point).distance_to(event.position) < radius:
				_move_holder()
		return
	if not event is InputEventKey or event.echo:
		return
	if event.keycode == KEY_SPACE and not event.pressed and _holding_shutter:
		_holding_shutter = false
		clock.stop_exposure()
	if not event.pressed:
		return
	match event.keycode:
		KEY_ENTER:
			clock.begin_totality()
		KEY_V:
			_glancing = not _glancing
			_aim()
		KEY_E:
			_move_holder()
		KEY_D:
			if clock.open_slide() or clock.close_slide():
				$SlideSound.play()
		KEY_SPACE:
			_holding_shutter = _release_shutter()
		KEY_T:
			if not _holding_shutter and not clock.stop_exposure():
				_release_shutter()


func _move_holder() -> void:
	if clock.insert_plate() or clock.eject_plate():
		$HolderSound.play()


func _release_shutter() -> bool:
	if not clock.start_exposure():
		return false
	$ReleaseSound.play()
	return true


func _aim() -> void:
	if _glancing:
		camera.look_at(camera.position + SUN_DIRECTION)
	else:
		camera.look_at(Vector3(-0.10, 1.01, -0.54))


func _rack_position(x: float, index: int) -> Vector3:
	return bench.to_global(Vector3(x, 1.131, 0.075 - index * 0.022))


func watch_position_seconds() -> float:
	return sweep.current_animation_position


func update_view(delta: float) -> void:
	var blend := 1.0 if reduced_motion else 1.0 - exp(-18.0 * delta)
	var reading := floorf(clock.elapsed) if reduced_motion else clock.elapsed
	sweep.seek(fposmod(reading, 60.0), true)
	shutter.position.z = lerpf(shutter.position.z,
		0.011 if clock.breech == Capture.Breech.EXPOSING else 0.023, blend)
	for i in _holders.size():
		var rests_in_breech := i + 1 == clock.next_plate and clock.breech != Capture.Breech.EMPTY
		var slot := _rack_position(0.31 if i < clock.crated_count else -0.32, i)
		_holders[i].position = _holders[i].position.lerp(receiver.position if rests_in_breech else slot, blend)
		var drawn := rests_in_breech and clock.breech in [
			Capture.Breech.DRAWN, Capture.Breech.EXPOSING, Capture.Breech.SPENT]
		_slides[i].position.x = lerpf(_slides[i].position.x, SLIDE_TRAVEL if drawn else 0.0, blend)
		if rests_in_breech:
			slide = _slides[i]
	sky.set_shader_parameter("cloud_time", 0.0 if reduced_motion else clock.elapsed)
	if clock.completed:
		var contact := 1.0 if reduced_motion else clampf(_seconds_after_contact / 3.0, 0.0, 1.0)
		sky.set_shader_parameter("contact", maxf(0.005, contact))
		sky_light.light_energy = lerpf(0.48, 2.0, contact)
	var prompt := _prompt()
	if caption.text != prompt:
		caption.text = prompt


func _set_transmission(value: float) -> void:
	sky.set_shader_parameter("transmission", value)
	sky_light.light_energy = lerpf(0.34, 0.68, value)


func _prompt() -> String:
	if clock.completed:
		return "Third contact · %d plates in the exposed case · V to look %s" % [
			clock.crated_count, "down" if _glancing else "up"]
	if not clock.started:
		return "Roça Sundy · 29 May 1919 · Enter at second contact"
	if _glancing:
		return "V · Look back to the breech"
	match clock.breech:
		Capture.Breech.EMPTY:
			if clock.next_plate > Capture.PLATE_COUNT:
				return "All holders crated · V to look up"
			return "Click or E · Slot holder %02d  /  V · Look up" % clock.next_plate
		Capture.Breech.INSERTED:
			return "D · Draw the dark slide"
		Capture.Breech.DRAWN:
			return "Space to hold or T to toggle · Count 2, 5, 10 or 20 ticks"
		Capture.Breech.EXPOSING:
			return ("Release Space" if _holding_shutter else "T") + " · Close the shutter"
		Capture.Breech.SPENT:
			return "D · Sheathe the dark slide"
		_:
			return "Click the holder or E · Crate the exposed plate"


func _inscription(prop: Node3D, text: String, location: Vector3, height: float) -> void:
	var mark := Label3D.new()
	mark.text = text
	mark.position = location
	mark.font_size = 64
	mark.outline_size = 0
	mark.pixel_size = height / 64.0
	mark.modulate = Color(0.12, 0.080, 0.056)
	mark.shaded = true
	prop.add_child(mark)
