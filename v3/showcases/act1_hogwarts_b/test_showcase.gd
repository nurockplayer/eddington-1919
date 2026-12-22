extends SceneTree

const SHOWCASE := "res://v3/showcases/act1_hogwarts_b/act1_hogwarts_b_showcase.gd"
const ASSETS := "res://v3/showcases/act1_hogwarts_b/assets/"
const HEROES := ["tower", "orrery", "refractor", "scholars_desk"]

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	expect(ResourceLoader.exists(SHOWCASE, "Script"), "Showcase entry point exists")
	if failures:
		finish()
		return

	var showcase: Script = load(SHOWCASE)
	var stage: Node3D = showcase.make_stage()
	root.add_child(stage)
	var bytes := 0
	for hero: String in HEROES:
		var path := ASSETS + hero + ".glb"
		var model := stage.get_node_or_null(hero.capitalize().replace(" ", ""))
		expect(model != null, hero + " loads as a scene")
		if model == null:
			continue
		var triangles := 0
		var baked := false
		for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for surface in range(instance.mesh.get_surface_count()):
				var arrays := instance.mesh.surface_get_arrays(surface)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				triangles += floori(indices.size() / 3.0)
				var material := instance.mesh.surface_get_material(surface) as BaseMaterial3D
				if material != null and material.albedo_texture != null:
					baked = baked or (
						is_2k(material.albedo_texture) and is_2k(material.normal_texture)
						and is_2k(material.metallic_texture) and is_2k(material.roughness_texture))
		print("%s: %d triangles" % [hero, triangles])
		expect(triangles > 15000, hero + " has more than 15,000 triangles")
		expect(baked, hero + " contains a baked 2K PBR material")
		bytes += FileAccess.open(path, FileAccess.READ).get_length()
	expect(bytes <= 35000000, "Embedded Blender assets fit within 35 MB")
	print("Embedded asset bytes: %d" % bytes)

	var environment: Environment = stage.get_node("Atmosphere").environment
	expect(environment.tonemap_mode == Environment.TONE_MAPPER_ACES and environment.glow_enabled,
		"ACES and HDR glow are enabled")
	expect(environment.volumetric_fog_enabled and environment.volumetric_fog_density > 0.0,
		"Volumetric fog scatters the moonlight")
	var beams := stage.get_node("Moonbeams").get_children()
	expect(beams.size() >= 3, "Shafts reach through the oculus and lancets")
	for beam: SpotLight3D in beams:
		expect(beam.light_volumetric_fog_energy > 0.0 and beam.transform.basis.z.y > 0.0,
			String(beam.name) + " casts a descending volumetric shaft")

	var snow := stage.get_node("ExteriorSnow").get_children()
	expect(snow.size() == 8, "Snow surrounds all eight lancet bays")
	for emitter: CPUParticles3D in snow:
		expect(emitter.emitting and emitter.mesh != null and emitter.position.length() > 8.5
			and emitter.gravity.y < 0.0,
			"Each exterior emitter renders falling 3D snow")

	var camera: Camera3D = stage.get_node("CinematicCamera")
	var positions: Array[Vector3] = []
	for key in range(KEY_1, KEY_5 + 1):
		press(stage, key)
		expect(camera.current and camera.position not in positions, "Preset %d moves the camera" % (key - KEY_1 + 1))
		positions.append(camera.position)
	press(stage, KEY_SPACE)
	stage._process(8.0)
	expect(camera.position.distance_to(positions[0]) < 1.0, "Space advances the tour to its next shot")
	press(stage, KEY_SPACE)
	var parked := camera.transform
	stage._process(8.0)
	expect(camera.transform == parked, "Space pauses the tour")

	var orrery: Node3D = stage.get_node("Orrery")
	var angle := orrery.rotation.y
	stage._process(1.0)
	expect(orrery.rotation.y != angle, "The orrery turns")
	press(stage, KEY_O)
	angle = orrery.rotation.y
	stage._process(1.0)
	expect(orrery.rotation.y == angle, "O stops the clockwork")
	press(stage, KEY_O)
	stage._process(1.0)
	expect(orrery.rotation.y != angle, "O restarts the clockwork")

	stage.free()
	finish()


func is_2k(texture: Texture2D) -> bool:
	return texture != null and texture.get_size() == Vector2(2048, 2048)


func press(stage: Node3D, key: int) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	stage._unhandled_key_input(event)


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func finish() -> void:
	print("Showcase: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
