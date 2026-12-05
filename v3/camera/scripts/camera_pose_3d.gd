class_name CameraPose3D
extends Resource

## Camera transform in the rig parent's space. Its -Z axis is the line of sight.
@export var transform := Transform3D.IDENTITY
@export_range(30.0, 50.0, 0.1, "degrees") var fov := 40.0:
	set(value):
		fov = clampf(value, 30.0, 50.0)
@export_range(0.04, 1000.0, 0.01, "suffix:m") var focus_distance := 2.0
## Smaller f-numbers make the practical DOF effect stronger during the pull.
@export_range(1.4, 16.0, 0.1) var aperture := 2.8
## Zero leaves DOF disabled. A positive value requests a 0.4–0.8 s beat.
@export_range(0.0, 0.8, 0.05, "suffix:s") var focus_pull_duration := 0.0
@export_range(0.4, 1.2, 0.05, "suffix:s") var transition_duration := 0.8:
	set(value):
		transition_duration = clampf(value, 0.4, 1.2)
## Optional normalized progress curve. The default is cubic smoothstep.
@export var easing_curve: Curve
