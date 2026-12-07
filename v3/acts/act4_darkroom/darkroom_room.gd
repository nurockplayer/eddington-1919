extends Node3D


func _ready() -> void:
	$BenchMount/Bench/Rig/Camera3D/OpticalComparison.comparison_measured.connect(
		func(_reference: int, _difference: int, _arcsec: float) -> void: set_process_input(false),
		CONNECT_ONE_SHOT)


func _input(event: InputEvent) -> void:
	# The child bench receives these controls first. Keep Tab and the D-pad from
	# also moving GUI focus into the director's footer during the measurement.
	if (event.is_action("ui_focus_next") or event.is_action("ui_focus_prev")
			or event.is_action("ui_left") or event.is_action("ui_right")
			or event.is_action("ui_up") or event.is_action("ui_down")):
		get_viewport().set_input_as_handled()
