extends RefCounted
## Shared observation/decision state for one run of the slice.
##
## Owns the cloud field that drifts across the Sun, the exposures the player
## times, and what each developed plate records. It holds no nodes, so it can be
## tested headless and is the natural unit to share if co-op is ever added
## (presentation and input stay local; this state is what players would share).
##
## ALL numbers here are an illustrative game model, not the 1919 measurements.

const PlateRender := preload("res://scripts/plate_render.gd")

const TOTALITY_S := 302.0        # HISTORICAL_RECORD: ~302 s of totality at Príncipe
const TIME_SCALE := 2.5          # game compresses totality ×2.5 (~2 real minutes)
## Illustrative setting error: added in quadrature to every plate the player reads
## with the micrometer, so a careless setting widens that plate's uncertainty.
const SET_SIGMA := 0.08
const TEX_SIZE := 256
const CLOUD_SCALE := 0.35        # sky-plane → cloud texture scale (shared with sky shader)
const SUN_R := 0.03              # visual solar radius in radians (exaggerated ~6× for readability)
const STAR_COUNT := 12
const EINSTEIN := 1.75           # arcsec at the limb, full deflection
const HALF := 0.87               # arcsec, the "Newtonian" half value
const PLATE_CHANGE_S := 4.0      # game-seconds to change a plate holder
const BASE_PLATES := 4           # holders Eddington already loaded himself
const MAX_EXTRA_PLATES := 8      # holders the player can fetch from the darkroom
const FOG_FULL_S := 25.0         # cloud-seconds of scattered light that fully fogs a plate
const CENTERED_DRIFT_RATE := 0.012

var run_seed: int
var wind := Vector2(0.0042, 0.0026)   # cloud texture uv per game-second
var sun_dir: Vector3
var sun_uv: Vector2
var gaps: Array = []                  # [{t, d, depth}] scheduled thinning over the Sun
var star_offsets := PackedVector2Array()   # in solar radii, local to the Sun
var cloud_img: Image
var contact_cloud_img: Image
var middle_seam_time := -100.0
var _dens := PackedFloat32Array()
var _contact_dens := PackedFloat32Array()

# --- preparation state ------------------------------------------------------
var briefed := false
var read_plan := false
var plates_carried := 0
var plates_delivered := 0
var drive_wound := false
var drive_rate_checked := false
# FICTION: normalized signed residual; winding alone leaves the original error.
const DRIVE_DEADBAND := 0.04
var drive_error := 1.0

# --- totality state ---------------------------------------------------------
var plates: Array = []        # developed plate dictionaries, in exposure order
var _open: Dictionary = {}    # exposure in progress

# --- analysis/judgment state ------------------------------------------------
var rule_id := ""
var bet_pick := -1               # Conversion arc A: prediction ledger pick (0..3) for this run
var measured := false
var reselected_after_seeing := false
var measured_selection = null    # plate numbers included at the last measurement
var measured_readings = null     # plate number -> reading at the last measurement
var first_result = null
var reselect_reason := ""
var reselect_added: Array = []
var reselect_removed: Array = []
var reselect_history: Array = []
var reselect_justified_so_far := true


func _init(p_seed: int = 1919) -> void:
	run_seed = p_seed
	var alt := deg_to_rad(56.0)
	var az := deg_to_rad(38.0)
	sun_dir = Vector3(-sin(az) * cos(alt), sin(alt), -cos(az) * cos(alt)).normalized()
	sun_uv = Vector2(sun_dir.x, sun_dir.z) / sun_dir.y * CLOUD_SCALE
	_make_stars()
	_make_gaps()
	_make_clouds()


# ---------------------------------------------------------------------------
# Field stars (stylised Hyades-like group around the eclipsed Sun)

func _make_stars() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1919_0529  # same star field every run, like a real star field
	star_offsets.clear()
	for i in STAR_COUNT:
		var a := r.randf() * TAU
		var d := r.randf_range(1.7, 4.3)
		star_offsets.append(Vector2(cos(a), sin(a)) * d)


## Effective clear seconds needed to record star `i` (0 = brightest).
static func star_threshold(i: int) -> float:
	return 1.6 * pow(1.25, i)


# ---------------------------------------------------------------------------
# Cloud field

func _make_gaps() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = run_seed
	gaps.clear()
	# RECONSTRUCTION: cloud persisted through totality and thinned somewhat late.
	# One early, brief, partial thinning; one or two mid; one better window late.
	var plan := [
		[r.randf_range(22.0, 60.0), r.randf_range(6.0, 9.0), r.randf_range(0.50, 0.62)],
		[r.randf_range(95.0, 140.0), r.randf_range(7.0, 11.0), r.randf_range(0.32, 0.48)],
		[r.randf_range(205.0, 245.0), r.randf_range(11.0, 16.0), r.randf_range(0.04, 0.14)],
	]
	if r.randf() < 0.6:
		plan.append([r.randf_range(262.0, 282.0), r.randf_range(5.0, 8.0), r.randf_range(0.15, 0.30)])
	plan[1][1] += PLATE_CHANGE_S  # room for a second thinning after the seam
	for g in plan:
		gaps.append({"t": g[0], "d": g[1], "depth": g[2]})
	gaps[1]["seam"] = true


func _make_clouds() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = run_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.011
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	var base := noise.get_seamless_image(TEX_SIZE, TEX_SIZE, false, false, 0.1, true)
	_dens.resize(TEX_SIZE * TEX_SIZE)
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var n := base.get_pixel(x, y).r
			_dens[y * TEX_SIZE + x] = 0.12 + 0.86 * smoothstep(0.28, 0.6, n)
	# A thick bank along the Sun's track for the whole of totality…
	var t := -30.0
	while t < TOTALITY_S + 30.0:
		_carve(_dens, sun_track(t), sun_track(t + 10.0), 0.05, 0.05, 0.93, true)
		t += 10.0
	# …with the scheduled thin patches cut into it.
	middle_seam_time = -100.0
	for g in gaps:
		_carve(_dens, sun_track(g.t), sun_track(g.t + g.d), 0.006, 0.03, g.depth, false)
		if g.get("seam", false):
			middle_seam_time = g.t + g.d * 0.5
	cloud_img = _cloud_image(_dens)
	_contact_dens = _dens
	contact_cloud_img = cloud_img
	_make_contact_clouds()


func _make_contact_clouds() -> void:
	var weather := RandomNumberGenerator.new()
	weather.seed = hash([run_seed, "third contact"])
	if weather.randf() < 0.8:
		# Apply this patch at C3, after the last exposure sample. Keep the
		# pre-contact field intact even where this patch overlaps its solar track.
		_contact_dens = _dens.duplicate()
		_carve(_contact_dens, sun_track(TOTALITY_S), sun_track(TOTALITY_S + 3.0),
			0.022, 0.03, weather.randf_range(0.40, 0.48), false)
		contact_cloud_img = _cloud_image(_contact_dens)


func _cloud_image(field: PackedFloat32Array) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(TEX_SIZE * TEX_SIZE)
	for i in field.size():
		bytes[i] = int(clampf(field[i], 0.0, 1.0) * 255.0)
	return Image.create_from_data(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_L8, bytes)


## Where in cloud-texture space the Sun's line of sight is at game-time `t`
## (unwrapped; the sky shader draws uv = plane * CLOUD_SCALE - wind * t).
func sun_track(t: float) -> Vector2:
	return sun_uv - wind * t


func _carve(field: PackedFloat32Array, a: Vector2, b: Vector2, r_full: float, r_soft: float, target: float, thicken: bool) -> void:
	var edge := r_full + r_soft
	var reach := edge if thicken else edge + 0.014
	var x0 := int(floor((minf(a.x, b.x) - reach) * TEX_SIZE))
	var x1 := int(ceil((maxf(a.x, b.x) + reach) * TEX_SIZE))
	var y0 := int(floor((minf(a.y, b.y) - reach) * TEX_SIZE))
	var y1 := int(ceil((maxf(a.y, b.y) + reach) * TEX_SIZE))
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 1e-9)
	var along := ab.normalized()
	var across := along.orthogonal()
	for y in range(y0, y1 + 1):
		var row := posmod(y, TEX_SIZE) * TEX_SIZE
		for x in range(x0, x1 + 1):
			var i := row + posmod(x, TEX_SIZE)
			var cur := field[i]
			var density := maxf(cur, target) if thicken else minf(cur, target)
			# Overlapping passes often cover pixels already at the target.
			if density == cur:
				continue
			var p := Vector2((x + 0.5) / TEX_SIZE, (y + 0.5) / TEX_SIZE)
			if not thicken:
				# Keep the solar track open while bending the sides of the thinning.
				var side := absf((p - a).dot(across))
				var bend := 0.009 * sin(p.dot(along) * 95.0) + 0.005 * sin(p.x * 164.0 + p.y * 127.0)
				p += across * bend * smoothstep(0.009, 0.029, side)
			var h := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			var dist := (p - (a + ab * h)).length()
			if dist > edge:
				continue
			var w := 1.0 - smoothstep(r_full, edge, dist)
			field[i] = lerpf(cur, density, w)


func _sample(uv: Vector2, t: float = 0.0) -> float:
	var field := _contact_dens if t >= TOTALITY_S else _dens
	var fx := uv.x * TEX_SIZE - 0.5
	var fy := uv.y * TEX_SIZE - 0.5
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var tx := fx - x0
	var ty := fy - y0
	var a := field[posmod(y0, TEX_SIZE) * TEX_SIZE + posmod(x0, TEX_SIZE)]
	var b := field[posmod(y0, TEX_SIZE) * TEX_SIZE + posmod(x0 + 1, TEX_SIZE)]
	var c := field[posmod(y0 + 1, TEX_SIZE) * TEX_SIZE + posmod(x0, TEX_SIZE)]
	var d := field[posmod(y0 + 1, TEX_SIZE) * TEX_SIZE + posmod(x0 + 1, TEX_SIZE)]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


func _sample_with_middle_band(uv: Vector2, t: float) -> float:
	var density := _sample(uv, t)
	var elapsed := t - middle_seam_time
	if middle_seam_time < 0.0 or absf(elapsed) >= 9.0:
		return density
	# Match eclipse_cloud.gdshaderinc in texture space so the plate meters the visible band.
	var along := wind.normalized()
	var offset := uv - sun_track(t) - 2.25 * wind * elapsed
	var side := offset.dot(Vector2(-along.y, along.x))
	var scallop := 0.005 * (sin(side * 96.0) + 0.5 * sin(side * 211.0)) * smoothstep(0.010, 0.034, absf(side))
	var island := Vector2((offset.dot(along) + 0.006 + scallop) / 0.020, side / 0.048)
	var distance := 0.020 * (island.length() - 1.0)
	var cover := (1.0 - smoothstep(-0.001, 0.001, distance)) * (1.0 - smoothstep(7.0, 9.0, absf(elapsed)))
	return lerpf(density, maxf(density, 0.93), cover)


## Cloud density over the Sun's disc at game-time `t` (0 clear … 1 opaque).
func cloud_over_sun(t: float) -> float:
	var c := sun_track(t)
	var k := 0.01
	return (_sample_with_middle_band(c, t) * 2.0
		+ _sample_with_middle_band(c + Vector2(k, 0), t) + _sample_with_middle_band(c - Vector2(k, 0), t)
		+ _sample_with_middle_band(c + Vector2(0, k), t) + _sample_with_middle_band(c - Vector2(0, k), t)) / 6.0


## Sample cloud density at an arbitrary UV coordinate (for upstream cloud checks/tests).
func cloud_at_uv(uv: Vector2, t: float) -> float:
	return _sample_with_middle_band(uv, t)


## Live humidity slip disturbance during totality; player trims drive_error back into deadband.
func apply_live_drift_disturbance(delta_err: float) -> void:
	drive_error = clampf(drive_error + delta_err, -1.0, 1.0)
	drive_rate_checked = drive_wound and absf(drive_error) <= DRIVE_DEADBAND


# ---------------------------------------------------------------------------
# Preparation consequences

func plates_available() -> int:
	return BASE_PLATES + mini(plates_delivered, MAX_EXTRA_PLATES)


## Image drift of the coelostat drive (trail units per exposure second).
## FICTION: after the morning's rain the drive needs re-winding and its rate
## observed through an illustrative diagram; Cottingham handles the mechanism.
func drift_rate() -> float:
	if drive_wound:
		return CENTERED_DRIFT_RATE if absf(drive_error) <= DRIVE_DEADBAND else CENTERED_DRIFT_RATE + 0.038 * absf(drive_error)
	return 0.075


# ---------------------------------------------------------------------------
# Exposures

func is_exposing() -> bool:
	return not _open.is_empty()


func open_shutter(t: float) -> void:
	_open = {"start": t, "duration": 0.0, "clear": 0.0, "cloudy": 0.0, "sunlit": false,
		"drive_trail": 0.0, "signed_drive_trail": 0.0}


func accumulate(dt: float, density: float) -> void:
	if _open.is_empty():
		return
	accumulate_light(dt, density)
	accumulate_drive(dt)


func accumulate_light(dt: float, density: float) -> void:
	_open.duration += dt
	_open.clear += (1.0 - density) * dt
	_open.cloudy += density * dt


func accumulate_drive(dt: float) -> void:
	if _open.is_empty():
		return
	var extra := (drift_rate() - CENTERED_DRIFT_RATE) * dt
	_open.drive_trail += extra
	if drive_wound:
		_open.signed_drive_trail += signf(drive_error) * extra


func close_shutter(sunlit := false) -> Dictionary:
	if _open.is_empty():
		return {}
	_open.sunlit = sunlit
	var p := develop(_open, plates.size())
	plates.append(p)
	_open = {}
	return p


## Turns a raw exposure record into what the developed plate shows.
func develop(raw: Dictionary, index: int) -> Dictionary:
	var p := raw.duplicate()
	p.index = index
	p.number = index + 1
	var fog := clampf(p.cloudy / FOG_FULL_S, 0.0, 1.0)
	if p.sunlit:
		fog = 1.0
	var eff: float = p.clear * (1.0 - 0.6 * fog)
	var stars := 0
	if not p.sunlit:
		for i in STAR_COUNT:
			if eff >= star_threshold(i):
				stars += 1
	# Authored exposure fixtures can still supply only light and duration.
	var trail: float = CENTERED_DRIFT_RATE * p.duration + p.drive_trail if p.has("drive_trail") else drift_rate() * p.duration
	p.fog = fog
	p.stars = stars
	p.trail = trail
	p.usable = stars >= 5
	if not p.usable:
		p.quality = "unusable"
	elif trail < 0.35 and fog < 0.6:
		p.quality = "good"
	else:
		p.quality = "poor"
	# Illustrative measurement model. Truth is the full deflection; visible trailing
	# smears images and (in this simplified model) biases the fit low; fog and few
	# stars widen the error.
	var r := RandomNumberGenerator.new()
	r.seed = hash([run_seed, index])
	var z := clampf(r.randfn(), -1.3, 1.3)
	var sigma := 0.25 * sqrt(5.0 / maxf(stars, 1)) * (1.0 + 0.9 * fog) * (1.0 + 2.0 * trail)
	p.sigma = sigma
	p.value = EINSTEIN - 0.9 * clampf(trail - 0.2, 0.0, 1.0) + sigma * z
	p.included = false
	# Conversion arc C: the player's own micrometer setting. `reading` is the
	# radial displacement they dialled in for reference star 0, in plate pixels;
	# `read` flips when they record it. The render draws that star at
	# EXAGGERATION * value / |offset| px, so reading_value() inverts it exactly.
	# The placeholder is 0.0, not NAN: NAN != NAN, and every plate dictionary is
	# compared by value in snapshots and replay checks.
	p.reading = 0.0
	p.read = false
	return p


# ---------------------------------------------------------------------------
# Analysis

## Included and usable plates that also carry the player's reading. A plate the
## player has not read with the micrometer does not count toward the result.
func included_usable() -> Array:
	return plates.filter(func(p): return p.included and p.usable and p.get("read", false))


## The deflection the player's micrometer setting implies, in arcseconds.
func reading_value(p: Dictionary) -> float:
	return float(p.reading) * star_offsets[0].length() / PlateRender.EXAGGERATION


## The plate-pixel displacement a given deflection would draw (inverse of
## reading_value); the honest bot and tests set the crosshair with this.
func reading_for_value(value: float) -> float:
	return float(value) * PlateRender.EXAGGERATION / star_offsets[0].length()


## Plate error and setting error, in quadrature.
func measured_sigma(p: Dictionary) -> float:
	var s := float(p.sigma)
	return sqrt(s * s + SET_SIGMA * SET_SIGMA)


## What one read plate contributes to the chart and the combination.
func measurement(p: Dictionary) -> Dictionary:
	return {"value": reading_value(p), "sigma": measured_sigma(p)}


func combined() -> Dictionary:
	var sel := included_usable()
	if sel.is_empty():
		return {"n": 0}
	var wsum := 0.0
	var vsum := 0.0
	for p in sel:
		var sigma := measured_sigma(p)
		var w: float = 1.0 / (sigma * sigma)
		wsum += w
		vsum += w * reading_value(p)
	return {"n": sel.size(), "value": vsum / wsum, "sigma": 1.0 / sqrt(wsum)}


## What the measured plates actually support: none / favors_e / favors_half / ambiguous.
func evidence_class() -> String:
	var c := combined()
	if c.n == 0:
		return "none"
	var de: float = absf(c.value - EINSTEIN) / c.sigma
	var dh: float = absf(c.value - HALF) / c.sigma
	if de <= 2.0 and dh > 2.0:
		return "favors_e"
	if dh <= 2.0 and de > 2.0:
		return "favors_half"
	return "ambiguous"


func count_quality(q: String) -> int:
	return plates.filter(func(p): return p.quality == q).size()


func selection_report() -> Dictionary:
	var omitted_good := plates.filter(func(p): return p.quality == "good" and not p.included)
	var included_poor := plates.filter(func(p): return p.quality == "poor" and p.included)
	var included_unusable := plates.filter(func(p): return p.quality == "unusable" and p.included)
	var justified := reselect_justified_so_far and reselect_reason == "quality"
	for number in reselect_removed:
		justified = justified and plates.any(func(p): return p.number == number and p.quality in ["poor", "unusable"])
	for number in reselect_added:
		justified = justified and plates.any(func(p): return p.number == number and p.quality == "good")
	return {
		"omitted_good": omitted_good.map(func(p): return p.number),
		"included_poor": included_poor.map(func(p): return p.number),
		"included_unusable": included_unusable.map(func(p): return p.number),
		"reselected": reselected_after_seeing,
		"reselect_reason": reselect_reason,
		"reselect_added": reselect_added.duplicate(),
		"reselect_removed": reselect_removed.duplicate(),
		"reselect_justified": justified,
		"reselect_history": reselect_history.duplicate(true),
	}
