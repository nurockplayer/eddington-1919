extends "res://tests/test_v2_e2e.gd"


func _run() -> void:
	print("CAPTURE staging")
	Engine.time_scale = 8.0
	var output := OS.get_environment("EDD_CAPTURE_DIR")
	var metadata := FileAccess.open(output.path_join("captures.tsv"), FileAccess.WRITE)
	var first := true
	for locale in ["en", "ja"]:
		for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			L.apply(locale)
			change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
			await scene_changed
			root.size = dimensions
			if not await _reach_voyage() or not await _press(_stages, L.t("v2.voyage.continue")):
				quit(1)
				return
			var voyage: Control = current_scene._stage
			if not await _expect("Voyage crossing page settles", func(): return not voyage._turning):
				quit(1)
				return
			var diagram = voyage.find_child("DeflectionPlate", true, false)
			var size_label := "%dx%d" % [dimensions.x, dimensions.y]
			for mode in ["flat", "newton", "einstein"]:
				if not await _press(diagram, L.t("v2.voyage.diagram." + mode)):
					quit(1)
					return
				if first:
					print("CAPTURE draw expected")
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				assert(image.get_size() == dimensions, "Unexpected capture size %s" % image.get_size())
				var filename := "%s-%s-%s.png" % [locale, size_label, mode]
				assert(image.save_png(output.path_join(filename)) == OK, "Could not save " + filename)
				metadata.store_csv_line([filename, mode, locale, size_label, str(GameSettings.text_scale),
					str(GameSettings.reduced_motion), Time.get_datetime_string_from_system(false, true) + " JST"], "\t")
				if first:
					print("CAPTURE first frame saved")
					first = false
			await current_scene._audio.stop_and_drain()
	metadata.close()
	print("CAPTURE done")
	quit()
