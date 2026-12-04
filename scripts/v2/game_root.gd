extends Control

const P := preload("res://scripts/v2/theme_palette.gd")
const Actions := preload("res://scripts/v2/input_actions.gd")
const EclipseSim := preload("res://scripts/eclipse_sim.gd")
const Checkpoint := preload("res://scripts/checkpoint.gd")
const TITLE := preload("res://scenes/v2/title_screen.tscn")
const CAMBRIDGE := preload("res://scenes/v2/act1_cambridge.tscn")
const VOYAGE := preload("res://scenes/v2/interlude_voyage.tscn")
const PRINCIPE := "res://scenes/v2/act2_principe.tscn"
const DARKROOM := "res://scenes/v2/act3_darkroom.tscn"
const FADE_SECONDS := 0.45
const VOLUME_CAPTIONS := {
	"Master": "v2.settings.master_volume",
	"Music": "v2.settings.music_volume",
	"SFX": "v2.settings.effects_volume",
}

var _stage: Node
var _sim: EclipseSim
var _from_cambridge := false
var _on_title := false
var _paused := false
var _transitioning := false
var _bet_1917 := -1
var _kit_page: int
var _resume_button: Button
var _stage_focus: Control
var _settings_done: Button
var _display_mode_option: OptionButton
var _resolution_option: OptionButton
var _language_option: OptionButton
var _language_error: Label

@onready var _story: Node = get_node("/root/Story")
@onready var _audio: Node = $AudioDirector
@onready var _stages: Control = $StageContainer
@onready var _dialogue: Control = $DialogueBar
@onready var _pause: Control = $PauseOverlay
@onready var _notes: Control = $HistoricalNotes
@onready var _settings: Control = $SettingsOverlay
@onready var _curtain: ColorRect = $FadeCurtain


func _ready() -> void:
	get_tree().auto_accept_quit = false
	GameSettings.load_settings()
	GameSettings.refresh_fonts(get_tree())
	GameSettings.apply_startup()
	_dialogue.audio_director = _audio
	_dialogue.line_shown.connect(_show_dialogue)
	_notes.closed.connect(_sync_overlays)
	_build_pause()
	_build_settings()
	_show_title()
	if "--package-smoke" in OS.get_cmdline_user_args():
		_smoke_title_to_cambridge()


func _smoke_title_to_cambridge() -> void:
	await get_tree().process_frame
	if _stage.scene_file_path == "res://scenes/v2/title_screen.tscn":
		print("PACKAGE_SMOKE title")
		print("PACKAGE_SMOKE title_caption=%s" % _stage.heading.text)
		_stage.start_full_pressed.emit()
		while _transitioning:
			await get_tree().process_frame
		if _stage.scene_file_path == "res://scenes/v2/act1_cambridge.tscn":
			print("PACKAGE_SMOKE cambridge")
	_quit_game()


func _mount(scene: PackedScene) -> Node:
	if _stage != null:
		_stages.remove_child(_stage)
		_stage.queue_free()
	_stage = scene.instantiate() if scene != null else CenterContainer.new()
	_stages.add_child(_stage)
	_stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return _stage


func _transition(enter: Callable) -> void:
	_transitioning = true
	_curtain.modulate.a = 0.0
	_curtain.show()
	var fade := create_tween().set_trans(Tween.TRANS_SINE)
	fade.tween_property(_curtain, "modulate:a", 1.0, FADE_SECONDS)
	fade.tween_callback(enter)
	fade.tween_property(_curtain, "modulate:a", 0.0, FADE_SECONDS)
	await fade.finished
	_curtain.hide()
	_transitioning = false


func _show_title() -> void:
	_on_title = true
	_dialogue.toggle_log(false)
	_dialogue.hide()
	_dialogue.set_process_unhandled_input(true)
	_dialogue.process_mode = PROCESS_MODE_DISABLED
	_audio.set_mood("title")
	var title := _mount(TITLE)
	title.continue_pressed.connect(_continue_game)
	title.start_full_pressed.connect(_start_game.bind(true))
	title.start_principe_pressed.connect(_start_game.bind(false))
	title.notes_pressed.connect(_open_notes)
	title.settings_pressed.connect(_open_settings)
	title.quit_pressed.connect(_quit_game)


func _show_dialogue(_entry: Dictionary) -> void:
	_dialogue.show()
	_dialogue.process_mode = PROCESS_MODE_PAUSABLE


func _start_game(from_cambridge: bool) -> void:
	_story.reset()
	_dialogue.history.clear()
	_sim = null
	_bet_1917 = -1
	_from_cambridge = from_cambridge
	_on_title = false
	if from_cambridge:
		_transition(_show_cambridge)
	else:
		_sim = EclipseSim.new(_pick_seed(false))
		_transition(_show_principe)


func _continue_game() -> void:
	var chapter := Checkpoint.restore()
	if chapter.is_empty():
		return
	_dialogue.history.clear()
	_on_title = false
	_bet_1917 = _story.v2_bet
	_from_cambridge = _story.v2_from_cambridge
	if chapter == "principe":
		_sim = EclipseSim.new(_story.v2_run_seed if _story.v2_run_seed >= 0 else _pick_seed(false))
		_transition(_show_principe)
	elif chapter == "darkroom":
		var resume: Dictionary = _story.darkroom_resume
		_story.darkroom_resume = {}
		_kit_page = int(resume.get("kit_page", 2))
		var seed_val := int(resume.get("run_seed", _story.v2_run_seed if _story.v2_run_seed >= 0 else 0))
		var legacy := resume.has("seed")
		if legacy:
			seed_val = int(resume.seed)
			_from_cambridge = bool(resume.from_departure)
			_bet_1917 = int(_story.bet_1917.get("pick", _bet_1917))
		_sim = EclipseSim.new(seed_val)
		if resume.get("sim", null) is Dictionary:
			Checkpoint.restore_darkroom(_sim, resume["sim"])
		_transition(_show_darkroom.bind(legacy and not _from_cambridge))
	elif chapter == "v2_sobral":
		var progress: Dictionary = _story.sobral_resume
		_story.sobral_resume = {}
		_kit_page = progress.kit_page
		_bet_1917 = progress.wager
		_sim = EclipseSim.new(progress.run_seed)
		Checkpoint.restore_darkroom(_sim, progress.sim)
		_transition(_show_darkroom.bind(false, progress))


func _show_cambridge() -> void:
	var act := _mount(CAMBRIDGE)
	act.act_finished.connect(_on_cambridge_finished)
	act.start_act(_dialogue, _audio)


func _on_cambridge_finished(bet_1917: int) -> void:
	_bet_1917 = bet_1917
	_transition(_show_voyage)


func _show_voyage() -> void:
	var voyage := _mount(VOYAGE)
	voyage.finished.connect(_on_voyage_finished)
	voyage.start_interlude(_audio)


func _on_voyage_finished() -> void:
	_sim = EclipseSim.new(_pick_seed(false))
	_transition(_show_principe)


func _show_principe() -> void:
	var act := _mount_act(PRINCIPE)
	if act != null:
		_story.v2_bet = _bet_1917
		_story.v2_from_cambridge = _from_cambridge
		_story.v2_run_seed = _sim.run_seed
		# Only the journey is checkpointed: a standalone 1919 run must never
		# replace a waiting journey save.
		if _from_cambridge:
			Checkpoint.save("principe")
		act.act_finished.connect(_on_principe_finished)
		act.start_act(_sim, _dialogue, _audio, _from_cambridge)


func _on_principe_finished(sim: EclipseSim, kit_page: int) -> void:
	_sim = sim
	_kit_page = kit_page
	_transition(_show_darkroom)


func _show_darkroom(legacy_standalone := false, sobral: Dictionary = {}) -> void:
	var act := _mount_act(DARKROOM)
	if act != null:
		_story.v2_bet = _bet_1917
		_story.v2_from_cambridge = _from_cambridge
		_story.v2_run_seed = _sim.run_seed
		if _from_cambridge and sobral.is_empty():
			Checkpoint.save("darkroom", {
				"run_seed": _sim.run_seed,
				"kit_page": _kit_page,
				"sim": Checkpoint.darkroom_state(_sim),
			})
		act.epilogue_reached.connect(_on_epilogue_reached.bind(legacy_standalone))
		act.replay_requested.connect(_replay)
		act.notes_requested.connect(_open_notes)
		act.title_requested.connect(_return_to_title)
		act.sobral_reached.connect(_save_sobral)
		if sobral.is_empty():
			act.start_act(_sim, _dialogue, _audio, _bet_1917, _kit_page, _from_cambridge)
		else:
			act.resume_sobral(_sim, _dialogue, _audio, sobral)


func _save_sobral(telegram_id: String, reason_id: String) -> void:
	Checkpoint.save("v2_sobral", {
		"run_seed": _sim.run_seed,
		"sim": Checkpoint.darkroom_state(_sim),
		"kit_page": _kit_page,
		"wager": _bet_1917,
		"telegram_id": telegram_id,
		"reason_id": reason_id,
	})


func _on_epilogue_reached(legacy_standalone := false) -> void:
	if _from_cambridge:
		Checkpoint.clear()
	elif legacy_standalone:
		Checkpoint.complete_standalone_darkroom()


func _mount_act(path: String) -> Node:
	if ResourceLoader.exists(path):
		return _mount(load(path))
	var center := _mount(null)
	var panel := _journal(center, "v2.menu.act_missing")
	panel.add_child(P.make_label(path.get_file(), 18, P.INK_MUTED))
	_menu_button(panel, "v2.menu.return_to_title", _return_to_title)
	return null


func _pick_seed(same_sky: bool) -> int:
	if _sim == null:
		return randi_range(0, 99999)
	if same_sky:
		return _sim.run_seed
	return (_sim.run_seed + randi_range(1, 99999)) % 100000


func _replay(same_sky: bool) -> void:
	_from_cambridge = false
	_sim = EclipseSim.new(_pick_seed(same_sky))
	_transition(_show_principe)


func _return_to_title() -> void:
	_paused = false
	_sync_overlays()
	_transition(_show_title)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_game()


func _quit_game() -> void:
	await _audio.stop_and_drain()
	get_tree().quit()


func _input(event: InputEvent) -> void:
	Actions.track_family(event)
	if _transitioning:
		get_viewport().set_input_as_handled()
		return
	if not get_tree().paused and _dialogue.visible and _dialogue.is_processing_unhandled_input():
		if event.is_action_pressed(Actions.OPEN_LOG):
			_dialogue.toggle_log()
			get_viewport().set_input_as_handled()
			return
		var accept := event.is_action("ui_accept")
		if (_dialogue.is_log_open()
				and (accept or event.is_action(Actions.DIALOGUE_ADVANCE))
				and not (accept and _dialogue.log_close_has_focus())):
			get_viewport().set_input_as_handled()
			return
	var cancel := event.is_action_pressed(Actions.CANCEL)
	var pause := event.is_action_pressed(Actions.PAUSE)
	if not (pause or cancel):
		return
	if _notes.visible:
		if cancel:
			_notes.close()
	elif _settings.visible:
		if cancel:
			_close_settings()
	elif _dialogue.is_log_open():
		if cancel:
			_dialogue.toggle_log(false)
	elif not _on_title and (pause or (_paused and cancel)):
		_toggle_pause()
	else:
		return
	get_viewport().set_input_as_handled()


func _toggle_pause() -> void:
	_paused = not _paused
	_sync_overlays()


func _open_notes() -> void:
	_notes.open()
	_sync_overlays()


func _open_settings() -> void:
	GameSettings.sync_fullscreen()
	_display_mode_option.select(1 if GameSettings.fullscreen else 0)
	_resolution_option.select(GameSettings.RESOLUTIONS.find(GameSettings.resolution))
	_sync_language_option()
	_language_error.hide()
	_settings.show()
	_sync_overlays()
	_settings_done.grab_focus()


func _close_settings() -> void:
	_settings.hide()
	_sync_overlays()


func _sync_overlays() -> void:
	var modal_open := _notes.visible or _settings.visible
	var was_paused := get_tree().paused
	if not was_paused:
		_stage_focus = get_viewport().gui_get_focus_owner()
	_pause.visible = _paused and not modal_open
	get_tree().paused = _paused or modal_open
	if _pause.visible:
		_resume_button.grab_focus()
	elif was_paused and not get_tree().paused:
		if is_instance_valid(_stage_focus) and _stage_focus.is_visible_in_tree():
			_stage_focus.grab_focus()
		_stage_focus = null


func _build_pause() -> void:
	var menu := _journal(_pause.get_node("Center"), "v2.pause.heading")
	_resume_button = _menu_button(menu, "v2.pause.resume", _toggle_pause)
	_menu_button(menu, "v2.pause.notes", _open_notes)
	_menu_button(menu, "v2.menu.settings", _open_settings)
	_menu_button(menu, "v2.menu.return_to_title", _return_to_title)
	_menu_button(menu, "v2.pause.quit", _quit_game)


func _build_settings() -> void:
	var menu := _journal(_settings.get_node("Center"), "v2.menu.settings")
	var frame: PanelContainer = menu.get_parent()
	frame.custom_minimum_size.x = 460
	for bus: String in GameSettings.VOLUME_KEYS:
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = GameSettings.volumes[bus]
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.value_changed.connect(_set_volume.bind(bus))
		_settings_row(menu, VOLUME_CAPTIONS[bus], slider)

	_display_mode_option = OptionButton.new()
	_display_mode_option.add_item(L.t("v2.settings.windowed"))
	_display_mode_option.add_item(L.t("v2.settings.fullscreen"))
	P.style_button(_display_mode_option, "compact", 18)
	_display_mode_option.get_popup().add_theme_font_override("font", P.sans_font())
	_display_mode_option.item_selected.connect(_set_display_mode)
	_settings_row(menu, "v2.settings.display_mode", _display_mode_option)

	_resolution_option = OptionButton.new()
	for resolution: Vector2i in GameSettings.RESOLUTIONS:
		_resolution_option.add_item(GameSettings.resolution_label(resolution))
	P.style_button(_resolution_option, "compact", 18)
	_resolution_option.item_selected.connect(_set_resolution)
	_settings_row(menu, "v2.settings.resolution", _resolution_option)

	_language_option = OptionButton.new()
	for locale: String in L.LOCALES:
		_language_option.add_item(L.NAMES[locale])
	P.style_button(_language_option, "compact", 18)
	var language_font := Fonts.for_locale("zh_TW")
	_language_option.add_theme_font_override("font", language_font)
	_language_option.get_popup().add_theme_font_override("font", language_font)
	_language_option.item_selected.connect(_set_language)
	_settings_row(menu, "v2.settings.language", _language_option)

	_language_error = P.make_label("v2.settings.language_save_error", 17, P.ACCENT_ALERT)
	_language_error.hide()
	menu.add_child(_language_error)

	var scales := OptionButton.new()
	for scale_factor: float in GameSettings.TEXT_SCALES:
		scales.add_item("%.2fx" % scale_factor if scale_factor < 1.0 else "%.1fx" % scale_factor)
	scales.select(GameSettings.TEXT_SCALES.find(GameSettings.text_scale))
	P.style_button(scales, "compact", 18)
	scales.item_selected.connect(_set_text_scale)
	_settings_row(menu, "v2.settings.text_size", scales)

	_add_checkbox(menu, "v2.settings.slower_totality", GameSettings.slower_totality, _set_slower_totality)
	_add_checkbox(menu, "v2.settings.reduced_motion", GameSettings.reduced_motion, _set_reduced_motion)
	_settings_done = _menu_button(menu, "v2.menu.close", _close_settings)


func _settings_row(menu: VBoxContainer, caption: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := P.make_label(caption, 19)
	label.custom_minimum_size.x = 168
	row.add_child(label)
	row.add_child(control)
	menu.add_child(row)


func _add_checkbox(menu: VBoxContainer, caption: String, value: bool, action: Callable) -> void:
	var checkbox := CheckBox.new()
	checkbox.text = caption
	checkbox.button_pressed = value
	P.bind_caption(checkbox, P.serif_font)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		checkbox.add_theme_color_override(state, P.INK)
	GameSettings.track_font(checkbox, 19)
	checkbox.toggled.connect(action)
	menu.add_child(checkbox)


func _set_volume(value: float, bus: String) -> void:
	GameSettings.set_volume(bus, value)


func _set_display_mode(index: int) -> void:
	GameSettings.set_fullscreen(index == 1)


func _set_resolution(index: int) -> void:
	GameSettings.set_resolution(GameSettings.RESOLUTIONS[index])


func _sync_language_option() -> void:
	var saved := GameSettings.language
	_language_option.select(L.LOCALES.find(saved if saved in L.LOCALES else L.current()))


func _set_language(index: int) -> void:
	var previous := GameSettings.language
	GameSettings.language = L.LOCALES[index]
	if GameSettings.save_language() != OK:
		GameSettings.language = previous
		_sync_language_option()
		_language_error.show()
		return

	_language_error.hide()
	L.apply(GameSettings.language)
	P.refresh_captions(_stage)
	_dialogue.refresh_captions()
	P.refresh_captions(_pause)
	P.refresh_captions(_settings)
	P.refresh_captions(_notes)
	_display_mode_option.set_item_text(0, L.t("v2.settings.windowed"))
	_display_mode_option.set_item_text(1, L.t("v2.settings.fullscreen"))
	_display_mode_option.add_theme_font_override("font", P.sans_font())
	_display_mode_option.get_popup().add_theme_font_override("font", P.sans_font())


func _set_text_scale(index: int) -> void:
	GameSettings.text_scale = GameSettings.TEXT_SCALES[index]
	GameSettings.refresh_fonts(get_tree())
	GameSettings.save_settings()


func _set_slower_totality(enabled: bool) -> void:
	GameSettings.slower_totality = enabled
	GameSettings.save_settings()


func _set_reduced_motion(enabled: bool) -> void:
	GameSettings.reduced_motion = enabled
	GameSettings.save_settings()


func _journal(center: CenterContainer, heading: String) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size.x = 420
	frame.add_theme_stylebox_override("panel", P.panel_box(P.PAPER, P.BRASS_DARK, 2, 26, 23, 4, 16))
	center.add_child(frame)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 12)
	frame.add_child(menu)
	var title := P.make_label(heading, 30, P.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	menu.add_child(title)
	menu.add_child(P.make_divider())
	return menu


func _menu_button(menu: VBoxContainer, caption: String, action: Callable) -> Button:
	var button := P.make_button(caption, "paper", 19)
	button.pressed.connect(action)
	menu.add_child(button)
	return button
