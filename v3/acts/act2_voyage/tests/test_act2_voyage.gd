extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
const SaveState := preload("res://v3/director/scripts/save_state.gd")
const Cabin := preload("../voyage_cabin.gd")
const Hall := preload("res://v3/acts/act5_london/burlington_hall.gd")
const CABIN := "res://v3/acts/act2_voyage/scenes/voyage_cabin.tscn"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_arcsecond_spacing(Cabin.WORDS)
	_check_arcsecond_spacing(Hall.WORDS)
	_check_arcsecond_spacing(Hall.FIGURES)
	var path := "user://voyage_test_%d.cfg" % OS.get_process_id()
	var director := TITLE.instantiate()
	director.save_path = path
	director.fade_seconds = 0.01
	director.card_seconds = 0.01
	root.add_child(director)
	director.state.unlock_act(1)
	director.set_reduced_motion(true)
	await director.enter_act(1)

	var voyage: Node = director.active_scene
	_expect(director.current_act == 1 and director.phase == director.Phase.ACT
		and voyage != null and voyage.scene_file_path == CABIN, "title director loads Act 2")
	_expect(not director.get_node("%PreviewCard").visible, "Act 2 does not show a preview")
	if voyage != null:
		_check_cabin_finishes(voyage)
		_expect(voyage.roll_amplitude == 0.0 and voyage.get_node("Cabin").rotation.z == 0.0,
			"saved reduced motion starts the cabin level")
		director.set_reduced_motion(false)
		await process_frame
		await process_frame
		_expect(voyage.roll_amplitude > 0.0 and voyage.get_node("Cabin").rotation.z != 0.0,
			"turning reduced motion off starts the roll")
		director.set_reduced_motion(true)
		await process_frame
		await process_frame
		_expect(voyage.roll_amplitude == 0.0 and voyage.get_node("Cabin").rotation.z == 0.0,
			"turning reduced motion on levels the cabin")
		_expect(director._act_next.disabled, "Act 3 Continue waits for the comparison")

		var button := voyage.get_node("HUD/Controls/ChartAction") as Button
		var caption := voyage.get_node("HUD/Controls/Caption") as Label
		_press(&"ui_focus_next")
		_press(&"ui_focus_next")
		var chart_focused := root.gui_get_focus_owner() == button
		_expect(chart_focused, "Tab reaches the chart from the director's initial focus")
		if chart_focused:
			_press(&"ui_accept")
		_expect(caption.text == voyage.WORDS[L.current()][1][0] and "0.87″" not in caption.text
			and director.state.unlocked_act == 1,
			"setting the dividers shows why stars near the Sun matter and leaves Act 3 locked")
		var sun := Vector3(-0.1136, 0.947, -0.0348)
		var ald := Vector3(-0.2282, 0.947, 0.2243)
		var limb_contact: Vector3 = voyage._legs[0].transform * (Vector3.DOWN * 0.5)
		var star_contact: Vector3 = voyage._legs[1].transform * (Vector3.DOWN * 0.5)
		_expect(absf(limb_contact.distance_to(sun) - 0.0131) < 0.001
			and absf(limb_contact.y - sun.y) < 0.001, "one divider point touches the eclipse Sun's limb")
		_expect(star_contact.distance_to(ald) < 0.001, "the other divider point touches Aldebaran")
		var chart_children: int = voyage.get_node("Cabin").get_child_count()
		if chart_focused:
			_press(&"ui_accept")
		_expect((voyage._legs[0].transform * (Vector3.DOWN * 0.5)).is_equal_approx(limb_contact)
			and (voyage._legs[1].transform * (Vector3.DOWN * 0.5)).is_equal_approx(star_contact)
			and voyage.get_node("Cabin").get_child_count() == chart_children,
			"comparing the predictions leaves the divider span and chart marks unchanged")
		_expect(director.state.unlocked_act == 2 and not director._act_next.disabled,
			"finishing the comparison with the keyboard unlocks and offers Act 3")
		_expect(SaveState.new(path).unlocked_act == 2, "a fresh save reader sees Act 3 unlocked")

		for locale: String in SaveState.LOCALES:
			director.set_locale(locale)
			await process_frame
			await process_frame
			var scientist: String = {"en": "Einstein", "ja": "アインシュタイン",
				"zh_TW": "愛因斯坦", "ko": "아인슈타인"}[locale]
			_expect(scientist in caption.text and "0.87″" in caption.text and "1.75″" in caption.text,
				"comparison caption includes both predictions in " + locale)
		for index in range(3):
			if root.gui_get_focus_owner() == director._act_title:
				break
			_press(&"ui_focus_next")
		var title_focused: bool = root.gui_get_focus_owner() == director._act_title
		if title_focused:
			_press(&"ui_accept")
			while director.phase == director.Phase.INTERLUDE:
				await process_frame
		_expect(title_focused and director.phase == director.Phase.TITLE, "keyboard returns to title from Act 2")

	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")
	print("Act 2 voyage: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_arcsecond_spacing(value: Variant) -> void:
	if value is Dictionary:
		for child: Variant in value.values():
			_check_arcsecond_spacing(child)
	elif value is Array:
		for child: Variant in value:
			_check_arcsecond_spacing(child)
	elif value is String and "″" in value:
		_expect(" ″" not in value, "arcsecond sign hugs its number in: " + value)
		var adjacent := RegEx.new()
		adjacent.compile("″(?:[\\p{Nd}±]|(?=\\p{L})\\p{Latin})")
		_expect(not adjacent.search(value), "arcsecond sign has spacing before a Latin letter, digit or ± in: " + value)


func _check_cabin_finishes(voyage: Node) -> void:
	var fittings := voyage.get_node("Cabin/Fittings")
	var glass := fittings.get_node_or_null("GlassBulb") as MeshInstance3D
	var filament := fittings.get_node("Filament") as MeshInstance3D
	_expect(glass != null and glass.mesh != filament.mesh
		and glass.get_active_material(0) != filament.get_active_material(0)
		and glass.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"the glass envelope is a separate, non-shadowing mesh around the emissive filament")
	var sole := fittings.get_node_or_null("Sole") as MeshInstance3D
	var deck := fittings.get_node("Deck") as MeshInstance3D
	_expect(sole != null and sole.get_active_material(0) != deck.get_active_material(0),
		"the cabin boards use a separate reflective finish from the moonlit deck")
	var legs_cast_shadows := false
	for leg: Node3D in voyage._legs:
		for mesh: MeshInstance3D in leg.find_children("*", "MeshInstance3D", true, false):
			legs_cast_shadows = legs_cast_shadows or mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_expect(not legs_cast_shadows, "the thin divider points do not seed speckle in the area-light shadow")
	var chart := fittings.get_node_or_null("ChartPaper") as MeshInstance3D
	_expect(chart != null and chart.get_active_material(0).disable_receive_shadows,
		"the chart paper does not receive the detached hand shadow")
	var rivets := fittings.get_node_or_null("SideRivets") as MeshInstance3D
	_expect(rivets != null and rivets.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and fittings.get_node("CreamSteel").cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"the side rail bolt heads do not cast stipple and the rest of the steel still casts shadows")


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + description)
