extends Node2D
## One person in the Sundy camp. Switches between poses: "work", "still",
## "look" (looking up) and "cheer" (third-contact reaction). Draws a simple
## engraved placeholder silhouette until the figure sheet lands; when the config
## gives textures for a pose, a Sprite2D shows that texture instead.

const POSES := ["work", "still", "look", "cheer", "kneel", "relief"]

var id := ""
var display_name := ""
var pose := "work"
var height_px := 120.0
var base_y := 0.0
var react_pose := "cheer"
var ink := Color(0.30, 0.205, 0.125)
var paper := Color(0.925, 0.875, 0.775)
var _textures := {}
var _kneel_scale := 1.0
var _sprite: Sprite2D
var _pending_pose := ""
var _pending_left := 0.0
var _material: ShaderMaterial


## `p_height` = figure height in layer pixels; `material` = a ShaderMaterial
## of the shared layer shader, so the figure takes the same ink/paper.
func setup(entry: Dictionary, p_height: float, material: ShaderMaterial = null) -> void:
	id = entry.id
	react_pose = entry.get("b5", "cheer")
	display_name = entry.name
	height_px = p_height
	_kneel_scale = entry.get("kneel_scale", 1.0)
	for key: String in entry.get("textures", {}):
		var path: String = entry.textures[key]
		if path != "" and ResourceLoader.exists(path):
			_textures[key] = load(path)
	if not _textures.is_empty():
		_sprite = Sprite2D.new()
		_sprite.centered = false
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_material = material
		_sprite.material = material
		add_child(_sprite)
	_apply()


## Local darkness at the figure's feet (0 day .. 1 totality).
func set_light(dark: float, hatch_pitch: float, rim_light: float) -> void:
	if _material:
		_material.set_shader_parameter("eclipse_t", dark)
		_material.set_shader_parameter("hatch_pitch", hatch_pitch)
		_material.set_shader_parameter("rim_light", rim_light)


func set_pose(p_pose: String, delay := 0.0) -> void:
	if delay > 0.0:
		_pending_pose = p_pose
		_pending_left = delay
		return
	_pending_pose = ""
	if pose == p_pose:
		return
	pose = p_pose
	_apply()


## Advanced by the scene clock so pose timing is deterministic in tests.
func step(dt: float) -> void:
	if _pending_pose == "":
		return
	_pending_left -= dt
	if _pending_left <= 0.0:
		var next := _pending_pose
		_pending_pose = ""
		pose = next
		_apply()


func set_tone(p_ink: Color, p_paper: Color) -> void:
	if p_ink.is_equal_approx(ink) and p_paper.is_equal_approx(paper):
		return
	ink = p_ink
	paper = p_paper
	queue_redraw()


const FALLBACK := {"work": "look", "look": "work", "still": "look", "cheer": "look",
	"kneel": "look", "relief": "work"}


func _apply() -> void:
	if _sprite:
		var key := pose if pose != "still" else "look"
		var exact := _textures.has(key)
		if not exact:
			key = FALLBACK.get(pose, "look")
		var tex: Texture2D = _textures.get(key, _textures.values()[0])
		var ref: Texture2D = _textures.get("look", _textures.values()[0])
		# Keep the same ground anchor when the pose changes.
		var s := height_px / float(ref.get_height())
		if key == "kneel":
			s *= _kneel_scale
		_sprite.texture = tex
		_sprite.scale = Vector2(s, s)
		_sprite.position = Vector2(-tex.get_width() * s * 0.5, -tex.get_height() * s)
		# Placeholder poses for missing sheet cells: lean in to work, hop to cheer.
		rotation = 0.0
		position.y = base_y
		if not exact and pose == "work":
			rotation = 0.16
		elif not exact and pose == "cheer":
			rotation = -0.06
			position.y = base_y - height_px * 0.03
	queue_redraw()


# Self-made placeholder: an ink silhouette with a paper rim, hatched body.
func _draw() -> void:
	if _sprite:
		return
	var h := height_px
	var head_r := h * 0.085
	var hip := Vector2(0, -h * 0.47)
	var neck := Vector2(0, -h * 0.80)
	var head := neck + Vector2(0, -head_r * 1.15)
	var arm_l := PackedVector2Array()
	var arm_r := PackedVector2Array()
	var shoulder := neck + Vector2(0, h * 0.04)
	match pose:
		"work":
			neck += Vector2(h * 0.06, h * 0.03)
			head = neck + Vector2(h * 0.07, -head_r * 0.8)
			arm_l = PackedVector2Array([shoulder, shoulder + Vector2(h * 0.16, h * 0.12), shoulder + Vector2(h * 0.27, h * 0.10)])
			arm_r = PackedVector2Array([shoulder, shoulder + Vector2(h * 0.10, h * 0.20), shoulder + Vector2(h * 0.22, h * 0.16)])
		"still", "kneel", "relief":
			arm_l = PackedVector2Array([shoulder, shoulder + Vector2(-h * 0.07, h * 0.18), shoulder + Vector2(-h * 0.06, h * 0.33)])
			arm_r = PackedVector2Array([shoulder, shoulder + Vector2(h * 0.07, h * 0.18), shoulder + Vector2(h * 0.06, h * 0.33)])
		"look":
			head = neck + Vector2(-h * 0.035, -head_r * 1.0)
			arm_l = PackedVector2Array([shoulder, shoulder + Vector2(-h * 0.07, h * 0.17), shoulder + Vector2(-h * 0.05, h * 0.31)])
			arm_r = PackedVector2Array([shoulder, shoulder + Vector2(h * 0.10, -h * 0.05), shoulder + Vector2(h * 0.03, -h * 0.13)])
		"cheer":
			arm_l = PackedVector2Array([shoulder, shoulder + Vector2(-h * 0.12, -h * 0.12), shoulder + Vector2(-h * 0.16, -h * 0.26)])
			arm_r = PackedVector2Array([shoulder, shoulder + Vector2(h * 0.12, -h * 0.12), shoulder + Vector2(h * 0.17, -h * 0.25)])
	var w := h * 0.11
	var body := PackedVector2Array([
		neck + Vector2(-w, h * 0.03), neck + Vector2(w, h * 0.03),
		hip + Vector2(w * 1.15, 0), Vector2(w * 0.9, -h * 0.02), Vector2(w * 0.2, -h * 0.02),
		hip + Vector2(0, h * 0.08), Vector2(-w * 0.2, -h * 0.02), Vector2(-w * 0.9, -h * 0.02),
		hip + Vector2(-w * 1.15, 0),
	])
	draw_colored_polygon(body, ink)
	draw_polyline(body + PackedVector2Array([body[0]]), paper.lerp(ink, 0.25), 1.2, true)
	for y in range(int(-h * 0.76), int(-h * 0.05), 5):
		draw_line(Vector2(-w * 0.8, y), Vector2(w * 0.8, y + 2), paper.lerp(ink, 0.55), 1.0, true)
	draw_polyline(arm_l, ink, h * 0.05, true)
	draw_polyline(arm_r, ink, h * 0.05, true)
	draw_circle(head, head_r, ink, true, -1.0, true)
	draw_arc(head, head_r, 0.0, TAU, 20, paper.lerp(ink, 0.25), 1.2, true)
	if pose == "look":
		# Raised face: a paper sliver where the light catches the chin.
		draw_arc(head, head_r * 0.8, -0.4, 0.9, 8, paper, 1.4, true)
	draw_line(Vector2(-h * 0.14, 0), Vector2(h * 0.14, 0), ink, 1.5, true)
