extends Control

## Emitted at C3 after the final sample and plate append, before presentation starts.
signal c3_locked
signal totality_finished(sim)

const Actions := preload("res://scripts/v2/input_actions.gd")
const P := preload("res://scripts/v2/theme_palette.gd")
const Settings := preload("res://scripts/settings.gd")
const EclipseSim := preload("res://scripts/eclipse_sim.gd")
const StoryZH := preload("res://scripts/v2/story_script_zh.gd")
const MAX_HOLDERS := 8
const WARMUP_S := 20.0
const SAMPLE_S := 0.25
const GEAR_SLIPS := [[82.0, 0.32], [192.0, -0.38]]
const CLOUD_CALLOUTS := [
	"v2.station.callout.first_gap",
	"v2.station.callout.second_gap",
	"v2.station.callout.third_gap",
	"v2.station.callout.fourth_gap",
]
const WALNUT := Color("#805440")
const END_GRAIN := Color("#50352a")
const METAL := Color("#c5a276")
const METAL_LIGHT := Color("#ecd4a1")
const METAL_SHADE := Color("#765232")
const OXIDE := Color("#843e24")
const RECESS := Color(0.085, 0.066, 0.052)
const GOLD_GREEN := Color(0.62, 0.70, 0.42)
const AMBER := Color(1.0, 0.62, 0.23)
const SUN_SCREEN := Vector2(0.60, 0.46)

enum Phase { IDLE, WARMUP, HUSH, TOTALITY, C3_LOCKING, FLASH }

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
var _lever_angle := -2.45
var _lever_tween: Tween
var _callout_tween: Tween
var _totality_callout_counts := {}
var _last_callout_id := ""
var _callout_speaker_id := ""
var _callout_line_id := ""
var _callout_args := []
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
var _look_prompt: Label
var _looking_up := false
var _exposure_note: Label
var _gauge: Control
var _stopwatch: Control
var _rack: Control
var _engraving_font: Font


func _ready() -> void:
	set_process(false)
	var hud: PanelContainer = $SkyViewport/ObservationHUD
	hud.add_theme_stylebox_override("panel", P.panel_box(P.PAPER_CARD, P.INK_SOFT, 2, 16, 10, 3, 8))
	var readouts := VBoxContainer.new()
	hud.add_child(readouts)
	_clock = P.make_label(L.t("v2.station.clock.warmup"), 23, P.INK)
	_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	readouts.add_child(_clock)
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 16)
	readouts.add_child(status)
	_holder_label = P.make_label(L.t("v2.station.plates.count") % [1, MAX_HOLDERS], 18, P.INK_SOFT)
	_holder_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_holder_label.custom_minimum_size.x = 94
	_shutter_status = P.make_label(L.t("v2.station.status.standby"), 18, P.INK_SOFT)
	_shutter_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_shutter_status.custom_minimum_size.x = 122
	status.add_child(_holder_label)
	status.add_child(_shutter_status)

	_callout.add_theme_stylebox_override("panel", P.panel_box(P.PAPER_CARD, P.INK_SOFT, 2, 24, 10, 3, 8))
	_callout.custom_minimum_size.x = 460
	var lines := VBoxContainer.new()
	lines.mouse_filter = MOUSE_FILTER_IGNORE
	_callout.add_child(lines)
	_callout_speaker = P.make_label("", 17, OXIDE, true, HORIZONTAL_ALIGNMENT_CENTER)
	_callout_line = P.make_label("", 19, P.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	lines.add_child(_callout_speaker)
	lines.add_child(_callout_line)

	_ready_button = _brass_button("v2.station.warmup.ready")
	_ready_button.hide()
	_ready_button.pressed.connect(_begin_hush)
	_warmup_actions.add_child(_ready_button)
	var skip := _brass_button("v2.station.warmup.skip")
	skip.pressed.connect(_begin_hush)
	_warmup_actions.add_child(skip)
	_warmup_actions.hide()

	_look_prompt = P.make_label("", 17, P.PAPER, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_sky.get_parent().add_child(_look_prompt)
	_look_prompt.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	_look_prompt.offset_left = -570
	_look_prompt.offset_right = -34
	_look_prompt.offset_top = -46
	_look_prompt.offset_bottom = -18
	_look_prompt.autowrap_mode = TextServer.AUTOWRAP_OFF

	_console.add_theme_stylebox_override("panel", P.panel_box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 27, 20, 0, 0))
	_console.draw.connect(_draw_bench)
	_console.resized.connect(_console.queue_redraw)
	_engraving_font = P.serif_font()
	_build_instruments()
	_frame.draw.connect(_draw_shelter)
	_sky.resized.connect(_size_sky)
	_size_sky()


func _build_instruments() -> void:
	var drive := _module("v2.station.drive.title")
	_gauge = _instrument_face(drive)
	_gauge.draw.connect(_draw_drive)
	_drive_note = P.make_label(L.t("v2.station.drive.keys"), 18, P.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_drive_note.add_theme_stylebox_override("normal", P.panel_box(P.PAPER_DARK, METAL_SHADE, 1, 4, 0, 1, 0))
	drive.add_child(_drive_note)
	var trims := HBoxContainer.new()
	trims.add_theme_constant_override("separation", 8)
	drive.add_child(trims)
	_slower = _brass_button("v2.station.drive.slower")
	_faster = _brass_button("v2.station.drive.faster")
	for button: Button in [_slower, _faster]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.disabled = true
		trims.add_child(button)
	_slower.button_down.connect(func(): _trim(-1.0, 0.045))
	_faster.button_down.connect(func(): _trim(1.0, 0.045))

	var shutter := _module("v2.station.shutter.title")
	_stopwatch = _instrument_face(shutter)
	_stopwatch.draw.connect(_draw_shutter)
	_exposure_note = P.make_label(L.t("v2.station.shutter.closed"), 18, P.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_exposure_note.add_theme_stylebox_override("normal", P.panel_box(P.PAPER_DARK, METAL_SHADE, 1, 4, 0, 1, 0))
	shutter.add_child(_exposure_note)
	_lever = _brass_button(L.t("v2.station.shutter.open") % L.t("v2.station.key.space"))
	_lever.pressed.connect(_toggle_shutter)
	_lever.disabled = true
	shutter.add_child(_lever)

	var holders := _module("v2.station.plates.title")
	_rack = _instrument_face(holders)
	_rack.draw.connect(_draw_holders)
	_exchange_progress = ProgressBar.new()
	_exchange_progress.max_value = EclipseSim.PLATE_CHANGE_S
	_exchange_progress.show_percentage = false
	_exchange_progress.custom_minimum_size.y = 6
	_exchange_progress.add_theme_stylebox_override("background", P.panel_box(RECESS, P.BRASS_DARK, 1, 0, 0, 3, 0))
	_exchange_progress.add_theme_stylebox_override("fill", P.panel_box(P.BRASS_BRIGHT, P.BRASS, 0, 0, 0, 3, 0))
	holders.add_child(_exchange_progress)
	_exchange = _brass_button(L.t("v2.station.plates.exchange"))
	_exchange.pressed.connect(_change_holder)
	_exchange.disabled = true
	holders.add_child(_exchange)


func _module(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", P.panel_box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 15, 12, 0, 0))
	panel.draw.connect(func(): _draw_engraved_walnut(panel, Rect2(Vector2.ONE, panel.size - Vector2(3, 5)), END_GRAIN))
	panel.resized.connect(panel.queue_redraw)
	_modules.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var nameplate := P.make_label(title, 22, P.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	nameplate.add_theme_stylebox_override("normal", P.panel_box(METAL, METAL_SHADE, 2, 6, 3, 2, 0))
	column.add_child(nameplate)
	return column


func _instrument_face(column: VBoxContainer) -> Control:
	var face := Control.new()
	face.size_flags_vertical = SIZE_EXPAND_FILL
	face.mouse_filter = MOUSE_FILTER_IGNORE
	face.custom_minimum_size.y = 100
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
		_audio.set_mood("principe_lead_in")
		_warmup_actions.show()
		_set_callout(StoryZH.C, "v2.station.callout.warmup_rule", [])
		_callout.modulate.a = 1.0
	_refresh_console()
	if not skip_warmup:
		_slower.grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _sim != null:
		for control in [_clock, _holder_label, _shutter_status, _drive_note, _exposure_note,
				_lever, _exchange, _look_prompt, _callout_speaker, _callout_line]:
			control.add_theme_font_override("font", P.serif_font())
		_engraving_font = P.serif_font()
		_refresh_console()
		_refresh_callout()


func _process(delta: float) -> void:
	if _phase == Phase.WARMUP or _phase == Phase.TOTALITY:
		var slower := _slower.button_pressed or Input.is_action_pressed(Actions.ST_TRIM_SLOWER)
		var faster := _faster.button_pressed or Input.is_action_pressed(Actions.ST_TRIM_FASTER)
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
				_ready_button.grab_focus()
		if _warmup_elapsed >= WARMUP_S:
			_begin_hush()
	elif _phase == Phase.TOTALITY:
		_advance_totality(delta)
	var look_up := _phase == Phase.TOTALITY and Input.is_action_pressed(Actions.ST_LOOK_UP)
	if _looking_up != look_up:
		_looking_up = look_up
		_sky.get_parent().anchor_bottom = 1.0 if look_up else 0.63
		_console.visible = not look_up
		_frame.visible = not look_up
		if not look_up and _phase == Phase.TOTALITY:
			(_exchange if not _exchange.disabled else _lever).grab_focus()
	_refresh_console()


func _input(event: InputEvent) -> void:
	if _phase == Phase.IDLE:
		return
	Actions.track_family(event)
	if _phase == Phase.WARMUP and _sim.drive_rate_checked and event.is_action_pressed(Actions.ST_BEGIN):
		_begin_hush()
	elif _phase == Phase.TOTALITY and event.is_action_pressed(Actions.ST_SHUTTER):
		_toggle_shutter()
	elif _phase == Phase.TOTALITY and event.is_action_pressed(Actions.ST_HOLDER):
		_change_holder()
	elif not ((_phase == Phase.WARMUP or _phase == Phase.TOTALITY)
			and (event.is_action(Actions.ST_TRIM_SLOWER, true) or event.is_action(Actions.ST_TRIM_FASTER, true))):
		return
	get_viewport().set_input_as_handled()


func _trim(direction: float, delta: float) -> void:
	if _phase != Phase.WARMUP and _phase != Phase.TOTALITY:
		return
	var speed := 0.16 if Input.is_action_pressed(Actions.ST_FINE) else 0.62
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
	_say(StoryZH.E, "v2.station.callout.totality_start")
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
	_lever.grab_focus()


func _advance_totality(delta: float) -> void:
	var previous := _t_game
	var speed := EclipseSim.TIME_SCALE * (0.5 if Settings.slower_totality else 1.0)
	_t_game = minf(_t_game + delta * speed, EclipseSim.TOTALITY_S)
	if _t_game == EclipseSim.TOTALITY_S:
		_phase = Phase.C3_LOCKING
	var elapsed := _t_game - previous
	_sky_material.set_shader_parameter("cloud_time", _t_game)
	_slip_left = maxf(0.0, _slip_left - delta)
	if _sim.is_exposing():
		while _sampled_until + SAMPLE_S <= _t_game:
			_sample_exposure(SAMPLE_S)
		var seconds_before := int(_exposure)
		_exposure = _t_game - _opened_at
		for tick in range(seconds_before, int(_exposure)):
			_audio.play_sfx("brass_tick", -14.0)
	elif int(previous / speed) < int(_t_game / speed):
		_audio.play_sfx("brass_tick", -20.0)
	if _change_left > 0.0:
		_change_left = maxf(0.0, _change_left - elapsed)
		if _change_left == 0.0:
			_holder += 1
			_holder_spent = false
			_exposure = 0.0
			_audio.play_sfx("brass_tick", -5.0, 0.92)

	for i in _sim.gaps.size():
		var forecast := float(_sim.gaps[i].t) - 8.0
		if previous < forecast and _t_game >= forecast:
			_say(StoryZH.E, CLOUD_CALLOUTS[i])
	if previous < 5.0 and _t_game >= 5.0:
		_say("", "v2.station.callout.cold")
	if previous < 12.0 and _t_game >= 12.0:
		_say(StoryZH.C, "v2.station.callout.birds")
	# Meter drive changes at their own boundaries. Cloud samples keep their cadence.
	var drive_from := previous
	for slip: Array in GEAR_SLIPS:
		var slip_at: float = slip[0]
		if previous < slip_at and _t_game >= slip_at:
			_sim.accumulate_drive(slip_at - drive_from)
			_gear_slip(slip[1])
			drive_from = slip_at
	_sim.accumulate_drive(_t_game - drive_from)
	if previous < 272.0 and _t_game >= 272.0:
		_say(StoryZH.E, "v2.station.callout.thirty_seconds")
	if _t_game >= 290.0:
		var seconds_to_contact := (EclipseSim.TOTALITY_S - _t_game) / speed
		var bead_light := smoothstep(290.0, 298.0, _t_game)
		_sky_material.set_shader_parameter("beads", bead_light * smoothstep(0.0, 0.85, seconds_to_contact))
		var lead_in := 0.85 if Settings.reduced_motion else 0.45
		_set_diamond(_diamond_at_contact() * (1.0 - smoothstep(0.0, lead_in, seconds_to_contact)))
		if previous < 292.0 and _t_game >= 292.0:
			_say(StoryZH.C, "v2.station.callout.ten_seconds" if _sim.is_exposing() else "v2.station.callout.ten_seconds_closed")
		if previous < 298.5 and _t_game >= 298.5:
			_audio.play_sfx("diamond_ring")
	if _phase == Phase.C3_LOCKING:
		_lock_c3()


func _gear_slip(adjustment: float) -> void:
	_sim.apply_live_drift_disturbance(adjustment)
	_slip_left = 2.4
	_audio.play_sfx("gear_slip")
	_say(StoryZH.C, "v2.station.callout.gear_slip" if adjustment > 0.0 else "v2.station.callout.drift")


func _sample_exposure(step: float) -> void:
	_sim.accumulate_light(step, _sim.cloud_over_sun(_sampled_until + step * 0.5))
	_sampled_until += step


func _toggle_shutter() -> void:
	if _phase != Phase.TOTALITY:
		return
	if _holder_spent:
		if _change_left > 0.0:
			_show_callout(StoryZH.E, "v2.station.status.changing")
		elif _holder == MAX_HOLDERS - 1:
			_show_callout(StoryZH.E, "v2.station.plates.empty", [_exposure])
		else:
			_show_callout(StoryZH.E, "v2.station.callout.shutter_spent")
		return
	if _sim.is_exposing():
		_close_shutter(false)
		if _last_callout_id == "v2.station.callout.ten_seconds":
			_say(StoryZH.C, "v2.station.callout.ten_seconds_closed")
		else:
			_say(StoryZH.E, "v2.station.callout.shutter_closed")
	else:
		_sim.open_shutter(_t_game)
		_move_lever(-0.70)
		_opened_at = _t_game
		_sampled_until = _t_game
		_exposure = 0.0
		_audio.play_sfx("shutter_open")
		_say(StoryZH.C, "v2.station.callout.shutter_open")
	_refresh_console()


func _close_shutter(sunlit: bool) -> void:
	if _sampled_until < _t_game:
		_sample_exposure(_t_game - _sampled_until)
	_sim.close_shutter(sunlit)
	_move_lever(-2.45)
	_holder_spent = true
	_audio.play_sfx("shutter_close")


func _move_lever(angle: float) -> void:
	if _lever_tween:
		_lever_tween.kill()
	if Settings.reduced_motion:
		_lever_angle = angle
	else:
		_lever_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_lever_tween.tween_property(self, "_lever_angle", angle, 0.14)


func _change_holder() -> void:
	if _phase != Phase.TOTALITY or not _holder_spent or _holder == MAX_HOLDERS - 1 or _change_left > 0.0:
		return
	_change_left = EclipseSim.PLATE_CHANGE_S
	_audio.play_sfx("plate_slide")
	_say(StoryZH.E, "v2.station.callout.exchange")
	_refresh_console()


func _lock_c3() -> void:
	if _sim.is_exposing():
		_close_shutter(true)
	c3_locked.emit()
	_start_c3_presentation()


func _start_c3_presentation() -> void:
	_phase = Phase.FLASH
	if _callout_tween:
		_callout_tween.kill()
	_callout.modulate.a = 0.0
	_sky_material.set_shader_parameter("cloud_tex", ImageTexture.create_from_image(_sim.contact_cloud_img))
	var peak := 0.0 if Settings.reduced_motion else 0.24 * (1.0 - _sim.cloud_over_sun(_t_game))
	var diamond_peak := _diamond_at_contact() if Settings.reduced_motion else 1.0
	var flare := create_tween().set_trans(Tween.TRANS_SINE)
	flare.tween_property(_sunlight, "color:a", peak, 0.20)
	flare.parallel().tween_method(_set_diamond, _diamond_at_contact(), diamond_peak, 0.20).set_ease(Tween.EASE_IN_OUT)
	flare.tween_property(_sunlight, "color:a", 0.0, 1.0)
	flare.parallel().tween_method(_set_eclipse, 1.0, 0.0, 1.0)
	flare.parallel().tween_method(_set_diamond, diamond_peak, 0.0, 1.0).set_ease(Tween.EASE_IN_OUT)
	flare.tween_callback(func():
		_phase = Phase.IDLE
		set_process(false)
		_audio.set_mood("principe_prep")
		totality_finished.emit(_sim)
	)


func has_changed_holder() -> bool:
	return _holder > 0


func _diamond_at_contact() -> float:
	return 0.30 if Settings.reduced_motion else 0.18


func _set_diamond(amount: float) -> void:
	_sky_material.set_shader_parameter("diamond", amount)


func _say(speaker: String, line_id: String) -> void:
	if _phase == Phase.TOTALITY:
		var shown: int = _totality_callout_counts.get(line_id, 0)
		if line_id == _last_callout_id or shown == 2:
			return
		_totality_callout_counts[line_id] = shown + 1
	_last_callout_id = line_id
	_show_callout(speaker, line_id)


func _show_callout(speaker: String, line_id: String, args := []) -> void:
	if _callout_tween:
		_callout_tween.kill()
	_set_callout(speaker, line_id, args)
	_callout.modulate.a = 0.0
	_callout_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_callout_tween.tween_property(_callout, "modulate:a", 1.0, 0.18)
	_callout_tween.tween_interval(2.15)
	_callout_tween.tween_property(_callout, "modulate:a", 0.0, 0.38)


func _set_callout(speaker: String, line_id: String, args: Array) -> void:
	_callout_speaker_id = speaker
	_callout_line_id = line_id
	_callout_args = args
	_refresh_callout()


func _refresh_callout() -> void:
	_callout_speaker.text = L.t(_callout_speaker_id)
	var line := L.t(_callout_line_id)
	_callout_line.text = line if _callout_args.is_empty() else line % _callout_args


func _refresh_console() -> void:
	var active := _phase == Phase.TOTALITY
	var exchange := L.t("v2.station.plates.exchange_pad" if Actions.gamepad else "v2.station.plates.exchange")
	_ready_button.text = L.t("v2.station.warmup.ready_pad" if Actions.gamepad else "v2.station.warmup.ready")
	var open := _sim.is_exposing()
	var changing := _change_left > 0.0
	var needs_recenter := active and absf(_sim.drive_error) > EclipseSim.DRIVE_DEADBAND
	var left := ceili(EclipseSim.TOTALITY_S - _t_game)
	_clock.text = L.t("v2.station.clock.warmup") if _phase == Phase.WARMUP else L.t("v2.station.clock.remaining") % [left / 60, left % 60]
	_holder_label.text = L.t("v2.station.plates.count") % [_holder + 1, MAX_HOLDERS]
	if open:
		_shutter_status.text = L.t("v2.station.status.close_on_cloud")
	elif changing:
		_shutter_status.text = L.t("v2.station.status.changing")
	elif active and _holder_spent and _holder < MAX_HOLDERS - 1:
		_shutter_status.text = exchange
	else:
		_shutter_status.text = L.t("v2.station.status.standby")
	_shutter_status.add_theme_color_override("font_color", OXIDE if open else P.INK_SOFT)
	_slower.disabled = not (active or _phase == Phase.WARMUP)
	_faster.disabled = _slower.disabled
	_drive_note.text = L.t("v2.station.drive.recenter") if needs_recenter else L.t(
		"v2.station.drive.pad" if Actions.gamepad else "v2.station.drive.keys")
	_look_prompt.visible = active
	_look_prompt.text = L.t("v2.station.look.pad" if Actions.gamepad else "v2.station.look.keys")
	_drive_note.add_theme_color_override("font_color", OXIDE if needs_recenter else P.INK)
	_lever.disabled = not active or _holder_spent or changing
	var shutter_key := "A" if Actions.gamepad else L.t("v2.station.key.space")
	_lever.text = L.t("v2.station.shutter.close" if open else "v2.station.shutter.open") % shutter_key
	if open:
		var risk := L.t("v2.station.exposure.short") if _exposure < 6.0 else (L.t("v2.station.exposure.risk") if _exposure >= 8.0 else L.t("v2.station.exposure.longer"))
		_exposure_note.text = L.t("v2.station.exposure.readout") % [_exposure, risk]
	elif changing:
		_exposure_note.text = L.t("v2.station.status.changing")
	elif _holder_spent:
		var readout := "v2.station.plates.empty" if _holder == MAX_HOLDERS - 1 else "v2.station.plates.exposed"
		_exposure_note.text = L.t(readout) % _exposure
	else:
		_exposure_note.text = L.t("v2.station.shutter.closed")
	_exposure_note.add_theme_color_override("font_color", OXIDE if open and _exposure >= 8.0 else P.INK)
	_exchange.disabled = not active or not _holder_spent or changing or _holder == MAX_HOLDERS - 1
	_exchange.text = L.t("v2.station.plates.exchange_timer") % _change_left if changing else exchange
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


# Self-made procedural art. Brief: copperplate bench, brass vernier and clock,
# pivoting shutter lever, and eight numbered double-dark slides in a timber rack.
func _draw_bench() -> void:
	var bounds := Rect2(Vector2.ZERO, _console.size)
	_draw_engraved_walnut(_console, bounds, WALNUT)
	_console.draw_rect(Rect2(0, 0, bounds.size.x, 7), METAL_SHADE)
	_console.draw_line(Vector2(0, 1), Vector2(bounds.size.x, 1), METAL_LIGHT, 2)
	_console.draw_rect(Rect2(0, bounds.end.y - 13, bounds.size.x, 13), END_GRAIN)
	_console.draw_line(Vector2(0, bounds.end.y - 14), Vector2(bounds.size.x, bounds.end.y - 14), P.INK, 2)


# Self-made procedural art. Brief: dark walnut with close copperplate cross-cuts
# at the lightbox case's pitch, beneath the brighter brass instruments.
func _draw_engraved_walnut(canvas: Control, rect: Rect2, wood: Color) -> void:
	_draw_wood(canvas, rect, wood)
	var inner := rect.grow(-3)
	# Six design units along the edge give a five-pixel perpendicular pitch at 1080p.
	for run in range(0, ceili(inner.size.x + inner.size.y), 6):
		var from := Vector2(maxf(0.0, run - inner.size.y), minf(run, inner.size.y))
		var to := Vector2(minf(run, inner.size.x), maxf(0.0, run - inner.size.x))
		canvas.draw_line(inner.position + from, inner.position + to, Color(0.07, 0.043, 0.029, 0.55), 1.15, true)


func _draw_wood(canvas: Control, rect: Rect2, wood: Color) -> void:
	canvas.draw_rect(rect, wood)
	for y in range(4, int(rect.size.y) - 3, 4):
		var grain := PackedVector2Array()
		var segments := ceili(rect.size.x / 15.0)
		for step in range(segments + 1):
			var x := rect.size.x * step / segments
			var bend := sin(x * 0.024 + y * 0.14) * 2.4 + sin(x * 0.009 + y * 0.31) * 1.4
			grain.append(rect.position + Vector2(x, y + bend))
		canvas.draw_polyline(grain, Color(P.INK, 0.48 if y % 12 == 0 else 0.25), 1.0, true)
	canvas.draw_rect(rect, P.INK, false, 2)
	canvas.draw_line(rect.position + Vector2(2, 2), Vector2(rect.end.x - 2, rect.position.y + 2), Color(METAL_LIGHT, 0.50), 1.5)


func _brass_button(caption: String) -> Button:
	var button := P.make_button(caption, "paper", 19)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var face: Color = {"normal": METAL, "hover": METAL_LIGHT, "pressed": P.BRASS, "disabled": Color("#a68c70")}[state]
		button.add_theme_stylebox_override(state, P.panel_box(face, P.INK_SOFT, 2, 12, 6, 3, 3))
	button.add_theme_color_override("font_disabled_color", P.INK_SOFT)
	return button


func _brass_plate(canvas: Control, rect: Rect2) -> void:
	canvas.draw_rect(Rect2(rect.position + Vector2(2, 5), rect.size), P.INK)
	canvas.draw_rect(rect, METAL_SHADE)
	canvas.draw_rect(rect.grow(-3), METAL)
	var inner := rect.grow(-5)
	for run in range(0, ceili(inner.size.x + inner.size.y), 6):
		var from := Vector2(maxf(0.0, run - inner.size.y), minf(run, inner.size.y))
		var to := Vector2(minf(run, inner.size.x), maxf(0.0, run - inner.size.x))
		canvas.draw_line(inner.position + from, inner.position + to, Color(METAL_SHADE, 0.39), 1.0, true)
	canvas.draw_rect(inner, Color(METAL_LIGHT, 0.72), false, 1.0)
	for x: float in [rect.position.x + 13, rect.end.x - 13]:
		for y: float in [rect.position.y + 13, rect.end.y - 13]:
			var screw := Vector2(x, y)
			canvas.draw_circle(screw, 4.5, P.INK_SOFT, true, -1, true)
			canvas.draw_circle(screw - Vector2(0, 0.7), 3.4, METAL_LIGHT, true, -1, true)
			canvas.draw_line(screw - Vector2(2, 2), screw + Vector2(2, 2), P.INK_SOFT, 1.4, true)


func _draw_drive() -> void:
	var center := _gauge.size * 0.5
	var half_width := _gauge.size.x * 0.38
	var scale := Rect2(center - Vector2(half_width + 8, 31), Vector2(half_width * 2 + 16, 65))
	_brass_plate(_gauge, Rect2(4, center.y - 48, _gauge.size.x - 8, 100))
	_gauge.draw_rect(scale, METAL_LIGHT)
	_gauge.draw_rect(scale, METAL_SHADE, false, 1.5)
	var deadband := half_width * EclipseSim.DRIVE_DEADBAND / 0.5
	_gauge.draw_rect(Rect2(center - Vector2(deadband, 30), Vector2(deadband * 2.0, 63)), Color(GOLD_GREEN, 0.46))
	for i in range(-20, 21):
		var x := center.x + half_width * i / 20.0
		var length_px := 15.0 if i % 5 == 0 else 8.0
		_gauge.draw_line(Vector2(x, center.y + 12), Vector2(x, center.y + 12 - length_px), P.INK, 1.4, true)
	for i in range(-2, 3):
		var numeral := str(i * 5) if i <= 0 else "+%d" % (i * 5)
		var x := center.x + half_width * i / 2.0
		_gauge.draw_string(_engraving_font, Vector2(x - 17, center.y + 29), numeral, HORIZONTAL_ALIGNMENT_CENTER, 34, 16, P.INK)
	var error := _sim.drive_error if _sim else 0.0
	var index := center + Vector2(clampf(error / 0.5, -1.0, 1.0) * half_width, 0)
	var cursor := Rect2(index - Vector2(14, 40), Vector2(28, 24))
	var cursor_color := GOLD_GREEN if absf(error) <= EclipseSim.DRIVE_DEADBAND else METAL
	if _slip_left > 0.0 and not Settings.reduced_motion:
		cursor_color = cursor_color.lerp(AMBER, 0.35 + 0.25 * sin(_slip_left * 12.0))
	_gauge.draw_rect(cursor, cursor_color)
	_gauge.draw_rect(cursor, P.INK, false, 2)
	for mark in range(-2, 3):
		var tick := index + Vector2(mark * 5, -16)
		_gauge.draw_line(tick, tick - Vector2(0, 6 if mark != 0 else 11), P.INK, 1.4, true)
	_gauge.draw_colored_polygon(PackedVector2Array([index + Vector2(-5, -16), index + Vector2(5, -16), index + Vector2(0, 1)]), P.INK)


func _draw_shutter() -> void:
	var dial := _stopwatch.size * Vector2(0.30, 0.50)
	var radius := minf(79.0, _stopwatch.size.y * 0.45)
	_brass_plate(_stopwatch, Rect2(4, dial.y - radius - 3, _stopwatch.size.x - 8, 2 * radius + 6))
	_stopwatch.draw_circle(dial + Vector2(1, 3), radius, P.INK, true, -1, true)
	_stopwatch.draw_circle(dial, radius, METAL_SHADE, true, -1, true)
	_stopwatch.draw_circle(dial, radius - 5, METAL_LIGHT, true, -1, true)
	_stopwatch.draw_arc(dial, radius - 9, 0.0, TAU, 64, P.INK_SOFT, 1.0, true)
	for i in 60:
		var tick := Vector2.from_angle(TAU * i / 60.0 - PI / 2.0)
		_stopwatch.draw_line(dial + tick * (radius - 11), dial + tick * (radius - (19 if i % 5 == 0 else 14)), P.INK_SOFT, 1.3, true)
		if i % 15 == 0:
			var numeral := "12" if i == 0 else str(i / 5)
			_stopwatch.draw_string(_engraving_font, dial + tick * (radius - 29) + Vector2(-14, 5), numeral, HORIZONTAL_ALIGNMENT_CENTER, 28, 16, P.INK)
	var hand := Vector2.from_angle(TAU * _exposure / 12.0 - PI / 2.0)
	_stopwatch.draw_line(dial - hand * 10, dial + hand * (radius - 13), OXIDE, 3, true)
	_stopwatch.draw_circle(dial, 4, P.INK, true, -1, true)

	var pivot := _stopwatch.size * Vector2(0.74, 0.69)
	var travel := radius * 0.92
	_stopwatch.draw_arc(pivot, travel, -2.45, -0.70, 28, METAL_LIGHT, 18, true)
	_stopwatch.draw_arc(pivot, travel, -2.45, -0.70, 28, RECESS, 12, true)
	var open := _sim != null and _sim.is_exposing()
	var grip := pivot + Vector2.from_angle(_lever_angle) * travel
	_stopwatch.draw_circle(pivot, 17, METAL_SHADE, true, -1, true)
	_stopwatch.draw_circle(pivot, 12, METAL_LIGHT, true, -1, true)
	_stopwatch.draw_line(pivot, grip, P.INK, 12, true)
	_stopwatch.draw_line(pivot, grip, P.BRASS_BRIGHT, 8, true)
	_stopwatch.draw_line(pivot - Vector2(1, 1), grip - Vector2(1, 1), METAL_LIGHT, 2, true)
	_stopwatch.draw_circle(pivot, 4, METAL_SHADE, true, -1, true)
	_stopwatch.draw_circle(grip, 11, P.INK, true, -1, true)
	_stopwatch.draw_circle(grip, 8, OXIDE if open else END_GRAIN, true, -1, true)
	_stopwatch.draw_arc(grip, 6, PI, PI * 1.8, 12, METAL_LIGHT, 1.6, true)


func _draw_holders() -> void:
	var pitch := _rack.size.x / MAX_HOLDERS
	var height := minf(_rack.size.y - 8, 146)
	var top := (_rack.size.y - height) * 0.5
	_draw_wood(_rack, Rect2(0, top, _rack.size.x, height), WALNUT)
	_rack.draw_rect(Rect2(4, top + 9, _rack.size.x - 8, height - 32), RECESS)
	for i in MAX_HOLDERS:
		var x := (i + 0.5) * pitch
		var spent := i < _holder or (i == _holder and _holder_spent)
		var loaded := i == _holder and not spent
		var inset := 25.0 if spent else (-2.0 if loaded else 13.0)
		var face := Rect2(x - pitch * 0.39, top + inset, pitch * 0.78, height - 14 - inset)
		_draw_wood(_rack, face, END_GRAIN if spent else WALNUT.lightened(0.17))
		_rack.draw_rect(face.grow(-5), METAL_LIGHT if loaded else P.INK_SOFT, false, 2)
		var pull := Rect2(x - pitch * 0.24, face.position.y + 7, pitch * 0.48, 6)
		_rack.draw_rect(pull, METAL if not spent else METAL_SHADE)
		_rack.draw_line(pull.position, Vector2(pull.end.x, pull.position.y), METAL_LIGHT, 1)
		if loaded:
			# Self-made procedural brass index tab on the raised dark slide.
			var tab_top := face.position.y - 3.0
			var tab := PackedVector2Array([
				Vector2(x - 12, tab_top), Vector2(x + 12, tab_top),
				Vector2(x + 12, tab_top + 9), Vector2(x, tab_top + 16),
				Vector2(x - 12, tab_top + 9),
			])
			_rack.draw_colored_polygon(tab, METAL_LIGHT)
			_rack.draw_line(tab[4], tab[3], METAL_SHADE, 2.0, true)
			_rack.draw_line(tab[3], tab[2], METAL_SHADE, 2.0, true)
			_rack.draw_line(tab[0], tab[1], P.PAPER, 1.5, true)
		var tag := Rect2(x - 13, face.get_center().y - 13, 26, 26)
		var tag_color := METAL_LIGHT if loaded else METAL
		if spent:
			tag_color = P.PAPER if _sim.plates[_first_plate + i].sunlit else Color("#a78569")
		_rack.draw_rect(tag, tag_color)
		_rack.draw_rect(tag, P.INK_SOFT, false, 1)
		_rack.draw_string(_engraving_font, Vector2(tag.position.x, tag.end.y - 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 21, P.INK)
	_draw_wood(_rack, Rect2(0, top + height - 26, _rack.size.x, 26), WALNUT)
