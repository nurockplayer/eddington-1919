extends Node3D

const HALF_WIDTH := 0.172
const HALF_DEPTH := 0.120
const BLOCK_BOTTOM := 0.0045
const WET := 0.16
const MATTE := 0.82
## The measured plate is plate W, as Act V names it; CJK entries use the locale's serif.
const ENTRY := {
	"en": ["Plate W · Star A", "Outward shift %.2f″", "At the Sun’s limb %.2f″"],
	"ja": ["乾板W · 星A", "外向きのずれ %.2f″", "太陽の縁で %.2f″"],
	"zh": ["底片 W · 星 A", "向外偏移 %.2f″", "換算至太陽邊緣 %.2f″"],
	"ko": ["건판 W · 별 A", "바깥쪽 이동 %.2f″", "태양 가장자리에서 %.2f″"],
}
const SERIFS := {
	"ja": preload("res://assets/fonts/NotoSerifJP-Game.otf"),
	"zh": preload("res://assets/fonts/NotoSerifTC-Game.otf"),
	"ko": preload("res://assets/fonts/NotoSerifKR-Game.otf"),
}
const CJK_ENTRY_SIZE := 48

@export var page_faces: ShaderMaterial
@export var page_edges: ShaderMaterial
@onready var page_mask: SubViewport = $PageMask
@onready var layout = $PageMask/Layout

var _inking: Tween


func _ready() -> void:
	page_faces.set_shader_parameter("lettering", page_mask.get_texture())
	$Leaves.mesh = _folded_pages()


## Both payload values are in arcseconds. Each call inks the plate W slot.
func write_reading(payload: Dictionary) -> Tween:
	if _inking:
		_inking.kill()
	var language := TranslationServer.get_locale().get_slice("_", 0)
	var words: Array = ENTRY.get(language, ENTRY.en)
	layout.entry = PackedStringArray([
		words[0],
		words[1] % payload["local_arcsec"],
		words[2] % payload["limb_arcsec"],
	])
	layout.entry_font = SERIFS.get(language, layout.HAND)
	layout.entry_size = CJK_ENTRY_SIZE if SERIFS.has(language) else layout.ENTRY_SIZE
	layout.queue_redraw()
	page_mask.render_target_update_mode = SubViewport.UPDATE_ONCE
	page_faces.set_shader_parameter("ink_reveal", 0.0)
	page_faces.set_shader_parameter("ink_roughness", WET)
	_inking = create_tween().set_parallel()
	_inking.tween_property(page_faces, "shader_parameter/ink_reveal", 1.0, 0.58)
	_inking.tween_property(page_faces, "shader_parameter/ink_roughness", MATTE, 1.0)
	return _inking


func _folded_pages() -> ArrayMesh:
	var faces := SurfaceTool.new()
	var edges := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	edges.begin(Mesh.PRIMITIVE_TRIANGLES)
	faces.set_material(page_faces)
	edges.set_material(page_edges)
	edges.set_smooth_group(-1)
	for side: float in [-1.0, 1.0]:
		var x_min := -HALF_WIDTH if side < 0.0 else 0.001
		var x_max := -0.001 if side < 0.0 else HALF_WIDTH
		for i in range(24):
			var x0 := lerpf(x_min, x_max, i / 24.0)
			var x1 := lerpf(x_min, x_max, (i + 1) / 24.0)
			var a := _page_point(x0, -1.0)
			var b := _page_point(x1, -1.0)
			var c := _page_point(x1, 1.0)
			var d := _page_point(x0, 1.0)
			_quad(faces, a, b, c, d)
			_quad(edges, b, a, _foot(a), _foot(b))
			_quad(edges, d, c, _foot(c), _foot(d))
		var left := _page_point(x_min, -1.0)
		var right := _page_point(x_max, 1.0)
		var near_left := _page_point(x_min, 1.0)
		var far_right := _page_point(x_max, -1.0)
		_quad(edges, left, near_left, _foot(near_left), _foot(left))
		_quad(edges, right, far_right, _foot(far_right), _foot(right))

	faces.generate_normals()
	edges.generate_normals()
	return edges.commit(faces.commit())


func _page_point(x: float, depth_sign: float) -> Vector3:
	var t := absf(x) / HALF_WIDTH
	var h := lerpf(0.020, 0.015 if x > 0.0 else 0.019, t)
	h += 0.007 * sin(PI * sqrt(t)) - 0.012 * exp(-24.0 * t)
	var corner := 0.002 * smoothstep(0.97, 1.0, t)
	return Vector3(x, h, depth_sign * (HALF_DEPTH - corner))


func _foot(top: Vector3) -> Vector3:
	return Vector3(top.x, BLOCK_BOTTOM, top.z)


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a, b, c, a, c, d]:
		surface.set_uv(Vector2(point.x / (2.0 * HALF_WIDTH), point.z / (2.0 * HALF_DEPTH))
			+ Vector2(0.5, 0.5))
		surface.add_vertex(point)
