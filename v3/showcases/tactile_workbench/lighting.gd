extends RefCounted


static func install(stage: Node3D, emitter: Vector3) -> void:
    var world := WorldEnvironment.new()
    var sky := ProceduralSkyMaterial.new()
    sky.sky_top_color = Color("#566f8b")
    sky.sky_horizon_color = Color("#c5a480")
    sky.ground_bottom_color = Color("#182023")
    sky.ground_horizon_color = Color("#736052")
    sky.sun_angle_max = 11.0
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("#111a1b")
    environment.sky = Sky.new()
    environment.sky.sky_material = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("#b7c4cc")
    environment.ambient_light_energy = 0.36
    environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.glow_enabled = true
    environment.glow_intensity = 0.26
    environment.glow_strength = 0.72
    world.environment = environment
    stage.add_child(world)

    backdrop(stage, Vector3(0.0, -0.99, 0.0), Vector3(18, 0.1, 18), Color("#24211e"))
    backdrop(stage, Vector3(0.0, 1.13, -1.73), Vector3(8, 4.4, 0.1), Color("#26332d"))
    for i in range(-4, 5):
        backdrop(stage, Vector3(i * 0.83, 0.23, -1.66), Vector3(0.025, 2.6, 0.029), Color("#403d30"))
    backdrop(stage, Vector3(0.0, 0.89, -1.64), Vector3(8, 0.055, 0.07), Color("#534633"))

    spot(stage, emitter, Vector3(0.65, 0, -0.10), Color("#ffc17d"), 4.3, 3.0, 62.0, true)
    spot(stage, Vector3(-1.5, 2.75, 1.15), Vector3(-0.5, 0, 0),
        Color("#e8d6b9"), 2.9, 6.5, 49.0, true)
    spot(stage, Vector3(-1.7, 1.26, -1.46), Vector3(0.1, 0.13, 0.25),
        Color("#7ec3da"), 2.3, 6.2, 52.0, false)
    spot(stage, Vector3(2.45, 1.15, 1.77), Vector3(0.18, 0.02, 0.03),
        Color("#ffd6a0"), 2.1, 6.0, 45.0, false)


static func backdrop(stage: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
    var box := BoxMesh.new()
    box.size = size
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.88
    box.material = material
    var piece := MeshInstance3D.new()
    piece.mesh = box
    piece.position = at
    stage.add_child(piece)


static func spot(stage: Node3D, at: Vector3, target: Vector3, color: Color,
        energy: float, reach: float, angle: float, shadows: bool) -> void:
    var light := SpotLight3D.new()
    light.position = at
    light.light_color = color
    light.light_energy = energy
    light.spot_range = reach
    light.spot_angle = angle
    light.spot_angle_attenuation = 1.18
    light.shadow_enabled = shadows
    light.light_size = 0.15
    stage.add_child(light)
    light.look_at(target)
