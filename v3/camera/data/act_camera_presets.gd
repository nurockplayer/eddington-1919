extends RefCounted

const Pose := preload("res://v3/camera/scripts/camera_pose_3d.gd")

# Name, eye, subject, vertical FOV, dolly seconds, focus-pull seconds.
const ACTS := [
	[
		[&"Cambridge Dome Wide", Vector3(0.22, 1.36, 2.1), Vector3(0, 1.35, -1.4), 43.0, 0.85, 0.0],
		[&"Orrery Close-up", Vector3(-0.26, 1.34, 0.60), Vector3(-0.29, 1.04, 0), 38.0, 0.85, 0.6],
		[&"Slit Sky Glance", Vector3(0.16, 1.40, 1.95), Vector3(0.42, 2.52, -4), 39.0, 0.8, 0.0],
	],
	[
		[&"RMS Anselm Cabin", Vector3(0.32, 1.34, 2.2), Vector3(0, 1.3, -1.4), 44.0, 0.85, 0.0],
		[&"Porthole Ocean", Vector3(0.20, 1.37, 0.82), Vector3(0.40, 1.64, -2.8), 36.0, 0.9, 0.0],
	],
	[
		[&"Príncipe Shelter", Vector3(0.20, 1.42, 2.05), Vector3(-0.1, 1.3, -1.2), 44.0, 0.9, 0.0],
		[&"Breech Plate Holder", Vector3(-0.26, 1.34, 0.64), Vector3(-0.3, 1.06, 0.15), 37.0, 0.8, 0.55],
		[&"Totality Sky Glance", Vector3(0.30, 1.42, 1.65), Vector3(0.68, 2.84, -5), 40.0, 0.85, 0.0],
	],
	[
		[&"Darkroom Bench Wide", Vector3(0.24, 1.36, 1.96), Vector3(-0.16, 1.10, -0.74), 43.0, 0.9, 0.0],
		[&"Drum Close-up", Vector3(-0.20, 1.32, 0.65), Vector3(-0.32, 1.04, 0), 38.0, 0.8, 0.5],
		[&"Eyepiece Pull", Vector3(0.10, 1.21, 0.43), Vector3(0.10, 1.13, 0.12), 35.0, 0.85, 0.7],
	],
	[
		[&"Burlington Hall Wide", Vector3(0.25, 1.35, 2.25), Vector3(0.05, 1.41, -2.1), 45.0, 0.9, 0.0],
		[&"Lantern Projector", Vector3(-0.23, 1.39, 0.71), Vector3(-0.3, 1.09, 0.05), 38.0, 0.8, 0.55],
		[&"Cosmic Crane-up", Vector3(0.72, 3.8, 4.8), Vector3(0.05, 1.55, -2.8), 45.0, 1.2, 0.0],
	],
]


## Returns fresh, rig-local poses for a zero-based act index, in shot order.
static func for_act(act_index: int) -> Dictionary[StringName, Pose]:
	var poses: Dictionary[StringName, Pose] = {}
	for shot: Array in ACTS[act_index]:
		var eye: Vector3 = shot[1]
		var subject: Vector3 = shot[2]
		var pose := Pose.new()
		pose.transform = Transform3D(Basis.IDENTITY, eye).looking_at(subject)
		pose.focus_distance = eye.distance_to(subject)
		pose.fov = shot[3]
		pose.transition_duration = shot[4]
		pose.focus_pull_duration = shot[5]
		poses[shot[0]] = pose
	return poses
