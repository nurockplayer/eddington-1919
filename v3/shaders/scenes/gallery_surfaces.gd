extends RefCounted
## Procedural textures for the gallery. Colour channels on shader data maps are linear.

# Dyson, Eddington & Davidson (1920), table I, standard x/y and photographic magnitudes.
# https://doi.org/10.1098/rsta.1920.0009
# The Sobral solar center (0.435, -0.260) is inferred from the tabulated displacements.
const ECLIPSE_STARS := [
	Vector3(0.026, -0.200, 7.0), Vector3(1.079, -0.328, 5.8),
	Vector3(0.348, 0.360, 5.5), Vector3(0.334, 0.472, 4.5),
	Vector3(-0.160, -1.107, 6.0), Vector3(0.587, 1.099, 4.5),
	Vector3(-0.707, -0.864, 7.0), Vector3(-0.727, -1.040, 7.0),
	Vector3(-0.483, -1.303, 7.0), Vector3(0.860, 1.321, 5.5),
	Vector3(-1.261, -0.160, 5.5), Vector3(-1.311, -0.918, 5.5),
	Vector3(0.089, 1.007, 8.0),
]


static func eclipse_stars(field_size: Vector2) -> ImageTexture:
	var size := Vector2i(1536, 1024)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
	for star: Vector3 in ECLIPSE_STARS:
		# Unit of table I is 50 arcminutes. Celestial east is left, north is up.
		var offset := (Vector2(star.x, star.y) - Vector2(0.435, -0.260)) * -3000.0
		var point := (offset / field_size + Vector2(0.5, 0.5)) * Vector2(size)
		var center := Vector2i(point)
		var strength := pow(10.0, -0.24 * (star.z - 4.5))
		for y in range(center.y - 5, center.y + 6):
			for x in range(center.x - 5, center.x + 6):
				if x >= 0 and x < size.x and y >= 0 and y < size.y:
					var radius_squared := Vector2(x, y).distance_squared_to(point)
					image.set_pixel(x, y, Color(strength * exp(-radius_squared / 4.5), 0, 0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func timber() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = 29
	noise.frequency = 0.09
	var image := Image.create_empty(192, 80, false, Image.FORMAT_RGB8)
	for y in image.get_height():
		for x in image.get_width():
			var grain := noise.get_noise_2d(x * 0.18, y * 2.7)
			var fine := noise.get_noise_2d(x * 0.6 + grain, y * 16.0)
			var shade := 0.91 + grain * 0.23 + fine * 0.065
			image.set_pixel(x, y, Color(0.22, 0.155, 0.116) * shade)
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.roughness = 0.55
	return material


static func sea_twilight() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = 19
	noise.frequency = 0.049
	var image := Image.create_empty(256, 112, false, Image.FORMAT_RGB8)
	for y in image.get_height():
		var t := float(y) / image.get_height()
		for x in image.get_width():
			var band := exp(-pow((t - 0.55) * 10.0, 2.0))
			var cloud := noise.get_noise_2d(x * 0.53, y * 1.72)
			var colour := Color(0.105, 0.166, 0.225).lerp(Color(0.46, 0.49, 0.49), band * 0.63)
			if t > 0.58:
				var swell := noise.get_noise_2d(x * 0.20, y * 3.8)
				colour = Color(0.09, 0.151, 0.171).lerp(Color(0.23, 0.31, 0.32), 0.23 + 0.26 * swell)
			else:
				colour *= 0.98 + cloud * 0.32
			image.set_pixel(x, y, colour)
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = ImageTexture.create_from_image(image)
	return material


static func metal_finish(preset: int) -> ImageTexture:
	var size := Vector2i(768, 96)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 1919
	noise.frequency = 0.10
	for y in size.y:
		var v := (float(y) + 0.5) / size.y
		var bevel := 1.0 - smoothstep(0.055, 0.19, minf(v, 1.0 - v))
		for x in size.x:
			var u := (float(x) + 0.5) / size.x
			var turn := u * TAU
			var grain := noise.get_noise_3d(cos(turn) * 82.0, sin(turn) * 82.0, y * 0.5)
			var crest := 0.0
			var recess := 0.0
			var engraving := 0.0
			match preset:
				0:
					crest = bevel * smoothstep(0.27, 0.48, grain) * 0.65
				1:
					crest = (0.50 + 0.50 * cos(turn * 56.0)) * smoothstep(0.15, 0.42, v)
					recess = (1.0 - crest) * (0.53 + grain * 0.33)
				2:
					var tick := posmod(x + 2, 8)
					var major := posmod(x + 2, 40) < 2
					var from_edge := 0.12 if major else 0.33
					if tick < 2 and v >= from_edge and v <= 0.71:
						engraving = 1.0
			image.set_pixel(x, y, Color(crest, recess, engraving, 0.5 + grain * 0.4))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func ink_strokes() -> ImageTexture:
	# Hand-drawn pen paths for “May 29”. x/y are page-relative.
	var paths := [
		[Vector2(0.15, 0.61), Vector2(0.17, 0.43), Vector2(0.22, 0.34), Vector2(0.24, 0.56),
			Vector2(0.28, 0.37), Vector2(0.31, 0.41), Vector2(0.32, 0.59), Vector2(0.36, 0.55)],
		[Vector2(0.40, 0.51), Vector2(0.37, 0.48), Vector2(0.35, 0.57), Vector2(0.38, 0.61),
			Vector2(0.41, 0.50), Vector2(0.41, 0.60), Vector2(0.45, 0.56)],
		[Vector2(0.47, 0.48), Vector2(0.46, 0.58), Vector2(0.49, 0.59), Vector2(0.53, 0.49),
			Vector2(0.51, 0.68), Vector2(0.46, 0.77), Vector2(0.44, 0.71), Vector2(0.51, 0.65), Vector2(0.56, 0.61)],
		[Vector2(0.61, 0.45), Vector2(0.65, 0.38), Vector2(0.69, 0.42), Vector2(0.68, 0.49),
			Vector2(0.62, 0.59), Vector2(0.66, 0.60), Vector2(0.71, 0.57)],
		[Vector2(0.78, 0.41), Vector2(0.74, 0.42), Vector2(0.73, 0.51), Vector2(0.77, 0.54),
			Vector2(0.80, 0.43), Vector2(0.79, 0.53), Vector2(0.75, 0.65), Vector2(0.72, 0.68)],
	]
	var image := Image.create_empty(768, 448, false, Image.FORMAT_RG8)
	var size := Vector2(image.get_size())
	for path_index in paths.size():
		var path: Array = paths[path_index]
		for segment in range(path.size() - 1):
			var a: Vector2 = path[segment]
			var b: Vector2 = path[segment + 1]
			var before: Vector2 = path[maxi(0, segment - 1)]
			var after: Vector2 = path[mini(path.size() - 1, segment + 2)]
			for step in 40:
				var t := float(step) / 39.0
				var point := a.cubic_interpolate(b, before, after, t) * size
				var progress := (path_index + (segment + t) / (path.size() - 1)) / paths.size()
				var radius := 1.25 + 1.25 * absf((b - a).normalized().y)
				_dab(image, point, radius, progress)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _dab(image: Image, point: Vector2, radius: float, progress: float) -> void:
	var center := Vector2i(point)
	for y in range(center.y - 3, center.y + 4):
		for x in range(center.x - 3, center.x + 4):
			var coverage := 1.0 - smoothstep(radius - 0.8, radius + 0.8,
				point.distance_to(Vector2(x, y)))
			var previous := image.get_pixel(x, y)
			if coverage > previous.r:
				var time := previous.g / previous.r if previous.r > 0.08 else progress
				image.set_pixel(x, y, Color(coverage, time * coverage, 0.0))
