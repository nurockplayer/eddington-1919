extends Node3D

const Catalogue := preload("res://v3/astronomy/star_catalogue.gd")
const ROLL_RADIANS := PI / 90.0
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
var _legs: Array[MeshInstance3D] = []

@onready var _bus: EpicEventBus = $EpicEventBus
@onready var _cabin: Node3D = $Cabin
@onready var _caption: Label = $HUD/Controls/Caption
@onready var _action: Button = $HUD/Controls/ChartAction


func _ready() -> void:
	_build_cabin()
	_build_chart()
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
	_cabin.rotation.z = sin(_time * TAU / 11.0) * roll_amplitude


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


func _build_cabin() -> void:
	var hull := Color("#66656a")
	_box(Vector3(0, -0.05, 0), Vector3(3.8, 0.1, 4.0), hull)
	_box(Vector3(0, 2.48, 0), Vector3(3.8, 0.1, 4.0), hull)
	for x in [-1.85, 1.85]:
		_box(Vector3(x, 1.2, 0), Vector3(0.1, 2.4, 4.0), hull)
	_box(Vector3(0, 1.2, -1.55), Vector3(3.7, 2.4, 0.1), hull)

	var sky := _disc(Vector3(0.78, 1.46, -1.484), 0.34, Color("#879dc8"))
	sky.rotation.x = PI / 2.0
	var twilight := sky.material_override as StandardMaterial3D
	twilight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var wood := Color("#725946")
	_box(Vector3(0, 0.89, 0), Vector3(1.65, 0.07, 1.12), wood)
	for x in [-0.72, 0.72]:
		for z in [-0.47, 0.47]:
			_box(Vector3(x, 0.43, z), Vector3(0.08, 0.86, 0.08), wood)
	_box(Vector3(-0.63, 1.10, 0.08), Vector3(0.04, 0.35, 0.04), Color("#655647"))
	_box(Vector3(-0.63, 1.30, 0.08), Vector3(0.14, 0.06, 0.14), Color("#d4a260"))


func _build_chart() -> void:
	_box(Vector3(0, CHART_Y - 0.010, 0), Vector3(1.04, 0.018, 0.82), Color("#d0c5aa"))
	var catalogue := Catalogue.load_catalogue()
	var sun: Dictionary = catalogue.sun
	_sun_radius = tan(deg_to_rad(sun.angular_radius_arcsec / 3600.0)) * CHART_FOCAL_LENGTH_MM * 0.001
	_disc(Vector3(0, CHART_Y, 0), _sun_radius, Color("#775522"))
	for star: Dictionary in Catalogue.eclipse_stars_by_proximity(catalogue):
		var point := Catalogue.project_to_plate_mm(star.ra_deg, star.dec_deg,
			sun.ra_deg, sun.dec_deg, CHART_FOCAL_LENGTH_MM) * 0.001
		_disc(Vector3(point.x, CHART_Y, -point.y), 0.005, Color("#292d32"))

	for leg in range(2):
		_legs.append(_box(Vector3.ZERO, Vector3(0.014, 1.0, 0.014), Color("#a69677")))
	_place_dividers(Vector3(-0.37, CHART_Y, 0.26), Vector3(-0.31, CHART_Y, 0.26))


func _place_dividers(first: Vector3, second: Vector3) -> void:
	var hinge := (first + second) * 0.5 + Vector3(0, 0.16, -0.08)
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
	mesh.height = 0.004
	return _primitive(mesh, at, color)


func _box(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _primitive(mesh, at, color)


func _primitive(mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	_cabin.add_child(instance)
	return instance
