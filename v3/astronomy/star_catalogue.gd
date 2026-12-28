extends RefCounted

const CATALOGUE_PATH := "res://v3/astronomy/data/hyades_1919.json"
const OXFORD_FOCAL_LENGTH_MM := 3352.8
const CORTIE_FOCAL_LENGTH_MM := 5791.2


static func load_catalogue() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CATALOGUE_PATH))


static func eclipse_stars_by_proximity(catalogue: Dictionary) -> Array[Dictionary]:
	var sun: Dictionary = catalogue.sun
	var stars: Array[Dictionary] = []
	for star: Dictionary in catalogue.stars:
		if star.has("plate_number"):
			stars.append(star)
	stars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return solar_distance_radii(a, sun) < solar_distance_radii(b, sun))
	return stars


static func solar_distance_radii(star: Dictionary, sun: Dictionary) -> float:
	var dec := deg_to_rad(star.dec_deg)
	var sun_dec := deg_to_rad(sun.dec_deg)
	var delta_ra := deg_to_rad(star.ra_deg - sun.ra_deg)
	var haversine := sin((dec - sun_dec) / 2.0) ** 2 \
		+ cos(dec) * cos(sun_dec) * sin(delta_ra / 2.0) ** 2
	var separation := 2.0 * asin(sqrt(clampf(haversine, 0.0, 1.0)))
	return rad_to_deg(separation) * 3600.0 / sun.angular_radius_arcsec


## East and north millimeters on a tangent plane. All angles share the same frame.
static func project_to_plate_mm(ra_deg: float, dec_deg: float, center_ra_deg: float,
		center_dec_deg: float, focal_length_mm: float) -> Vector2:
	var delta_ra := deg_to_rad(ra_deg - center_ra_deg)
	var dec := deg_to_rad(dec_deg)
	var center_dec := deg_to_rad(center_dec_deg)
	var projection := sin(center_dec) * sin(dec) + cos(center_dec) * cos(dec) * cos(delta_ra)
	assert(projection > 0.0, "A plate can only project stars in its forward hemisphere")
	var east := cos(dec) * sin(delta_ra)
	var north := cos(center_dec) * sin(dec) - sin(center_dec) * cos(dec) * cos(delta_ra)
	return Vector2(east, north) * (focal_length_mm / projection)
