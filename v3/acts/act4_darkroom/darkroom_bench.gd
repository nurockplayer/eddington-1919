extends "res://slice3d/scripts/bench_flow.gd"

@onready var _bench_focus: Control = $"../../BenchFocus"


func _ready() -> void:
	super._ready()
	# Plate W opens resting on the light box. The original pickup, reseat and
	# measuring sequence then operates on this same piece of glass.
	_plate.reparent(_stage, false)
	_plate.transform = Transform3D.IDENTITY
	_plate.set_backlit(true)
	_finishes[_plate_pick].set_shader_parameter("glass_edge_light_x", _plate.global_position.x - 0.047)
	_opal.set_shader_parameter("lit", true)
	$PlateBox.hide()

	# The inherited rig exchanges two representations of the desk lamp on the
	# optical pull. The slice's fill lights contribute no energy in this room.
	$Bounce.light_energy = 0.0
	$ComparatorBounce.light_energy = 0.0
	$PlateBox/BenchBounce.light_energy = 0.0
	$Lamp/EnamelFill.light_energy = 0.0
	$Lamp/Shade/Key.spot_range = 1.03
	var liner := $Lamp/Shade/OpalLiner as MeshInstance3D
	var liner_finish := liner.material_override.duplicate() as ShaderMaterial
	liner_finish.set_shader_parameter("emission_scale", 0.31)
	liner.material_override = liner_finish
	var bulb := $Lamp/Shade/Bulb as MeshInstance3D
	var bulb_finish := bulb.mesh.material.duplicate() as ShaderMaterial
	bulb_finish.set_shader_parameter("emission_scale", 0.06)
	bulb.material_override = bulb_finish

	var underlight := SpotLight3D.new()
	underlight.name = "LightBoxSpill"
	underlight.position = Vector3(0.0, 0.004, 0.0)
	underlight.rotation_degrees.x = 90.0
	underlight.light_color = Color(0.86, 0.93, 1.0)
	underlight.light_energy = 0.025
	underlight.spot_range = 0.18
	underlight.spot_angle = 70.0
	_stage.add_child(underlight)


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
