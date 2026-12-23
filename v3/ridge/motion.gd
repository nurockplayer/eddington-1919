extends RefCounted
## Actor-space controls fitted by tools/hero/mocap.py. The local library is
## optional on source checkouts without the licensed Adobe downloads.
const PATH := "res://v3/ridge/field_motion.tres"
const WIDTH := 12
const ROOT := 0
const SPINE := 1
const ARM := 2
const FOREARM := 3
const HAND := 4
const BEND := 5
const ANKLE := 6
const SIDE := 5
var idle: PackedVector3Array
var walk: PackedVector3Array
var run: PackedVector3Array
var jump: PackedVector3Array
var pose := PackedVector3Array()
var strength := 0.0
var jump_weight := 0.0
var jump_frame := 0.0

func _init() -> void:
	if not ResourceLoader.exists(PATH): return
	var bank := load(PATH)
	idle = bank.get_meta("idle")
	walk = bank.get_meta("walk")
	run = bank.get_meta("run")
	jump = bank.get_meta("jump")
	if idle.size()!=298*WIDTH or walk.size()!=37*WIDTH or run.size()!=21*WIDTH or jump.size()!=43*WIDTH:
		push_error("Rebuild field motion with tools/hero/mocap.py")
		return
	pose.resize(WIDTH)

func _mix(clip: PackedVector3Array, frame: float, amount: float, once := false, mirror := false) -> void:
	if amount<=0: return
	var count := clip.size()/WIDTH
	var a := floori(frame)%count
	var b := mini(a+1,count-1) if once else (a+1)%count
	var t := frame-floorf(frame)
	for j in WIDTH:
		var c := j
		if mirror and j>=ARM: c += SIDE if j<ARM+SIDE else -SIDE
		var v := clip[a*WIDTH+c].lerp(clip[b*WIDTH+c],t)
		if mirror:
			if j==SPINE: v *= Vector3(1,-1,-1)
			elif j!=BEND and j!=BEND+SIDE: v.x = -v.x
		pose[j] = pose[j].lerp(v,amount)

func sample(actor, travel: float, sprint: float, climb: float, air: bool) -> void:
	if pose.is_empty(): return
	var still: float = actor.breath*30.0+(109 if actor.kit else 0)
	_mix(idle,still,1.0)
	_mix(walk,actor.phase*37,travel)
	_mix(run,actor.phase*21,travel*sprint)
	# Launch and flight follow vertical speed, not a timer. A late landing
	# holds the final airborne pose. Only contact releases the recovery.
	if air:
		jump_frame = clampf(10.0+(6.48-actor.vertical)*1.62,10,31)
	elif actor.landing>0:
		jump_frame = 32.0+(0.32-actor.landing)*30
	else:
		jump_frame = 0.0
	jump_weight = actor.air_mix if air else smoothstep(0.0,0.27,actor.landing)*actor.impact
	# X Bot touches down on its right boot. Match the next planted leg.
	_mix(jump,jump_frame,jump_weight,true,actor.lead_foot==0)
	# Give the authored acting and contact poses priority over the idle sway.
	strength = (1.0-climb)*(1.0-0.73*actor.stoop)*(1.0-0.65*actor.expression.length())
	strength = clampf(strength,0,1)

func upper_body(actor, i: int) -> void:
	var side := i*SIDE
	var upper: Node3D = actor.arms[i]
	var elbow: Node3D = actor.forearms[i]
	var palm: Node3D = actor.palms[i]
	var to_chest: Basis = actor.chest.basis.inverse()
	var arm := (to_chest*pose[ARM+side]).normalized()
	# Clear the expedition straps. The X Bot capture has no coat or case.
	arm.x += (0.07 if i else -0.07)
	var a := Basis(Quaternion(Vector3.DOWN,arm.normalized()))
	var f := Basis(Quaternion(Vector3.DOWN,(to_chest*pose[FOREARM+side]).normalized()))
	var h := Basis(Quaternion(Vector3.DOWN,(f.inverse()*to_chest*pose[HAND+side]).normalized()))
	upper.basis = upper.basis.slerp(a,strength)
	elbow.basis = elbow.basis.slerp(a.inverse()*f,strength)
	palm.basis = palm.basis.slerp(h,0.68*strength)
