extends RefCounted
## Draws a developed glass negative from what the
## exposure actually recorded: field stars above the plate's limit, scattered
## cloud light as fog, and trailing from coelostat drift. ILLUSTRATIVE images,
## not reproductions of the (lost) Príncipe plates.

const SIZE := 360
const SUN_PX := 34.0
# Illustrative pixels per arcsecond: 2.57 * (1.75 / 1.5) * 2 = ~6 px
# in the 2× loupe. No physical plate scale is modelled, so this is not a true magnification factor.
const EXAGGERATION := 2.57
const TRAIL_DIR := Vector2(0.83, 0.56)


static func render_example(kind: String) -> ImageTexture:
	# A fixed teaching field, independent of the player's run and plate selection.
	var sim := {"run_seed": 19190529, "drive_wound": false, "drive_error": 1.0, "STAR_COUNT": 12, "star_offsets": PackedVector2Array()}
	for i in sim.STAR_COUNT:
		var angle: float = TAU * i / sim.STAR_COUNT
		sim.star_offsets.append(Vector2(cos(angle), sin(angle)) * (3.2 + 0.4 * (i % 3)))
	var plate := {"index": 0, "fog": 0.05, "trail": 0.0, "stars": sim.STAR_COUNT,
		"duration": 6.0, "sunlit": false, "value": 0.0}
	if kind == "trailed":
		plate.trail = 0.6
	elif kind == "fogged":
		plate.fog = 0.7
		plate.stars = 3
	return render(sim, plate)


static func render(sim, plate) -> ImageTexture:
	return ImageTexture.create_from_image(render_image(sim, plate))


static func render_image(sim, plate) -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var buf := PackedFloat32Array()
	buf.resize(SIZE * SIZE)
	var r := RandomNumberGenerator.new()
	var comparison: bool = plate == null
	r.seed = hash([sim.run_seed, -1 if comparison else plate.index])
	var fog: float = 0.0 if comparison else plate.fog
	var stars: int = sim.STAR_COUNT if comparison else plate.stars
	var trail: float = 0.0 if comparison else plate.trail
	# FICTION: residual drift skews the trail in its observed direction.
	var trail_skew := 0.0
	if not comparison and sim.drive_wound:
		trail_skew = (trail - 0.012 * plate.duration) * 13.0 * signf(sim.drive_error)
	var length := trail * 26.0
	var steps := maxi(1, int(length * 1.5))
	# Subtract the mean square of the evenly spaced samples so skew leaves
	# their centroid at plate.value's position, including its simulated bias.
	var mean_square := float(steps + 1) / (12.0 * (steps - 1)) if steps > 1 else 0.0
	var blank: bool = not comparison and plate.duration < 0.5
	var c := Vector2(SIZE, SIZE) * 0.5
	# Cloud mottling + fog veil.
	var noise := FastNoiseLite.new()
	noise.seed = r.randi()
	noise.frequency = 0.012
	for y in SIZE:
		for x in SIZE:
			var v := 0.03 + fog * (0.38 + 0.22 * noise.get_noise_2d(x, y))
			v += r.randf() * 0.035  # emulsion grain
			buf[y * SIZE + x] = v
	if not comparison and not blank:
		# Exposure from the corona around the unexposed lunar disc.
		var corona := 0.9 * (1.0 - 0.5 * fog)
		if plate.sunlit:
			corona = 2.5
		for y in SIZE:
			for x in SIZE:
				var d := Vector2(x, y).distance_to(c) / SUN_PX
				var i := y * SIZE + x
				# The limb is blended over one plate pixel: a hard edge shows as stairs in the loupe.
				var edge := clampf((d - 1.0) * SUN_PX + 0.5, 0.0, 1.0)
				buf[i] = lerpf(0.02 + fog * 0.1, buf[i] + corona * pow(1.0 / maxf(d, 1.0), 2.6), edge)
	if not blank:
		# Stars: brightest first, only those above the plate's limit.
		for s in stars:
			var p: Vector2 = c + sim.star_offsets[s] * SUN_PX
			if not comparison:
				var offset: Vector2 = sim.star_offsets[s]
				p += offset.normalized() * EXAGGERATION * plate.value / maxf(offset.length(), 1.0)
			var bright := 1.2 - s * 0.06
			for k in steps:
				var t := float(k) / (steps - 1) - 0.5 if steps > 1 else 0.0
				var off := TRAIL_DIR * (length * t + trail_skew * (t * t - mean_square))
				_splat(buf, p + off, 1.6, bright / sqrt(steps) * (1.0 + 0.4 * minf(length, 3.0) / 3.0))
	for y in SIZE:
		for x in SIZE:
			var density := clampf(buf[y * SIZE + x], 0.0, 1.0)
			img.set_pixel(x, y, Color(0.81, 0.80, 0.76).lerp(Color(0.09, 0.085, 0.08), density))
	return img


## The rehearsal shares the developed plate's star profile, over transparent glass.
static func render_check(sharp: PackedVector2Array, smudges: PackedVector2Array) -> ImageTexture:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var buf := PackedFloat32Array()
	buf.resize(SIZE * SIZE)
	for centre in sharp:
		_splat(buf, centre * SIZE, 2.0, 1.1)
	for centre in smudges:
		_splat(buf, centre * SIZE, 6.5, 0.19)
	for y in SIZE:
		for x in SIZE:
			var density := buf[y * SIZE + x]
			if density > 0.0:
				img.set_pixel(x, y, Color(0.08, 0.09, 0.09, minf(density, 1.0)))
	return ImageTexture.create_from_image(img)


static func _splat(buf: PackedFloat32Array, p: Vector2, radius: float, amount: float) -> void:
	var rr := int(ceil(radius * 3.0))
	for dy in range(-rr, rr + 1):
		for dx in range(-rr, rr + 1):
			var x := int(p.x) + dx
			var y := int(p.y) + dy
			if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
				continue
			var d2 := Vector2(x - p.x, y - p.y).length_squared()
			buf[y * SIZE + x] += amount * exp(-d2 / (2.0 * radius * radius))
