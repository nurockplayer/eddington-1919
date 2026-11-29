extends SceneTree
## Pinhole crescents under the palms: placed in the shade, shaped by the sky's
## own Sun-and-Moon frame, lit only while sunlight reaches the ground.
const Sim := preload("res://scripts/eclipse_sim.gd")
const World := preload("res://scripts/world_builder.gd")
const SunCrescents := preload("res://scripts/sun_crescents.gd")
var checks := 0
var failures := 0


class LayoutWorld extends World:
	var shrub_layouts := {}

	func _init(camp: Node3D) -> void:
		super(camp)

	func multimesh(id: String, xforms: Array, group := "") -> Array:
		if group == "veg_shrub":
			shrub_layouts[id + "_multi"] = xforms
		return super(id, xforms, group)

	func card_multimesh(name: String, mesh: Mesh, xforms: Array, group: String) -> MultiMeshInstance3D:
		if group == "veg_shrub":
			shrub_layouts[name] = xforms
		return super(name, mesh, xforms, group)


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)


func _run() -> void:
	var sim := Sim.new(1919)
	var root3d := Node3D.new()
	root.add_child(root3d)
	var wb := LayoutWorld.new(root3d)
	wb.build()
	check(wb.palm_crowns.size() == 15, "every palm reports its crown: %d" % wb.palm_crowns.size())
	# Crowns are where the fronds really hang, lean included.
	var leaf_tops := []
	for palm in root3d.get_tree().get_nodes_in_group("veg_palm"):
		leaf_tops.append((palm.get_child(1) as Node3D).global_position)
	var matched := 0
	for crown: Vector3 in wb.palm_crowns:
		for top: Vector3 in leaf_tops:
			if crown.distance_to(top) < 0.01:
				matched += 1
				break
	check(matched == wb.palm_crowns.size(), "crowns follow each trunk's lean: %d/%d" % [matched, wb.palm_crowns.size()])
	# The breeze nods every frond a few degrees but never moves the crowns.
	var sway = wb.palm_sway
	var frond_count := 0
	var shared_mesh: Mesh
	var shared_material: Material
	var dead_palms := 0
	for palm in get_nodes_in_group("veg_palm"):
		var count := palm.get_child_count() - 1  # trunk, then frond pivots
		check(count in [12, 14, 15], "twelve living fronds and optional dead fronds")
		dead_palms += int(count > 12)
		frond_count += count
		for i in count:
			var mesh := palm.get_child(i + 1).get_child(0) as MeshInstance3D
			if shared_mesh == null:
				shared_mesh = mesh.mesh
				shared_material = mesh.material_override
			check(mesh.mesh == shared_mesh and mesh.material_override == shared_material, "all fronds share mesh and material")
	check(dead_palms > 0 and dead_palms < 15, "dead fronds hang under some crowns")
	check(sway != null and sway.fronds.size() == frond_count, "every living and dead frond sways")
	_check_vegetation_layout(wb.shrub_layouts)
	if sway != null and not sway.fronds.is_empty():
		var frond: Node3D = sway.fronds[5]
		var rest := frond.rotation
		var at := frond.global_position
		var widest := 0.0
		var moved := false
		for step in 40:
			sway.sway(step * 0.25)
			widest = maxf(widest, rad_to_deg((frond.rotation - rest).length()))
			moved = moved or not frond.rotation.is_equal_approx(rest)
		check(moved and widest < 5.0, "fronds nod gently: at most %.1f°" % widest)
		check(frond.global_position.is_equal_approx(at), "the crown stays put while fronds sway")
		sway.sway(0.0)
	var sc = SunCrescents.new()
	sc.setup(wb.palm_crowns, sim.sun_dir)
	root3d.add_child(sc)
	var mm: MultiMesh = sc.multimesh
	check(mm.instance_count == 15 * SunCrescents.GAPS_PER_PALM, "frond gaps under every palm")
	# Each spot lies down-sun of its crown: the shade, not the palm's foot.
	var away := Vector2(-sim.sun_dir.x, -sim.sun_dir.z).normalized()
	var down_sun := 0
	for i in mm.instance_count:
		var t: Transform3D = sc.spots[i]
		var crown: Vector3 = wb.palm_crowns[i / SunCrescents.GAPS_PER_PALM]
		var off := Vector2(t.origin.x - crown.x, t.origin.z - crown.z)
		if off.dot(away) > 0.0:
			down_sun += 1
		if i == 0:
			check(t.origin.y > 0.0 and t.origin.y < 0.05, "spot rests on the ground")
			check(t.basis.get_scale().x > 4.0 and t.basis.get_scale().x < 10.0, "image scales with gap height")
	check(down_sun > mm.instance_count * 0.9, "spots fall in the palms' shade: %d/%d" % [down_sun, mm.instance_count])
	# The ground map inverts the projection: the Sun's own edge lands at 1 solar radius.
	var t1 := sim.sun_dir.cross(Vector3.UP).normalized()
	var g := SunCrescents._ground(t1 * SunCrescents.SPOT_SUN_R, sim.sun_dir)
	var m: Vector4 = sc.ground_to_sun
	var lp := Vector2(m.x * g.x + m.y * g.y, m.z * g.x + m.w * g.y)
	check(lp.distance_to(Vector2(1, 0)) < 1e-4, "ground map returns the Sun's edge to 1 radius: %s" % lp)
	# A pinhole image is inverted: the Sun's right edge lands on the ground's left of the shade line.
	var right_world := Vector3(g.x, 0, g.y)
	check(right_world.dot(Vector3(t1.x, 0, t1.z)) < 0.0, "pinhole image is inverted")
	# Low Sun stretches the spot along its azimuth: longer than wide.
	var t2 := t1.cross(sim.sun_dir)
	var g2 := SunCrescents._ground(t2 * SunCrescents.SPOT_SUN_R, sim.sun_dir)
	check(g2.length() > g.length() * 1.1, "spot is an ellipse stretched away from the Sun")
	var size_cm := g.length() * 2.0 * 7.0 * 100.0
	check(size_cm > 10.0 and size_cm < 20.0, "spot under a 7 m gap is palm-sized: %.1f cm" % size_cm)
	var mat := sc.material_override as ShaderMaterial
	check(mat.shader.code.contains("uniform vec2 moon_c"), "shader takes the sky's Moon offset")
	sc.set_eclipse(0.8, 0.6)
	check(sc.visible and is_equal_approx(mat.get_shader_parameter("brightness"), 0.6), "lit in the partial phase")
	check((mat.get_shader_parameter("moon_c") as Vector2).is_equal_approx(Vector2(0.2 * 2.1, 0.12 * 0.2)), "Moon placed as in the sky shader")
	var sky_src := FileAccess.get_file_as_string("res://shaders/eclipse_sky.gdshader")
	check(sky_src.contains("vec2 moon_c = vec2((1.0 - contact) * 2.1, 0.12 * (1.0 - contact));"), "sky shader's Moon formula is unchanged")
	check(sky_src.contains("float cloud_visibility = 1.0 - smoothstep(0.35, 0.80, dens);"), "sky shader's cloud cut is unchanged")
	check(SunCrescents.sunlight(1.0, 0.93) == 0.0, "thick cloud over the Sun puts the spots out")
	check(SunCrescents.sunlight(0.5, 0.2) == 0.5, "thin cloud leaves them lit")
	sc.set_eclipse(0.9, SunCrescents.sunlight(0.4, 0.93))
	check(not sc.visible, "hidden while cloud covers the Sun")
	sc.set_eclipse(1.0, 0.0)
	check(not sc.visible, "dark in totality")
	root3d.free()
	print("%d sun crescent checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_vegetation_layout(layouts: Dictionary) -> void:
	# F1's accepted Sundy layout at d0ce4978. Headless MultiMesh readback
	# does not preserve transforms, so record the inputs to instancing.
	var expected := {
		"shrub_cocoa_multi": [63, "f5cd942c3a15d020871d3d2e149a83120ca503b7f4025857090fa59810c66e0a"],
		"banana_clump_multi": [21, "43724a84e65c6be5ded470152d0a6f550ff0afbd7138b1b102db0d69287bf070"],
	}
	for name in layouts:
		var transforms: Array = layouts[name]
		var components := PackedInt32Array()
		for xf: Transform3D in transforms:
			# Keep position, yaw and scale while tolerating platform float noise.
			for v: Vector3 in [xf.basis.x, xf.basis.y, xf.basis.z, xf.origin]:
				components.append(roundi(v.x * 1000))
				components.append(roundi(v.y * 1000))
				components.append(roundi(v.z * 1000))
		var signature := [transforms.size(), var_to_bytes(components).hex_encode().sha256_text()]
		check(signature == expected.get(name), "Sundy transforms for %s: %s" % [name, signature])
	check(layouts.size() == expected.size(), "both production vegetation models checked")
