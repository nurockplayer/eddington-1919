extends Control

signal totality_finished(sim)

const P := preload("res://scripts/v2/theme_palette.gd")
const Settings := preload("res://scripts/settings.gd")
const EclipseSim := preload("res://scripts/eclipse_sim.gd")
const StoryZH := preload("res://scripts/v2/story_script_zh.gd")
const MAX_HOLDERS := 8
const WARMUP_S := 20.0
const SAMPLE_S := 0.25
const WALNUT := Color(0.15, 0.102, 0.074)
const RECESS := Color(0.085, 0.066, 0.052)
const GOLD_GREEN := Color(0.62, 0.70, 0.42)
const AMBER := Color(1.0, 0.62, 0.23)
const SUN_SCREEN := Vector2(0.60, 0.46)

enum Phase { IDLE, WARMUP, HUSH, TOTALITY, FLASH }

@onready var _sky: ColorRect = $SkyViewport/Sky
@onready var _sky_material: ShaderMaterial = _sky.material
@onready var _frame: Control = $SkyViewport/ShelterFrame
@onready var _callout: PanelContainer = $SkyViewport/Callout
@onready var _warmup_actions: HBoxContainer = $SkyViewport/WarmupActions
@onready var _console: PanelContainer = $InstrumentConsole
@onready var _modules: HBoxContainer = $InstrumentConsole/Modules
@onready var _sunlight: ColorRect = $Sunlight

var _sim: EclipseSim
var _audio: Node
var _phase := Phase.IDLE
var _warmup_elapsed := 0.0
var _steady := 0.0
var _t_game := 0.0
var _holder := 0
var _first_plate := 0
var _holder_spent := false
var _change_left := 0.0
var _slip_left := 0.0
var _opened_at := 0.0
var _sampled_until := 0.0
var _exposure := 0.0
var _callout_tween: Tween
var _contact_tween: Tween

var _clock: Label
var _holder_label: Label
var _shutter_status: Label
var _callout_speaker: Label
var _callout_line: Label
var _ready_button: Button
var _slower: Button
var _faster: Button
var _lever: Button
var _exchange: Button
var _exchange_progress: ProgressBar
var _drive_note: Label
var _exposure_note: Label
var _gauge: Control
var _stopwatch: Control
var _rack: Control
var _rack_font: Font


func _ready() -> void:
	set_process(false)
	var hud: PanelContainer = $SkyViewport/ObservationHUD
	hud.add_theme_stylebox_override("panel", P.panel_box(Color(P.INK, 0.91), P.BRASS_DARK, 1, 16, 10, 12))
	var readouts := VBoxContainer.new()
	hud.add_child(readouts)
	_clock = P.make_label("定天鏡校準熱身", 23, P.PAPER)
	readouts.add_child(_clock)
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 16)
	readouts.add_child(status)
	_holder_label = P.make_label("底片 1 / 8", 16, P.PAPER_DARK, false)
	_holder_label.custom_minimum_size.x = 94
	_shutter_status = P.make_label("待機", 16, P.BRASS_BRIGHT, false)
	_shutter_status.custom_minimum_size.x = 122
	status.add_child(_holder_label)
	status.add_child(_shutter_status)

	_callout.add_theme_stylebox_override("panel", P.panel_box(Color(P.NIGHT_SKY, 0.94), P.BRASS, 1, 24, 10, 6))
	_callout.custom_minimum_size.x = 460
	var lines := VBoxContainer.new()
	lines.mouse_filter = MOUSE_FILTER_IGNORE
	_callout.add_child(lines)
	_callout_speaker = P.make_label("", 15, P.BRASS_BRIGHT, false, HORIZONTAL_ALIGNMENT_CENTER)
	_callout_line = P.make_label("", 19, P.PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)
	lines.add_child(_callout_speaker)
	lines.add_child(_callout_line)

	_ready_button = P.make_button("✦ 全食即將開始 — 就位 [Enter/點擊]", "brass", 18)
	_ready_button.hide()
	_ready_button.pressed.connect(_begin_hush)
	_warmup_actions.add_child(_ready_button)
	var skip := P.make_button("略過熱身，直接進入全食", "dark", 17)
	skip.pressed.connect(_begin_hush)
	_warmup_actions.add_child(skip)
	_warmup_actions.hide()

	_console.add_theme_stylebox_override("panel", P.panel_box(P.DEEP_BG, P.BRASS_DARK, 2, 22, 15, 0, 0))
	_build_instruments()
	_frame.draw.connect(_draw_shelter)
	_sky.resized.connect(_size_sky)
	_size_sky()


func _build_instruments() -> void:
	var drive := _module("定天鏡微調儀")
	_gauge = _instrument_face(drive)
	_gauge.clip_contents = true
	var engraving := TextureRect.new()
	engraving.texture = P.load_tex("res://assets/art/vignettes/coelostat.jpg")
	engraving.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	engraving.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	engraving.modulate.a = 0.22
	engraving.mouse_filter = MOUSE_FILTER_IGNORE
	engraving.show_behind_parent = true
	_gauge.add_child(engraving)
	engraving.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_gauge.draw.connect(_draw_drive)
	_drive_note = P.make_label("A / D・方向鍵　Shift 微調", 16, P.PAPER_DARK, false, HORIZONTAL_ALIGNMENT_CENTER)
	drive.add_child(_drive_note)
	var trims := HBoxContainer.new()
	trims.add_theme_constant_override("separation", 8)
	drive.add_child(trims)
	_slower = P.make_button("◀ 減慢", "brass", 18)
	_faster = P.make_button("加速 ▶", "brass", 18)
	for button: Button in [_slower, _faster]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.disabled = true
		trims.add_child(button)
	_slower.button_down.connect(func(): _trim(-1.0, 0.045))
	_faster.button_down.connect(func(): _trim(1.0, 0.045))

	var shutter := _module("快門遮光板拉桿")
	_stopwatch = _instrument_face(shutter)
	_stopwatch.draw.connect(_draw_shutter)
	_exposure_note = P.make_label("遮光板已闔上", 16, P.PAPER_DARK, false, HORIZONTAL_ALIGNMENT_CENTER)
	shutter.add_child(_exposure_note)
	_lever = P.make_button("空白鍵 / 點擊：拉開遮光板", "brass", 18, Vector2(0, 46))
	_lever.pressed.connect(_toggle_shutter)
	_lever.disabled = true
	shutter.add_child(_lever)

	var holders := _module("木質底片匣槽")
	_rack = _instrument_face(holders)
	_rack_font = P.sans_font()
	_rack.draw.connect(_draw_holders)
	_exchange_progress = ProgressBar.new()
	_exchange_progress.max_value = EclipseSim.PLATE_CHANGE_S
	_exchange_progress.show_percentage = false
	_exchange_progress.custom_minimum_size.y = 6
	_exchange_progress.add_theme_stylebox_override("background", P.panel_box(RECESS, P.BRASS_DARK, 1, 0, 0, 3, 0))
	_exchange_progress.add_theme_stylebox_override("fill", P.panel_box(P.BRASS_BRIGHT, P.BRASS, 0, 0, 0, 3, 0))
	holders.add_child(_exchange_progress)
	_exchange = P.make_button("換片 [R]", "brass", 18)
	_exchange.pressed.connect(_change_holder)
	_exchange.disabled = true
	holders.add_child(_exchange)


func _module(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", P.panel_box(WALNUT, P.BRASS_DARK, 1, 13, 10, 6, 4))
	_modules.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	column.add_child(P.make_label(title, 20, P.BRASS_BRIGHT))
	column.add_child(P.make_divider(P.BRASS_DARK))
	return column


func _instrument_face(column: VBoxContainer) -> Control:
	var face := Control.new()
	face.size_flags_vertical = SIZE_EXPAND_FILL
	face.mouse_filter = MOUSE_FILTER_IGNORE
	face.custom_minimum_size.y = 56
	face.resized.connect(face.queue_redraw)
	column.add_child(face)
	return face


func start_station(p_sim, p_audio: Node, skip_warmup: bool = false) -> void:
	_sim = p_sim
	_audio = p_audio
	_first_plate = _sim.plates.size()
	_sim.drive_wound = true
	_sim.drive_rate_checked = false
	_sim.drive_error = 0.48
	_phase = Phase.WARMUP
	_set_eclipse(0.0)
	_sky_material.set_shader_parameter("cloud_tex", ImageTexture.create_from_image(_sim.cloud_img))
	_sky_material.set_shader_parameter("sun_uv", _sim.sun_uv)
	_sky_material.set_shader_parameter("wind", _sim.wind)
	_sky_material.set_shader_parameter("middle_seam_time", _sim.middle_seam_time)
	_sky_material.set_shader_parameter("star_pos", _sim.star_offsets)
	_sky_material.set_shader_parameter("cloud_time", -WARMUP_S)
	_frame.queue_redraw()
	set_process(true)
	if skip_warmup:
		_begin_hush()
	else:
		_warmup_actions.show()
		_say(StoryZH.C, "把星點調進中央刻線，穩住別動。")
	_refresh_console()


func _process(delta: float) -> void:
	if _phase == Phase.WARMUP or _phase == Phase.TOTALITY:
		var slower := _slower.button_pressed or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
		var faster := _faster.button_pressed or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
		if slower != faster:
			_trim(float(int(faster) - int(slower)), delta)
	if _phase == Phase.WARMUP:
		_warmup_elapsed = minf(_warmup_elapsed + delta, WARMUP_S)
		_sky_material.set_shader_parameter("cloud_time", _warmup_elapsed - WARMUP_S)
		if not _sim.drive_rate_checked:
			_steady = _steady + delta if absf(_sim.drive_error) <= EclipseSim.DRIVE_DEADBAND else 0.0
			if _steady >= 1.5:
				_sim.drive_rate_checked = true
				_ready_button.show()
				_say(StoryZH.C, "走速穩了！全食就快到了。")
		if _warmup_elapsed >= WARMUP_S:
			_begin_hush()
	elif _phase == Phase.TOTALITY:
		_advance_totality(delta)
	_refresh_console()


func _input(event: InputEvent) -> void:
	if _phase == Phase.IDLE or not event is InputEventKey:
		return
	if _phase == Phase.WARMUP and _sim.drive_rate_checked and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		if event.pressed and not event.echo:
			_begin_hush()
	elif _phase == Phase.TOTALITY and event.keycode in [KEY_SPACE, KEY_R]:
		if event.pressed and not event.echo:
			if event.keycode == KEY_SPACE:
				_toggle_shutter()
			else:
				_change_holder()
	elif event.keycode not in [KEY_LEFT, KEY_RIGHT]:
		return
	get_viewport().set_input_as_handled()


func _trim(direction: float, delta: float) -> void:
	if _phase != Phase.WARMUP and _phase != Phase.TOTALITY:
		return
	var speed := 0.16 if Input.is_key_pressed(KEY_SHIFT) else 0.62
	var adjustment := direction * speed * delta
	if _phase == Phase.WARMUP:
		_sim.drive_error = clampf(_sim.drive_error + adjustment, -1.0, 1.0)
	else:
		_sim.apply_live_drift_disturbance(adjustment)


func _begin_hush() -> void:
	_phase = Phase.HUSH
	_warmup_actions.hide()
	_frame.queue_redraw()
	_audio.set_mood("totality_hush")
	_say(StoryZH.E, "第二接觸。全食開始，聽我的口令。")
	if _contact_tween:
		_contact_tween.kill()
	_contact_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_contact_tween.tween_method(_set_eclipse, 0.0, 1.0, 2.2)
	_contact_tween.parallel().tween_method(
		func(t: float): _sky_material.set_shader_parameter("cloud_time", t),
		_warmup_elapsed - WARMUP_S, 0.0, 2.2
	)
	_contact_tween.tween_callback(_begin_totality)


func _set_eclipse(amount: float) -> void:
	_sky_material.set_shader_parameter("darkness", lerpf(0.22, 1.0, amount))
	_sky_material.set_shader_parameter("contact", lerpf(0.72, 1.0, amount))
	_sky_material.set_shader_parameter("returning_daylight", _phase == Phase.FLASH)


func _begin_totality() -> void:
	if _contact_tween:
		_contact_tween.kill()
		_contact_tween = null
	_set_eclipse(1.0)
	_phase = Phase.TOTALITY
	_audio.set_mood("totality_active")
	_refresh_console()


func _advance_totality(delta: float) -> void:
	var previous := _t_game
	var speed := EclipseSim.TIME_SCALE * (0.5 if Settings.slower_totality else 1.0)
	_t_game = minf(_t_game + delta * speed, EclipseSim.TOTALITY_S)
	var elapsed := _t_game - previous
	_sky_material.set_shader_parameter("cloud_time", _t_game)
	_slip_left = maxf(0.0, _slip_left - delta)
	if _sim.is_exposing():
		while _sampled_until + SAMPLE_S <= _t_game:
			_sample_exposure(SAMPLE_S)
		var seconds_before := int(_exposure)
		_exposure = _t_game - _opened_at
		for tick in range(seconds_before, int(_exposure)):
			_audio.play_sfx("metronome")
	if _change_left > 0.0:
		_change_left = maxf(0.0, _change_left - elapsed)
		if _change_left == 0.0:
			_holder += 1
			_holder_spent = false
			_exposure = 0.0

	for gap: Dictionary in _sim.gaps:
		var forecast := float(gap.t) - 8.0
		if previous < forecast and _t_game >= forecast:
			_say(StoryZH.E, "左邊的雲要裂開了，準備拉板！")
	if previous < 82.0 and _t_game >= 82.0:
		_gear_slip(0.32)
	if previous < 192.0 and _t_game >= 192.0:
		_gear_slip(-0.38)
	if previous < 272.0 and _t_game >= 272.0:
		_say(StoryZH.E, "還有三十秒！手上這一匣別浪費。")
	if _t_game >= 290.0:
		_sky_material.set_shader_parameter("beads", smoothstep(290.0, 299.0, _t_game))
		_sky_material.set_shader_parameter("diamond", smoothstep(290.0, 302.0, _t_game))
		if previous < 292.0 and _t_game >= 292.0:
			_say(StoryZH.C, "十秒就到第三接觸！陽光回來前闔上快門！")
		if previous < 298.5 and _t_game >= 298.5:
			_audio.play_sfx("diamond_ring")
	if _t_game >= EclipseSim.TOTALITY_S:
		_finish_observation()


func _gear_slip(adjustment: float) -> void:
	_sim.apply_live_drift_disturbance(adjustment)
	_slip_left = 2.4
	_audio.play_sfx("gear_slip")
	_say(StoryZH.C, "濕氣讓齒輪又打滑了！把星點拉回中央！")


func _sample_exposure(step: float) -> void:
	_sim.accumulate(step, _sim.cloud_over_sun(_sampled_until + step * 0.5))
	_sampled_until += step


func _toggle_shutter() -> void:
	if _phase != Phase.TOTALITY or _holder_spent or _change_left > 0.0:
		return
	if _sim.is_exposing():
		_close_shutter(false)
		_say(StoryZH.E, "快門已闔！準備換片。")
	else:
		_sim.open_shutter(_t_game)
		_opened_at = _t_game
		_sampled_until = _t_game
		_exposure = 0.0
		_audio.play_sfx("shutter_open")
		_say(StoryZH.C, "快門開了，穩住走速！")
	_refresh_console()


func _close_shutter(sunlit: bool) -> void:
	if _sampled_until < _t_game:
		_sample_exposure(_t_game - _sampled_until)
	_sim.close_shutter(sunlit)
	_holder_spent = true
	_audio.play_sfx("shutter_close")


func _change_holder() -> void:
	if _phase != Phase.TOTALITY or not _holder_spent or _holder == MAX_HOLDERS - 1 or _change_left > 0.0:
		return
	_change_left = EclipseSim.PLATE_CHANGE_S
	_audio.play_sfx("plate_slide")
	_say(StoryZH.E, "換片！四秒，等我推到底。")
	_refresh_console()


func _finish_observation() -> void:
	_phase = Phase.FLASH
	if _sim.is_exposing():
		_close_shutter(true)
	var peak := 0.16 if Settings.reduced_motion else 0.36
	var flare := create_tween().set_trans(Tween.TRANS_SINE)
	flare.tween_property(_sunlight, "color:a", peak, 0.20)
	flare.tween_property(_sunlight, "color:a", 0.0, 1.0)
	flare.parallel().tween_method(_set_eclipse, 1.0, 0.0, 1.0)
	flare.parallel().tween_method(func(amount: float):
		_sky_material.set_shader_parameter("beads", amount)
		_sky_material.set_shader_parameter("diamond", amount)
	, 1.0, 0.0, 1.0)
	flare.tween_callback(func():
		_phase = Phase.IDLE
		set_process(false)
		_audio.set_mood("principe_prep")
		totality_finished.emit(_sim)
	)


func _say(speaker: String, line: String) -> void:
	if _callout_tween:
		_callout_tween.kill()
	_callout_speaker.text = speaker
	_callout_line.text = line
	_callout.modulate.a = 0.0
	_callout_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_callout_tween.tween_property(_callout, "modulate:a", 1.0, 0.18)
	_callout_tween.tween_interval(2.15)
	_callout_tween.tween_property(_callout, "modulate:a", 0.0, 0.38)


func _refresh_console() -> void:
	var active := _phase == Phase.TOTALITY
	var open := _sim.is_exposing()
	var changing := _change_left > 0.0
	var centered := absf(_sim.drive_error) <= EclipseSim.DRIVE_DEADBAND
	var left := ceili(EclipseSim.TOTALITY_S - _t_game)
	_clock.text = "定天鏡校準熱身" if _phase == Phase.WARMUP else "全食剩餘 %02d:%02d" % [left / 60, left % 60]
	_holder_label.text = "底片 %d / %d" % [_holder + 1, MAX_HOLDERS]
	_shutter_status.text = "曝光中 %.1fs" % _exposure if open else ("換片中" if changing else "待機")
	_shutter_status.modulate = AMBER if open else Color.WHITE
	_slower.disabled = not (active or _phase == Phase.WARMUP)
	_faster.disabled = _slower.disabled
	_drive_note.text = "齒輪打滑・立即微調" if _slip_left > 0.0 and not centered else "A / D・方向鍵　Shift 微調"
	_drive_note.modulate = AMBER if _slip_left > 0.0 and not centered else Color.WHITE
	_lever.disabled = not active or _holder_spent or changing
	_lever.text = "空白鍵 / 點擊：關閉快門" if open else "空白鍵 / 點擊：拉開遮光板"
	if open:
		var risk := "短曝光保底" if _exposure < 6.0 else ("深曝高風險" if _exposure >= 8.0 else "延長曝光")
		_exposure_note.text = "%.1f s · %s" % [_exposure, risk]
	elif changing:
		_exposure_note.text = "等待新底片匣"
	elif _holder_spent:
		_exposure_note.text = "底片匣已用完" if _holder == MAX_HOLDERS - 1 else "%.1f s · 請換片" % _exposure
	else:
		_exposure_note.text = "遮光板已闔上"
	_exposure_note.modulate = AMBER if open and _exposure >= 8.0 else Color.WHITE
	_exchange.disabled = not active or not _holder_spent or changing or _holder == MAX_HOLDERS - 1
	_exchange.text = "換片中 · %.1f s" % _change_left if changing else "換片 [R]"
	_exchange_progress.value = EclipseSim.PLATE_CHANGE_S - _change_left if changing else 0.0
	_gauge.queue_redraw()
	_stopwatch.queue_redraw()
	_rack.queue_redraw()


func _size_sky() -> void:
	_sky_material.set_shader_parameter("viewport_size", _sky.size)
	_sky_material.set_shader_parameter("sun_screen", SUN_SCREEN)
	_sky_material.set_shader_parameter("sun_radius_px", _sky.size.y * 0.084)
	_frame.queue_redraw()


func _draw_shelter() -> void:
	var w := _frame.size.x
	var roof := Color(0.05, 0.038, 0.032)
	_frame.draw_rect(Rect2(0, 0, w, 15), roof)
	_frame.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * 0.23, 0), Vector2(0, 57)]), roof)
	_frame.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.77, 0), Vector2(w, 0), Vector2(w, 57)]), roof)
	_frame.draw_line(Vector2(0, 15), Vector2(w, 15), Color(P.BRASS, 0.22), 1.0)
	var sun := _frame.size * SUN_SCREEN
	var reticle := Color(P.BRASS_BRIGHT, 0.48)
	var radius := _frame.size.y * 0.16
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var tick := sun + direction * radius
		_frame.draw_line(tick, tick + direction * 12.0, reticle, 1.0, true)
	if _phase == Phase.WARMUP:
		var wind_tip := Vector2(101.0, _frame.size.y * 0.63)
		_frame.draw_line(wind_tip - Vector2(67, 0), wind_tip, reticle, 1.5, true)
		_frame.draw_polyline(PackedVector2Array([wind_tip - Vector2(9, 5), wind_tip, wind_tip - Vector2(9, -5)]), reticle, 1.5, true)


func _draw_drive() -> void:
	var center := _gauge.size * Vector2(0.5, 0.57)
	var half_width := _gauge.size.x * 0.40
	var strip := Rect2(center - Vector2(half_width + 9, 24), Vector2(2.0 * half_width + 18, 48))
	_gauge.draw_rect(strip, Color(RECESS, 0.94))
	var pulse := 0.0
	if _slip_left > 0.0:
		pulse = (_slip_left / 2.4) * (0.8 if Settings.reduced_motion else 0.7 + 0.3 * sin(_slip_left * 12.0))
	_gauge.draw_rect(strip, P.BRASS_DARK.lerp(AMBER, pulse), false, 1.5)
	var deadband := half_width * EclipseSim.DRIVE_DEADBAND / 0.5
	_gauge.draw_rect(Rect2(center - Vector2(deadband, 21), Vector2(deadband * 2.0, 42)), Color(GOLD_GREEN, 0.36))
	for i in range(-10, 11):
		var x := center.x + half_width * i / 10.0
		var length_px := 16.0 if i % 5 == 0 else 8.0
		_gauge.draw_line(Vector2(x, center.y + 19), Vector2(x, center.y + 19 - length_px), P.BRASS)
	var error := _sim.drive_error if _sim else 0.0
	var pip := center + Vector2(clampf(error / 0.5, -1.0, 1.0) * half_width, -8.0)
	var glow := GOLD_GREEN if absf(error) <= EclipseSim.DRIVE_DEADBAND else P.BRASS_BRIGHT
	_gauge.draw_circle(pip, 11.0, Color(glow, 0.16), true, -1.0, true)
	_gauge.draw_circle(pip, 4.5, P.PAPER_SOFT, true, -1.0, true)


func _draw_shutter() -> void:
	var dial := _stopwatch.size * Vector2(0.33, 0.51)
	var radius := minf(_stopwatch.size.y * 0.43, _stopwatch.size.x * 0.16)
	_stopwatch.draw_circle(dial, radius, RECESS, true, -1.0, true)
	_stopwatch.draw_arc(dial, radius, 0.0, TAU, 64, P.BRASS, 2.0, true)
	for i in 12:
		var tick := Vector2.from_angle(TAU * i / 12.0 - PI / 2.0)
		_stopwatch.draw_line(dial + tick * (radius - 4.0), dial + tick * (radius - (11.0 if i % 3 == 0 else 8.0)), P.BRASS_BRIGHT, 1.3, true)
	var hand := Vector2.from_angle(TAU * _exposure / 12.0 - PI / 2.0)
	_stopwatch.draw_line(dial, dial + hand * (radius - 11.0), P.BRASS_BRIGHT, 2.0, true)
	_stopwatch.draw_circle(dial, 3.2, P.BRASS_BRIGHT, true, -1.0, true)
	var center := _stopwatch.size * Vector2(0.72, 0.51)
	var socket := Rect2(center - Vector2(29, 22), Vector2(58, 44))
	_stopwatch.draw_rect(socket, RECESS)
	_stopwatch.draw_rect(socket, P.BRASS, false, 2.0)
	var blade := socket.grow(-5.0)
	var open := _sim != null and _sim.is_exposing()
	if open:
		blade.size.x = 9.0
		_stopwatch.draw_rect(socket.grow(-6.0), Color(AMBER, 0.30))
	_stopwatch.draw_rect(blade, P.BRASS_DARK if not open else P.BRASS)
	_stopwatch.draw_line(blade.position + Vector2(2, 1), Vector2(blade.end.x - 1, blade.position.y + 1), P.BRASS_BRIGHT)


func _draw_holders() -> void:
	var pitch := _rack.size.x / MAX_HOLDERS
	var height := minf(_rack.size.y - 10.0, 85.0)
	var rack_top := (_rack.size.y - height) * 0.5
	_rack.draw_rect(Rect2(0, rack_top, _rack.size.x, height), RECESS)
	for i in MAX_HOLDERS:
		var x := (i + 0.5) * pitch
		var outline := P.BRASS_DARK
		var fill := P.PAPER_DARK
		var loaded := i == _holder and not _holder_spent
		if i < _holder or (i == _holder and _holder_spent):
			fill = Color.WHITE if _sim.plates[_first_plate + i].sunlit else Color(0.49, 0.31, 0.19)
		elif loaded:
			fill = P.BRASS_BRIGHT
			outline = P.BRASS_BRIGHT
		var face := Rect2(x - pitch * 0.37, rack_top + 7.0, pitch * 0.74, height - 14.0)
		_rack.draw_rect(face, fill)
		_rack.draw_rect(face, outline, false, 2.0 if loaded else 1.0)
		_rack.draw_line(face.position + Vector2(4, 4), Vector2(face.end.x - 4, face.position.y + 4), Color(P.INK, 0.45))
		_rack.draw_string(_rack_font, Vector2(face.position.x, face.get_center().y + 5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, face.size.x, 14, P.INK)
