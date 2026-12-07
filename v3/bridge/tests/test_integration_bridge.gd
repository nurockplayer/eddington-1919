extends SceneTree

const Context := preload("../scripts/expedition_context.gd")
const Bus := preload("../scripts/epic_event_bus.gd")
const Overlay := preload("../scripts/overlay_coordinator.gd")
const PLATE := {
	"number": 16, "opened_at": 268.0, "duration": 10.0, "mean_transmission": 0.8,
	"snr": 5.0, "measurable": true, "rating": "measurable",
}

var _failures := 0
var _checks := 0


class Modules extends Node:
	signal settings_changed(prefs: Dictionary)
	var is_open := false
	var cover := Rect2()
	var settings_open := false
	var settings_camera: Camera3D
	var prefers_reduced_motion := false
	var reduced_motion: Variant
	var journal_data: Dictionary
	var locale := ""
	var text_scale := 0.0
	var effects: Array = []
	var input_events := 0

	func open_journal() -> void: is_open = true
	func close_journal() -> void: is_open = false
	func open_case() -> void:
		settings_open = true
		settings_camera.make_current()
	func close_case() -> void: settings_open = false
	func update_expedition_data(data: Dictionary) -> void: journal_data = data
	func get_preferences() -> Dictionary:
		return {"locale": "ja", "volumes": {"Master": 0.5}, "reduced_motion": prefers_reduced_motion}
	func set_locale(value: String) -> void: locale = value
	func set_text_scale(scale: float) -> void: text_scale = scale
	func show_caption(key: String) -> void: effects.append(key)
	func play_act(act: int) -> void: effects.append(act)
	func cue(beat: StringName) -> void: effects.append(beat)
	func transition_to(pose: StringName, duration: float) -> void: effects.append([pose, duration])
	func _input(event: InputEvent) -> void:
		input_events += 1
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not is_open and cover.has_point(event.position):
				open_journal()
				get_viewport().set_input_as_handled()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_five_acts()
	_test_overlays()
	_test_serialization()
	_test_all_cloud()
	print("Integration bridge: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(int(_failures > 0))


func _test_five_acts() -> void:
	var bus := Bus.new()
	var modules := Modules.new()
	var events: Array = []
	var journal_updates: Array = []
	var prefs: Array = []
	var cues: Array = []
	bus.act_entered.connect(func(act: int) -> void: events.append(act))
	bus.act_completed.connect(func(act: int, payload: Dictionary) -> void:
		events.append(-act)
		_check(bus.context.to_dict().has(payload.keys()[0]), "completion publishes the shared context")
	)
	bus.journal_data_updated.connect(func(context: Context) -> void: journal_updates.append(context))
	bus.settings_updated.connect(func(value: Dictionary) -> void: prefs.append(value))
	bus.audio_cue_requested.connect(func(_cue: StringName, params: Dictionary) -> void: cues.append(params))
	bus.bind_cinema(modules, modules, modules)
	bus.bind_journal(modules)
	modules.prefers_reduced_motion = true
	bus.bind_settings_case(modules)
	_check(modules.reduced_motion == true, "saved reduced motion reaches camera rig")
	modules.settings_changed.emit({"reduced_motion": false})
	_check(modules.reduced_motion == false, "disabling reduced motion reaches camera rig")
	modules.settings_changed.emit({"text_scale": 1.1, "reduced_motion": true})
	_check(modules.reduced_motion == true, "enabling reduced motion reaches camera rig")
	_check(bus.context.locale == "ja" and bus.context.volumes.master == 0.5, "settings case initializes preferences")
	_check(prefs.back().reduced_motion and modules.locale == "ja" and modules.text_scale == 1.1,
		"settings events reach caption adapter")
	var payloads := [
		{"cambridge_bet": "newton", "tribunal_stance": "quaker_conscience_first"},
		{"madeira_allocation": {"sobral_canisters": 3, "principe_canisters": 1}},
		{"exposed_plates": [PLATE]},
		{"principe_reading": {"value": 1.61, "error": 0.30, "measurable_count": 1}},
		{"kit_letter_opened": true, "sobral_astro_weight": 0.25, "combined_deflection": {
			"value": 1.75, "error": 0.15, "methodology_stance": "partial_weight",
		}},
	]
	for act in range(Bus.Act.CAMBRIDGE, Bus.Act.LONDON + 1):
		bus.enter_act(act)
		bus.complete_act(act, payloads[act - 1])
	bus.caption_requested.emit("london.arrival", Bus.Act.LONDON)
	bus.audio_cue_requested.emit(&"release", {"gain": 0.5})
	bus.camera_pose_requested.emit(&"lectern", 1.25)
	_check(events == [1, -1, 2, -2, 3, -3, 4, -4, 5, -5], "five act entries and completions")
	_check(bus.context.cambridge_bet == "newton" and bus.context.tribunal_stance == "quaker_conscience_first",
		"Act I choices persist through Act V")
	_check(bus.context.madeira_allocation.principe_canisters == 1, "Act II payload")
	_check(bus.context.exposed_plates == [PLATE] and modules.journal_data.get("plates") == {16: 0.8}, "Act III reaches journal")
	_check(bus.context.principe_reading.measurable_count == 1 and not bus.context.zero_reading_route, "Act IV reading")
	_check(bus.context.kit_letter_opened and bus.context.sobral_astro_weight == 0.25
		and bus.context.combined_deflection.methodology_stance == "partial_weight", "Act V letter, weighting, and measurement")
	_check(journal_updates.size() == 5 and journal_updates.back() == bus.context, "journal receives the live resource")
	_check(modules.effects == [1, 2, 3, 4, 5, "london.arrival", &"release", [&"lectern", 1.25]]
		and cues == [{"gain": 0.5}], "cinema signals reach their adapters")
	bus.free()
	modules.free()


func _test_overlays() -> void:
	var overlay := Overlay.new()
	var modules := Modules.new()
	var act := Modules.new()
	var act_camera := Camera3D.new()
	modules.settings_camera = Camera3D.new()
	act.add_child(act_camera)
	modules.add_child(modules.settings_camera)
	var focus := Button.new()
	var pauses: Array[bool] = []
	modules.cover = Rect2(70, 30, 20, 20)
	root.add_child(act)
	root.add_child(modules)
	act_camera.make_current()
	root.add_child(focus)
	root.add_child(overlay)
	overlay.configure(modules, modules, func(paused: bool) -> void:
		pauses.append(paused)
		act.set_process_input(not paused)
	)
	focus.grab_focus()
	_press(KEY_J)
	_check(modules.is_open and not modules.settings_open and root.gui_get_focus_owner() == null,
		"J opens journal and releases act focus")
	_press(KEY_ESCAPE)
	_check(not modules.is_open and modules.settings_open, "Esc replaces journal with settings")
	_press(KEY_J)
	_check(modules.is_open and not modules.settings_open and pauses == [true],
		"J replaces settings with journal without resuming the act")
	_press(KEY_J, true)
	_check(modules.is_open, "key repeat leaves the overlay open")
	_press(KEY_RIGHT)
	_check(modules.input_events == 1 and act.input_events == 0, "only the open overlay receives navigation input")
	_press(KEY_J)
	_check(not modules.is_open and root.gui_get_focus_owner() == focus and pauses == [true, false],
		"closing journal restores act input and its original focus")
	_press(KEY_ESCAPE)
	_check(root.get_camera_3d() == modules.settings_camera, "opening settings selects its camera")
	_press(KEY_ESCAPE)
	_check(root.get_camera_3d() == act_camera, "closing settings restores the act camera")
	_check(not modules.settings_open and root.gui_get_focus_owner() == focus and pauses == [true, false, true, false],
		"closing settings also restores act input and its original focus")
	_press(KEY_RIGHT)
	_check(modules.input_events == 1 and act.input_events == 1, "navigation returns to the act after closing")
	_click(Vector2(100, 100))
	_check(not modules.is_open and act.input_events == 2, "clicking outside the cover reaches the act")
	focus.grab_focus()
	_click(Vector2(80, 40))
	_check(modules.is_open and not modules.settings_open and act.input_events == 2
		and pauses.back() and root.gui_get_focus_owner() == null, "clicking the closed cover opens the journal and pauses act input")
	_press(KEY_J)
	_check(not modules.is_open and not pauses.back() and root.gui_get_focus_owner() == focus,
		"closing a journal opened by its cover restores act input and focus")
	overlay.free()
	modules.free()
	act.free()
	focus.free()


func _press(code: Key, repeated := false) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	key.echo = repeated
	root.push_input(key, true)


func _click(position: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = position
	root.push_input(click, true)


func _test_serialization() -> void:
	var context := Context.from_dict({
		"locale": "zh_TW", "text_scale": 1.2, "reduced_motion": true,
		"volumes": {"master": 0.75, "ambience": 0.4, "foley": 0.0},
		"cambridge_bet": "einstein", "tribunal_stance": "science_above_borders",
		"madeira_allocation": {"sobral_canisters": 2, "principe_canisters": 2}, "kit_letter_opened": true,
		"exposed_plates": [PLATE], "sobral_astro_weight": 0.25,
		"principe_reading": {"value": 1.61, "error": 0.30, "measurable_count": 1},
		"combined_deflection": {"value": 1.75, "error": 0.15, "methodology_stance": "partial_weight"},
	})
	_check(Context.from_dict(JSON.parse_string(JSON.stringify(context.to_dict()))).to_dict() == context.to_dict(),
		"JSON round-trips preferences, plates, and readings")
	var bad := Context.from_dict({
		"locale": "fr", "text_scale": "1.1", "reduced_motion": 1,
		"volumes": {"master": -1, "ambience": 3, "foley": INF},
		"cambridge_bet": "other", "kit_letter_opened": "true", "sobral_astro_weight": 2.0,
		"exposed_plates": [false, {"number": 16}, PLATE.merged({"snr": NAN}, true), PLATE],
		"principe_reading": {"value": INF, "error": 1.0, "measurable_count": 1},
		"combined_deflection": {"value": 1.61, "error": NAN, "methodology_stance": "partial_weight"},
	})
	_check(bad.locale == "en" and bad.text_scale == 1.0 and not bad.reduced_motion, "reject invalid preference types and locale")
	_check(bad.volumes == {"master": 0.0, "ambience": 1.0, "foley": 1.0} and bad.sobral_astro_weight == 1.0, "clamp finite ranges")
	_check(bad.cambridge_bet.is_empty() and not bad.kit_letter_opened, "reject invalid narrative choices")
	_check(bad.exposed_plates == [PLATE] and bad.principe_reading.is_empty() and bad.combined_deflection.is_empty(),
		"reject malformed plates and nonfinite science")
	_check(Context.from_dict([]).to_dict() == Context.new().to_dict(), "reject a non-dictionary JSON root")


func _test_all_cloud() -> void:
	for plates in [[], [PLATE.merged({"measurable": false, "rating": "faint"}, true)]]:
		var bus := Bus.new()
		var routes: Array[bool] = []
		bus.act_entered.connect(func(act: int) -> void:
			if act == Bus.Act.LONDON:
				routes.append(bus.context.zero_reading_route)
		)
		bus.enter_act(Bus.Act.PRINCIPE)
		bus.complete_act(Bus.Act.PRINCIPE, {"exposed_plates": plates})
		_check(bus.context.zero_reading_route, "Act III accepts all-cloud exposures")
		bus.enter_act(Bus.Act.DARKROOM)
		bus.complete_act(Bus.Act.DARKROOM, {"principe_reading": {"measurable_count": 0}})
		bus.context = Context.from_dict(JSON.parse_string(JSON.stringify(bus.context.to_dict())))
		bus.enter_act(Bus.Act.LONDON)
		_check(routes == [true] and bus.context.principe_reading == {"value": null, "error": null, "measurable_count": 0},
			"Act V receives zero readings after serialization")
		bus.free()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
