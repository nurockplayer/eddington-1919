extends SceneTree

const LIB := "res://v3/shaders/lib/"
const SHOWCASE := "res://v3/shaders/scenes/shader_showcase.tscn"
const RENDERER_BINDINGS := {
	"rain_glass_refraction": "uniform sampler2D screen_image : hint_screen_texture",
	"volumetric_dust_shaft": "uniform sampler2D scene_depth : hint_depth_texture",
}
const CONTRACTS := {
	"einstein_lensing": {
		"limb_deflection_arcsec": [0.0, 0.87, 1.75],
		"solar_radius_arcsec": [900.0, 948.0, 1000.0],
		"field_size_arcsec": [Vector2(2800, 2800), Vector2(10200, 8400)],
		"star_field": [TYPE_OBJECT],
		"photographic_negative": [false, true],
	},
	"rain_glass_refraction": {
		"animation_seconds": [0.0, 2.5],
		"frozen_seconds": [0.0, 2.5],
		"reduced_motion": [false, true],
		"refraction_pixels": [0.0, 2.8, 6.0],
		"condensation": [0.0, 0.5, 1.0],
	},
	"volumetric_dust_shaft": {
		"source_position": [Vector3(0, 2, 0)],
		"stop_position": [Vector3(1, 0, 0)],
		"source_radius": [0.02, 0.65],
		"stop_radius": [0.08, 1.2],
		"light_color": [Color(1, 0.7, 0.4), Color(0.6, 0.75, 1)],
		"scattering": [0.0, 0.08, 0.2],
		"animation_seconds": [0.0, 3.5],
		"frozen_seconds": [0.0, 3.5],
		"reduced_motion": [false, true],
	},
	"period_three_metal": {
		"metal_preset": [0, 1, 2],
		"finish_map": [TYPE_OBJECT],
	},
	"ink_wet_dry": {
		"stroke_map": [TYPE_OBJECT],
		"animation_seconds": [0.0, 3.5],
		"frozen_seconds": [0.0, 4.2, 13.0],
		"writing_seconds": [0.1, 3.2, 10.0],
		"dry_seconds": [0.1, 1.0, 3.0],
		"reduced_motion": [false, true],
	},
}

class EngineErrors extends Logger:
	var messages: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			messages.append("%s:%d %s %s" % [file, line, code, rationale])


var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var errors := EngineErrors.new()
	OS.add_logger(errors)
	for shader_name: String in CONTRACTS:
		_check_shader(shader_name, CONTRACTS[shader_name])
	_check_showcase()
	OS.remove_logger(errors)
	_check(errors.messages.is_empty(), "Godot emitted zero errors: %s" % str(errors.messages))
	print("Cinematic shaders: %d passed, %d failed" % [_passed, _failed])
	quit(int(_failed > 0))


func _check_shader(shader_name: String, contract: Dictionary) -> void:
	var path := LIB + shader_name + ".gdshader"
	if not _check(FileAccess.file_exists(path), "%s exists" % path):
		return
	var shader := load(path) as Shader
	if not _check(shader != null and shader.get_mode() == Shader.MODE_SPATIAL,
			"%s loads as a spatial shader" % shader_name):
		return
	# Dummy RenderingServer compiles the Godot shader language when shader code is set.
	# Uniform reflection proves the compiler produced a usable parameter list.
	var types := {}
	for uniform in shader.get_shader_uniform_list():
		types[uniform.name] = uniform.type
	# Screen and depth textures are bound by the renderer and omitted from material parameters.
	if RENDERER_BINDINGS.has(shader_name):
		_check(shader.code.contains(RENDERER_BINDINGS[shader_name]),
			"%s declares its renderer-bound sampler" % shader_name)
	var material := ShaderMaterial.new()
	material.shader = shader
	for parameter: String in contract:
		var values: Array = contract[parameter]
		var expected_type := TYPE_OBJECT if values == [TYPE_OBJECT] else typeof(values[0])
		if not _check(types.get(parameter) == expected_type,
				"%s reflects %s as %s" % [shader_name, parameter, type_string(expected_type)]):
			continue
		if expected_type == TYPE_OBJECT:
			var image := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
			values = [ImageTexture.create_from_image(image)]
		for value: Variant in values:
			material.set_shader_parameter(parameter, value)
			_check(material.get_shader_parameter(parameter) == value,
				"%s accepts %s = %s" % [shader_name, parameter, str(value)])


func _check_showcase() -> void:
	if not _check(FileAccess.file_exists(SHOWCASE), "showcase scene exists"):
		return
	var gallery = (load(SHOWCASE) as PackedScene).instantiate()
	root.add_child(gallery)
	gallery.set_process(false)
	_check(gallery.get_viewport().get_camera_3d() != null, "showcase has an active 3D camera")
	for index in range(5):
		_press(gallery, KEY_1 + index)
		for exhibit in range(5):
			_check(gallery.exhibits[exhibit].visible == (exhibit == index),
				"key %d selects exhibit %d exclusively" % [index + 1, index + 1])
	_press(gallery, KEY_3)
	var source: Vector3 = gallery.shaft.get_shader_parameter("source_position")
	_press(gallery, KEY_3)
	_check(gallery.shaft.get_shader_parameter("source_position") != source,
		"reselecting exhibit 3 changes the physical source")
	_press(gallery, KEY_1)
	_press(gallery, KEY_L)
	_check(is_equal_approx(gallery.lens.get_shader_parameter("limb_deflection_arcsec"), 0.87),
		"L selects the Newtonian deflection")
	_press(gallery, KEY_L)
	_check(is_equal_approx(gallery.lens.get_shader_parameter("limb_deflection_arcsec"), 1.75),
		"L selects the Einstein deflection")

	gallery.advance_animation(0.625)
	var animated: Array[ShaderMaterial] = [gallery.rain, gallery.shaft, gallery.ink]
	_press(gallery, KEY_R)
	var frozen: Array[float] = []
	for material in animated:
		frozen.append(material.get_shader_parameter("animation_seconds"))
		_check(material.get_shader_parameter("reduced_motion") == true,
			"R sets reduced motion on %s" % material.shader.resource_path.get_file())
		_check(material.get_shader_parameter("frozen_seconds") == frozen.back(),
			"R captures the current phase of %s" % material.shader.resource_path.get_file())
	for delta in [0.25, 0.75, 2.0]:
		gallery.advance_animation(delta)
	for index in animated.size():
		_check(animated[index].get_shader_parameter("animation_seconds") == frozen[index],
			"reduced motion freezes %s exactly" % animated[index].shader.resource_path.get_file())
	_press(gallery, KEY_R)
	gallery.advance_animation(0.25)
	for index in animated.size():
		_check(animated[index].get_shader_parameter("reduced_motion") == false
			and is_equal_approx(animated[index].get_shader_parameter("animation_seconds"),
				frozen[index] + 0.25),
			"motion resumes on %s" % animated[index].shader.resource_path.get_file())
	gallery.free()


func _press(gallery: Node3D, key: int) -> void:
	var event := InputEventKey.new()
	event.keycode = key as Key
	event.pressed = true
	gallery._unhandled_key_input(event)


func _check(ok: bool, description: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL %s" % description)
	return ok
