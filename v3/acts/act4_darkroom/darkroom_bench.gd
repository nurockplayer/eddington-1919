extends "res://slice3d/scripts/bench_flow.gd"

@onready var _bench_focus: Control = $"../../BenchFocus"


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		super._input(event)
		return
	if not _bench_focus.has_focus() or event.is_action("ui_focus_prev", true):
		return

	super._input(event)
	# Forward Tab and drum arrows control the bench. Shift+Tab and the
	# keyboard's vertical arrows can move focus back to the director.
	if (event is InputEventKey and event.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT]
			or event is InputEventJoypadButton and event.button_index in [
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]):
		get_viewport().set_input_as_handled()
