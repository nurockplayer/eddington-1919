extends Node3D

const Stage := preload("stage.gd")
const Score := preload("score.gd")
const SERIF_TC := preload("res://assets/fonts/NotoSerifTC-Variable.ttf")
const SERIF_JP := preload("res://assets/fonts/NotoSerifJP-Game.otf")
const SANS_JP := preload("res://assets/fonts/NotoSansJP-Regular.otf")
const SANS_TC := preload("res://assets/fonts/NotoSansTC-Regular.otf")
const WENKAI_TC := preload("res://assets/fonts/LXGWWenKaiTC-Regular.ttf")

const CUTS := [0.0, 9.0, 18.0, 31.0, 40.0, 49.0, 60.0]
const LOCALES := ["zh_TW", "en", "ja", "zh_CN"]
const TITLES := [
	["1915 · 柏林來信", "1915 · A LETTER FROM BERLIN", "1915 · ベルリンからの手紙", "1915 · 柏林来信"],
	["1919 · 橫渡大西洋", "1919 · ACROSS THE ATLANTIC", "1919 · 大西洋横断", "1919 · 横渡大西洋"],
	["302 秒 · 撕裂雲層的日全食", "302 SECONDS · THE ECLIPSE", "302秒 · 雲を裂く皆既日食", "302 秒 · 撕裂云层的日全食"],
	["兩張倖存的玻璃底片", "TWO SURVIVING GLASS PLATES", "生き残った二枚のガラス乾板", "两张幸存的玻璃底片"],
	["牛頓的宇宙，到此為止", "NEWTON'S UNIVERSE ENDS HERE", "ニュートンの宇宙はここまで", "牛顿的宇宙，到此为止"],
	["雲層之後：1919", "BEYOND THE CLOUDS: 1919", "雲の向こう：1919", "云层之后：1919"],
]
const STAGE_NAMES := ["Cambridge", "Atlantic", "Principe", "Darkroom", "Royal Society", "Einstein Ring"]
const CAPTURES := [
	"01-cambridge-1915", "02-atlantic-storm", "03-principe-diamond-ring",
	"04-roca-sundy-darkroom", "05-royal-society-verdict", "06-einstein-ring",
]
const KEY_ART_TIMES := [5.8, 13.92, 28.54, 35.1, 46.3, 51.15]

# Camera start/end, aim start/end, vertical FOV start/end, focal distance start/end.
const DOLLIES := [
	[Vector3(2.30, 2.57, 6.29), Vector3(.83, 2.38, 4.70), Vector3(-.06, 2.11, -.16), Vector3(.12, 2.03, -.15), 44.0, 43.0, 6.9, 4.5],
	[Vector3(-2.15, 2.65, 6.07), Vector3(-.40, 2.68, 4.61), Vector3(.31, 2.35, -.63), Vector3(.45, 2.46, -.85), 51.0, 49.0, 4.6, 7.1],
	[Vector3(-1.45, 2.18, 7.80), Vector3(-.27, 2.35, 6.96), Vector3(.23, 2.17, -.01), Vector3(.33, 2.37, -.18), 47.0, 47.0, 7.6, 49.0],
	[Vector3(2.35, 3.30, 5.25), Vector3(.90, 2.92, 3.56), Vector3(-.09, 1.76, -.08), Vector3(.17, 1.64, -.09), 46.0, 46.0, 5.93, 3.65],
	[Vector3(-2.25, 2.61, 6.50), Vector3(-.05, 2.54, 5.37), Vector3(.18, 2.77, -1.18), Vector3(.43, 2.77, -1.26), 45.0, 43.0, 6.8, 8.3],
	[Vector3(.42, 2.78, 8.48), Vector3(0, 2.70, 6.89), Vector3(0, 2.37, -.78), Vector3(0, 2.34, -.78), 52.0, 49.0, 8.3, 8.7],
]
const AMBIENT := [
	Color(.25, .35, .49), Color(.23, .36, .47), Color(.23, .30, .43),
	Color(.30, .10, .12), Color(.28, .20, .14), Color(.22, .25, .34),
]

var stages: Array[Stage]
var hosted := false
var camera := Camera3D.new()
var score := Score.new()
var title := Label.new()
var top_bar := ColorRect.new()
var bottom_bar := ColorRect.new()

var elapsed := 0.0
var shot := -1
var running := true

var _locale := 0
var _letterbox := true
var _env := Environment.new()
var _lens := CameraAttributesPractical.new()
var _font := FontVariation.new()
var _left_bar := ColorRect.new()
var _right_bar := ColorRect.new()
var _rule := ColorRect.new()


func _ready() -> void:
	if not hosted:
		var window := get_window()
		window.title = "Beyond the Clouds: 1919"
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		Engine.max_fps = 60
		_configure_viewport(get_viewport())
	_build_world()
	_build_titles()
	get_viewport().size_changed.connect(_layout_titles)
	add_child(score)
	_pose()

	var args := OS.get_cmdline_user_args()
	var capture_arg := args.find("--capture-dir")
	if not hosted and capture_arg >= 0:
		running = false
		if capture_arg + 1 == args.size():
			push_error("--capture-dir requires a directory path")
			get_tree().quit(2)
		elif DisplayServer.get_name() == "headless":
			push_error("--capture-dir requires a windowed Forward+ renderer")
			get_tree().quit(2)
		else:
			_capture.call_deferred(args[capture_arg + 1])
	else:
		score.sync(elapsed, running)


func _configure_viewport(viewport: Viewport) -> void:
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.use_taa = true


func _build_world() -> void:
	var surround := WorldEnvironment.new()
	var sky := Sky.new()
	var studio := ProceduralSkyMaterial.new()
	studio.sky_top_color = Color(.14, .20, .32)
	studio.sky_horizon_color = Color(.40, .37, .31)
	studio.ground_horizon_color = Color(.17, .12, .10)
	studio.ground_bottom_color = Color(.028, .031, .045)
	studio.sun_angle_max = 0.0
	sky.sky_material = studio
	_env.sky = sky
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(.006, .009, .017)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_energy = .55
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.08
	_env.glow_enabled = true
	_env.glow_intensity = .74
	_env.glow_bloom = .08
	_env.volumetric_fog_density = .034
	_env.volumetric_fog_length = 18.0
	_env.volumetric_fog_albedo = Color(.81, .68, .52)
	_env.volumetric_fog_gi_inject = 0.0
	surround.environment = _env
	add_child(surround)

	camera.near = .08
	camera.far = 102.0
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_near_enabled = true
	_lens.dof_blur_far_transition = 4.0
	_lens.dof_blur_near_transition = 1.6
	_lens.dof_blur_amount = .067
	camera.attributes = _lens
	add_child(camera)
	camera.make_current()

	for i in STAGE_NAMES.size():
		var stage := Stage.new()
		stage.name = STAGE_NAMES[i]
		stage.position.x = 150.0 * i
		add_child(stage)
		stage.build(i)
		stage.hide()
		stages.append(stage)


func _build_titles() -> void:
	var overlay := CanvasLayer.new()
	add_child(overlay)
	for bar in [top_bar, bottom_bar, _left_bar, _right_bar, _rule]:
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.color = Color("#050508")
		overlay.add_child(bar)
	_rule.color = Color("#c69356")

	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#f4d8a7"))
	title.add_theme_color_override("font_shadow_color", Color(.012, .008, .006, .90))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 2)
	_font.variation_embolden = .15
	title.add_theme_font_override("font", _font)
	overlay.add_child(title)


func picture_rect(size: Vector2) -> Rect2:
	if not _letterbox:
		return Rect2(Vector2.ZERO, size)
	var width := minf(size.x, size.y * 2.39)
	var aperture := Vector2(width, width / 2.39)
	return Rect2((size - aperture) * .5, aperture)


func _layout_titles() -> void:
	var size := get_viewport().get_visible_rect().size
	var picture := picture_rect(size)
	top_bar.size = Vector2(size.x, picture.position.y)
	bottom_bar.position = Vector2(0, picture.end.y)
	bottom_bar.size = Vector2(size.x, size.y - picture.end.y)
	_left_bar.size = Vector2(picture.position.x, size.y)
	_right_bar.position.x = picture.end.x
	_right_bar.size = _left_bar.size
	for bar in [top_bar, bottom_bar, _left_bar, _right_bar]:
		bar.visible = _letterbox

	var finale := shot == 5
	var margin := picture.size.x * .077
	var scale_factor := minf(picture.size.x / 1920.0, picture.size.y / 804.0)
	var font_size := maxi(1, roundi(scale_factor * (76.0 if finale else 43.0)))
	var baseline := picture.position.y + picture.size.y * (.81 if finale else .824)
	title.add_theme_font_size_override("font_size", font_size)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if finale else HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(picture.position.x + margin, baseline)
	title.size = Vector2(picture.size.x - 2.0 * margin, font_size * 1.44)
	_rule.size = Vector2((104.0 if finale else 75.0) * scale_factor, maxf(1.0, 1.6 * scale_factor))
	_rule.position = Vector2(size.x * .5 - _rule.size.x * .5 if finale else title.position.x, baseline - 12.0 * scale_factor)


func set_showcase_locale(locale: String) -> void:
	_locale = LOCALES.find(locale)
	_set_title()


func _set_title() -> void:
	_font.base_font = SERIF_JP if _locale == 2 else SERIF_TC
	_font.fallbacks = [SERIF_TC, SANS_JP, SANS_TC] if _locale == 2 else [SERIF_JP, WENKAI_TC, SANS_TC, SANS_JP]
	_font.spacing_glyph = 3 if _locale == 1 else 1
	title.text = TITLES[shot][_locale]
	_layout_titles()


func _process(delta: float) -> void:
	advance(delta)
	score.fill()


func advance(delta: float) -> void:
	if running:
		elapsed = minf(CUTS[6], elapsed + delta)
		_pose()
		if elapsed == CUTS[6]:
			running = false
			score.sync(elapsed, running)


func seek(seconds: float) -> void:
	elapsed = clampf(seconds, 0.0, CUTS[6])
	_pose()
	score.sync(elapsed, running)


func _pose() -> void:
	var next := 0
	while next < 5 and elapsed >= CUTS[next + 1]:
		next += 1
	if next != shot:
		if shot >= 0:
			stages[shot].hide()
		shot = next
		stages[shot].show()
		_env.volumetric_fog_enabled = shot == 4
		_env.ambient_light_color = AMBIENT[shot]
		_set_title()

	var stage := stages[shot]
	var local: float = elapsed - CUTS[shot]
	var duration: float = CUTS[shot + 1] - CUTS[shot]
	var ease := smoothstep(0.0, duration, local)
	var motion: Array = DOLLIES[shot]
	var start: Vector3 = motion[0]
	var aim: Vector3 = motion[2]
	var sway: float = .043 if shot == 1 else .015
	camera.position = stage.position + start.lerp(motion[1], ease)
	camera.position += sway * Vector3(sin(local * 2.14), sin(local * 1.74 + 1.0), sin(local * 1.1) * .5)
	camera.look_at(stage.position + aim.lerp(motion[3], ease))
	camera.rotate_object_local(Vector3.BACK, sway * .24 * sin(local * 2.4))
	camera.fov = lerpf(motion[4], motion[5], ease)
	var focal := lerpf(motion[6], motion[7], ease)
	_lens.dof_blur_near_distance = minf(focal - 1.18, 5.0)
	_lens.dof_blur_far_distance = focal + 1.31
	stage.pose(shot, local, shot == 3 and score.key_down(local))

	var entrance := smoothstep(.15, .85 if shot == 5 else 1.65, local)
	var departure := 1.0 if shot == 5 else 1.0 - smoothstep(duration - 1.18, duration - .17, local)
	title.modulate.a = entrance * departure
	_rule.modulate.a = title.modulate.a * .85


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var key := (event as InputEventKey).keycode
	match key:
		KEY_SPACE:
			running = not running
			if running and elapsed == CUTS[6]:
				seek(0.0)
			else:
				score.sync(elapsed, running)
		KEY_R:
			running = true
			seek(0.0)
		KEY_L:
			_locale = (_locale + 1) % LOCALES.size()
			_set_title()
		KEY_B:
			_letterbox = not _letterbox
			_layout_titles()
		_:
			if key >= KEY_1 and key <= KEY_6:
				seek(CUTS[key - KEY_1])


func _claim_capture_directory(directory: String) -> Error:
	var parent_result := DirAccess.make_dir_recursive_absolute(directory.get_base_dir())
	# Creating the final directory claims the path before either run writes a PNG.
	return DirAccess.make_dir_absolute(directory) if parent_result == OK else parent_result


func _capture(directory: String) -> void:
	if not directory.is_absolute_path():
		directory = ProjectSettings.globalize_path("res://".path_join(directory))
	directory = directory.simplify_path()
	var result := _claim_capture_directory(directory)
	if result != OK:
		if result == ERR_ALREADY_EXISTS:
			push_error("Capture directory %s already exists. Choose a new path." % directory)
		else:
			push_error("Cannot create capture directory %s: %s" % [directory, error_string(result)])
		get_tree().quit(1)
		return

	var tree := get_tree()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_configure_viewport(viewport)
	tree.root.add_child(viewport)
	reparent(viewport, false)
	camera.make_current()

	for i in CAPTURES.size():
		seek(KEY_ART_TIMES[i])
		for frame in 10:
			await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var path := directory.path_join(CAPTURES[i] + ".png")
		result = image.save_png(path)
		if result != OK:
			push_error("Cannot write %s: %s" % [path, error_string(result)])
			tree.quit(1)
			return
		print("Saved ", path)
	tree.quit()
