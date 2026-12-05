class_name OverlayCoordinator
extends Node
## Place after the act input nodes in the viewport so the coordinator sees
## modal hotkeys first. The director supplies the active act's input gate.

enum Overlay { NONE, JOURNAL, SETTINGS, MEDALS }

signal overlay_changed(active: Overlay)

var _active := Overlay.NONE
var _journal: Node
var _settings_case: Node
var _pause_act_input: Callable
var _act_focus: Control
var _has_medals := false
var _hub_shortcut: Callable


func _ready() -> void:
	set_process_input(_journal != null)


## Both overlays handle their own pointer and navigation input in _input.
## The coordinator owns J and Esc. The journal reports cover opens via is_open.
func configure(journal: Node, settings_case: Node, pause_act_input: Callable, has_medals := false,
		hub_shortcut := Callable()) -> void:
	_journal = journal
	_settings_case = settings_case
	_pause_act_input = pause_act_input
	_has_medals = has_medals
	_hub_shortcut = hub_shortcut
	_journal.set_process_input(false)
	_settings_case.set_process_input(false)
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and _hub_shortcut.is_valid() \
			and _hub_shortcut.call(event, _active != Overlay.NONE):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event.keycode in [KEY_J, KEY_ESCAPE]
			or (_has_medals and event.keycode == KEY_M)):
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			var targets := {KEY_J: Overlay.JOURNAL, KEY_ESCAPE: Overlay.SETTINGS, KEY_M: Overlay.MEDALS}
			var target: Overlay = targets[event.keycode]
			_show(Overlay.NONE if target == _active else target)
	elif _active != Overlay.NONE:
		if _active == Overlay.JOURNAL:
			_journal.call(&"_input", event)
		elif _active == Overlay.SETTINGS:
			_settings_case.call(&"_input", event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_journal.call(&"_input", event)
		if _journal.get(&"is_open"):
			_show(Overlay.JOURNAL)


func close_overlay() -> void:
	_show(Overlay.NONE)


func _show(target: Overlay) -> void:
	if target == _active:
		return
	match _active:
		Overlay.NONE:
			_act_focus = get_viewport().gui_get_focus_owner()
			if _act_focus:
				_act_focus.release_focus()
			_pause_act_input.call(true)
		Overlay.JOURNAL:
			_journal.call(&"close_journal")
		Overlay.SETTINGS:
			_settings_case.call(&"close_case")
	_active = target
	match _active:
		Overlay.NONE:
			_pause_act_input.call(false)
			if is_instance_valid(_act_focus) and _act_focus.is_visible_in_tree():
				_act_focus.grab_focus()
			_act_focus = null
		Overlay.JOURNAL:
			_journal.call(&"open_journal")
		Overlay.SETTINGS:
			_settings_case.call(&"open_case")
	overlay_changed.emit(_active)
