extends Node3D

const Catalogue := preload("res://v3/astronomy/star_catalogue.gd")
const PlayerHand := preload("res://v3/assets/player_hand/player_hand.tscn")
const DividerHinge := preload("assets/divider_hinge.glb")
const DividerLeg := preload("assets/divider_leg.glb")
const ROLL_RADIANS := PI / 60.0
const FIELD_PATH := "res://v3/acts/act2_voyage/field_1919.json"
const FIELD_MIN := Vector2(61.25, 14.0) # 4h05m, +14°
const FIELD_MAX := Vector2(72.50, 28.0) # 4h50m, +28°
const CHART_METRES_PER_DEGREE := 0.050
const STARBOARD_BEARING := 254.4 # Scene -Z; an estimated ship heading for the estimated fix.
const CHART_Y := 0.947
const CAPTION_KEYS := ["voyage.chart", "voyage.newton", "voyage.comparison"]
const WORDS := {
	"en": [
		["The May eclipse puts the Sun among the Hyades.", "Set the dividers"],
		["The dividers span the gap to Aldebaran. Newton predicts 0.87″ at the Sun’s limb.", "Compare with Einstein"],
		["At the Sun’s limb, Newton predicts 0.87″ and Einstein predicts 1.75″."],
	],
	"ja": [
		["5月の日食では、太陽はヒアデス星団の中に見える。", "ディバイダーを置く"],
		["ディバイダーでアルデバランまでの間隔を取る。太陽の縁でのニュートンの予測は 0.87″。", "アインシュタインの予測と比べる"],
		["太陽の縁での予測はニュートンが 0.87″、アインシュタインが 1.75″。"],
	],
	"zh_TW": [
		["五月日食時，太陽會出現在畢宿星團中。", "放置分規"],
		["分規取的是到畢宿五的間距。牛頓預測太陽邊緣的偏折為 0.87″。", "比較愛因斯坦的預測"],
		["在太陽邊緣，牛頓預測的偏折為 0.87″，愛因斯坦則為 1.75″。"],
	],
	"ko": [
		["5월 일식 때 태양은 히아데스 성단 사이에 놓입니다.", "디바이더 놓기"],
		["디바이더로 알데바란까지의 간격을 잽니다. 태양 가장자리에서 뉴턴의 예측은 0.87″입니다.", "아인슈타인의 예측과 비교"],
		["태양 가장자리에서 뉴턴은 0.87″, 아인슈타인은 1.75″의 편향을 예측합니다."],
	],
}

var roll_amplitude := ROLL_RADIANS
var _time := 0.0
var _step := 0
var _caption_key: String = CAPTION_KEYS[0]
var _sun_limb: Vector3
var _reference_star: Vector3
var _legs: Array[Node3D] = []
var _grip: Node3D
var _divider_hinge: Node3D

@onready var _bus: EpicEventBus = $EpicEventBus
@onready var _cabin: Node3D = $Cabin
@onready var _sea: ShaderMaterial = $NightSea.material_override
@onready var _caption: Label = $HUD/Controls/Caption
@onready var _action: Button = $HUD/Controls/ChartAction


func _ready() -> void:
	var finishes := _cabin_finishes()
	_apply_finishes($Cabin/Fittings, finishes, GeometryInstance3D.GI_MODE_STATIC)
	var field: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIELD_PATH))
	_build_chart(finishes, field.additional_chart_stars)
	_build_sky(field)
	_action.pressed.connect(_measure)
	_bus.settings_updated.connect(_apply_settings)
	_bus.caption_requested.connect(_show_caption)
	_sync_settings()
	V3Soundscape.attach(self, _bus, _caption)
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
	_caption.text = WORDS[L.current()][CAPTION_KEYS.find(key)][0]
	if _step < CAPTION_KEYS.size() - 1:
		_action.text = WORDS[L.current()][_step][1]


func _measure() -> void:
	if _step == 0:
		_place_dividers(_sun_limb, _reference_star)
	_step += 1
	_bus.caption_requested.emit(CAPTION_KEYS[_step], EpicEventBus.Act.VOYAGE)
	if _step == CAPTION_KEYS.size() - 1:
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
	filament.emission_energy_multiplier = 12.0
	var glass := ShaderMaterial.new()
	glass.shader = preload("bulb_glass.gdshader")
	var reflector := _finish(Color("#eee0bc"), 0.65)
	# The shade lining reflects the enclosed bulb; its contribution stays inside the shade.
	reflector.emission_enabled = true
	reflector.emission = Color("#ffdbad")
	reflector.emission_energy_multiplier = 0.75
	var paper := _finish(Color("#e0d7c4"), 0.94, 0.0,
		preload("res://slice3d/assets/ledger/paper001_color.jpg"), null,
		preload("res://slice3d/assets/ledger/paper001_roughness.jpg"))
	paper.metallic_specular = 0.13
	var chart_paper := paper.duplicate() as StandardMaterial3D
	# Keep the hand's shading while removing its detached shadow from the page.
	chart_paper.disable_receive_shadows = true
	var cream_steel := _finish(Color("#aaa18d"), 0.65, 0.12, null, steel_normal, steel_roughness)
	var varnish := _finish(Color("#514a48"), 0.57, 0.0,
		preload("res://slice3d/assets/wood/wood_table_large_diff_2k.jpg"),
		preload("res://slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg"),
		preload("res://slice3d/assets/wood/wood_table_large_rough_2k.jpg"))
	varnish.clearcoat_enabled = true
	varnish.clearcoat = 0.30
	varnish.clearcoat_roughness = 0.35
	var wool := _finish(Color("#d2c6b6"), 0.88, 0.0, wool_diffuse, wool_normal)
	wool.uv1_scale = Vector3(3, 3, 1)
	var sole := ShaderMaterial.new()
	sole.shader = preload("sole.gdshader")
	sole.set_shader_parameter("wood", preload("assets/deck_diffuse.jpg"))
	sole.set_shader_parameter("wood_normal", preload("assets/deck_nor_gl.jpg"))
	return {
		"Paint": _finish(Color("#dedad7"), 0.75, 0.0, preload("assets/paint_diffuse.jpg"),
			preload("assets/paint_nor_gl.jpg"), preload("assets/paint_rough.jpg")),
		"Deck": _finish(Color("#a79788"), 0.30, 0.0, preload("assets/deck_diffuse.jpg"),
			preload("assets/deck_nor_gl.jpg")),
		"Sole": sole,
		"Varnish": varnish,
		"Steel": _finish(Color("#66717e"), 0.62, 0.40, null, steel_normal, steel_roughness),
		"CreamSteel": cream_steel,
		"SideRivets": cream_steel,
		# The bench's lacquered brass colour, over a restrained scan for micro-surface detail.
		"Brass": _finish(Color(0.745, 0.588, 0.333), 0.43, 0.72, null, steel_normal, steel_roughness),
		"Shade": _finish(Color("#333633"), 0.62, 0.39, null, steel_normal, steel_roughness),
		"Reflector": reflector,
		"GlassBulb": glass,
		"Filament": filament,
		"Wool": wool,
		"Paper": paper,
		"ChartPaper": chart_paper,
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
			if finish_name in ["GlassBulb", "Filament", "Reflector"]:
				mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			if finish_name in ["GlassBulb", "Filament", "Reflector", "Paper", "ChartPaper", "SideRivets"]:
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_chart(finishes: Dictionary, additional_stars: Array) -> void:
	var catalogue := Catalogue.load_catalogue()
	var sun: Dictionary = catalogue.sun
	var center := _chart_position(sun.ra_deg, sun.dec_deg)
	var radius: float = sun.angular_radius_arcsec * CHART_METRES_PER_DEGREE / 3600.0
	var limb := TorusMesh.new()
	limb.inner_radius = radius - 0.00055
	limb.outer_radius = radius + 0.00055
	limb.rings = 48
	limb.ring_segments = 8
	_ink(limb, center, Color("#665a46"))

	for ra: float in [FIELD_MIN.x, 65.0, 68.75, FIELD_MAX.x]:
		_rule(_chart_position(ra, FIELD_MIN.y), _chart_position(ra, FIELD_MAX.y))
	for dec in range(14, 29, 2):
		_rule(_chart_position(FIELD_MIN.x, dec), _chart_position(FIELD_MAX.x, dec))

	for star: Dictionary in catalogue.stars:
		var angles := Vector2(star.ra_deg, star.dec_deg)
		if angles.clamp(FIELD_MIN, FIELD_MAX) != angles:
			continue
		var point := _chart_position(angles.x, angles.y)
		_star_dot(point, star.v_mag)
		if star.catalog_id == "HIP 21421":
			_reference_star = point
	for star: Array in additional_stars:
		_star_dot(_chart_position(star[1], star[2]), star[3])
	_sun_limb = center + center.direction_to(_reference_star) * radius

	var note := PlaneMesh.new()
	note.size = Vector2(0.32, 0.10)
	var pencil := _ink(note, Vector3(0.287, CHART_Y, 0.08), Color.WHITE)
	pencil.albedo_texture = preload("assets/pencil_predictions.svg")
	pencil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for index in range(2):
		var leg := DividerLeg.instantiate() as Node3D
		_cabin.add_child(leg)
		_apply_finishes(leg, finishes, GeometryInstance3D.GI_MODE_DYNAMIC)
		# The subpixel points seed stippled area-light shadows on the page.
		for mesh: MeshInstance3D in leg.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_legs.append(leg)
	_divider_hinge = DividerHinge.instantiate() as Node3D
	_cabin.add_child(_divider_hinge)
	_apply_finishes(_divider_hinge, finishes, GeometryInstance3D.GI_MODE_DYNAMIC)
	_grip = PlayerHand.instantiate() as Node3D
	_cabin.add_child(_grip)
	_grip.set_pose(&"Dividers")
	_grip.basis = Basis.looking_at(Vector3(0.79, 0.19, -0.58), Vector3.UP) * Basis(Vector3.BACK, deg_to_rad(-45.0))
	_place_dividers(_sun_limb + Vector3.UP * 0.025, _reference_star + Vector3.UP * 0.025)


func _build_sky(field: Dictionary) -> void:
	# PyEphem topocentric positions at 00:51 UT, 9 March 1919.
	# The observer at 52.7° N, 5.2° W is a route estimate (see LICENSES.md).
	var moon := _sky_direction(field.moon_az_alt_deg[0], field.moon_az_alt_deg[1])
	var sun := _sky_direction(field.sun_az_alt_deg[0], field.sun_az_alt_deg[1])
	_sea.set_shader_parameter("moon_direction", moon)
	_sea.set_shader_parameter("moon_sunward", (sun - moon * sun.dot(moon)).normalized())
	_sea.set_shader_parameter("moon_radius", deg_to_rad(field.moon_diameter_arcsec / 7200.0))
	_sea.set_shader_parameter("moon_lit_fraction", field.moon_lit_fraction)
	var stars := PackedVector4Array()
	for star: Array in field.sky_stars:
		var star_direction := _sky_direction(star[1], star[2])
		stars.append(Vector4(star_direction.x, star_direction.y, star_direction.z, star[3]))
	_sea.set_shader_parameter("stars", stars)
	$Moonlight.look_at($Moonlight.global_position - moon, Vector3.UP)


func _sky_direction(azimuth: float, altitude: float) -> Vector3:
	var bearing := deg_to_rad(azimuth - STARBOARD_BEARING)
	var elevation := deg_to_rad(altitude)
	return Vector3(sin(bearing) * cos(elevation), sin(elevation), -cos(bearing) * cos(elevation))


func _place_dividers(first: Vector3, second: Vector3) -> void:
	var hinge := (first + second) * 0.5 + Vector3(0, 0.182, -0.043)
	_divider_hinge.position = hinge
	_grip.position = hinge + Vector3(0.0, 0.003, 0.009) - _grip.basis * _grip.contact
	var tips := [first, second]
	for index in range(_legs.size()):
		var arm := _legs[index]
		var tip: Vector3 = tips[index]
		var direction := hinge - tip
		arm.position = (hinge + tip) * 0.5
		arm.quaternion = Quaternion(Vector3.UP, direction.normalized())
		arm.scale.y = direction.length()


func _chart_position(ra: float, dec: float) -> Vector3:
	# North away from the seat, east left. RA is scaled at the chart's central declination.
	var x := -0.13 - (ra - 66.875) * cos(deg_to_rad(21.0)) * CHART_METRES_PER_DEGREE
	return Vector3(x, CHART_Y, (21.0 - dec) * CHART_METRES_PER_DEGREE)


func _star_dot(at: Vector3, magnitude: float) -> void:
	var radius := clampf(0.0036 * pow(2.512, -0.30 * (magnitude - 2.0)), 0.0009, 0.0051)
	var dot_mesh := CylinderMesh.new()
	dot_mesh.top_radius = radius
	dot_mesh.bottom_radius = radius
	dot_mesh.height = 0.0002
	dot_mesh.radial_segments = 12
	_ink(dot_mesh, at + Vector3.UP * 0.0002, Color("#36352f"))


func _rule(from: Vector3, to: Vector3) -> void:
	var line := BoxMesh.new()
	line.size = (to - from).abs() + Vector3(0.0009, 0.0001, 0.0009)
	_ink(line, (from + to) * 0.5, Color("#b6aa93"))


func _ink(mesh: PrimitiveMesh, at: Vector3, color: Color) -> StandardMaterial3D:
	var instance := MeshInstance3D.new()
	var material := _finish(color, 1.0)
	material.metallic_specular = 0.0
	material.disable_receive_shadows = true
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cabin.add_child(instance)
	return material
