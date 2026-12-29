extends "res://v3/acts/act3_principe/act3.gd"
## The lamp, the cloud volume and the negative follow the same moving column.

const Run := preload("run.gd")
var night: Run


func cloud_conditions() -> Vector2:
	if _clock < 0.0 or _clock >= c3:
		return super.cloud_conditions()
	var opacity := night.cover(_clock)
	# Keep the last bead visible as the storm front passes across the aperture.
	return Vector2(lerpf(0.71, 1.085, opacity * smoothstep(0.0, 5.0, _clock)), 0.0)


func show_shutter(open: bool) -> void:
	_dark_slide.position = _slide_rest + Vector3.BACK * (0.10 if open else 0.0)
