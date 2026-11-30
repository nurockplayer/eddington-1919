extends RefCounted
## v3 Sundy totality: art paths, layer depths and timing in one place.
##
## Art batch 1 (assets/art/v3/, PR #735) is wired in below; swapping art is a
## path change here. PLACEHOLDER_LAYERS keeps the pre-batch single keyed plate.
## Missing figure textures fall back to procedural silhouettes (sundy_figure.gd).

# --- art --------------------------------------------------------------------

## Depth layers, back to front. `parallax` 0 = fixed to the sky, 1 = moves with
## the camera, >1 = foreground that slides out faster. `delay` is the moon-shadow
## lag in seconds (far first). Batch 2 HD layers are hole-free below the sea
## line and under the near silhouette, so parallax can be strong; `fallback` is
## the batch-1 plate (same registration, half size) used if the HD file is absent.
## `sky_key` keys out pale paper sky above the horizon (only needed for the placeholder photo, which has its own sky).
const ART := "res://assets/art/v3/"
const LAYERS := [
	{"name": "far", "texture": ART + "sundy_far_hd.png", "fallback": ART + "sundy_far.png",
		"parallax": 0.85, "delay": 0.0, "height": 1.0,
		"horizon": true, "bands": false, "flecks": false, "sky_key": 0.0},
	{"name": "mid", "texture": ART + "sundy_mid_hd.png", "fallback": ART + "sundy_mid.png",
		"parallax": 1.0, "delay": 0.55, "height": 1.0,
		"horizon": false, "bands": true, "flecks": true, "sky_key": 0.0},
	{"name": "near", "texture": ART + "sundy_near_hd.png", "fallback": ART + "sundy_near.png",
		"parallax": 1.35, "delay": 1.1, "height": 1.0,
		"horizon": false, "bands": true, "flecks": false, "sky_key": 0.0},
]
## Placeholder (before art batch 1): one mid layer keyed out of the old camp plate.
const PLACEHOLDER_LAYERS := [
	{"name": "mid", "texture": "res://assets/art/stages/principe_camp.jpg", "parallax": 1.0,
		"delay": 0.55, "height": 1.0, "horizon": true, "bands": true, "flecks": true, "sky_key": 1.0},
]
## Which layer the figures stand on (drawn just above it, below the near layer).
const FIGURE_LAYER := "mid"

## Figure textures per pose ("work", "look", "cheer", "kneel", "relief"); a
## missing pose falls back to a near one (with a lean or hop); no textures at all
## draws the procedural silhouette. `at` = feet in layer UV, `height` = height of
## the looking-up cutout as a fraction of the layer height (all poses share its
## native scale, so a kneeling cutout stands lower). `b5` = third-contact reaction.
const FIGURES := [
	{"id": "eddington", "name": "愛丁頓", "at": Vector2(0.155, 0.83), "height": 0.30, "textures": {
		"work": ART + "sundy_eddington_working.png", "look": ART + "sundy_eddington_looking_up.png",
		"relief": ART + "sundy_eddington_relief.png"}},
	{"id": "cottingham", "name": "科廷漢姆", "at": Vector2(0.335, 0.80), "height": 0.29, "textures": {
		"work": ART + "sundy_cottingham_working.png", "look": ART + "sundy_cottingham_looking_up.png"}},
	{"id": "worker_hat", "name": "工人", "at": Vector2(0.575, 0.745), "height": 0.215, "b5": "cheer", "textures": {
		"work": ART + "sundy_worker_hat_working.png", "look": ART + "sundy_worker_hat_looking_up.png",
		"cheer": ART + "sundy_worker_hat_cheering.png", "kneel": ART + "sundy_worker_hat_kneeling.png"}},
	{"id": "worker_headscarf", "name": "工人", "at": Vector2(0.655, 0.725), "height": 0.19, "b5": "kneel", "textures": {
		"work": ART + "sundy_worker_headscarf_working.png", "look": ART + "sundy_worker_headscarf_looking_up.png",
		"cheer": ART + "sundy_worker_headscarf_cheering.png", "kneel": ART + "sundy_worker_headscarf_kneeling.png"}},
	{"id": "worker_sleeves", "name": "工人", "at": Vector2(0.735, 0.735), "height": 0.195, "b5": "cheer", "textures": {
		"work": ART + "sundy_worker_rolled_sleeves_working.png", "look": ART + "sundy_worker_rolled_sleeves_looking_up.png",
		"cheer": ART + "sundy_worker_rolled_sleeves_cheering.png", "kneel": ART + "sundy_worker_rolled_sleeves_kneeling.png"}},
]

## Bird sheet: five 192 px cells (0-3 wing cycle, 4 perched take-off).
## Trees in near-layer UV where the flock circles and settles, and bursts from.
const BIRDS := ART + "sundy_birds.png"
const BIRD_TREES := [Vector2(0.06, 0.16), Vector2(0.93, 0.14)]

## Layout in layer UV (art batch 1, 1869x842): sea horizon, ground below which
## shadow bands run, and the shade under the shelter roof for sun-flecks.
const HORIZON_UV := 0.55
const GROUND_UV := 0.68
const FLECK_RECT := Rect2(0.21, 0.70, 0.42, 0.10)

## Camera framings: centre in design-viewport heights from the panorama
## centre, and zoom over fit-to-height (art is 842 px tall: keep <= 1.15).
const SHOTS := {
	"camp": {"at": Vector2(-0.12, 0.0), "zoom": 1.05},
	"push": {"at": Vector2(-0.22, 0.04), "zoom": 1.15},
	"wide": {"at": Vector2(0.0, 0.0), "zoom": 1.0},
	"work": {"at": Vector2(-0.16, 0.05), "zoom": 1.12},
	"contact": {"at": Vector2(-0.1, 0.03), "zoom": 1.1},
	"receipt": {"at": Vector2(-0.2, 0.03), "zoom": 1.08},
}

const SUN_SCREEN := Vector2(0.64, 0.17)
const SUN_RADIUS_H := 0.052
const SUN_RADIUS_LOOK_H := 0.078

# --- palette (ink/paper duotone, day -> totality) ---------------------------

const DAY_PAPER := Color(0.925, 0.875, 0.775)
const DAY_INK := Color(0.30, 0.205, 0.125)
const NIGHT_PAPER := Color(0.385, 0.425, 0.49)
const NIGHT_INK := Color(0.065, 0.075, 0.175)
const WARM_INK := Color(0.93, 0.60, 0.31)
const CORONA_LINE := Color(0.96, 0.97, 1.0)

# --- timing -----------------------------------------------------------------

const REHEARSAL_MAX_S := 60.0
## B1 runs the pre-totality clock from T-90 to T-LOCK_S at PRE_SCALE eclipse
## seconds per real second; B2 (locked) runs T-LOCK_S -> T0 at 1x.
const PRE_START := -90.0
const PRE_SCALE := 2.0
const LOCK_S := 4.0
const LOOKUP_PROTECTED_S := 7.0
const SHADOW_BANDS_FROM := -15.0
const CONTACT_HOLD_S := 5.0
const LAST_SHUTTER_GRACE_S := 1.5
const HOLDERS := 6
## Real seconds per game second of totality comes from EclipseSim.TIME_SCALE.
const SAMPLE_S := 0.25
