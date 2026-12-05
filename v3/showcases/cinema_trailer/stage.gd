extends Node3D

const SKY := preload("sky.gdshader")
const OCEAN := preload("ocean.gdshader")
const EINSTEIN_RING := preload("einstein_ring.gdshader")

const ASSETS := [
	preload("assets/01_cambridge.glb"),
	preload("assets/02_atlantic.glb"),
	preload("assets/03_principe.glb"),
	preload("assets/04_darkroom.glb"),
	preload("assets/05_royal_society.glb"),
	preload("assets/06_einstein_ring.glb"),
]

var model: Node3D
var sky: ShaderMaterial
var ocean: ShaderMaterial
var ring: ShaderMaterial
var storm_light: DirectionalLight3D
var lamp: OmniLight3D
var gimbals: Array[Node3D]
var telegraph: Node3D


func build(index: int) -> void:
	model = ASSETS[index].instantiate()
	model.name = "Model"
	add_child(model)
	var dome := SphereMesh.new()
	dome.radius = 48.0
	dome.height = 96.0
	dome.radial_segments = 48
	dome.rings = 24
	sky = surface(dome, SKY, Vector3(0, 2, 0))
	sky.set_shader_parameter("stage", index)
	match index:
		0:
			omni(Vector3(-2.1, 4.2, 2.4), Color("#97bfe9"), 2.3, 10.0)
			omni(Vector3(-1.2, 3.1, -2.0), Color("#6b95d8"), 1.8, 8.0)
			lamp = omni(Vector3(1.65, 2.30, -.22), Color("#ffb45e"), 2.4, 6.8)
			gimbals.append(model.find_child("CambridgeGimbal", true, false) as Node3D)
		1:
			var mesh := PlaneMesh.new()
			mesh.size = Vector2(108, 95)
			mesh.subdivide_width = 144
			mesh.subdivide_depth = 144
			ocean = surface(mesh, OCEAN, Vector3(0, -1.30, -29))
			storm_light = sun(Vector3(-30, -25, 0), Color("#6cafe9"), 1.0)
			omni(Vector3(-2.5, 3.4, 2.39), Color("#ffb759"), 2.0, 5.6)
		2:
			sun(Vector3(-21, 154, 0), Color("#fbc07d"), 1.65)
			omni(Vector3(-2.2, 3.28, 2.8), Color("#6d8aaf"), 1.5, 9.0)
			omni(Vector3(3.2, 2.0, .1), Color("#efab6a"), .80, 7.0)
		3:
			lamp = omni(Vector3(-2.43, 3.18, -2.33), Color("#ff203d"), 4.65, 8.0)
			omni(Vector3(1.3, 3.45, 1.8), Color("#ff5d55"), 1.80, 6.2)
			omni(Vector3(-2.5, 2.8, .7), Color("#f0a16f"), .76, 4.8)
			telegraph = model.find_child("TelegraphLever", true, false) as Node3D
		4:
			omni(Vector3(1.82, 3.74, 1.32), Color("#f6be73"), 2.1, 8.0)
			omni(Vector3(-2.9, 2.4, .65), Color("#a07560"), 1.6, 6.0)
			var projector := SpotLight3D.new()
			projector.light_color = Color("#ffd290")
			projector.light_energy = 5.7
			projector.light_volumetric_fog_energy = 4.8
			projector.spot_angle = 13.8
			projector.spot_range = 8.4
			projector.spot_angle_attenuation = .72
			add_child(projector)
			projector.position = Vector3(-1.72, 1.74, .32)
			projector.look_at(to_global(Vector3(1.16, 3.03, -2.46)))
		5:
			var disc := QuadMesh.new()
			disc.size = Vector2(7.0, 7.0)
			ring = surface(disc, EINSTEIN_RING, Vector3(0, 2.50, -1.60))
			omni(Vector3(-1.9, 4.5, 1.16), Color("#f3ad65"), 3.4, 8.0)
			omni(Vector3(2.4, 1.2, .29), Color("#67a9f2"), 2.8, 8.0)
			omni(Vector3(.4, 2.44, -1.87), Color("#ed9c3b"), 3.1, 7.0)
			for pivot_name in ["TitleOuterGimbal", "TitleInnerGimbal"]:
				gimbals.append(model.find_child(pivot_name, true, false) as Node3D)


func pose(index: int, time: float, key_down: bool) -> void:
	sky.set_shader_parameter("seconds", time)
	match index:
		0:
			gimbals[0].rotation.y = time * .13
			lamp.light_energy = 2.32 + .19 * sin(time * 12.6) + .08 * sin(time * 27.1)
		1:
			var flash := 0.0
			for strike in [1.78, 4.92, 7.64]:
				flash += exp(-pow((time - strike) / .078, 2.0))
				flash += .38 * exp(-pow((time - strike - .14) / .105, 2.0))
			sky.set_shader_parameter("lightning", flash)
			ocean.set_shader_parameter("lightning", flash)
			ocean.set_shader_parameter("seconds", time)
			storm_light.light_energy = .74 + flash * 3.4
		2:
			var diamond := .9 * exp(-pow((time - 1.36) / .49, 2.0))
			diamond += 1.12 * exp(-pow((time - 10.54) / .64, 2.0))
			sky.set_shader_parameter("diamond", diamond)
		3:
			telegraph.rotation.z = -.10 if key_down else .035
			lamp.light_energy = 4.72 if key_down else 4.50
		5:
			gimbals[0].rotation = Vector3(.26 * sin(time * .56), time * .18 + .17, time * .24)
			gimbals[1].rotation = Vector3(-time * .12, -.39 + .44 * sin(time * .6), -time * .34)
			ring.set_shader_parameter("seconds", time)


func surface(mesh: Mesh, shader: Shader, at: Vector3) -> ShaderMaterial:
	var shape := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = shader
	shape.mesh = mesh
	shape.material_override = material
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.position = at
	add_child(shape)
	return material


func omni(at: Vector3, tint: Color, energy: float, distance: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = distance
	light.omni_attenuation = 1.3
	light.light_volumetric_fog_energy = 0.0
	add_child(light)
	return light


func sun(angles: Vector3, tint: Color, energy: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = tint
	light.light_energy = energy
	light.light_volumetric_fog_energy = 0.0
	add_child(light)
	return light
