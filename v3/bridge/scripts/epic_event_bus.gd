class_name EpicEventBus
extends Node
## The scene director calls enter_act after loading each act and supplies its
## expedition fields to complete_act. Act III supplies the final exposure array.

const Context := preload("expedition_context.gd")

enum Act { CAMBRIDGE = 1, VOYAGE, PRINCIPE, DARKROOM, LONDON }

signal act_entered(act_id: Act)
signal act_completed(act_id: Act, payload: Dictionary)
signal caption_requested(key: String, act_id: Act)
signal audio_cue_requested(cue_id: StringName, params: Dictionary)
signal camera_pose_requested(pose_name: StringName, duration: float)
signal journal_data_updated(context: Context)
signal settings_updated(prefs: Dictionary)

var context: Context = Context.new()


func enter_act(act_id: Act) -> void:
	act_entered.emit(act_id)


func complete_act(act_id: Act, payload: Dictionary) -> void:
	context.apply_expedition_data(payload)
	if act_id == Act.PRINCIPE:
		context.zero_reading_route = not context.exposed_plates.any(
			func(plate: Dictionary) -> bool: return plate.measurable)
	journal_data_updated.emit(context)
	act_completed.emit(act_id, payload)


## Use for journal entries revealed before an act completes.
func update_expedition_data(data: Dictionary) -> void:
	context.apply_expedition_data(data)
	journal_data_updated.emit(context)


func update_settings(prefs: Dictionary) -> void:
	context.apply_preferences(prefs)
	settings_updated.emit(context.preferences())


## Bind the shared modules once after they are ready. The existing soundscape
## selects cues by act and cue ID. Other listeners may consume the cue parameters.
func bind_cinema(captions: Node, soundscape: Node, camera: Node) -> void:
	caption_requested.connect(Callable(captions, &"show_caption").unbind(1))
	act_entered.connect(Callable(soundscape, &"play_act"))
	audio_cue_requested.connect(Callable(soundscape, &"cue").unbind(1))
	camera_pose_requested.connect(Callable(camera, &"transition_to"))
	var sync_cinema_settings := func(prefs: Dictionary) -> void:
		captions.call(&"set_locale", prefs.locale)
		captions.call(&"set_text_scale", prefs.text_scale)
		camera.reduced_motion = prefs.reduced_motion
	settings_updated.connect(sync_cinema_settings)
	sync_cinema_settings.call(context.preferences())


func bind_journal(journal: Node) -> void:
	var sync_journal := func(expedition: Context) -> void:
		var plates := {}
		for plate in expedition.exposed_plates:
			plates[plate.number] = plate.mean_transmission
		journal.call(&"update_expedition_data", {"plates": plates, "astro_weight": expedition.sobral_astro_weight})
	journal_data_updated.connect(sync_journal)
	settings_updated.connect(func(prefs: Dictionary) -> void: journal.call(&"set_locale", prefs.locale))
	sync_journal.call(context)
	journal.call(&"set_locale", context.locale)


func bind_settings_case(settings_case: Node) -> void:
	settings_case.connect(&"settings_changed", update_settings)
	update_settings(settings_case.call(&"get_preferences"))
