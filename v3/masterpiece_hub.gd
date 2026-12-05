extends "res://v3/director/scripts/epic_director.gd"

const Bus := preload("res://v3/bridge/scripts/epic_event_bus.gd")
const Context := preload("res://v3/bridge/scripts/expedition_context.gd")
const Overlays := preload("res://v3/bridge/scripts/overlay_coordinator.gd")
const AudioCinema := preload("res://v3/audio/soundscape_director.gd")
const Tracker := preload("res://v3/achievements/milestone_tracker.gd")
const Toast := preload("res://v3/achievements/milestone_toast.gd")
const NorthumberlandPose := preload("res://v3/tools/blender_gen/northumberland/pose.gd")
const LOCALES := ["zh_TW", "en", "ja", "zh_CN"]
const ENCLOSED_BOX := "res://v3/acts/act1_enclosed_box/scenes/enclosed_box_demo.tscn"
const TRIBUNAL := "res://v3/acts/tribunal_1918/scenes/tribunal_desk.tscn"
const MADEIRA := "res://v3/acts/madeira_harbor/scenes/madeira_table.tscn"
const ECLIPSE := "res://v3/acts/act3_play/scenes/principe_play.tscn"
const SOBRAL := "res://v3/acts/sobral_archive/scenes/sobral_table.tscn"
const COURT := "res://v3/acts/october_court/scenes/october_court.tscn"
const FOLLOWING_SCENES := [[ENCLOSED_BOX, TRIBUNAL], [MADEIRA], [ECLIPSE], [SOBRAL, COURT], []]
const HERO_CAPTIONS := [
	"act1.dome", "act2.passage", "act3.storm", "act4.comparison", "act5.meeting",
]
const VIGNETTE_CAPTIONS := {
	ENCLOSED_BOX: "act1.forecast", MADEIRA: "act2.split",
	SOBRAL: "act4.limits", COURT: "act4.dispatch",
}

@export var storage_dir := "user://"

var bus: Bus
var _tracker: Tracker
var _stage := 0
var _captions_revision := 0
var _showcase_target := -1

@onready var _scenes: Node3D = $Scenes
@onready var _captions = $Captions
@onready var _coordinator: Overlays = $OverlayCoordinator
@onready var _settings = $PhysicalOverlays/Settings/World/Case


func _enter_tree() -> void:
	save_path = storage_dir.path_join("epic_v3_director.cfg")
	get_node("PhysicalOverlays/Settings/World/Case").preferences_path = storage_dir.path_join("epic_v3_masterpiece_prefs.cfg")
	_tracker = Tracker.new(storage_dir.path_join("epic_v3_milestones.json"))
	get_node("PhysicalOverlays/Medals/World/Drawer").bind(_tracker)


func _ready() -> void:
	menu_locales = LOCALES
	language_names = ["繁中", "EN", "JA", "简中"]
	super._ready()
	var audio := AudioCinema.new()
	audio.name = "AudioCinema"
	audio.use_diegetic_buses = true
	add_child(audio)
	_settings.apply_audio_preferences()
	bus = Bus.new()
	bus.name = "EpicEventBus"
	add_child(bus)
	bus.act_entered.connect(audio.play_act)
	bus.audio_cue_requested.connect(audio.cue.unbind(1))
	bus.caption_requested.connect(_show_caption.unbind(1))
	bus.settings_updated.connect(_apply_preferences)
	bus.bind_journal($Journal)
	bus.bind_settings_case(_settings)
	var toast := Toast.new()
	add_child(toast)
	toast.bind(_tracker)
	# Scenes receive input after the root viewport's overlay coordinator.
	move_child(_coordinator, -1)
	_coordinator.configure($Journal, _settings, _pause_scene_input, true)
	_coordinator.overlay_changed.connect(_present_overlay)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_L:
		set_locale(LOCALES[(LOCALES.find(state.locale) + 1) % LOCALES.size()])
	elif event.keycode >= KEY_F1 and event.keycode <= KEY_F6:
		_showcase(event.keycode - KEY_F1)
	else:
		return
	get_viewport().set_input_as_handled()


func set_locale(locale: String) -> void:
	_settings.set_locale(locale)


func set_reduced_motion(enabled: bool) -> void:
	_settings.set_reduced_motion(enabled)


func _apply_preferences(prefs: Dictionary) -> void:
	state.locale = prefs.locale
	state.reduced_motion = prefs.reduced_motion
	L.apply(state.locale)
	GameSettings.reduced_motion = state.reduced_motion
	GameSettings.text_scale = prefs.text_scale
	if active_scene and &"reduced_motion" in active_scene:
		active_scene.set("reduced_motion", state.reduced_motion)
	_captions.set_locale(state.locale)
	_captions.set_text_scale(prefs.text_scale)
	_refresh_menu()
	if phase == Phase.INTERLUDE and _card.visible:
		_card_title.text = acts[current_act].cards[state.locale]


func enter_act(index: int) -> void:
	if phase == Phase.INTERLUDE or index > state.unlocked_act:
		return
	if index == 0 and phase == Phase.TITLE:
		bus.context = Context.new()
		bus.update_settings(_settings.get_preferences())
		bus.update_expedition_data({})
		_tracker.begin_run()
	await _enter_stage(index, 0, true)


func advance() -> void:
	if phase != Phase.ACT:
		return
	if current_act == 4 and not active_scene.get("epilogue_complete"):
		active_scene.call("advance_projection")
		return
	var next_stage := _stage + 1
	if next_stage <= FOLLOWING_SCENES[current_act].size():
		await _enter_stage(current_act, next_stage, false)
		return
	var act_id := (current_act + 1) as Bus.Act
	bus.complete_act(act_id, {})
	_tracker.finish_act(act_id)
	if current_act + 1 == acts.size():
		await show_title()
	else:
		state.unlock_act(maxi(current_act + 1, state.unlocked_act))
		await enter_act(current_act + 1)


func show_title() -> void:
	if phase == Phase.INTERLUDE:
		return
	_coordinator.close_overlay()
	_clear_caption()
	$AudioCinema.play_act(0)
	await super.show_title()
	_dispatch_showcase()


func _showcase(index: int) -> void:
	_showcase_target = index
	_dispatch_showcase()


func _dispatch_showcase() -> void:
	if _showcase_target == -1 or phase == Phase.INTERLUDE:
		return
	var index := _showcase_target
	_showcase_target = -1
	if index == acts.size():
		show_title()
	else:
		_enter_stage(index, 0, false)


func _fade_to_black() -> void:
	# The inherited fade owns the title and controls; stage cameras stay under Scenes.
	var departing := active_scene
	active_scene = null
	if departing:
		departing.process_mode = Node.PROCESS_MODE_DISABLED
	await super._fade_to_black()
	if departing:
		_scenes.remove_child(departing)
		departing.queue_free()


func _enter_stage(index: int, stage: int, show_card: bool) -> void:
	_coordinator.close_overlay()
	_clear_caption()
	await _fade_to_black()
	_camera.clear_current(false)
	_observatory.environment = null
	var entering_act := current_act != index or stage == 0
	current_act = index
	_stage = stage
	var act: Dictionary = acts[index]
	if show_card:
		_card_title.text = act.cards[state.locale]
		_coordinates.text = act.coordinates
		_card.show()
		await _fade(0.0)
		await get_tree().create_timer(card_seconds).timeout
		await _fade(1.0)
		_card.hide()
	var scene_file: String = act.scene if stage == 0 else FOLLOWING_SCENES[index][stage - 1]
	var scene := load(scene_file) as PackedScene
	assert(scene != null, "Cannot load expedition scene %s" % scene_file)
	active_scene = scene.instantiate()
	if &"reduced_motion" in active_scene:
		active_scene.set("reduced_motion", state.reduced_motion)
	if scene_file.ends_with("act1_dome.tscn"):
		active_scene.set("orrery_path", "res://v3/assets/models/orrery_a.glb")
	if scene_file == COURT:
		active_scene.set("locale", state.locale)
		if bus.context.sobral_astro_weight == 1.0:
			active_scene.set("astro_weight", "equal")
	_scenes.add_child(active_scene)
	var act_id := (index + 1) as Bus.Act
	if entering_act:
		bus.enter_act(act_id)
	_wire_scene(scene_file)
	await _fade(0.0)
	phase = Phase.ACT
	_act_actions.show()
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caption: String = HERO_CAPTIONS[index] if stage == 0 else VIGNETTE_CAPTIONS.get(scene_file, "")
	if not caption.is_empty():
		bus.caption_requested.emit(caption, act_id)
	_dispatch_showcase()


func _wire_scene(scene_file: String) -> void:
	match scene_file.get_file():
		"act1_dome.tscn":
			var model := (load("res://v3/assets/models/northumberland.glb") as PackedScene).instantiate() as Node3D
			active_scene.get_node("Telescope").hide()
			active_scene.add_child(model)
			NorthumberlandPose.apply(model, deg_to_rad(17.0), deg_to_rad(-3.23))
			active_scene.connect("mercury_observed", _tracker.unlock.bind("mercury_43"))
		"enclosed_box_demo.tscn":
			active_scene.connect("light_observed", _tracker.unlock.bind("falling_light"))
		"tribunal_desk.tscn":
			active_scene.connect("stance_filed", _record_tribunal)
		"madeira_table.tscn":
			active_scene.connect("expedition_split_confirmed", _record_madeira)
		"act3.tscn":
			active_scene.call("install_observing_rig")
		"principe_play.tscn":
			var clock = active_scene.get_node("EclipseCaptureController")
			clock.totality_progress_changed.connect(_eclipse_contact)
			clock.plate_exposed.connect(_record_plate)
			clock.act_completed.connect(_record_totality)
		"darkroom_room.tscn":
			var optics := active_scene.get_node("BenchMount/Bench/Rig/Camera3D/OpticalComparison")
			optics.connect("comparison_measured", _record_deflection)
		"sobral_table.tscn":
			active_scene.connect("stance_recorded", _record_sobral)
			active_scene.connect("instrument_inspected", _tracker.inspect_sobral_crate)
		"october_court.tscn":
			active_scene.connect("kit_letter_read", _record_letter)
		"burlington_hall.tscn":
			active_scene.connect("slide_projected", _tracker.project_slide)
			active_scene.connect("epilogue_reached", _london_epilogue)


func _record_tribunal(stance: StringName) -> void:
	bus.update_expedition_data({"tribunal_stance": stance})
	if stance == &"quaker_conscience_first":
		_tracker.unlock("conscience_of_1918")


func _record_madeira() -> void:
	var cargo: Array = active_scene.call("manifest")
	bus.update_expedition_data({"madeira_allocation": {
		"sobral_canisters": cargo[0][0], "principe_canisters": cargo[1][0],
	}})
	_tracker.unlock("two_ships_one_shadow")


func _eclipse_contact(progress: float) -> void:
	if progress == 0.0 or progress == 1.0:
		var cue := &"c2" if progress == 0.0 else &"c3"
		bus.audio_cue_requested.emit(cue, {})
		bus.caption_requested.emit("act3." + cue, Bus.Act.PRINCIPE)


func _record_plate(plate: Dictionary) -> void:
	var clock = active_scene.get_node("EclipseCaptureController")
	bus.update_expedition_data({"exposed_plates": clock.plates})
	_tracker.record_plate(plate.number, plate.measurable, plate.opened_at >= 268.0)


func _record_totality(plates: Array[Dictionary]) -> void:
	bus.update_expedition_data({"exposed_plates": plates})
	_tracker.record_totality(Context.TOTALITY_SECONDS, false)
	var measurable := plates.filter(func(plate: Dictionary) -> bool: return plate.measurable)
	var all_cloud := not plates.is_empty() and plates.all(
		func(plate: Dictionary) -> bool: return plate.rating == "fogged")
	_tracker.record_expedition(all_cloud, measurable.size())


func _record_deflection(_reference: int, _difference: int, reading: float) -> void:
	record_deflection(reading)
	bus.audio_cue_requested.emit(&"measure", {})
	# The bench emits comparison_measured only after both stars were centred.
	_tracker.record_micrometer(true, 0)


func _record_sobral(record: Dictionary) -> void:
	bus.update_expedition_data({"sobral_astro_weight": record.astro_weight, "combined_deflection": {
		"value": record.deflection_arcsec, "error": record.probable_error_arcsec,
		"methodology_stance": record.stance,
	}})
	_tracker.commit_astro_weight()


func _record_letter() -> void:
	bus.update_expedition_data({"kit_letter_opened": true})
	_tracker.unlock("kit_returns")


func _london_epilogue() -> void:
	bus.audio_cue_requested.emit(&"release", {})
	bus.caption_requested.emit("act5.chair", Bus.Act.LONDON)


func _pause_scene_input(paused: bool) -> void:
	_scenes.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


func _present_overlay(overlay: Overlays.Overlay) -> void:
	$PhysicalOverlays/Settings.visible = overlay == Overlays.Overlay.SETTINGS
	$PhysicalOverlays/Medals.visible = overlay == Overlays.Overlay.MEDALS


func _show_caption(key: String) -> void:
	_captions_revision += 1
	var revision := _captions_revision
	_captions.show_caption(key)
	await get_tree().create_timer(4.0).timeout
	if revision == _captions_revision:
		_captions.clear_caption()


func _clear_caption() -> void:
	_captions_revision += 1
	_captions.clear_caption()
