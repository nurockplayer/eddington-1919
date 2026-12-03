extends Node
## v3 Sundy totality: one camp scene from rehearsal to the plate receipt.
##
## B0 rehearsal -> B1 last partial phase (camp view) -> B2 locked second contact
## -> B3 protected look-up (totality clock paused) -> B4 work (EclipseSim drives
## clouds, shutter, holders, drive) -> B5 third contact -> B6 receipt.
##
## Every timer advances through step(dt), so headless tests can drive the scene
## deterministically (set `manual = true` and call step()). Lighting is computed
## as a pure function of the beat clocks in _update_lighting() and pushed to the
## shared layer shader (shaders/v3/sundy_layer.gdshader) on every depth layer,
## the figures and the sky (shaders/v3/sundy_sky.gdshader).

signal beat_changed(beat: int, beat_name: String)
signal finished(kit_page_line: int)

const Cfg := preload("res://scripts/v3/sundy_config.gd")
const Lines := preload("res://scripts/v3/sundy_lines.gd")
const Receipt := preload("res://scripts/v3/sundy_receipt.gd")
const Figure := preload("res://scripts/v3/sundy_figure.gd")
const Instruments := preload("res://scripts/v3/sundy_instruments.gd")
const EclipseSim := preload("res://scripts/eclipse_sim.gd")
const Settings := preload("res://scripts/settings.gd")
const AudioDirector := preload("res://scripts/v2/audio_director.gd")
const Engraving := preload("res://scripts/v2/darkroom_engraving.gd")
const LayerShader := preload("res://shaders/v3/sundy_layer.gdshader")
const SkyShader := preload("res://shaders/v3/sundy_sky.gdshader")

enum Beat { REHEARSAL, PARTIAL, LOCK, LOOKUP, WORK, CONTACT, RECEIPT }
const BEAT_NAMES := ["B0 rehearsal", "B1 partial", "B2 second contact", "B3 look-up",
	"B4 work", "B5 third contact", "B6 receipt"]
const SWEEP_S := 2.4
const UMBRA_R := Vector2(2.4, 1.5)
const UMBRA_SOFT := 0.3
const DESIGN_H := 900.0

# --- configuration set before _ready (tests, capture) -----------------------
var run_seed := 77
var skip_rehearsal := false
var manual := false
var use_audio := true
var save_path := "user://v3_sundy.cfg"
var layers_config: Array = Cfg.LAYERS

# --- state ------------------------------------------------------------------
var sim: EclipseSim
var beat := Beat.REHEARSAL
var beat_time := 0.0          # real seconds in the current beat
var beat_log: Array = []
var eclipse_clock := Cfg.PRE_START   # eclipse seconds relative to second contact (B1/B2)
var t_game := 0.0             # totality clock, game seconds (EclipseSim time)
var exit_s := -1.0            # real seconds since third contact
var light := {}

var practice_open_left := 0.0
var practiced := false
var holder_loaded := false
var holder := 0
var holder_spent := false
var change_left := 0.0
var slip_left := 0.0
var opened_at := 0.0
var sampled_until := 0.0
var exposure_s := 0.0
var holder_plates := {}       # holder index -> sim.plates index
var holder_samples := {}      # holder index -> Array of [game_t, step, density]
var sunlit_open := false
var last_closed := false
var theme_landed := false
var drive_steady_s := 0.0
var drive_said := false

var look_hold := false
var look_amount := 0.0        # 0 work view .. 1 wide look-up
var look_log: Array = []      # [{protected, start_t, end_t, real_s}]
var _look_entry := {}
var protected_lookup_done := false
var samples_while_looking := 0   # exposure samples taken during held look-ups
var settle_left := 0.0        # hands back on the instruments after a look-up
const SETTLE_S := 0.6

var birds_circling: Array[GPUParticles2D] = []
var birds_burst: Array[GPUParticles2D] = []
var birds_settled := false
var kit_page_line := -1
var receipt: Array = []
var _said := {}

# --- nodes ------------------------------------------------------------------
var _audio: Node
var _world: Node2D
var _camera: Camera2D
var _layers: Array = []       # [{cfg, node, sprite, material, aspect, size}]
var _figures: Array = []
var _sky: ColorRect
var _sky_mat: ShaderMaterial
var _ui: CanvasLayer
var strip: Instruments
var _callout: PanelContainer
var _callout_speaker: Label
var _callout_zh: Label
var _callout_en: Label
var _callout_left := 0.0
var _hint: Label
var _choice_box: VBoxContainer
var _receipt_panel: PanelContainer
var _receipt_label: Label
var _again: Button
var _cam_from := {}
var _cam_to := {}
var _cam_t := 0.0
var _cam_dur := 1.0
var _cam := {"at": Vector2.ZERO, "zoom": 1.0}
var _hatch_pitch := 3.6


func _ready() -> void:
	_parse_args()
	sim = EclipseSim.new(run_seed)
	sim.drive_wound = true
	sim.drive_rate_checked = false
	sim.drive_error = 0.48
	sim.plates_delivered = Cfg.HOLDERS - EclipseSim.BASE_PLATES
	if use_audio:
		_audio = AudioDirector.new()
		add_child(_audio)
	_build_sky()
	_build_world()
	_build_ui()
	_cam = Cfg.SHOTS.camp.duplicate()
	_camera_to("camp", 0.01)
	_set_beat(Beat.REHEARSAL)
	if _audio:
		_audio.set_mood("principe_prep", 0.5)
	var rehearsed: bool = _load_cfg().get_value("run", "rehearsed", false)
	if skip_rehearsal:
		_finish_rehearsal()
	else:
		_say("open_e")
		_hint_text(Lines.HINTS.practice + ("　　" + Lines.HINTS.skip if rehearsed else ""))
	step(0.0)


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			run_seed = int(arg.get_slice("=", 1))
		elif arg == "--skip-rehearsal":
			skip_rehearsal = true


func _process(delta: float) -> void:
	if not manual:
		step(delta)


# ---------------------------------------------------------------------------
# Build

func _viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _build_sky() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -5
	add_child(layer)
	_sky = ColorRect.new()
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SkyShader
	_sky.material = _sky_mat
	layer.add_child(_sky)
	_sky_mat.set_shader_parameter("cloud_tex", ImageTexture.create_from_image(sim.cloud_img))
	_sky_mat.set_shader_parameter("sun_uv", sim.sun_uv)
	_sky_mat.set_shader_parameter("wind", sim.wind)
	_sky_mat.set_shader_parameter("middle_seam_time", sim.middle_seam_time)
	_sky_mat.set_shader_parameter("star_pos", sim.star_offsets)
	_palette_uniforms(_sky_mat)


func _palette_uniforms(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("day_paper", Cfg.DAY_PAPER)
	mat.set_shader_parameter("day_ink", Cfg.DAY_INK)
	mat.set_shader_parameter("night_paper", Cfg.NIGHT_PAPER)
	mat.set_shader_parameter("night_ink", Cfg.NIGHT_INK)
	mat.set_shader_parameter("warm_ink", Cfg.WARM_INK)


func _build_world() -> void:
	_world = Node2D.new()
	add_child(_world)
	_camera = Camera2D.new()
	_world.add_child(_camera)
	_camera.make_current()
	var vp := _viewport_size()
	var far_ground: Texture2D
	for entry: Dictionary in layers_config:
		var path: String = entry.texture
		if path == "" or not ResourceLoader.exists(path):
			path = entry.get("fallback", "")
		if path == "" or not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		var node := Node2D.new()
		node.name = "Layer_" + entry.name
		_world.add_child(node)
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var h := DESIGN_H * float(entry.height)
		var s := h / float(tex.get_height())
		sprite.scale = Vector2(s, s)
		var mat := ShaderMaterial.new()
		mat.shader = LayerShader
		_palette_uniforms(mat)
		if entry.name == "far":
			far_ground = tex
		elif entry.name == "mid" and far_ground != null:
			mat.set_shader_parameter("replace_ground", true)
			mat.set_shader_parameter("clean_ground", far_ground)
		var aspect := float(tex.get_width()) / float(tex.get_height())
		mat.set_shader_parameter("layer_aspect", aspect)
		mat.set_shader_parameter("umbra_radius", UMBRA_R)
		mat.set_shader_parameter("umbra_soft", UMBRA_SOFT)
		mat.set_shader_parameter("sky_key", float(entry.sky_key))
		if entry.sky_key > 0.0:
			mat.set_shader_parameter("sky_key_lum", 0.62)
		mat.set_shader_parameter("horizon_y", Cfg.HORIZON_UV)
		mat.set_shader_parameter("ground_y", Cfg.GROUND_UV)
		var fr: Rect2 = Cfg.FLECK_RECT
		mat.set_shader_parameter("fleck_rect", Vector4(fr.position.x, fr.position.y, fr.size.x, fr.size.y))
		# ~5 screen px at 1080p for a typical 1.08 zoom.
		_hatch_pitch = 5.0 / (s * (1080.0 / DESIGN_H) * 1.08)
		mat.set_shader_parameter("hatch_pitch", _hatch_pitch)
		sprite.material = mat
		node.add_child(sprite)
		_layers.append({"cfg": entry, "node": node, "sprite": sprite, "material": mat,
			"aspect": aspect, "size": Vector2(tex.get_width(), tex.get_height()) * s})
		if entry.name == Cfg.FIGURE_LAYER:
			_build_figures(node, Vector2(tex.get_width(), tex.get_height()) * s)
		if entry.name == "near":
			_build_birds(node, Vector2(tex.get_width(), tex.get_height()) * s)
	if _figures.is_empty() and not _layers.is_empty():
		_build_figures(_layers[0].node, _layers[0].size)


func _build_figures(parent: Node2D, layer_size: Vector2) -> void:
	for entry: Dictionary in Cfg.FIGURES:
		var fig := Figure.new()
		var at: Vector2 = entry.at
		fig.position = (at - Vector2(0.5, 0.5)) * layer_size
		fig.base_y = fig.position.y
		var mat := ShaderMaterial.new()
		mat.shader = LayerShader
		_palette_uniforms(mat)
		parent.add_child(fig)
		fig.setup(entry, float(entry.height) * layer_size.y, mat)
		_figures.append(fig)


## Birds: GPUParticles2D silhouettes from the bird sheet (frames 0-3 flap).
## A flock circles each tree until T-30, then settles; one burst per tree at
## third contact.
func _build_birds(parent: Node2D, layer_size: Vector2) -> void:
	if not ResourceLoader.exists(Cfg.BIRDS):
		return
	var sheet: Texture2D = load(Cfg.BIRDS)
	var cell := float(sheet.get_height())
	var flap := AtlasTexture.new()
	flap.atlas = sheet
	flap.region = Rect2(0, 0, cell * 4.0, cell)
	var anim := CanvasItemMaterial.new()
	anim.particles_animation = true
	anim.particles_anim_h_frames = 4
	anim.particles_anim_v_frames = 1
	anim.particles_anim_loop = true
	for tree: Vector2 in Cfg.BIRD_TREES:
		var at := (tree - Vector2(0.5, 0.5)) * layer_size
		var circling := _bird_emitter(flap, anim, at, false)
		parent.add_child(circling)
		birds_circling.append(circling)
		var burst := _bird_emitter(flap, anim, at + Vector2(0, layer_size.y * 0.08), true)
		parent.add_child(burst)
		birds_burst.append(burst)


func _bird_emitter(tex: Texture2D, anim: CanvasItemMaterial, at: Vector2, burst: bool) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.texture = tex
	p.material = anim
	p.position = at
	p.local_coords = true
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


func _birds_settle() -> void:
	for p: GPUParticles2D in birds_circling:
		p.emitting = false
	birds_settled = true


func _birds_burst() -> void:
	for p: GPUParticles2D in birds_burst:
		p.restart()
		p.emitting = true


## Screen-space rect of a depth layer under the current camera.
func layer_screen_rect(l: Dictionary) -> Rect2:
	var node: Node2D = l.node
	var size: Vector2 = l.size * node.scale
	var world_pos: Vector2 = node.position - size * 0.5
	var vp := _viewport_size()
	return Rect2((world_pos - _camera.position) * _camera.zoom + vp * 0.5, size * _camera.zoom)


## Names of layers whose edge is inside the viewport (should always be empty).
func layers_with_visible_edge() -> Array:
	var view := Rect2(Vector2.ZERO, _viewport_size()).grow(-0.5)
	var out := []
	for l: Dictionary in _layers:
		if not layer_screen_rect(l).encloses(view):
			out.append(l.cfg.name)
	return out


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	strip = Instruments.new()
	strip.ctl = self
	_ui.add_child(strip)
	var font := V2Palette.serif_font()

	_callout = PanelContainer.new()
	_callout.add_theme_stylebox_override("panel", _paper_box())
	_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	_callout.add_child(col)
	_callout_speaker = _label(font, 18, Color("#843e24"))
	_callout_zh = _label(font, 24, Color(0.125, 0.102, 0.082))
	_callout_en = _label(font, 17, Color(0.30, 0.25, 0.2))
	for l in [_callout_speaker, _callout_zh, _callout_en]:
		col.add_child(l)
	_ui.add_child(_callout)
	_callout.hide()

	_hint = _label(font, 19, Color(0.125, 0.102, 0.082))
	_hint.add_theme_stylebox_override("normal", _paper_box(10, 4))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(_hint)
	_hint.hide()

	_choice_box = VBoxContainer.new()
	_choice_box.add_theme_constant_override("separation", 8)
	for i in Lines.KIT_CHOICES.size():
		var b := Button.new()
		b.text = "%d　%s\n　 %s" % [i + 1, Lines.KIT_CHOICES[i][0], Lines.KIT_CHOICES[i][1]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_color_override("font_color", Color(0.125, 0.102, 0.082))
		b.add_theme_stylebox_override("normal", _paper_box(14, 8))
		b.add_theme_stylebox_override("hover", _paper_box(14, 8, Color(0.97, 0.93, 0.84)))
		b.pressed.connect(choose_kit_page.bind(i))
		_choice_box.add_child(b)
	_ui.add_child(_choice_box)
	_choice_box.hide()

	_receipt_panel = PanelContainer.new()
	_receipt_panel.add_theme_stylebox_override("panel",
		V2Palette.panel_box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 24, 20, 0, 0))
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 10)
	rcol.draw.connect(func():
		var card_size := Vector2(rcol.size.x, _again.get_rect().end.y)
		Engraving.paper(rcol, Rect2(Vector2.ZERO, card_size).grow(16), V2Palette.PAPER)
	)
	_receipt_panel.add_child(rcol)
	var receipt_heading := _label(V2Palette.display_font(), 24, Engraving.OXIDE)
	receipt_heading.text = "底片收據　Plate receipt"
	Engraving.rule(receipt_heading, Engraving.OXIDE)
	rcol.add_child(receipt_heading)
	_receipt_label = _label(font, 20, V2Palette.INK)
	rcol.add_child(_receipt_label)
	_again = V2Palette.make_button(Lines.HINTS.again, "compact", 18, Vector2.ZERO)
	_again.focus_mode = Control.FOCUS_NONE
	_again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_again.pressed.connect(restart_same_sky)
	rcol.add_child(_again)
	_ui.add_child(_receipt_panel)
	_receipt_panel.hide()
	get_viewport().size_changed.connect(_layout_ui)
	_layout_ui()


func _label(font: Font, px: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# Text over the engraving always sits on its own paper ground.
func _paper_box(px := 20, py := 12, bg := Color(0.945, 0.914, 0.847, 0.97)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = Color(0.245, 0.205, 0.168)
	box.set_border_width_all(2)
	box.set_corner_radius_all(3)
	box.content_margin_left = px
	box.content_margin_right = px
	box.content_margin_top = py
	box.content_margin_bottom = py
	return box


func _layout_ui() -> void:
	var vp := _viewport_size()
	_callout.position = Vector2(vp.x * 0.13, 64)
	_callout.custom_minimum_size = Vector2(vp.x * 0.33, 0)
	_callout.size = _callout.custom_minimum_size
	_hint.position = Vector2(vp.x * 0.13, 18)
	_hint.custom_minimum_size = Vector2(vp.x * 0.39, 0)
	_hint.size = _hint.custom_minimum_size
	_choice_box.position = Vector2(vp.x * 0.16, vp.y * 0.42)
	_choice_box.custom_minimum_size = Vector2(vp.x * 0.68, 0)
	_receipt_panel.position = Vector2(vp.x * 0.595, vp.y * 0.045)
	_receipt_panel.custom_minimum_size = Vector2(vp.x * 0.385, 0)
	_receipt_panel.size = _receipt_panel.custom_minimum_size


# ---------------------------------------------------------------------------
# Clock

func step(dt: float) -> void:
	beat_time += dt
	match beat:
		Beat.REHEARSAL:
			_step_rehearsal(dt)
		Beat.PARTIAL:
			_step_partial(dt)
		Beat.LOCK:
			_step_lock(dt)
		Beat.LOOKUP:
			_step_lookup(dt)
		Beat.WORK:
			_step_work(dt)
		Beat.CONTACT:
			_step_contact(dt)
		Beat.RECEIPT:
			_step_receipt(dt)
	slip_left = maxf(0.0, slip_left - dt)
	for fig in _figures:
		fig.step(dt)
	if _callout_left > 0.0:
		_callout_left -= dt
		if _callout_left <= 0.0:
			_callout.hide()
	_step_camera(dt)
	_update_lighting()
	_apply_lighting()
	strip.visible = beat != Beat.RECEIPT
	strip.refresh()


func _set_beat(b: Beat) -> void:
	beat = b
	beat_time = 0.0
	beat_log.append(b)
	beat_changed.emit(b, BEAT_NAMES[b])


func _step_rehearsal(dt: float) -> void:
	if practice_open_left > 0.0:
		practice_open_left -= dt
		if practice_open_left <= 0.0:
			_play("shutter_close")
			_say("practice_done")
			_hint_text(Lines.HINTS.holder)
	if beat_time > 7.0 and not _said.has("open_c") and not practiced:
		_say("open_c")
	if holder_loaded and beat_time - _said.get("holder_in", INF) > 2.0:
		_finish_rehearsal()
	elif beat_time >= Cfg.REHEARSAL_MAX_S:
		_finish_rehearsal()


func _finish_rehearsal() -> void:
	practiced = true
	holder_loaded = true
	practice_open_left = 0.0
	var cfg := _load_cfg()
	cfg.set_value("run", "rehearsed", true)
	cfg.save(save_path)
	eclipse_clock = Cfg.PRE_START
	_set_beat(Beat.PARTIAL)
	_camera_to("push", (-Cfg.LOCK_S - Cfg.PRE_START) / Cfg.PRE_SCALE)
	_hint_text(Lines.HINTS.trim)
	_say("count_90")


func _step_partial(dt: float) -> void:
	var prev := eclipse_clock
	eclipse_clock = minf(eclipse_clock + dt * Cfg.PRE_SCALE, -Cfg.LOCK_S)
	_trim_from_keys(dt)
	if absf(sim.drive_error) <= EclipseSim.DRIVE_DEADBAND:
		drive_steady_s += dt
		if drive_steady_s >= 1.5 and not drive_said:
			drive_said = true
			sim.drive_rate_checked = true
			_say("drive_steady")
	else:
		drive_steady_s = 0.0
	if _crossed(prev, eclipse_clock, -60.0):
		_say("count_60")
		_fade_bed("birds", -30.0, 10.0)
	if _crossed(prev, eclipse_clock, -30.0):
		_say("count_30")
		_birds_settle()
		_fade_bed("birds", -48.0, 8.0)
	if _crossed(prev, eclipse_clock, -10.0):
		_say("count_10")
	if eclipse_clock >= -Cfg.LOCK_S:
		_set_beat(Beat.LOCK)
		_hint_text("")
		if _audio:
			_audio.set_mood("totality_hush")


func _step_lock(_dt: float) -> void:
	eclipse_clock = -Cfg.LOCK_S + beat_time
	if beat_time >= Cfg.LOCK_S:
		eclipse_clock = 0.0
		if sim.is_exposing():
			_close_shutter(false)   # the protected look-up exposes nothing
		_set_beat(Beat.LOOKUP)
		_begin_look(true)
		_camera_to("wide", 2.0)
		_say("covered")
		for i in _figures.size():
			_figures[i].set_pose("look", 0.12 * i)
		if _audio:
			_audio.set_mood("totality_active", 2.5)


func _step_lookup(_dt: float) -> void:
	# The protected look-up: the totality clock does not run.
	if beat_time >= Cfg.LOOKUP_PROTECTED_S:
		_end_look()
		protected_lookup_done = true
		_set_beat(Beat.WORK)
		_camera_to("work", 1.5)
		_hint_text(Lines.HINTS.work)
		for fig in _figures:
			if fig.id == "eddington" or fig.id == "cottingham":
				fig.set_pose("work", 0.2 if fig.id == "eddington" else 0.5)


func totality_speed() -> float:
	return EclipseSim.TIME_SCALE * (0.5 if Settings.slower_totality else 1.0)


func _step_work(dt: float) -> void:
	var prev := t_game
	t_game = minf(t_game + dt * totality_speed(), EclipseSim.TOTALITY_S)
	var elapsed := t_game - prev
	settle_left = maxf(0.0, settle_left - dt)
	if hands_free():
		_trim_from_keys(dt)
	if sim.is_exposing():
		# Looking up does not touch the exposure: the sim keeps sampling.
		while sampled_until + Cfg.SAMPLE_S <= t_game:
			_sample_exposure(Cfg.SAMPLE_S)
			if look_hold:
				samples_while_looking += 1
		var before := int(exposure_s)
		exposure_s = t_game - opened_at
		for _tick in range(before, int(exposure_s)):
			_play("metronome", -14.0)
	if change_left > 0.0:
		change_left = maxf(0.0, change_left - elapsed)
		if change_left == 0.0:
			holder += 1
			holder_spent = false
			exposure_s = 0.0
	var target := 1.0 if look_hold else 0.0
	look_amount = move_toward(look_amount, target, dt / 0.6)
	for g: Dictionary in sim.gaps:
		if _crossed(prev, t_game, float(g.t) - 8.0):
			_say("gap")
	if _crossed(prev, t_game, 6.0):
		_say("birds")
	for pair in [[60.0, "left_4"], [120.0, "left_3"], [180.0, "left_2"], [240.0, "left_1"]]:
		if _crossed(prev, t_game, pair[0]):
			_say(pair[1])
	if _crossed(prev, t_game, 82.0):
		_gear_slip(0.32)
	if _crossed(prev, t_game, 192.0):
		_gear_slip(-0.38)
	if _crossed(prev, t_game, 272.0):
		_say("watch_cloud")
	if _crossed(prev, t_game, 292.0):
		_say("light_back")
		if look_hold:
			set_look_hold(false)
	if _crossed(prev, t_game, 298.5):
		_play("diamond_ring")
	if t_game >= EclipseSim.TOTALITY_S:
		_begin_contact()


func _begin_contact() -> void:
	if look_hold:
		set_look_hold(false)
	look_amount = 0.0
	exit_s = 0.0
	if sim.is_exposing():
		if sampled_until < t_game:
			_sample_exposure(t_game - sampled_until)
		sunlit_open = true
		_hint_text(Lines.HINTS.close_last)
	else:
		last_closed = true
		_hint_text("")
	_sky_mat.set_shader_parameter("cloud_tex", ImageTexture.create_from_image(sim.contact_cloud_img))
	_set_beat(Beat.CONTACT)
	_camera_to("contact", 1.2)
	# >= 3 figures react within 1 s: hats, cheers, one kneels.
	var delays := [0.15, 0.3, 0.45, 0.6, 0.8]
	for i in _figures.size():
		var fig = _figures[i]
		var react: String = fig.react_pose
		if fig.id == "eddington":
			react = "work"        # still at the plate box
		elif fig.id == "cottingham":
			react = "look"
		fig.set_pose(react, delays[i % delays.size()])
	_birds_burst()
	_fade_bed("birds", -14.0, 0.6)
	if _audio:
		_audio.set_mood("principe_prep", 0.8)


func _step_contact(_dt: float) -> void:
	exit_s = beat_time
	if sunlit_open and exit_s >= Cfg.LAST_SHUTTER_GRACE_S:
		_close_shutter(true)
	if last_closed and not theme_landed and exit_s >= 0.6:
		theme_landed = true
		if _audio and _audio.has_method("_crossfade_music"):
			_audio._crossfade_music("coda_resolution.ogg", -12.0, false, 1.5)
	if last_closed and exit_s >= Cfg.CONTACT_HOLD_S:
		_begin_receipt()


func _begin_receipt() -> void:
	_set_beat(Beat.RECEIPT)
	_camera_to("receipt", 2.0)
	_hint_text("")
	var loaded := holder + 1 if holder_loaded else 0
	receipt = Receipt.build(sim, mini(loaded, Cfg.HOLDERS), holder_plates, holder_samples)
	_say("after", 4.0)
	for fig in _figures:
		if fig.id == "eddington":
			fig.set_pose("relief")
		elif fig.id == "cottingham":
			fig.set_pose("still")


func _step_receipt(_dt: float) -> void:
	if beat_time >= 4.0 and kit_page_line < 0 and not _choice_box.visible:
		_say("kit_ask", 999.0)
		_choice_box.show()
		_hint_text(Lines.HINTS.kit)


func _crossed(a: float, b: float, mark: float) -> bool:
	return a < mark and b >= mark


# ---------------------------------------------------------------------------
# Player verbs (keys and buttons call these; tests call them directly)

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var k := event as InputEventKey
	if k.keycode in [KEY_W, KEY_UP]:
		if not k.echo:
			set_look_hold(k.pressed)
		get_viewport().set_input_as_handled()
		return
	if not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_SPACE:
			press_shutter()
		KEY_R:
			press_holder()
		KEY_ENTER, KEY_KP_ENTER:
			if beat == Beat.REHEARSAL and _load_cfg().get_value("run", "rehearsed", false):
				_finish_rehearsal()
			elif beat == Beat.RECEIPT and kit_page_line >= 0:
				restart_same_sky()
		KEY_1, KEY_2, KEY_3:
			if beat == Beat.RECEIPT and _choice_box.visible:
				choose_kit_page(k.keycode - KEY_1)
		_:
			return
	get_viewport().set_input_as_handled()


func _trim_from_keys(dt: float) -> void:
	var slower := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var faster := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	if slower != faster:
		trim(float(int(faster) - int(slower)), dt)


## One simple verb: nudge the coelostat drive rate.
func trim(direction: float, dt: float) -> void:
	if beat != Beat.PARTIAL and beat != Beat.WORK:
		return
	if not hands_free():
		return
	var speed := 0.16 if Input.is_key_pressed(KEY_SHIFT) else 0.62
	var adj := direction * speed * dt
	if beat == Beat.PARTIAL:
		sim.drive_error = clampf(sim.drive_error + adj, -1.0, 1.0)
	else:
		sim.apply_live_drift_disturbance(adj)


func can_toggle_shutter() -> bool:
	if beat == Beat.CONTACT:
		return sim.is_exposing()
	return beat == Beat.WORK and hands_free() and holder_loaded and not holder_spent and change_left <= 0.0


func can_change_holder() -> bool:
	return beat == Beat.WORK and hands_free() and holder_spent and change_left <= 0.0 \
		and holder < Cfg.HOLDERS - 1


func press_shutter() -> void:
	if beat == Beat.REHEARSAL:
		if practice_open_left <= 0.0 and not practiced:
			practiced = true
			practice_open_left = 1.4
			_play("shutter_open")
			_hint_text("")
		return
	if not can_toggle_shutter():
		return
	if sim.is_exposing():
		_close_shutter(beat == Beat.CONTACT and exit_s > 0.25)
		if beat == Beat.WORK:
			_say("closed")
	else:
		sim.open_shutter(t_game)
		opened_at = t_game
		sampled_until = t_game
		exposure_s = 0.0
		holder_samples[holder] = []
		_play("shutter_open")
		_say("opened")


func press_holder() -> void:
	if beat == Beat.REHEARSAL:
		if practiced and practice_open_left <= 0.0 and not holder_loaded:
			holder_loaded = true
			_play("plate_slide")
			_say("holder_in")
			_said["holder_in"] = beat_time
			_hint_text("")
		return
	if not can_change_holder():
		return
	change_left = EclipseSim.PLATE_CHANGE_S
	_play("plate_slide")
	_say("change")


## Hold to look up during work, allowed any time in B4. The clock keeps
## running and the hands leave the instruments: shutter, holder and drive trim
## are inert, an open shutter keeps exposing exactly as the sim says, and the
## drive drifts untrimmed. Controls respond again SETTLE_S after release.
func set_look_hold(on: bool) -> void:
	if on == look_hold:
		return
	if on:
		if beat != Beat.WORK:
			return
		look_hold = true
		_begin_look(false)
		_hint_text("")
		for fig in _figures:
			if fig.id == "eddington" or fig.id == "cottingham":
				fig.set_pose("look")
	else:
		look_hold = false
		_end_look()
		if beat == Beat.WORK:
			settle_left = SETTLE_S
			_hint_text(Lines.HINTS.work)
			for fig in _figures:
				if fig.id == "eddington" or fig.id == "cottingham":
					fig.set_pose("work")


func _begin_look(is_protected: bool) -> void:
	_look_entry = {"protected": is_protected, "start_t": t_game, "start_beat_time": beat_time,
		"start_beat": beat, "plates": sim.plates.size(), "exposing": sim.is_exposing(),
		"samples": samples_while_looking}


func _end_look() -> void:
	if _look_entry.is_empty():
		return
	_look_entry.end_t = t_game
	_look_entry.plates_after = sim.plates.size()
	_look_entry.samples_after = samples_while_looking
	_look_entry.real_s = beat_time - float(_look_entry.start_beat_time) if beat == _look_entry.start_beat else 0.0
	look_log.append(_look_entry)
	_look_entry = {}


func choose_kit_page(i: int) -> void:
	if beat != Beat.RECEIPT or kit_page_line >= 0 or i < 0 or i >= Lines.KIT_CHOICES.size():
		return
	kit_page_line = i
	var cfg := _load_cfg()
	cfg.set_value("kit_page", "kit_page_line", i)
	cfg.set_value("kit_page", "text_zh", Lines.KIT_CHOICES[i][0])
	cfg.set_value("kit_page", "text_en", Lines.KIT_CHOICES[i][1])
	cfg.set_value("kit_page", "seed", run_seed)
	cfg.save(save_path)
	_choice_box.hide()
	_callout.hide()
	_hint_text("")
	_play("choice_select")
	_show_receipt()
	finished.emit(i)


func _show_receipt() -> void:
	var rows := PackedStringArray()
	for e: Dictionary in receipt:
		var head := "%d 號匣　%s / %s" % [e.holder, e.label[0], e.label[1]]
		if e.exposed:
			head += "　（%.1f 秒，雲 %d%%）" % [e.seconds, roundi(e.mean_cloud * 100.0)]
		rows.append(head)
		rows.append("　　%s  %s" % [e.detail[0], e.detail[1]])
	rows.append("")
	rows.append("煙燻也好、空匣也好，都是能如實回報的結果。")
	rows.append("A smear or an empty holder is still something honest to report.")
	_receipt_label.text = "\n".join(rows)
	_receipt_panel.show()


func restart_same_sky() -> void:
	if manual:
		return
	get_tree().reload_current_scene()


# ---------------------------------------------------------------------------
# Exposure helpers (same pattern as v2's station)

func _sample_exposure(step_s: float) -> void:
	var d := sim.cloud_over_sun(sampled_until + step_s * 0.5)
	sim.accumulate(step_s, d)
	(holder_samples[holder] as Array).append([sampled_until, step_s, d])
	sampled_until += step_s


func _close_shutter(sunlit: bool) -> void:
	if sampled_until < t_game:
		_sample_exposure(t_game - sampled_until)
	sim.close_shutter(sunlit)
	holder_plates[holder] = sim.plates.size() - 1
	holder_spent = true
	_play("shutter_close")
	if beat == Beat.CONTACT:
		sunlit_open = false
		last_closed = true
		_hint_text("")


func _gear_slip(adj: float) -> void:
	sim.apply_live_drift_disturbance(adj)
	slip_left = 2.4
	_play("gear_slip")
	_say("slip")


func is_rehearsal() -> bool:
	return beat == Beat.REHEARSAL


func is_trimming() -> bool:
	return beat == Beat.PARTIAL or (beat == Beat.WORK and hands_free())


## Hands on the instruments: not looking up and past the 0.6 s settle.
func hands_free() -> bool:
	return not look_hold and settle_left <= 0.0


func is_working() -> bool:
	return beat == Beat.WORK


func holders_total() -> int:
	return Cfg.HOLDERS


func holder_spent_at(i: int) -> bool:
	return i < holder or (i == holder and holder_spent)


func lever_open() -> bool:
	return sim.is_exposing() or practice_open_left > 0.0


func clock_text() -> String:
	match beat:
		Beat.REHEARSAL:
			return "排練"
		Beat.PARTIAL, Beat.LOCK:
			return "全食前 %d 秒" % ceili(-eclipse_clock)
		Beat.CONTACT, Beat.RECEIPT:
			return "陽光回來了"
	var left := ceili(EclipseSim.TOTALITY_S - t_game)
	return "全食剩餘 %d:%02d" % [left / 60, left % 60]


# ---------------------------------------------------------------------------
# Dialogue, audio hooks, save

func _say(key: String, hold := 0.0) -> void:
	_said[key] = beat_time
	var line: Array = Lines.LINES[key]
	_callout_speaker.text = line[0]
	_callout_speaker.visible = line[0] != ""
	_callout_zh.text = line[1]
	_callout_en.text = line[2]
	_callout.show()
	_callout_left = hold if hold > 0.0 else clampf(2.0 + line[1].length() * 0.12, 2.5, 7.0)


func _hint_text(s: String) -> void:
	_hint.text = s
	_hint.visible = s != ""


func _play(kind: String, db := -4.0) -> void:
	if _audio:
		_audio.play_sfx(kind, db)


## Hook: v2's director keeps its bed players private; fade them when present.
func _fade_bed(key: String, db: float, fade_s: float) -> void:
	if _audio and _audio.has_method("_fade_bed"):
		_audio._fade_bed(key, db, fade_s)


func _load_cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(save_path)
	return cfg


# ---------------------------------------------------------------------------
# Camera: Camera2D push/pull with per-layer parallax

func _camera_to(shot: String, dur: float) -> void:
	_cam_from = _cam.duplicate()
	_cam_to = Cfg.SHOTS[shot].duplicate()
	_cam_to.name = shot
	_cam_t = 0.0
	_cam_dur = maxf(dur, 0.01)


func _step_camera(dt: float) -> void:
	_cam_t = minf(_cam_t + dt, _cam_dur)
	var k := smoothstep(0.0, 1.0, _cam_t / _cam_dur)
	if Settings.reduced_motion:
		k = 1.0
	var base_at: Vector2 = (_cam_from.at as Vector2).lerp(_cam_to.at, k)
	var base_zoom: float = lerpf(_cam_from.zoom, _cam_to.zoom, k)
	var wide: Dictionary = Cfg.SHOTS.wide
	var la := smoothstep(0.0, 1.0, look_amount)
	_cam = {"at": base_at.lerp(wide.at, la), "zoom": lerpf(base_zoom, wide.zoom, la)}
	var vp := _viewport_size()
	var z: float = _cam.zoom
	var c: Vector2 = _cam.at * DESIGN_H
	# Keep the fit-to-height mid layer covering the screen.
	var zz := z * maxf(1.0, vp.y / DESIGN_H)
	var half_h := DESIGN_H * 0.5
	var max_y := maxf(0.0, half_h - vp.y * 0.5 / zz)
	c.y = clampf(c.y, -max_y, max_y)
	if not _layers.is_empty():
		var half_w: float = _layers[0].size.x * 0.5
		var max_x := maxf(0.0, half_w - vp.x * 0.5 / zz - 8.0)
		c.x = clampf(c.x, -max_x, max_x)
	_camera.position = c
	_camera.zoom = Vector2(zz, zz)
	# Parallax works on the shot zoom `z`; the fit-to-window factor (zz / z)
	# scales every layer alike, so it lives only on the Camera2D.
	for l: Dictionary in _layers:
		var f: float = l.cfg.parallax
		var zf := 1.0 + (z - 1.0) * f
		var cf := c * f
		var node: Node2D = l.node
		node.position = c - cf * zf / z
		node.scale = Vector2.ONE * zf / z


# ---------------------------------------------------------------------------
# Lighting: one eclipse_t-driven state shared by every layer, figure and sky

func _update_lighting() -> void:
	var L := {"eclipse_t": 0.0, "west_dim": 0.0, "entry_s": -1.0, "daylight_return": 0.0,
		"night": 0.0, "contact": 0.45, "returning": 0.0, "beads": 0.0, "diamond": 0.0, "bead_growth": 0.0,
		"horizon": 0.0, "bands": 0.0, "flecks": 0.0, "fleck_phase": 0.75, "cloud_time": 0.0}
	match beat:
		Beat.REHEARSAL:
			L.cloud_time = Cfg.PRE_START
		Beat.PARTIAL:
			var p := inverse_lerp(Cfg.PRE_START, -Cfg.LOCK_S, eclipse_clock)
			L.eclipse_t = 0.42 * pow(p, 1.7)
			L.west_dim = smoothstep(-45.0, -Cfg.LOCK_S, eclipse_clock)
			L.contact = lerpf(0.45, 0.965, p)
			L.bands = smoothstep(Cfg.SHADOW_BANDS_FROM, Cfg.SHADOW_BANDS_FROM + 4.0, eclipse_clock)
			L.flecks = smoothstep(-60.0, -30.0, eclipse_clock)
			L.cloud_time = eclipse_clock
		Beat.LOCK:
			var s := beat_time
			L.eclipse_t = 0.42
			L.west_dim = 1.0
			L.entry_s = s
			L.night = smoothstep(1.8, 3.6, s)
			L.contact = lerpf(0.965, 1.0, smoothstep(0.0, 2.0, s))
			L.diamond = smoothstep(0.0, 0.35, s) * (1.0 - smoothstep(0.6, 1.6, s))
			L.beads = smoothstep(0.9, 1.4, s) * (1.0 - smoothstep(2.6, 3.3, s))
			L.horizon = smoothstep(2.0, 4.0, s)
			L.bands = 1.0 - smoothstep(1.0, 2.5, s)
			L.flecks = 1.0 - smoothstep(0.0, 1.5, s)
			L.cloud_time = eclipse_clock
		Beat.LOOKUP, Beat.WORK:
			L.eclipse_t = 0.42
			L.west_dim = 1.0
			L.entry_s = 99.0
			L.night = 1.0
			L.contact = 1.0
			L.horizon = 1.0
			L.cloud_time = t_game
			L.returning = 1.0
			var until_c3 := (EclipseSim.TOTALITY_S - t_game) / totality_speed()
			L.beads = 1.0 - smoothstep(0.0, 1.25, until_c3)
		Beat.CONTACT, Beat.RECEIPT:
			var e := exit_s + (beat_time if beat == Beat.RECEIPT else 0.0)
			L.eclipse_t = 0.42
			L.west_dim = 1.0
			L.entry_s = 99.0
			L.daylight_return = clampf(e / 10.0, 0.0, 1.0)
			L.night = 1.0 - smoothstep(0.0, 1.7, e)
			L.returning = 1.0
			L.contact = 1.0 - 0.15 * smoothstep(0.0, 10.0, e)
			L.beads = 1.0 - smoothstep(0.12, 0.48, e)
			L.diamond = smoothstep(0.0, 0.12, e) * (1.0 - smoothstep(0.95, 1.55, e))
			L.bead_growth = clampf((e - 0.25) / 0.75, 0.0, 1.0)
			L.horizon = 1.0 - smoothstep(0.0, 7.0, e)
			L.bands = smoothstep(0.3, 1.0, e) * (1.0 - smoothstep(3.5, 5.0, e))
			L.flecks = 0.6 * (1.0 - smoothstep(0.0, 4.0, beat_time)) if beat == Beat.RECEIPT else smoothstep(1.0, 2.5, e)
			L.fleck_phase = -0.75
			L.cloud_time = EclipseSim.TOTALITY_S + e
	light = L


## Moon-shadow ellipse centre for a layer (layer heights from its centre).
func umbra_center(delay: float, aspect: float) -> float:
	var off := aspect * 0.5 + UMBRA_R.x * (1.0 + UMBRA_SOFT) + 0.05
	if light.get("entry_s", -1.0) >= 0.0:
		var p := clampf((float(light.entry_s) - delay) / SWEEP_S, 0.0, 1.0)
		return lerpf(-off, 0.0, smoothstep(0.0, 1.0, p))
	return -off


## The same darkness the layer shader computes at `uv` (0 day .. 1 totality).
func dark_at(layer_name: String, uv: Vector2) -> float:
	for l: Dictionary in _layers:
		if l.cfg.name == layer_name:
			return _dark(float(l.cfg.delay), float(l.aspect), uv)
	return 0.0


func _dark(delay: float, aspect: float, uv: Vector2) -> float:
	var q := Vector2((uv.x - 0.5) * aspect - umbra_center(delay, aspect), uv.y - 0.4)
	var ell := (q / UMBRA_R).length()
	var umbra := 1.0 - smoothstep(1.0 - UMBRA_SOFT, 1.0 + UMBRA_SOFT, ell)
	var dim := clampf(light.eclipse_t + light.west_dim * (1.0 - uv.x) * 0.35, 0.0, 1.0)
	# Same six eased tonal stages as the layer shader, with the west side ahead.
	var p: float = light.daylight_return
	var stage := 6.0 * (p + 0.8 * p * (1.0 - p) * (0.5 - uv.x))
	var daylight := (floorf(stage) + smoothstep(0.0, 1.0, fposmod(stage, 1.0))) / 6.0
	return lerpf(dim, 1.0, umbra) * (1.0 - daylight)


static func ink_at(dark: float) -> Color:
	return Cfg.DAY_INK.lerp(Cfg.NIGHT_INK, dark)


static func paper_at(dark: float) -> Color:
	return Cfg.DAY_PAPER.lerp(Cfg.NIGHT_PAPER, dark)


func _apply_lighting() -> void:
	for l: Dictionary in _layers:
		var m: ShaderMaterial = l.material
		var cfg: Dictionary = l.cfg
		m.set_shader_parameter("eclipse_t", light.eclipse_t)
		m.set_shader_parameter("west_dim", light.west_dim)
		m.set_shader_parameter("umbra_x", umbra_center(float(cfg.delay), float(l.aspect)))
		m.set_shader_parameter("daylight_return", light.daylight_return)
		m.set_shader_parameter("horizon_glow", light.horizon if cfg.horizon else 0.0)
		m.set_shader_parameter("bands", light.bands if cfg.bands else 0.0)
		m.set_shader_parameter("band_time", beat_time)
		m.set_shader_parameter("flecks", light.flecks if cfg.get("flecks", false) else 0.0)
		m.set_shader_parameter("fleck_phase", light.fleck_phase)
	var fig_layer := Cfg.FIGURE_LAYER
	for fig in _figures:
		var uv: Vector2 = Vector2.ZERO
		for e: Dictionary in Cfg.FIGURES:
			if e.id == fig.id:
				uv = e.at - Vector2(0, float(e.height) * 0.5)
		var d := dark_at(fig_layer, uv)
		fig.set_light(d, _hatch_pitch * 0.8, light.horizon)
		fig.set_tone(ink_at(d), paper_at(d))

	var vp := _viewport_size()
	var m := _sky_mat
	var la := smoothstep(0.0, 1.0, look_amount)
	m.set_shader_parameter("viewport_size", vp)
	var sun := Cfg.SUN_SCREEN - Vector2(_cam.at.x * 0.04, 0.0)
	m.set_shader_parameter("sun_screen", sun)
	m.set_shader_parameter("sun_radius_px", vp.y * lerpf(Cfg.SUN_RADIUS_H, Cfg.SUN_RADIUS_LOOK_H, la))
	m.set_shader_parameter("eclipse_t", light.eclipse_t)
	m.set_shader_parameter("umbra_x", umbra_center(-0.2, vp.x / vp.y))
	m.set_shader_parameter("umbra_radius", UMBRA_R)
	m.set_shader_parameter("umbra_soft", UMBRA_SOFT)
	m.set_shader_parameter("daylight_return", light.daylight_return)
	m.set_shader_parameter("night", light.night)
	m.set_shader_parameter("contact", light.contact)
	m.set_shader_parameter("returning", light.returning)
	m.set_shader_parameter("beads", light.beads)
	m.set_shader_parameter("diamond", light.diamond)
	m.set_shader_parameter("bead_growth", light.bead_growth)
	m.set_shader_parameter("cloud_time", light.cloud_time)
	m.set_shader_parameter("horizon_glow", light.horizon)
	m.set_shader_parameter("horizon_y_px", horizon_screen_y())


## Screen y of the sea horizon on the far layer (for the sky's glow band).
func horizon_screen_y() -> float:
	var vp := _viewport_size()
	for l: Dictionary in _layers:
		if l.cfg.name == "far" or _layers.size() == 1:
			var node: Node2D = l.node
			var local_y: float = (Cfg.HORIZON_UV - 0.5) * float(l.size.y)
			var world_y := node.position.y + local_y * node.scale.y
			return (world_y - _camera.position.y) * _camera.zoom.y + vp.y * 0.5
	return vp.y * 0.55
