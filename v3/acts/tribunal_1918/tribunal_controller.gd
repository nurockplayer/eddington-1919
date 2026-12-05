extends Node3D

signal stance_filed(stance: StringName)

const Paper := preload("res://v3/acts/tribunal_1918/tribunal_paper.gd")
const Records := preload("res://v3/acts/tribunal_1918/tribunal_records.gd")
const FolderBase := preload("res://v3/acts/tribunal_1918/assets/folder_base.glb")
const FolderCover := preload("res://v3/acts/tribunal_1918/assets/folder_cover.glb")

const DESK_HEIGHT := 0.761
const PAPER_HEIGHT := 0.777
const BLOTTER := Rect2(-0.34, 0.013, 0.68, 0.48)
const FILED := Vector3(-0.165, PAPER_HEIGHT, 0.115)
const LANDED := Vector3(0.17, PAPER_HEIGHT, 0.143)
const DECLARATION_HOMES := [Vector3(-0.535, DESK_HEIGHT, 0.264), Vector3(0.545, DESK_HEIGHT, 0.384)]
const STOCK := Color("#dac7a4")
const GREY_DAY := Color(0.68, 0.78, 0.91)
const AUTUMN_LIGHT := Color(1.0, 0.81, 0.54)
const DRAG_THRESHOLD := 8.0

@export var reduced_motion := false
var folios: Array[Paper] = []
var covers: Array[Node3D] = []
var declarations: Array[Paper] = []
var inspected_count := 0
var reading_index := -1 # Dossiers first, then declarations.
var stance: StringName
var stamped := false
var armistice := false
var imprint: Label3D
var newspaper: Paper
var manifest: Paper

var _dragging := -1
var _drag_origin: Vector2
var _drag_moved := false
var _reading_home: Transform3D
var _paper_motion: Tween
var _stamp_home: Vector3

@onready var camera: Camera3D = $Seat
@onready var stamp: Node3D = $Stamp
@onready var _stamp_model: MeshInstance3D = $Stamp/StampModel/official_stamp
@onready var _stamp_triangles := _stamp_model.mesh.generate_triangle_mesh()
@onready var window_light: SpotLight3D = $WindowLight
@onready var window_material: ShaderMaterial = $Window.material_override


func _ready() -> void:
	reduced_motion = reduced_motion or "--reduced-motion" in OS.get_cmdline_user_args()
	window_material.set_shader_parameter("motion", 0.0 if reduced_motion else 1.0)
	camera.make_current()
	_stamp_home = stamp.position
	_lay_out_dossiers()
	_lay_out_ruling()
	_lay_out_armistice()


func _sheet(at: Vector3, dimensions: Vector2, tint := STOCK) -> Paper:
	var sheet := Paper.new()
	sheet.position = at
	sheet.build(dimensions, tint)
	add_child(sheet)
	return sheet


func _lay_out_dossiers() -> void:
	for index in range(Records.FOLIOS.size()):
		var text: Array = Records.FOLIOS[index]
		var folder: Node3D = FolderBase.instantiate()
		folder.position = Vector3(-0.485 + 0.32 * index, 0.761, -0.215)
		add_child(folder)

		var cover := Node3D.new()
		cover.position = Vector3(-0.1355, 0.015, 0)
		folder.add_child(cover)
		cover.add_child(FolderCover.instantiate())
		var docket := Paper.new()
		docket.position = Vector3(0.1355, 0.005, -0.043)
		docket.build(Vector2(0.231, 0.049), STOCK.darkened(0.06))
		cover.add_child(docket)
		docket.print_text(text[0], 0.0, 0.00022)
		covers.append(cover)

		var folio := _sheet(folder.position + Vector3.UP * 0.010, Vector2(0.25, 0.283))
		folio.print_text(text[1], -0.116, 0.00018)
		folio.rule(-0.102, Paper.INK, 0.213)
		folio.print_text(text[2], -0.078, 0.00038)
		folio.print_text(text[3], -0.052, 0.00021)
		folio.print_text(text[4], 0.026, 0.000213)
		folio.rule(0.097, Paper.INK, 0.213)
		folio.print_text(text[5], 0.108, 0.000174)
		folio.print_text("Return this leaf  ·  click the paper or Esc", 0.126, 0.000172)
		folios.append(folio)

	for index in range(Records.DECLARATIONS.size()):
		var text: Array = Records.DECLARATIONS[index]
		var slip := _sheet(DECLARATION_HOMES[index], Vector2(0.269, 0.150), Color("#ddc59c"))
		slip.print_text(text[0], -0.055, 0.00022)
		slip.rule(-0.042, Paper.INK, 0.22)
		slip.print_text(text[1], -0.005, 0.00023)
		slip.print_text("A. S. Eddington  ·  reconstructed declaration", 0.050, 0.000175)
		slip.print_text("Return this slip  ·  click the paper or Esc", 0.065, 0.000172)
		declarations.append(slip)


func _lay_out_ruling() -> void:
	var guide := _sheet(Vector3(0.544, DESK_HEIGHT, 0.047), Vector2(0.276, 0.142))
	guide.print_text("CLERK’S CASE INDEX", -0.049, 0.00025)
	guide.rule(-0.035, Paper.INK, 0.23)
	guide.print_text("Read the folders in order  ·  1, 2, 3\nClick a slip to read  ·  Shift+4 / Shift+5\nDrag a slip to the blotter  ·  4 or 5\nPress the brass stamp  ·  Space", 0.009, 0.000228)
	guide.print_text("Guildhall  /  Cambridge", 0.054, 0.000174)

	var ruling := _sheet(Vector3(0, PAPER_HEIGHT, 0.341), Vector2(0.355, 0.238))
	ruling.print_text("CAMBRIDGE BOROUGH TRIBUNAL", -0.091, 0.00024)
	ruling.rule(-0.075, Paper.INK, 0.3)
	ruling.print_text("Exemption order  ·  11 July 1918", -0.053, 0.00026)
	ruling.print_text("Twelve months on condition that Eddington\ncontinue his present work. The tribunal gave\nparticular regard to the coming eclipse.",
		-0.003, 0.000235)
	ruling.print_text("Historical summary  ·  expedition imprint reconstructed", 0.094, 0.000177)
	imprint = ruling.print_text("EXEMPT\nCONDITIONAL: PRÍNCIPE EXPEDITION · 29 MAY 1919",
		0.056, 0.00024, Paper.CRIMSON)
	imprint.rotation.y = 0.025
	imprint.hide()
	Paper.print_on($InkPad, "EXEMPT — CONDITIONAL:\nECLIPSE 1919",
		Vector3(0, 0.016, -0.079), 0.00017)


func _lay_out_armistice() -> void:
	newspaper = _sheet(Vector3(0.544, DESK_HEIGHT + 0.003, 0.047), Vector2(0.282, 0.152),
		Color("#cbc2ac"))
	newspaper.print_text("11 NOVEMBER 1918", -0.056, 0.00018)
	newspaper.print_text("ARMISTICE", -0.034, 0.00040)
	newspaper.rule(-0.016, Paper.INK, 0.23)
	newspaper.print_text("The fighting on the Western Front has stopped.\nRationing continues. Some objectors remain in prison.",
		0.013, 0.000191)
	newspaper.print_text("Turn the clipping  ·  Enter", 0.057, 0.000206)
	newspaper.hide()

	manifest = _sheet(LANDED, Vector2(0.299, 0.190), Color("#dfcb9e"))
	manifest.print_text("EXPEDITION SHIPPING MANIFEST", -0.069, 0.000224)
	manifest.rule(-0.053, Paper.INK, 0.26)
	manifest.print_text("Príncipe  ·  Eclipse of 29 May 1919", -0.034, 0.00024)
	manifest.print_text("A. S. Eddington and E. T. Cottingham\nTelescope, coelostat and clock drive\nPhotographic plates and dark slides",
		0.016, 0.000227)
	manifest.print_text("Working copy  ·  reconstructed", 0.069, 0.000177)
	manifest.hide()


func inspect_document(index: int) -> bool:
	if reading_index != -1 or stamped or _paper_is_moving():
		return false
	if index < folios.size():
		if index > inspected_count:
			return false
		inspected_count = maxi(inspected_count, index + 1)
	elif not _can_file():
		return false
	reading_index = index
	_reading_home = _document(index).global_transform
	var presentation := camera.global_transform * Transform3D(Basis(Vector3.RIGHT, PI / 2),
		Vector3(0, 0.006, -0.355))
	_move_document(index, presentation, 1.87)
	return true


func close_document() -> void:
	var index := reading_index
	reading_index = -1
	_move_document(index, _reading_home, 0.0)


func _document(index: int) -> Paper:
	return folios[index] if index < folios.size() else declarations[index - folios.size()]


func _paper_is_moving() -> bool:
	return _paper_motion != null and _paper_motion.is_running()


func _move_document(index: int, pose: Transform3D, hinge: float) -> void:
	if _paper_is_moving():
		_paper_motion.kill()
	var paper := _document(index)
	if reduced_motion:
		paper.global_transform = pose
		if index < folios.size():
			covers[index].rotation.z = hinge
		return
	_paper_motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_paper_motion.tween_property(paper, "global_transform", pose, 0.24)
	if index < folios.size():
		_paper_motion.tween_property(covers[index], "rotation:z", hinge, 0.20)


func _can_file() -> bool:
	return inspected_count == folios.size() and reading_index == -1 and not stamped and not _paper_is_moving()


func select_stance(index: int) -> bool:
	if not _can_file():
		return false
	stance = Records.STANCES[index]
	declarations[1 - index].position = DECLARATION_HOMES[1 - index]
	declarations[index].position = FILED
	return true


func press_stamp() -> bool:
	if not _can_file() or stance == &"":
		return false
	stamped = true
	stance_filed.emit(stance)
	if reduced_motion:
		_press_ink()
		newspaper.show()
		return true

	var swing := create_tween().set_trans(Tween.TRANS_SINE)
	swing.tween_property(stamp, "position", Vector3(0, 0.935, 0.397), 0.24)
	swing.tween_property(stamp, "position:y", PAPER_HEIGHT + 0.001, 0.14).set_ease(Tween.EASE_IN)
	swing.tween_callback(_press_ink)
	swing.tween_property(imprint, "modulate:a", 1.0, 0.14)
	swing.parallel().tween_property(stamp, "position:y", 0.935, 0.14)
	swing.tween_property(stamp, "position", _stamp_home, 0.23)
	swing.tween_callback(newspaper.show)
	return true


func _press_ink() -> void:
	imprint.modulate.a = 1.0 if reduced_motion else 0.29
	imprint.show()
	$StampThud.play()


func begin_armistice() -> bool:
	if armistice or not newspaper.visible:
		return false
	armistice = true
	newspaper.position.x = 0.509
	newspaper.rotation.y = -0.09
	$ChurchBells.play()
	if reduced_motion:
		_armistice_light(1.0)
		manifest.show()
		return true

	var clearing := create_tween().set_trans(Tween.TRANS_SINE)
	clearing.tween_method(_armistice_light, 0.0, 1.0, 1.85)
	clearing.parallel().tween_callback(_deliver_manifest).set_delay(0.88)
	return true


func _armistice_light(amount: float) -> void:
	window_light.light_color = GREY_DAY.lerp(AUTUMN_LIGHT, amount)
	window_light.light_energy = lerpf(1.45, 4.0, amount)
	window_light.spot_angle = lerpf(53.0, 17.0, amount)
	window_material.set_shader_parameter("rain", lerpf(1.0, 0.28, amount))
	window_material.set_shader_parameter("armistice", amount)


func _deliver_manifest() -> void:
	manifest.position = LANDED + Vector3(0.02, 0.16, -0.12)
	manifest.rotation = Vector3(-0.30, 0.13, 0.14)
	manifest.show()
	var landing := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD)
	landing.tween_property(manifest, "position", LANDED, 0.55).set_ease(Tween.EASE_IN)
	landing.tween_property(manifest, "rotation", Vector3(0, 0.065, 0), 0.55)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and _dragging == -1:
		var key: Key = event.keycode
		if event.shift_pressed:
			if event.physical_keycode == KEY_4 or event.physical_keycode == KEY_5:
				key = event.physical_keycode
			elif key == KEY_DOLLAR:
				key = KEY_4
			elif key == KEY_PERCENT:
				key = KEY_5
		match key:
			KEY_1, KEY_2, KEY_3:
				inspect_document(key - KEY_1)
			KEY_4, KEY_5:
				var index := key - KEY_4
				if event.shift_pressed:
					inspect_document(folios.size() + index)
				else:
					select_stance(index)
			KEY_SPACE:
				press_stamp()
			KEY_ENTER:
				begin_armistice()
			KEY_ESCAPE:
				if reading_index != -1:
					close_document()
				else:
					get_tree().quit()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pick_up(event.position)
		elif _dragging != -1:
			_drop_declaration(event.position)
	elif event is InputEventMouseMotion and _dragging != -1:
		_drag_moved = _drag_moved or event.position.distance_to(_drag_origin) >= DRAG_THRESHOLD
		if not _drag_moved:
			return
		var point: Variant = _desk_point(event.position, PAPER_HEIGHT + 0.014)
		if point != null:
			declarations[_dragging].position = point


func _pick_up(pointer: Vector2) -> void:
	if reading_index != -1:
		if _document(reading_index).hit(camera, pointer):
			close_document()
		return

	for index in range(folios.size()):
		if folios[index].hit(camera, pointer):
			inspect_document(index)
			return

	if newspaper.visible and newspaper.hit(camera, pointer):
		begin_armistice()
		return

	if _can_file():
		for index in range(declarations.size()):
			if declarations[index].hit(camera, pointer):
				_dragging = index
				_drag_origin = pointer
				_drag_moved = false
				return
		var world_to_mesh := _stamp_model.global_transform.affine_inverse()
		var origin := world_to_mesh * camera.project_ray_origin(pointer)
		var direction := world_to_mesh.basis * camera.project_ray_normal(pointer)
		if not _stamp_triangles.intersect_ray(origin, direction).is_empty():
			press_stamp()


func _drop_declaration(pointer: Vector2) -> void:
	var index := _dragging
	_dragging = -1
	if not _drag_moved and pointer.distance_to(_drag_origin) < DRAG_THRESHOLD:
		inspect_document(folios.size() + index)
		return
	var point: Variant = _desk_point(pointer, PAPER_HEIGHT)
	if point != null and BLOTTER.has_point(Vector2(point.x, point.z)):
		select_stance(index)
	else:
		declarations[index].position = FILED if stance == Records.STANCES[index] else DECLARATION_HOMES[index]


func _desk_point(pointer: Vector2, height: float) -> Variant:
	return Plane(Vector3.UP, height).intersects_ray(camera.project_ray_origin(pointer),
		camera.project_ray_normal(pointer))
