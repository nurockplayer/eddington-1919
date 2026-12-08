extends Node3D

const FIGURES := preload("assets/seated_audience.glb")
const FABRIC := preload("res://v3/acts/act2_voyage/assets/wool_diffuse.jpg")
const FABRIC_NORMAL := preload("res://v3/acts/act2_voyage/assets/wool_nor_gl.jpg")
const SURFACE := preload("audience.gdshader")

const VARIANTS := ["brushed", "parted", "bald", "cropped", "greying", "upswept"]
const SUITS := [Color("#53555b"), Color("#776c60"), Color("#62676b"),
	Color("#7c756b"), Color("#625650"), Color("#4e555b")]
const CUSHION_TOP := 0.523
const SPILL_LAYER := 1 << 1

var figures: Array[Dictionary] = []


func build() -> void:
	name = "Audience"
	var library := FIGURES.instantiate()
	var surface := ShaderMaterial.new()
	surface.shader = SURFACE
	surface.set_shader_parameter("wool", FABRIC)
	surface.set_shader_parameter("wool_normal", FABRIC_NORMAL)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19191106
	var seats := {}
	for row in range(1, 7):
		for side: int in [-1, 1]:
			for place in 4:
				if ((row - 1) * 3 + place + side) % 7 == 0:
					continue
				var tier := "near" if row >= 4 else "far"
				var column := 3 - place if side < 0 else 4 + place
				var appearance := (row * 2 + column + 1) % VARIANTS.size()
				var variant: String = VARIANTS[appearance]
				var key := tier + "_" + variant
				if not seats.has(key):
					seats[key] = []

				# Keep the wide lens, with taller builds staged toward the front.
				var scale := lerpf(1.40, 1.10, (row - 1) / 5.0) * rng.randf_range(0.98, 1.025)
				var yaw := deg_to_rad(rng.randf_range(-10.0, 10.0))
				var origin := Vector3(side * (1.37 + place * 0.79) + rng.randf_range(-0.08, 0.08),
					CUSHION_TOP * (1.0 - scale), -3.50 + 1.11 * row + rng.randf_range(-0.04, 0.025))
				var transform := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), origin)
				var tint := (SUITS[appearance] as Color).srgb_to_linear()
				tint *= rng.randf_range(0.91, 1.08)
				seats[key].append({"row": row, "inner": place == 0, "right": side > 0,
					"seat": Vector2i(column, row), "variant": variant, "transform": transform, "tint": tint})

	for key: String in seats:
		var model := library.get_node(key) as MeshInstance3D
		var batch := MultiMeshInstance3D.new()
		batch.name = key
		batch.material_override = surface
		batch.layers |= SPILL_LAYER
		# Keep the screen's room shadows. The seated bodies are filling the dark
		# benches and receive its spill in the same opaque pass as their rims.
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = model.mesh
		multimesh.instance_count = seats[key].size()
		batch.multimesh = multimesh
		add_child(batch)
		var crown := (model.get_node(key + "_Crown") as Node3D).position
		var chin := (model.get_node(key + "_Chin") as Node3D).position
		var rim := (model.get_node(key + "_Rim") as Node3D).position
		for i in multimesh.instance_count:
			var figure: Dictionary = seats[key][i]
			var instance: Transform3D = figure.transform
			multimesh.set_instance_transform(i, instance)
			var tint: Color = figure.tint
			tint.a = chin.y
			multimesh.set_instance_custom_data(i, tint)
			figure.crown = instance * crown
			figure.chin = instance * chin
			figure.rim = instance * rim
			figures.append(figure)

	library.free()
