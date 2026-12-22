extends Node3D
## Articulated figures. Local forward is -Z. Legs are two-link chains with
## the stride driven by metres travelled rather than absolute game time.
const G = preload("outfitter.gd")
const Portrait = preload("portrait.gd")
var g := G.new()
var rig := preload("field_rig.gd").new()
var hips := Node3D.new()
var chest := Node3D.new()
var head := Node3D.new()
var thighs := []
var calves := []
var arms := []
var forearms := []
var boots := []
var knuckles: Array[Node3D] = []
var fingertips: Array[Node3D] = []
var thumbs: Array[Node3D] = []
var pack: MeshInstance3D
var lids: Node3D
var portrait := Portrait.new()
var phase := 0.0
var kit := false
var breath := 0.0

func joint(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = p
	return n

func dress(helper: bool) -> void:
	kit = helper
	g.prepare(kit)
	if kit:
		scale = Vector3(0.928,0.969,0.94)
	add_child(hips)
	hips.add_child(chest)
	chest.add_child(head)
	head.position.y = 0.63
	g.loft("trouser",Vector3.ZERO,[[-0.077,0.098,0.084],[-0.025,0.165,0.12],[0.03,0.187,0.136],[0.11,0.179,0.13],[0.15,0.152,0.1]],28,0.032)
	g.flush(hips)
	var shirt := g.tunic(chest,kit)
	g.wardrobe(chest,kit)
	if not kit:
		pack = g.carrier(chest)
	lids = portrait.sculpt(head,kit,g.materials)
	for side: float in [-1.0,1.0]:
		_limbs(side)
	hips.position.y = 0.935
	rig.fit(self,shirt)
	pose(0,0,false,0,0)

func _limbs(s: float) -> void:
	var thigh := joint(hips,Vector3(s*0.091,0,0))
	var calf := joint(thigh,Vector3(0,-0.434,0))
	var boot := joint(calf,Vector3(0,-0.438,0))
	thighs.append(thigh)
	calves.append(calf)
	boots.append(boot)
	for y in [-0.17,-0.36]:
		g.loft("strap",Vector3(0,y,0),[[0,0.084 if y > -0.2 else 0.065,0.085 if y > -0.2 else 0.074],[0.022,0.082 if y > -0.2 else 0.064,0.084 if y > -0.2 else 0.073]])
	g.box("brass",Vector3(s*0.079,-0.156,0),Vector3(0.012,0.025,0.038))
	g.box("binding",Vector3(s*0.086,-0.156,0),Vector3(0.004,0.014,0.024))
	g.flush(calf)
	g.loft("sole",Vector3.ZERO,[[-0.089,0.064,0.14,0,-0.066],[-0.064,0.075,0.161,0,-0.066]],16)
	g.loft("leather",Vector3.ZERO,[[-0.068,0.073,0.157,0,-0.065],[-0.025,0.072,0.149,0,-0.06],[-0.009,0.066,0.139,0,-0.056],[0.01,0.063,0.101,0,-0.022],[0.053,0.053,0.064]],16)
	for k in 3:
		g.box("strap",Vector3(0,0.025-k*0.011,-0.069-k*0.027),Vector3(0.082,0.009,0.011))
	g.flush(boot)
	var arm := joint(chest,Vector3(0.204*s,0.49,0))
	var elbow := joint(arm,Vector3(0,-0.318,0))
	arms.append(arm)
	forearms.append(elbow)
	for j in 3:
		var y := -0.274+j*0.019
		g.loft("cuff",Vector3(0,y,0),[[-0.014,0.076,0.087],[0,0.083,0.092],[0.014,0.075,0.083]],18,0.06,Basis(Vector3.BACK,0.06*cos(j*2.3)))
	g.flush(arm)
	g.oval("skin",Vector3(0,-0.328,0),Vector3(0.027,0.054,0.046))
	if s<0:
		g.loft("strap",Vector3(0,-0.25,0),[[0,0.038,0.043],[0.026,0.038,0.043]],18)
		g.oval("brass",Vector3(s*0.038,-0.237,0),Vector3(0.01,0.022,0.022))
		g.oval("tape",Vector3(s*0.043,-0.237,0),Vector3(0.006,0.018,0.018))
	g.flush(elbow)
	# Each row of phalanges shares a hinge so the whole grip costs only
	# three more meshes per hand. Keep the individual fingers tapered.
	var knuckle := joint(elbow,Vector3(0,-0.361,0))
	var tip := joint(knuckle,Vector3(0,-0.036,0))
	var thumb := joint(elbow,Vector3(-s*0.011,-0.319,-0.028))
	knuckles.append(knuckle)
	fingertips.append(tip)
	thumbs.append(thumb)
	for j in 4:
		var z := (j-1.5)*0.021
		g.oval("skin",Vector3(0,-0.015,z),Vector3(0.013,0.026,0.011),Basis.IDENTITY,8)
	g.flush(knuckle,"Knuckles")
	for j in 4:
		var length: float = [0.036,0.041,0.037,0.028][j]
		g.oval("skin",Vector3(-s*0.003,-length*0.42,(j-1.5)*0.021),Vector3(0.011,length*0.61,0.0105),Basis(Vector3.BACK,-s*0.19),8)
	g.flush(tip,"Fingertips")
	g.oval("skin",Vector3(-s*0.013,-0.019,-0.009),Vector3(0.017,0.034,0.016),Basis(Vector3.BACK,-s*0.48))
	g.oval("skin",Vector3(-s*0.027,-0.044,-0.013),Vector3(0.013,0.024,0.013),Basis.IDENTITY)
	g.flush(thumb,"Thumb")

func _curl(i: int, closed: float) -> void:
	var inward := 1.0 if i==0 else -1.0
	knuckles[i].rotation.z = inward*(0.09+closed*1.05)
	fingertips[i].rotation.z = inward*(0.18+closed*1.30)
	thumbs[i].rotation = Vector3(-0.16*closed,inward*0.48*closed,inward*(0.15-closed*0.25))

var pace := 0.0
var air_mix := 0.0
var landing := 0.0
var impact := 0.0
var vertical := 0.0
var turn := 0.0
var gaze := Vector2.ZERO
var footfall := false
var grade := 0.0
var stoop := 0.0
var was_air := false
var look := Vector2.ZERO
var weight := 0.0
var expression := Vector4.ZERO
var lead_foot := 0
var strain := 0.0

func reset_motion() -> void:
	pace = 0
	air_mix = 0
	landing = 0
	impact = 0
	vertical = 0
	turn = 0
	grade = 0
	stoop = 0
	weight = 0
	strain = 0
	expression = Vector4.ZERO
	portrait.quiet()
	was_air = false
	phase = 0
	gaze = Vector2.ZERO
	look = Vector2.ZERO
	pose(0,0,false,0,0)

func pose(delta: float, speed: float, air: bool, reach: float, brace: float) -> void:
	breath += delta
	var blink := fposmod(breath+(0.71 if kit else 0.23),3.82 if kit else 4.37)
	lids.visible = blink<0.177
	if lids.visible:
		lids.scale.y = maxf(0.01,sin(PI*blink/0.177))
	var old := phase
	var velocity := clampf(speed/scale.z,0,5.5)
	var stride := lerpf(1.32,2.93,smoothstep(1.3,4.8,velocity))
	if not air: phase = fposmod(phase+delta*velocity/stride,1.0)
	footfall = not air and floori(old*2)!=floori(phase*2)
	if air and not was_air:
		lead_foot = 0 if phase<0.25 or phase>0.75 else 1
	if was_air and not air:
		landing = 0.32
		phase = lead_foot*0.5
	if air: impact = maxf(impact,clampf(-vertical/5.8,0,1))
	was_air = air
	var settle := sin(PI*landing/0.32)*impact
	landing = maxf(0,landing-delta)
	if landing==0 and not air: impact = 0
	air_mix = move_toward(air_mix,float(air),delta*9)
	var climb := smoothstep(0,1,reach)
	pace = move_toward(pace,velocity,delta*23)
	stoop = move_toward(stoop,brace,delta*4.4)
	var travel := smoothstep(0.0,1.2,pace)
	var sprint := smoothstep(1.3,4.6,pace)
	var wave := cos((phase+0.073)*TAU)
	var swing := sin((phase+0.073)*TAU)
	var bounce := sin((phase-0.025)*TAU*2)
	var motion := (1-air_mix)*travel
	var fall := smoothstep(-5.6,4.6,-vertical)
	strain = lerpf(strain,maxf(0.27*sprint,0.72*climb+0.34*settle),1-exp(-delta*11))
	portrait.animate(delta,expression+Vector4(0,strain,0,0))
	var lift := 0.935-motion*(0.021+sprint*0.023+bounce*(0.021+0.025*sprint))
	lift += 0.004*sin(breath*3.0)
	# The phase closest to touchdown determines how far the pelvis can rise.
	# Keep a small bend in the knee even at the far end of the stance.
	var stance := lerpf(0.52,0.26,sprint)
	for i in 2:
		var t := fposmod(phase+0.5*i,1)
		var z := stride*(clampf(t,0,stance)-stance*0.5)
		var contact := (1-smoothstep(stance,stance+0.08,t))+smoothstep(0.9,1,t)
		if t>0.9: z = -stride*stance*0.5
		var limit := 0.089-grade*z+sqrt(0.868*0.868-z*z)
		lift = lerpf(lift,minf(lift,limit),motion*contact)
	hips.position = Vector3(-0.023*swing*motion,lift-0.147*settle-0.087*stoop-0.12*climb,0)
	var bank := clampf(turn,-1,1)*motion
	chest.rotation = Vector3(-0.054-0.24*sprint-0.12*stoop-0.3*settle-0.4*climb-0.02*bounce*motion,
		0.144*wave*motion+0.17*bank,0.047*swing*motion+0.187*bank+0.035*stoop)
	gaze = gaze.lerp(look,1.0-exp(-delta*6.8))
	head.rotation = Vector3(-chest.rotation.x*0.79-0.18*fall*air_mix+gaze.y+0.018*sin(3.3*breath),
		-chest.rotation.y*0.7+0.23*bank+0.055*sin(1.7*breath)+gaze.x,-0.53*chest.rotation.z)
	if pack:
		weight = lerpf(weight,-0.028*bounce*motion+0.024*air_mix-0.067*settle,1-exp(-delta*15))
		pack.position.y = 0.35+weight
		pack.rotation = Vector3(0.034+0.7*weight,-0.052*wave*motion,-0.057*swing*motion)
	for i in 2:
		var s := i*2.0-1.0
		_leg(i,fposmod(phase+0.5*i,1),stride,travel,sprint,fall,climb)
		_curl(i,(0.11+0.31*motion)*(1-air_mix))
		var step := fposmod(phase+0.5*i,1.0)
		var drive := -cos((step+0.073)*TAU)*motion
		var upper := -0.21-0.21*sprint+drive*(0.48+0.31*sprint)
		var elbow := 0.41+0.79*sprint+0.14*drive
		# Catch, drive, recoil and recovery. Elbow flexion peaks just
		# after the shoulder swings forward. Maintain walking at low speed.
		var run := _swing(step)
		upper = lerpf(upper,run.x,motion*sprint)
		elbow = lerpf(elbow,run.y,motion*sprint)
		var outward := s*(0.148+0.18*stoop+0.098*sprint+settle*0.33)
		upper = lerpf(upper,0.28-s*(1 if lead_foot==0 else -1)*(1.3-1.08*fall)+0.25*sin(PI*fall),air_mix)
		outward = lerpf(outward,s*(0.35+0.68*sin(PI*fall)+0.19*fall),air_mix)
		elbow = lerpf(elbow,0.74-0.33*fall,air_mix)
		# Shoulder blades slide up and forward before the hand plants.
		arms[i].position = Vector3(s*0.204,0.49+0.012*motion*drive+0.028*climb,
			-0.029*drive-0.021*climb)
		arms[i].rotation = Vector3(lerpf(upper,1.45+0.43*s,climb),-s*0.12*sprint,outward)
		forearms[i].rotation = Vector3(lerpf(elbow,0.34,climb),0,-s*0.19*sprint)

	rig.drive()

# Shoulder and elbow angles at eighth-stride intervals, with matching
# tangents either side of the loop. The stance leg has the trailing arm.
const RUN := [Vector2(-1.07,0.94), Vector2(-0.61,1.04), Vector2(0.07,1.26),
	Vector2(0.59,1.48), Vector2(0.45,1.54), Vector2(-0.26,1.31),
	Vector2(-0.95,1.07), Vector2(-1.21,0.89)]

func _swing(t: float) -> Vector2:
	var u := t*RUN.size()
	var i := floori(u)
	return RUN[i].cubic_interpolate(RUN[(i+1)%8],RUN[(i+7)%8],RUN[(i+2)%8],u-i)

func _leg(i: int, t: float, stride: float, travel: float, sprint: float, fall: float, climb: float) -> void:
	# During stance the ankle moves back by the distance travelled in world
	# space. During recovery it folds up behind the knee before swinging through.
	var stance := lerpf(0.52,0.26,sprint)
	var u := clampf((t-stance)/(1-stance),0,1)
	var z := stride*(minf(t,stance)-stance*0.5)
	z += stride*((1-stance)*u-smoothstep(0,1,u))
	var heel := sin(u*PI)*(1.0+0.44*cos(u*PI))
	var roll := -sprint*heel*0.67+0.14*sin(u*TAU)*-1
	var h := 0.089+(0.14+0.24*sprint)*heel*travel
	z = lerpf(0.041 if i else -0.041,z,travel)
	h -= grade*z
	var dy := hips.position.y-h
	var d := clampf(Vector2(dy,z).length(),0.046,0.8719)
	var knee := acos(clampf((d*d-0.434*0.434-0.438*0.438)/(2*0.434*0.438),-1,1))
	var thigh := atan2(-z,dy)+atan2(0.438*sin(knee),0.434+0.438*cos(knee))
	var lead := i==lead_foot
	thigh = lerpf(thigh,1.32-0.76*fall if lead else -0.29+0.67*fall,air_mix)
	knee = lerpf(knee,1.23-0.52*fall if lead else 1.33-0.48*fall,air_mix)
	thigh = lerpf(thigh,1.54 if i==0 else 0.09,climb)
	knee = lerpf(knee,1.76 if i==0 else 0.61,climb)
	thighs[i].rotation = Vector3(thigh,0,(1 if i else -1)*0.075*stoop)
	calves[i].rotation.x = -knee
	boots[i].rotation.x = knee-thigh+lerpf(grade+roll*travel,-0.47+0.36*fall,air_mix)-0.24*climb

func reach_hand(i: int, target: Vector3, strength: float, grasp := true) -> void:
	if grasp:
		_curl(i,lerpf(0.11,1.0,smoothstep(0.36,0.96,strength)))
	# Solve the two bones in shoulder space. The pole keeps the elbows
	# outside the rib cage while the hand stays fixed on a rung or spoke.
	var upper: Node3D = arms[i]
	var lower: Node3D = forearms[i]
	var axis := chest.to_local(target)-upper.position
	var d := clampf(axis.length(),0.04,0.652)
	var direction := axis.normalized()
	var pole := Vector3(1 if i else -1,-1.33,0.71)
	var bend := (pole-direction*direction.dot(pole)).normalized()
	var a := (0.318*0.318-0.335*0.335+d*d)/(2*d)
	var elbow := direction*a+bend*sqrt(maxf(0,0.318*0.318-a*a))
	var b := Basis(Quaternion(Vector3.DOWN,elbow.normalized()))
	var f := Basis(Quaternion(Vector3.DOWN,(direction*d-elbow).normalized()))
	upper.basis = upper.basis.slerp(b,strength)
	lower.basis = lower.basis.slerp(b.inverse()*f,strength)
	rig.drive()
