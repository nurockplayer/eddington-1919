extends SceneTree
## Príncipe linen stays darker than skin under the night safelight.
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)


func _surfaces(figure: Node, material_name: String) -> Array:
	var found := []
	for mi in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for i in mesh.get_surface_count():
			var source := mesh.surface_get_material(i) as BaseMaterial3D
			if source != null and source.resource_name == material_name:
				found.append({"instance": mi, "index": i, "source": source, "active": mi.get_active_material(i)})
	return found


func _check_rays(main: Node, body: StaticBody3D, phase: String) -> void:
	var figure := body.get_node("figure") as Node3D
	var center := figure.global_position + Vector3.UP * 1.15
	body.collision_layer |= 1 << 19
	await physics_frame
	for offset in [0.0, -0.5, 0.5]:
		var target: Vector3 = center + Vector3.RIGHT * offset
		var query := PhysicsRayQueryParameters3D.create(target + Vector3.BACK, target - Vector3.BACK)
		query.collision_mask = 1 << 19
		var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
		check((not hit.is_empty() and hit.collider == body) if offset == 0.0 else hit.is_empty(),
			"%s %s interaction ray at offset %.1f" % [phase, body.get_meta("interact_id"), offset])
	body.collision_layer &= ~(1 << 19)


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.set_process(false)
	var figures := [main.world.eddington, main.world.cottingham]
	for figure in figures:
		await _check_rays(main, figure, "day")
	var linen_by_figure := []
	var skin_by_figure := []
	for figure in figures:
		var linens := _surfaces(figure, "E1919_linen")
		var skins := _surfaces(figure, "E1919_skin")
		var garment_tag := 20.0 if figure.get_meta("interact_id") == "eddington" else 19.0
		check(not linens.is_empty(), "%s has E1919_linen" % figure.name)
		check(not skins.is_empty(), "%s has E1919_skin" % figure.name)
		for item in linens:
			var print_material := item.active as ShaderMaterial
			check(print_material != null and print_material.shader == preload("res://shaders/figure_engraving.gdshader")
				and is_equal_approx(print_material.get_shader_parameter("figure_tag"), garment_tag),
				"%s daylight linen uses its engraved garment material" % figure.name)
			item["color"] = item.source.albedo_color
		for item in skins:
			item["color"] = item.active.albedo_color
		linen_by_figure.append(linens)
		skin_by_figure.append(skins)
	main._begin_night()
	for i in 600:
		if main.world.eddington.position == main.world.eddington_night:
			break
		await process_frame
	check(main.world.eddington.position == main.world.eddington_night, "night transition reaches Eddington's darkroom position")
	for figure in figures:
		await _check_rays(main, figure, "night")
	for figure_index in figures.size():
		var figure: Node = figures[figure_index]
		for item in linen_by_figure[figure_index]:
			var active := item.instance.get_active_material(item.index) as BaseMaterial3D
			check(active != null and active.albedo_color.r <= item.source.albedo_color.r * 0.6, "%s night linen is at most 60%% of source red" % figure.name)
			check(item.source.albedo_color == item.color, "%s source linen material is unchanged" % figure.name)
		for item in skin_by_figure[figure_index]:
			var active := item.instance.get_active_material(item.index) as BaseMaterial3D
			check(active == item.source and active.albedo_color == item.color,
				"%s night skin restores its unchanged mesh material" % figure.name)
	print("%d night dress checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)
