extends SceneTree

const DOME := preload("../act1_dome.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var dome := DOME.instantiate()
	root.add_child(dome)
	var probe := dome.get_node_or_null("InstrumentReflections") as ReflectionProbe
	if probe == null:
		printerr("FAIL: Frame A needs a local reflection probe for the instrument metal")
		quit(1)
		return
	var scope := dome.get_node("Telescope")
	var circle := scope.find_child("Equatoreal hour circle", true, false) as MeshInstance3D
	var eyepiece := scope.find_child("Sliding drawtube and ocular", true, false) as MeshInstance3D
	var wall := dome.get_node("Room/OctagonalWalls") as MeshInstance3D
	var lattice := dome.get_node("Roof/ZincSheets") as MeshInstance3D
	var sky := dome.get_node("StarField") as MeshInstance3D
	var environment := dome.get("environment") as Environment
	var scoped := probe.reflection_mask & circle.layers and probe.reflection_mask & eyepiece.layers \
		and not probe.reflection_mask & (wall.layers | lattice.layers | sky.layers)
	var warm_pool := probe.interior and probe.ambient_mode == ReflectionProbe.AMBIENT_DISABLED \
		and environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR \
		and environment.ambient_light_sky_contribution == 0.0 \
		and environment.reflected_light_source == Environment.REFLECTION_SOURCE_DISABLED
	var on := probe.intensity
	dome.call("dim_lamp")
	if not (scoped and warm_pool and is_equal_approx(on, 30.0)
			and is_equal_approx(probe.intensity, on * dome.LAMP_DOWN)):
		printerr("FAIL: Instrument-only reflections should start at intensity 30 and dim with the lamp")
		quit(1)
		return
	print("Act 1 instrument reflections: PASS")
	quit()
