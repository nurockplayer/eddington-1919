extends RefCounted
## The camera follows the character's physical travel, so it also works when
## stopping, backtracking or approaching a shot from the opposite direction.
var height := 0.0
var pursuit := 0.0
var focus := 0.0
var shake := 0.0
var manual := 0.0
var closeup_time := 0.0
var lens := CameraAttributesPractical.new()
var framing := 0.0
## 0..1 while airborne over the first gap; eased so take-off and landing never pop.
var hang := 0.0
## 0..1 as the collapse front closes on the runner; eased, sampled from crumble.
var chase := 0.0
## Last crumble seen, to fire one soft jolt per panel release. -1 = intact.
var crack := -1.0

func setup(cam: Camera3D) -> void:
	cam.attributes = lens
	lens.dof_blur_far_transition = 7.0
	lens.dof_blur_amount = 0.044

func reset(y: float) -> void:
	height = y
	pursuit = 0
	focus = 0
	shake = 0
	manual = 0
	closeup_time = 0
	framing = 0
	hang = 0
	chase = 0
	crack = -1.0
	lens.dof_blur_far_enabled = false

func look_input() -> void:
	manual = 1.0

func observe(c: Camera3D, r, dt: float) -> void:
	if r.aligned and not r.reduced:
		# Look past the focussing screen to the speaker. This is an optical
		# reverse shot. Neither the player nor the camera must cross the rig.
		closeup_time = minf(1.0,closeup_time+dt*0.75)
		r.target.hide()
		r.actor.show()
		var face: Vector3 = r.kit.head.global_position+Vector3.UP*0.093
		c.position = Vector3(-1.17,8.79,-111.34).lerp(Vector3(-1.12,8.8,-111.19),smoothstep(0,1,closeup_time))
		c.look_at(face+Vector3(-0.115,-0.054,0.088))
		c.fov = 29.5
		lens.dof_blur_amount = 0.077
		lens.dof_blur_far_distance = c.position.distance_to(face)+0.23
		lens.dof_blur_far_transition = 1.65
		lens.dof_blur_far_enabled = true
	else:
		var aiming: Vector3 = r.target.position
		c.position = aiming+Vector3(0.13,0.07,1.58)
		c.look_at(aiming)
		c.fov = 43.0
		r.actor.hide()
		lens.dof_blur_far_enabled = false
	r.coast.stage.get_node("DistantBay").position = c.position

func follow(r,dt: float) -> void:
	var cam: Camera3D = r.cam
	var body: CharacterBody3D = r.body
	var d: float = r.distance
	var aim := Basis(Vector3.UP,r.yaw)*Basis(Vector3.RIGHT,r.pitch)
	var speed := Vector2(body.velocity.x,body.velocity.z).length()
	var damping := 1.0-exp(-dt*6.0)
	pursuit = lerpf(pursuit,smoothstep(1.5,4.8,speed),damping)
	height = lerpf(height,body.position.y,1.0-exp(-dt*9.0))
	manual = maxf(0,manual-dt)
	var guidance := (1-smoothstep(0.025,0.4,absf(wrapf(r.yaw,-PI,PI))))*(1-smoothstep(0.02,0.26,absf(r.pitch+0.22)))
	if r.reduced: guidance = 0
	var target: float = guidance*(1-smoothstep(0.0,0.56,manual))
	framing = move_toward(framing,target,dt*4.3) if dt else target
	var pivot := Vector3(body.position.x,height+1.22,body.position.z)
	var dest := pivot+aim.z*(3.48+0.39*pursuit)+aim.x*0.73+Vector3.UP*0.12
	var lens_angle := 49.0+5.5*pursuit
	var direction := aim
	var blur := 0.0
	var opening := (1-smoothstep(0.3,3.4,r.elapsed))*(1-smoothstep(1.0,4.7,d))
	var span := smoothstep(4.1,8.1,d)*(1-smoothstep(10.2,14.3,d))
	var climb := 0.0
	for edge in [21.0,82.0]:
		climb = maxf(climb,smoothstep(edge-2.9,edge-0.5,d)*(1.0-smoothstep(edge+0.14,edge+2.9,d)))
	var cache := smoothstep(35,40.75,d)*(1-smoothstep(42.5,46,d))*smoothstep(1.8,3.0,body.position.x)
	var crane := smoothstep(61.0,65.0,d)*(1-smoothstep(66.0,68.2,d))
	var crossing := smoothstep(86.6,91.7,d)*(1-smoothstep(96.3,101.4,d))
	var settle := 1.0-exp(-dt*3.2) if dt else 1.0
	hang = lerpf(hang,0.0 if body.is_on_floor() else span,settle)
	chase = lerpf(chase,_closing(r,body.position.z),settle)
	_jolt(r,body.position.z)
	var blend := 0.0
	var eye := pivot
	var interest := pivot
	var focal := lens_angle
	if opening>0:
		blend = opening
		eye += Vector3(0.84,0.23,2.63)
		interest += Vector3(0.39,0.015,-0.58)
		focal = 41
		blur = 0.34
	elif span>0:
		blend = span
		# Swing broadside as the far lip rises into the frame. Travel, not
		# an animation timer, takes us back over the shoulder on landing.
		var vault := smoothstep(6.7,11.8,d)
		eye += Vector3(-3.65,0.97,3.67).lerp(Vector3(-4.27,-0.16,1.38),vault)
		# In the air, rise and ease back a little so the far lip and the drop
		# share the frame; the landing spot stays readable ahead of the runner.
		eye += Vector3(-0.32,0.42,0.38)*hang
		interest += Vector3(0,-0.41-0.22*hang,-1.35+1.22*vault-0.35*hang)
		focal = 48+3.0*sin(vault*PI)+2.4*hang
	elif climb>0:
		blend = climb
		eye += Vector3(-3.4,0.59,2.42)
		interest += Vector3(0,0.03,-0.56)
		focal = 46
	elif cache>0:
		blend = cache
		eye += Vector3(1.22,1.12,2.97)
		interest = pivot.lerp(r.CRATES+Vector3.UP*0.39,0.49)
		focal = 47.0
	elif crane>0:
		blend = crane
		# Hold the operator, pawl and Kit on the same side of the axis.
		var lock_in := smoothstep(0.0,1.0,r.lever_grip)
		var drop := smoothstep(0.0,1.0,1.0-r.gate)
		eye += Vector3(1.92-0.66*drop,0.72-0.32*drop,2.63-0.31*lock_in)
		interest = pivot.lerp(r.coast.capstan.position+Vector3(0.51,0.15,0),0.79)
		focal = 42-2.2*lock_in
		blur = 0.65
	elif crossing>0:
		blend = crossing
		var run := smoothstep(88.4,97.2,d)
		eye += Vector3(-5.68,1.26,3.38).lerp(Vector3(-7.96,0.68,-0.62),run)
		# Broadside tracking shot. While the hole is far behind, lead the
		# runner so the remaining deck reads; as it closes, ease back and wider
		# so the falling panels and the runner share the frame.
		eye += Vector3(-0.55,0.3,0.95)*chase
		var behind := lerpf(-0.35,0.56+1.22*run,0.45+0.55*chase)
		interest += Vector3(0,-0.64-0.49*run,behind)
		focal = 52+3*run+4*chase
	if blend>0:
		var amount := framing*blend
		# Interpolate both ends of the sightline together. Interpolating only
		# the angles causes a large framing error halfway through a dolly.
		dest = dest.lerp(eye,amount)
		var forward := (pivot+aim.x*0.73+Vector3.UP*0.12).lerp(interest,amount)
		direction = Basis.looking_at(forward-dest)
		lens_angle = lerpf(lens_angle,focal,amount)
	if r.reduced:
		lens_angle = 52.0
		dest = pivot+aim.z*3.87+aim.x*0.73
		direction = aim
	var hit := body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pivot,dest,1))
	if not hit.is_empty():
		dest = hit.position+hit.normal*0.19
		var correction := 1.0-smoothstep(0.6,2.6,dest.distance_to(pivot))
		if pivot.distance_to(dest)>0.04:
			direction = direction.slerp(Basis.looking_at(pivot-dest),correction)
	shake = move_toward(shake,0,dt*3.8)
	if not r.reduced:
		var step: float = r.actor.phase*TAU
		var pulse := sin(PI*shake)*shake
		dest.y += 0.013*pursuit*sin(2*step)-0.13*pulse
		direction *= Basis(Vector3.BACK,0.0065*cos(step)*pursuit+0.011*pulse)
	if r.leaving:
		# Return across the same axis as Kit's close-up and hold both faces.
		var t := smoothstep(0,2.48,r.rig_time) if not r.reduced else 1.0
		dest = Vector3(-0.91,8.85,-111.47).lerp(Vector3(-0.94,8.95,-111.585),t)
		direction = Basis.looking_at(Vector3(-0.85,8.675,-110.28)-dest)
		var aspect := cam.get_viewport().get_visible_rect().size.aspect()
		# Keep both actors in the frame in narrower window layouts.
		lens_angle = lerpf(45,49,t)+clampf((1.48-aspect)*30,0,16)
		blur = 0.8 if not r.reduced else 0.0
	cam.position = dest
	cam.basis = direction
	cam.fov = lens_angle
	focus = lerpf(focus,blur*(1 if r.leaving else blend*framing),damping) if dt else blur*framing
	lens.dof_blur_far_enabled = focus>0.05 and not r.reduced
	lens.dof_blur_amount = 0.054*focus
	lens.dof_blur_far_transition = 5.0
	lens.dof_blur_far_distance = dest.distance_to(pivot)+1.05
	if r.leaving and not r.reduced:
		var far_face := maxf(dest.distance_to(r.actor.head.global_position),dest.distance_to(r.kit.head.global_position))
		lens.dof_blur_far_distance = far_face+0.24
		lens.dof_blur_far_transition = 2.0
	r.coast.stage.get_node("DistantBay").position = dest
	var clearance := 1.24 if crane*framing>0.45 else 2.94
	r.kit.visible = r.leaving or r.kit.position.distance_to(dest)>clearance

## How close the collapse front is behind the runner, 0 (none) to 1 (at heel).
## Panel i spans z in [-89-i, -88-i]; released panels open the hole.
func _closing(r, z: float) -> float:
	if r.crumble<0: return 0.0
	var opened := 0
	for i in r.coast.deck.size():
		if r.crumble>=r.breakaway.release_time(i): opened = i+1
	if opened==0: return 0.0
	var gap: float = (-88.0-opened)-z
	return 1.0-smoothstep(0.8,4.2,gap) if gap>-1.0 else 0.0

## One soft jolt per panel that lets go near the runner. Pure camera feel:
## never moves the body and is skipped under reduced motion.
func _jolt(r, z: float) -> void:
	if r.crumble<0 or r.reduced or framing<0.5:
		crack = r.crumble
		return
	if crack>=0:
		for i in r.coast.deck.size():
			var at: float = r.breakaway.release_time(i)
			if at>crack and at<=r.crumble:
				var near := 1.0-smoothstep(1.2,6.0,absf(z-(-88.5-i)))
				shake = maxf(shake,0.3*near)
	crack = r.crumble
