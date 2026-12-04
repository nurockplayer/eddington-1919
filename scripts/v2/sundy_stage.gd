extends ColorRect
## Sundy renderer ported from v3/sundy (PR #827). The station supplies the clock
## and owns the desk, player actions and handoff.

const LayerShader := preload("res://shaders/v3/sundy_layer.gdshader")
const SkyShader := preload("res://shaders/v3/sundy_sky.gdshader")
const DESIGN_H := 900.0
const UMBRA_R := Vector2(2.4, 1.5)
const UMBRA_SOFT := 0.30
const HORIZON_UV := 0.55
const GROUND_UV := 0.68
const FLECK_RECT := Vector4(0.21, 0.70, 0.42, 0.10)
const SUN_SCREEN := Vector2(0.64, 0.17)
const WORK_AT := Vector2(-0.16, 0.05)
const CONTACT_AT := Vector2(-0.10, 0.03)
const LAYERS := [
	{"texture": preload("res://assets/art/v3/sundy_far_hd.png"), "parallax": 0.85},
	{"texture": preload("res://assets/art/v3/sundy_mid_hd.png"), "parallax": 1.0},
	{"texture": preload("res://assets/art/v3/sundy_near_hd.png"), "parallax": 1.35},
]
const FIGURES := [
	{"at": Vector2(0.155, 0.83), "height": 0.30, "textures": {
		"work": preload("res://assets/art/v3/neon/eddington_working.png"), "look": preload("res://assets/art/v3/neon/eddington_looking_up.png")}},
	{"at": Vector2(0.335, 0.80), "height": 0.29, "textures": {
		"work": preload("res://assets/art/v3/neon/cottingham_working.png"), "look": preload("res://assets/art/v3/neon/cottingham_looking_up.png")}},
	{"at": Vector2(0.575, 0.745), "height": 0.215, "textures": {
		"look": preload("res://assets/art/v3/neon/worker_straw_looking_up.png"),
		"cheer": preload("res://assets/art/v3/neon/worker_straw_cheering.png")}},
	{"at": Vector2(0.655, 0.725), "height": 0.19, "kneel_scale": 81.0 / 106.0, "textures": {
		"look": preload("res://assets/art/v3/neon/worker_woman_looking_up.png"),
		"cheer": preload("res://assets/art/v3/neon/worker_woman_cheering.png"), "kneel": preload("res://assets/art/v3/neon/worker_woman_kneeling.png")}},
	{"at": Vector2(0.735, 0.735), "height": 0.195, "textures": {
		"look": preload("res://assets/art/v3/neon/worker_man_looking_up.png"),
		"cheer": preload("res://assets/art/v3/neon/worker_man_cheering.png")}},
]

const REACTIONS := ["work", "look", "cheer", "kneel", "cheer"]
const REACTION_TIMES := [0.15, 0.30, 0.45, 0.60, 0.80]

var sky_material := ShaderMaterial.new()
var _layers: Array[Sprite2D] = []
var _figures: Array[Sprite2D] = []
var _circling: Array[GPUParticles2D] = []
var _burst: Array[GPUParticles2D] = []
var _look := 0.0
var _contact := -1.0
var _eclipse := 0.0
var _cloud_time := 0.0
var _beads := 0.0
var _reduced_motion := false
var _sun_px := Vector2.ZERO
var _sun_radius_px := 0.0
var _camera_at := WORK_AT
var _camera_zoom := 1.12


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	sky_material.shader = SkyShader
	material = sky_material
	for i in LAYERS.size():
		var sprite := Sprite2D.new()
		sprite.texture = LAYERS[i].texture
		sprite.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var mat := ShaderMaterial.new()
		mat.shader = LayerShader
		mat.set_shader_parameter("layer_aspect", float(sprite.texture.get_width()) / sprite.texture.get_height())
		mat.set_shader_parameter("hatch_pitch", 5.0 / (DESIGN_H / sprite.texture.get_height() * 1.2 * 1.08))
		mat.set_shader_parameter("horizon_y", HORIZON_UV)
		mat.set_shader_parameter("ground_y", GROUND_UV)
		mat.set_shader_parameter("fleck_rect", FLECK_RECT)
		if i == 1:
			mat.set_shader_parameter("replace_ground", true)
			mat.set_shader_parameter("clean_ground", LAYERS[0].texture)
		sprite.material = mat
		add_child(sprite)
		_layers.append(sprite)
	_build_figures()
	_build_birds()
	resized.connect(_render)
	_render()


func set_weather(sim, reduced_motion: bool) -> void:
	_reduced_motion = reduced_motion
	sky_material.set_shader_parameter("cloud_tex", ImageTexture.create_from_image(sim.cloud_img))
	sky_material.set_shader_parameter("contact_cloud_tex", ImageTexture.create_from_image(sim.contact_cloud_img))
	sky_material.set_shader_parameter("sun_uv", sim.sun_uv)
	sky_material.set_shader_parameter("wind", sim.wind)
	sky_material.set_shader_parameter("middle_seam_time", sim.middle_seam_time)
	sky_material.set_shader_parameter("star_pos", sim.star_offsets)


func set_eclipse(amount: float) -> void:
	_eclipse = amount
	if amount == 1.0:
		for bird in _circling:
			bird.emitting = false
	_render()


func set_clock(t: float, until_c3: float = INF) -> void:
	_cloud_time = t
	_beads = 1.0 - smoothstep(0.0, 1.25, until_c3)
	sky_material.set_shader_parameter("cloud_time", t)
	sky_material.set_shader_parameter("returning", float(t >= 0.0))
	sky_material.set_shader_parameter("beads", _beads)


func set_look(up: bool, delta: float) -> void:
	var next := move_toward(_look, float(up), delta / 0.6)
	if next != _look:
		_look = next
		_render()


func begin_contact() -> void:
	for bird in _burst:
		bird.restart()
		bird.emitting = true
	set_contact(0.0)


func set_contact(seconds: float) -> void:
	_contact = seconds
	for i in _figures.size():
		if seconds >= REACTION_TIMES[i]:
			_set_pose(i, REACTIONS[i])
	_render()


func _render() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var look := smoothstep(0.0, 1.0, _look)
	var contact := maxf(0.0, _contact)
	var travel := 0.0 if _reduced_motion else smoothstep(0.0, 1.2, contact)
	_camera_at = WORK_AT.lerp(Vector2.ZERO, look).lerp(CONTACT_AT, travel)
	_camera_zoom = lerpf(lerpf(1.12, 1.0, look), 1.1, travel)
	var fit := maxf(1.0, size.y / DESIGN_H)
	var view_zoom := _camera_zoom * fit
	var far_size := _layers[0].texture.get_size()
	var half_width := DESIGN_H * far_size.x / far_size.y * 0.5
	var bounds := Vector2(maxf(0.0, half_width - size.x * 0.5 / view_zoom - 8.0),
		maxf(0.0, DESIGN_H * 0.5 - size.y * 0.5 / view_zoom))
	var centre := (_camera_at * DESIGN_H).clamp(-bounds, bounds)
	var night := _eclipse * (1.0 - smoothstep(0.0, 1.7, contact))
	var daylight := clampf(contact / 10.0, 0.0, 1.0)
	var horizon := _eclipse * (1.0 - smoothstep(0.0, 7.0, contact))
	var bands := smoothstep(0.3, 1.0, contact) * (1.0 - smoothstep(3.5, 5.0, contact))
	var flecks := smoothstep(1.0, 2.5, contact)
	var eclipse_t := 0.42 * _eclipse
	for i in _layers.size():
		var sprite := _layers[i]
		var parallax: float = LAYERS[i].parallax
		var z := (1.0 + (_camera_zoom - 1.0) * parallax) * fit
		sprite.position = size * 0.5 - centre * parallax * z
		sprite.scale = Vector2.ONE * DESIGN_H / sprite.texture.get_height() * z
		var aspect := float(sprite.texture.get_width()) / sprite.texture.get_height()
		var mat: ShaderMaterial = sprite.material
		mat.set_shader_parameter("eclipse_t", eclipse_t)
		mat.set_shader_parameter("west_dim", _eclipse)
		mat.set_shader_parameter("umbra_x", _umbra_x(aspect))
		mat.set_shader_parameter("daylight_return", daylight)
		mat.set_shader_parameter("horizon_glow", horizon if i == 0 else 0.0)
		mat.set_shader_parameter("bands", bands if i != 0 else 0.0)
		mat.set_shader_parameter("band_time", contact)
		mat.set_shader_parameter("flecks", flecks if i == 1 else 0.0)
		mat.set_shader_parameter("fleck_phase", -0.75)
	for i in _figures.size():
		var entry: Dictionary = FIGURES[i]
		var uv: Vector2 = entry.at - Vector2(0.0, entry.height * 0.5)
		var aspect := _layers[1].texture.get_size().aspect()
		var q := Vector2((uv.x - 0.5) * aspect - _umbra_x(aspect), uv.y - 0.4)
		var umbra := 1.0 - smoothstep(1.0 - UMBRA_SOFT, 1.0 + UMBRA_SOFT, (q / UMBRA_R).length())
		var stage := 6.0 * (daylight + 0.8 * daylight * (1.0 - daylight) * (0.5 - uv.x))
		var return_light := (floorf(stage) + smoothstep(0.0, 1.0, fposmod(stage, 1.0))) / 6.0
		var dim := eclipse_t + _eclipse * (1.0 - uv.x) * 0.35
		var mat: ShaderMaterial = _figures[i].material
		mat.set_shader_parameter("eclipse_t", lerpf(dim, 1.0, umbra) * (1.0 - return_light))
		mat.set_shader_parameter("rim_light", horizon)
	var sun := SUN_SCREEN - Vector2(_camera_at.x * 0.04, 0.0)
	_sun_px = sun * size
	_sun_radius_px = size.y * lerpf(lerpf(0.052, 0.078, look), 0.052, travel)
	sky_material.set_shader_parameter("viewport_size", size)
	sky_material.set_shader_parameter("sun_screen", sun)
	sky_material.set_shader_parameter("sun_radius_px", _sun_radius_px)
	sky_material.set_shader_parameter("eclipse_t", eclipse_t)
	sky_material.set_shader_parameter("umbra_x", _umbra_x(size.aspect()))
	sky_material.set_shader_parameter("daylight_return", daylight)
	sky_material.set_shader_parameter("night", night)
	sky_material.set_shader_parameter("contact", lerpf(0.72, 1.0, _eclipse) - 0.15 * smoothstep(0.0, 10.0, contact))
	sky_material.set_shader_parameter("returning", float(_cloud_time >= 0.0))
	sky_material.set_shader_parameter("beads", _beads * (1.0 - smoothstep(0.12, 0.48, contact)))
	sky_material.set_shader_parameter("diamond", smoothstep(0.0, 0.12, contact) * (1.0 - smoothstep(0.95, 1.55, contact)))
	sky_material.set_shader_parameter("bead_growth", clampf((contact - 0.25) / 0.75, 0.0, 1.0))
	sky_material.set_shader_parameter("cloud_time", _cloud_time + contact)
	sky_material.set_shader_parameter("contact_cloud_mix", smoothstep(0.0, 0.12, contact))
	sky_material.set_shader_parameter("horizon_glow", horizon)
	sky_material.set_shader_parameter("horizon_y_px", _layers[0].position.y + (HORIZON_UV - 0.5) * far_size.y * _layers[0].scale.y)


func _umbra_x(aspect: float) -> float:
	return -(aspect * 0.5 + UMBRA_R.x * (1.0 + UMBRA_SOFT) + 0.05) * (1.0 - _eclipse)


func _build_figures() -> void:
	for i in FIGURES.size():
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var mat := ShaderMaterial.new()
		mat.shader = LayerShader
		mat.set_shader_parameter("hatch_pitch", 3.6 * 0.8)
		sprite.material = mat
		_layers[1].add_child(sprite)
		_figures.append(sprite)
		_set_pose(i, "work" if i < 2 else "look")


func _set_pose(i: int, pose: String) -> void:
	var entry: Dictionary = FIGURES[i]
	var sprite := _figures[i]
	var tex: Texture2D = entry.textures[pose]
	if sprite.texture == tex:
		return
	var layer_size := _layers[1].texture.get_size()
	var pose_scale: float = entry.height * layer_size.y / entry.textures.look.get_height()
	if pose == "kneel":
		pose_scale *= entry.kneel_scale
	sprite.texture = tex
	sprite.scale = Vector2.ONE * pose_scale
	sprite.position = (entry.at - Vector2(0.5, 0.5)) * layer_size - tex.get_size() * pose_scale * Vector2(0.5, 1.0)


func _build_birds() -> void:
	var sheet := preload("res://assets/art/v3/sundy_birds.png")
	var cell := float(sheet.get_height())
	var flap := AtlasTexture.new()
	flap.atlas = sheet
	flap.region = Rect2(0, 0, cell * 4.0, cell)
	var anim := CanvasItemMaterial.new()
	anim.particles_animation = true
	anim.particles_anim_h_frames = 4
	anim.particles_anim_v_frames = 1
	anim.particles_anim_loop = true
	var layer_size := _layers[2].texture.get_size()
	for tree in [Vector2(0.06, 0.16), Vector2(0.93, 0.14)]:
		var at: Vector2 = (tree - Vector2(0.5, 0.5)) * layer_size
		var circling := _bird_emitter(flap, anim, at, false)
		_layers[2].add_child(circling)
		_circling.append(circling)
		var burst := _bird_emitter(flap, anim, at + Vector2(0, layer_size.y * 0.08), true)
		_layers[2].add_child(burst)
		_burst.append(burst)


func _bird_emitter(tex: Texture2D, anim: CanvasItemMaterial, at: Vector2, burst: bool) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.texture = tex
	p.material = anim
	p.position = at
	p.local_coords = true
	p.scale = Vector2.ONE * _layers[2].texture.get_height() / DESIGN_H
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.gravity = Vector3.ZERO
	m.anim_speed_min = 10.0
	m.anim_speed_max = 14.0
	if burst:
		p.amount = 18
		p.lifetime = 3.5
		p.one_shot = true
		p.explosiveness = 0.85
		p.emitting = false
		m.emission_sphere_radius = 40.0
		m.direction = Vector3(0, -1, 0)
		m.spread = 55.0
		m.initial_velocity_min = 140.0
		m.initial_velocity_max = 240.0
		m.scale_min = 0.18
		m.scale_max = 0.3
	else:
		p.amount = 9
		p.lifetime = 5.0
		p.emitting = true
		p.preprocess = 5.0
		m.emission_sphere_radius = 70.0
		m.direction = Vector3(1, -0.3, 0)
		m.spread = 180.0
		m.initial_velocity_min = 25.0
		m.initial_velocity_max = 55.0
		m.orbit_velocity_min = 0.05
		m.orbit_velocity_max = 0.12
		m.scale_min = 0.14
		m.scale_max = 0.22
	p.process_material = m
	return p
