extends Node3D

const Catalogue := preload("res://v3/astronomy/star_catalogue.gd")
const GripScene := preload("assets/grip.glb")
const DividerLeg := preload("assets/divider_leg.glb")
const ROLL_RADIANS := PI / 60.0
const CHART_FOCAL_LENGTH_MM := 13000.0
const CHART_Y := 0.947
const DEFLECTIONS := [0.87, 1.75]
const METRES_PER_ARCSECOND := 0.10 # Enlarged comparison marks, separate from the sky projection.
const CAPTION_KEYS := ["voyage.chart", "voyage.newton", "voyage.comparison"]
const WORDS := {
	"en": [
		["The May eclipse puts the Sun among the Hyades.", "Set the dividers"],
		["Newton predicts 0.87″ at the Sun’s limb. The spacing is enlarged.", "Compare with Einstein"],
		["At the Sun’s limb, Newton predicts 0.87″ and Einstein predicts 1.75″. The spacing is enlarged."],
	],
	"ja": [
		["5月の日食では、太陽はヒアデス星団の中に見える。", "ディバイダーを置く"],
		["太陽の縁でのニュートンの予測は 0.87″。間隔は拡大表示。", "アインシュタインの予測と比べる"],
		["太陽の縁での予測はニュートンが 0.87″、アインシュタインが 1.75″。間隔は拡大表示。"],
	],
	"zh_TW": [
		["五月日食時，太陽會出現在畢宿星團中。", "放置分規"],
		["牛頓預測太陽邊緣的偏折為 0.87″。間距已放大。", "比較愛因斯坦的預測"],
		["在太陽邊緣，牛頓預測的偏折為 0.87″，愛因斯坦則為 1.75″。間距已放大。"],
	],
	"ko": [
		["5월 일식 때 태양은 히아데스 성단 사이에 놓입니다.", "디바이더 놓기"],
		["태양 가장자리에서 뉴턴의 예측은 0.87″입니다. 간격은 확대되어 있습니다.", "아인슈타인의 예측과 비교"],
		["태양 가장자리에서 뉴턴은 0.87″, 아인슈타인은 1.75″의 편향을 예측합니다. 간격은 확대되어 있습니다."],
	],
}

var roll_amplitude := ROLL_RADIANS
var _time := 0.0
var _step := 0
var _caption_key: String = CAPTION_KEYS[0]
var _sun_radius := 0.0
var _legs: Array[Node3D] = []
var _grip: Node3D

@onready var _bus: EpicEventBus = $EpicEventBus
@onready var _cabin: Node3D = $Cabin
@onready var _sea: ShaderMaterial = $NightSea.material_override
@onready var _caption: Label = $HUD/Controls/Caption
@onready var _action: Button = $HUD/Controls/ChartAction


func _ready() -> void:
	var finishes := _cabin_finishes()
	_apply_finishes($Cabin/Fittings, finishes, GeometryInstance3D.GI_MODE_STATIC)
	_build_chart(finishes)
	GameSettings.track_font(_caption, 24)
	GameSettings.track_font(_action, 22)
	V2Palette.bind_caption(_caption, V2Palette.serif_font,
		func() -> String: return WORDS[L.current()][CAPTION_KEYS.find(_caption_key)][0])
	_action.pressed.connect(_measure)
	_bus.settings_updated.connect(_apply_settings)
	_bus.caption_requested.connect(_show_caption)
	_sync_settings()
	_bus.enter_act(EpicEventBus.Act.VOYAGE)
	_bus.caption_requested.emit(CAPTION_KEYS[0], EpicEventBus.Act.VOYAGE)


func _process(delta: float) -> void:
	# The standalone director reads the shared Settings Case preference.
	_sync_settings()
	_time += delta
	show_roll_at(_time)


func show_roll_at(seconds: float) -> void:
	_cabin.rotation.z = -cos(seconds * TAU / 11.0) * roll_amplitude
	_sea.set_shader_parameter("wave_time", 0.0 if roll_amplitude == 0.0 else seconds)


func _sync_settings() -> void:
	if _bus.context.reduced_motion != GameSettings.reduced_motion or _bus.context.locale != L.current():
		_bus.update_settings({"reduced_motion": GameSettings.reduced_motion, "locale": L.current()})


func _apply_settings(prefs: Dictionary) -> void:
	roll_amplitude = 0.0 if prefs.reduced_motion else ROLL_RADIANS
	_show_caption(_caption_key, EpicEventBus.Act.VOYAGE)


func _show_caption(key: String, _act: EpicEventBus.Act) -> void:
	_caption_key = key
	V2Palette.refresh_caption(_caption)
	if _step < DEFLECTIONS.size():
		_action.text = WORDS[L.current()][_step][1]
		_action.add_theme_font_override("font", V2Palette.serif_font())


func _measure() -> void:
	var span: float = DEFLECTIONS[_step] * METRES_PER_ARCSECOND
	var mark := Vector3(_sun_radius + span, CHART_Y, 0)
	_disc(mark, 0.009, Color("#145852"))
	_place_dividers(Vector3(_sun_radius, CHART_Y, 0), mark)
	_step += 1
	_bus.caption_requested.emit(CAPTION_KEYS[_step], EpicEventBus.Act.VOYAGE)
	if _step == DEFLECTIONS.size():
		_action.hide()
		_bus.complete_act(EpicEventBus.Act.VOYAGE, {})


func _cabin_finishes() -> Dictionary:
	var steel_normal := preload("assets/metal_nor_gl.jpg")
	var steel_roughness := preload("assets/metal_rough.jpg")
	var wool_normal := preload("assets/wool_nor_gl.jpg")
	var wool_diffuse := preload("assets/wool_diffuse.jpg")
	var filament := _finish(Color("#fff4de"), 0.6)
	filament.emission_enabled = true
	filament.emission = Color("#ffd79b")
	filament.emission_energy_multiplier = 2.5
	var varnish := _finish(Color("#514a48"), 0.57, 0.0,
		preload("res://slice3d/assets/wood/wood_table_large_diff_2k.jpg"),
		preload("res://slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg"),
		preload("res://slice3d/assets/wood/wood_table_large_rough_2k.jpg"))
	varnish.clearcoat_enabled = true
	varnish.clearcoat = 0.30
	varnish.clearcoat_roughness = 0.35
	var wool := _finish(Color("#4b4c4c"), 0.88, 0.0, wool_diffuse, wool_normal)
	wool.uv1_scale = Vector3(3, 3, 1)
	var skin := _finish(Color("#b18069"), 0.68)
	skin.metallic_specular = 0.26
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_skin_mode = true
	skin.subsurf_scatter_strength = 0.14
	return {
		"Paint": _finish(Color("#d8cbb3"), 0.75, 0.0, preload("assets/paint_diffuse.jpg"),
			preload("assets/paint_nor_gl.jpg"), preload("assets/paint_rough.jpg")),
		"Deck": _finish(Color("#89817a"), 0.62, 0.0, preload("assets/deck_diffuse.jpg"),
			preload("assets/deck_nor_gl.jpg"), preload("assets/deck_rough.jpg")),
		"Varnish": varnish,
		"Steel": _finish(Color("#66717e"), 0.62, 0.40, null, steel_normal, steel_roughness),
		"CreamSteel": _finish(Color("#aaa18d"), 0.65, 0.12, null, steel_normal, steel_roughness),
		# The bench's lacquered brass colour, over a restrained scan for micro-surface detail.
		"Brass": _finish(Color(0.745, 0.588, 0.333), 0.43, 0.72, null, steel_normal, steel_roughness),
		"Shade": _finish(Color("#333633"), 0.62, 0.39, null, steel_normal, steel_roughness),
		"Reflector": _finish(Color("#ebe0c5"), 0.53),
		"Filament": filament,
		"Wool": wool,
		"Lining": _finish(Color("#d6cbb6"), 0.88, 0.0, wool_diffuse, wool_normal),
		"Paper": _finish(Color("#e5d6b8"), 0.86, 0.0,
			preload("res://slice3d/assets/ledger/paper001_color.jpg"), null,
			preload("res://slice3d/assets/ledger/paper001_roughness.jpg")),
		"Skin": skin,
		"Nail": _finish(Color("#bb9587"), 0.38),
	}


func _finish(color: Color, roughness: float, metalness := 0.0,
		diffuse: Texture2D = null, normal: Texture2D = null,
		roughness_map: Texture2D = null) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = diffuse
	material.roughness = roughness
	material.roughness_texture = roughness_map
	material.metallic = metalness
	material.normal_enabled = normal != null
	material.normal_texture = normal
	material.normal_scale = 0.38
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


func _apply_finishes(model: Node3D, materials: Dictionary,
		gi_mode: GeometryInstance3D.GIMode) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.gi_mode = gi_mode
		for index in range(mesh.mesh.get_surface_count()):
			var finish_name := mesh.mesh.surface_get_material(index).resource_name
			mesh.set_surface_override_material(index, materials[finish_name])
			if finish_name == "Filament":
				mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			if finish_name in ["Filament", "Paper"]:
				# The nearly flat page receives the dividers' shadows without self-shadowing.
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_chart(finishes: Dictionary) -> void:
	var catalogue := Catalogue.load_catalogue()
	var sun: Dictionary = catalogue.sun
	_sun_radius = tan(deg_to_rad(sun.angular_radius_arcsec / 3600.0)) * CHART_FOCAL_LENGTH_MM * 0.001
	_disc(Vector3(0, CHART_Y, 0), _sun_radius, Color("#775522"))
	for star: Dictionary in Catalogue.eclipse_stars_by_proximity(catalogue):
		var point := Catalogue.project_to_plate_mm(star.ra_deg, star.dec_deg,
			sun.ra_deg, sun.dec_deg, CHART_FOCAL_LENGTH_MM) * 0.001
		_disc(Vector3(point.x, CHART_Y, -point.y), 0.005, Color("#292d32"))

	for index in range(2):
		var leg := DividerLeg.instantiate() as Node3D
		_cabin.add_child(leg)
		_apply_finishes(leg, finishes, GeometryInstance3D.GI_MODE_DYNAMIC)
		_legs.append(leg)
	_grip = GripScene.instantiate() as Node3D
	_cabin.add_child(_grip)
	_apply_finishes(_grip, finishes, GeometryInstance3D.GI_MODE_DYNAMIC)
	_place_dividers(Vector3(-0.371, CHART_Y, 0.235), Vector3(-0.208, CHART_Y, 0.207))


func _place_dividers(first: Vector3, second: Vector3) -> void:
	var hinge := (first + second) * 0.5 + Vector3(0, 0.182, -0.043)
	_grip.position = hinge
	var tips := [first, second]
	for index in range(_legs.size()):
		var arm := _legs[index]
		var tip: Vector3 = tips[index]
		var direction := hinge - tip
		arm.position = (hinge + tip) * 0.5
		arm.quaternion = Quaternion(Vector3.UP, direction.normalized())
		arm.scale.y = direction.length()


func _disc(at: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.0008
	return _primitive(mesh, at, color)


func _primitive(mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	_cabin.add_child(instance)
	return instance
