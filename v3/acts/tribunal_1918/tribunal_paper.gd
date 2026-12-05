extends Node3D
## A sheet of card with movable, world-space printing.

const INK := Color("#221a15")
const CRIMSON := Color("#891d33")
const SERIF := ["Georgia", "Liberation Serif", "Noto Serif"]
var size: Vector2


func build(dimensions: Vector2, tint: Color) -> void:
	size = dimensions
	var card := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, 0.0016, size.y)
	card.mesh = mesh
	var stock := StandardMaterial3D.new()
	stock.albedo_color = tint
	stock.roughness = 0.93
	stock.emission_enabled = true
	stock.emission = tint
	stock.emission_energy_multiplier = 0.22
	card.material_override = stock
	add_child(card)


static func print_on(surface: Node3D, words: String, at: Vector3, scale_px: float,
		color := INK, size_px := 48) -> Label3D:
	var print_line := Label3D.new()
	var type := SystemFont.new()
	type.font_names = PackedStringArray(SERIF)
	print_line.font = type
	print_line.font_size = size_px
	print_line.pixel_size = scale_px
	print_line.modulate = color
	print_line.outline_size = 0
	print_line.line_spacing = 1
	print_line.text = words
	print_line.position = at
	print_line.rotation.x = -PI / 2
	surface.add_child(print_line)
	return print_line


func print_text(words: String, z: float, scale_px: float, color := INK) -> Label3D:
	var line := print_on(self, words, Vector3(0, 0.0011, z), scale_px, color)
	var width := line.font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT,
		-1, line.font_size).x
	line.pixel_size = minf(scale_px, size.x * 0.92 / width)
	return line


func rule(z: float, color: Color, width: float) -> void:
	var line := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, 0.00015, 0.00075)
	line.mesh = mesh
	var ink := StandardMaterial3D.new()
	ink.albedo_color = color
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.material_override = ink
	line.position = Vector3(0, 0.001, z)
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)


func hit(camera: Camera3D, pointer: Vector2) -> bool:
	var plane := Plane(global_basis.y, global_position)
	var point: Variant = plane.intersects_ray(camera.project_ray_origin(pointer),
		camera.project_ray_normal(pointer))
	if point == null:
		return false
	var local := to_local(point)
	return Rect2(-size * 0.5, size).has_point(Vector2(local.x, local.z))
