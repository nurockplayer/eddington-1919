extends SceneTree

const Act := preload("res://v3/acts/act3_principe/act3.tscn")
const CATALOGUE_C2 := {
	1339: Vector2(43.84740, 297.90493), # 53 Tauri
	1346: Vector2(45.52240, 290.50984), # Gamma Tauri
	1373: Vector2(45.74149, 293.43606), # Delta¹ Tauri
	1375: Vector2(44.80355, 298.14395),
	1387: Vector2(44.73613, 300.08357), # Kappa¹ Tauri
	1388: Vector2(44.78059, 299.96587), # Kappa² Tauri
	1392: Vector2(44.74476, 300.87620), # 69 Tauri
	1399: Vector2(44.88741, 301.23596), # 72 Tauri
	1403: Vector2(45.55287, 299.51022),
	1409: Vector2(46.52596, 296.28047), # Epsilon Tauri
	1411: Vector2(47.47740, 291.77145), # Theta¹ Tauri
	1412: Vector2(47.52215, 291.64947), # Theta² Tauri
	1457: Vector2(49.01167, 293.31801), # Aldebaran, foreground
}

var failures := 0
var act: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	act = Act.instantiate()
	act.playing = false
	root.add_child(act)
	_check(act.c3 == 302.0, "Totality must last 302 seconds")

	# Sample the actual shader and Environment inputs used by the scene.
	var lit := false
	for second in range(-150, 0):
		act.seek(second)
		var ray := _rays()
		if second < -120:
			_check(ray == 0.0, "Ray before the final 120 seconds at %d" % second)
		else:
			lit = lit or ray > 0.0
	_check(lit, "Thin Sun produces visible rays")
	act.seek(-1.0)
	var ambient_before: float = act.environment.ambient_light_energy
	var zenith_before: Color = act.sky_colour(Vector3.UP)
	_check(_rays() > 0.0, "Ingress diamond ring produces rays")
	act.seek(0.0)
	_check(_rays() == 0.0, "All rays go out at C2")
	act.seek(1.0)
	_check(ambient_before >= 10.0 * act.environment.ambient_light_energy,
		"Ambient light loses at least 10× between C2−1 and C2+1")
	var zenith: Color = act.sky_colour(Vector3.UP)
	_check(zenith_before.get_luminance() >= 10.0 * zenith.get_luminance(),
		"Zenith loses at least 10× between C2−1 and C2+1")
	_check(zenith.b > zenith.r and zenith.b > 0.0, "Totality zenith is indigo")
	for azimuth in range(360):
		var bearing := deg_to_rad(azimuth)
		var rim: Color = act.sky_colour(Vector3(sin(bearing), 0.0, -cos(bearing)))
		_check(rim.r > rim.b, "Amber horizon at azimuth %d°" % azimuth)
	for second in range(1, int(act.c3)):
		act.seek(second)
		_check(_rays() == 0.0, "Ray during totality at C2+%d s" % second)
	act.seek(act.c3)
	_check(_rays() > 0.0, "Egress diamond ring produces rays")
	act.seek(act.c3 + 3.0)
	_check(_rays() == 0.0, "Rays end after the egress diamond ring")

	act.seek(0.0)
	var stars: PackedVector4Array = act.sky_material.get_shader_parameter("stars") if act.sky_material.shader else PackedVector4Array()
	_check(stars.size() == CATALOGUE_C2.size(), "Rendered field contains the catalogue subset")
	var index := 0
	for hr in CATALOGUE_C2:
		var alt_az: Vector2 = CATALOGUE_C2[hr]
		var alt := deg_to_rad(alt_az.x)
		var az := deg_to_rad(alt_az.y)
		var expected := Vector3(cos(alt) * sin(az), sin(alt), -cos(alt) * cos(az))
		if index < stars.size():
			var star := Vector3(stars[index].x, stars[index].y, stars[index].z)
			_check(rad_to_deg(star.angle_to(expected)) <= 0.1, "HR %d within 0.1° of Yale position" % hr)
		index += 1

	for mesh in act.find_children("*", "MeshInstance3D", true, false):
		# The shaded celestial field itself has no mesh. The lamp is the lone emitter.
		var material: StandardMaterial3D = mesh.material_override
		_check(not material.emission_enabled or mesh.name == &"Filament",
			"No celestial or shaft emission mesh: %s" % mesh.name)
	act.queue_free()
	print("Act 3 sky: 6 checks %s (%d failures)" % ["passed" if failures == 0 else "failed", failures])
	quit(0 if failures == 0 else 1)


func _rays() -> float:
	var value: Variant = act.sky_material.get_shader_parameter("ray_intensity")
	return 0.0 if value == null else float(value)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		# Keep the red run readable even when a whole sampled band is wrong.
		if failures <= 8:
			printerr("FAIL: " + message)
