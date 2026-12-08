extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
const SIZE := Vector2i(1920, 1080)
const ROW_MASK := """
shader_type spatial;
render_mode unshaded;
varying vec3 seat_row;
varying float back;
void vertex() {
	seat_row = INSTANCE_CUSTOM.rgb;
	back = NORMAL.z;
}
void fragment() {
	float coat = step(0.49, UV2.x) * step(UV2.x, 0.51);
	float measured_back = max(seat_row.r, seat_row.b) * coat * step(0.20, back);
	ALBEDO = mix(vec3(0.0, 1.0, 0.0), seat_row, measured_back);
}
"""

var _output := OS.get_environment("EDD_CAPTURE_DIR")


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	print("CAPTURE staging")
	root.size = SIZE
	GameSettings.load_settings()
	var director := TITLE.instantiate()
	director.save_path = GameSettings.settings_path()
	root.add_child(director)
	director.state.unlock_act(4)
	director.record_deflection(1.75)
	print("CAPTURE draw expected")
	await director.enter_act(4)
	var hall: Node = director.active_scene
	if not await _save_frame("before"):
		return
	print("CAPTURE first frame saved")
	if not await _save_figure_mask(hall.get_node("Audience"), "before-mask"):
		return
	(hall.get_node("HUD/BoardAction") as Button).pressed.emit()
	await hall.slide_change.finished
	if not await _save_frame("after"):
		return
	if not await _save_figure_mask(hall.get_node("Audience"), "after-mask"):
		return
	print("CAPTURE done")
	quit()


func _save_figure_mask(audience: Node, name: String) -> bool:
	# Keep the row colors for coat backs and mark all other figure pixels green.
	var shader := Shader.new()
	shader.code = ROW_MASK
	var mask := ShaderMaterial.new()
	mask.shader = shader
	var colors := [Color.BLACK, Color.MAGENTA, Color.CYAN, Color.YELLOW]
	var materials: Dictionary[MultiMeshInstance3D, Material] = {}
	var custom_data: Array[Color] = []
	var seat := 0
	for batch: MultiMeshInstance3D in audience.get_children():
		materials[batch] = batch.material_override
		batch.material_override = mask
		for instance in batch.multimesh.instance_count:
			custom_data.append(batch.multimesh.get_instance_custom_data(instance))
			var row: int = audience.figures[seat].row
			batch.multimesh.set_instance_custom_data(instance, colors[row] if row <= 3 else Color.BLACK)
			seat += 1
	var saved := await _save_frame(name)
	seat = 0
	for batch: MultiMeshInstance3D in materials:
		batch.material_override = materials[batch]
		for instance in batch.multimesh.instance_count:
			batch.multimesh.set_instance_custom_data(instance, custom_data[seat])
			seat += 1
	return saved


func _save_frame(name: String) -> bool:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != SIZE or image.save_png(_output.path_join(name + ".png")) != OK:
		printerr("CAPTURE ERROR: could not save 1920×1080 %s frame" % name)
		quit(1)
		return false
	return true
