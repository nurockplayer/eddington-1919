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
	ALBEDO = seat_row * coat * step(0.20, back);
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
	if not await _save_frame("before"):
		return
	print("CAPTURE first frame saved")
	var hall: Node = director.active_scene
	(hall.get_node("HUD/BoardAction") as Button).pressed.emit()
	await hall.slide_change.finished
	if not await _save_frame("after"):
		return

	# Mark the visible rear-facing wool per row with the same depth and camera.
	var audience := hall.get_node("Audience")
	var shader := Shader.new()
	shader.code = ROW_MASK
	var mask := ShaderMaterial.new()
	mask.shader = shader
	var colors := [Color.BLACK, Color.MAGENTA, Color.CYAN, Color.YELLOW]
	var seat := 0
	for batch: MultiMeshInstance3D in audience.get_children():
		batch.material_override = mask
		for instance in batch.multimesh.instance_count:
			var row: int = audience.figures[seat].row
			batch.multimesh.set_instance_custom_data(instance, colors[row] if row <= 3 else Color.BLACK)
			seat += 1
	if not await _save_frame("row-mask"):
		return
	print("CAPTURE done")
	quit()


func _save_frame(name: String) -> bool:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != SIZE or image.save_png(_output.path_join(name + ".png")) != OK:
		printerr("CAPTURE ERROR: could not save 1920×1080 %s frame" % name)
		quit(1)
		return false
	return true
