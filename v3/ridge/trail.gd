extends Node3D
## The dispatch case • Príncipe, 29 May 1919. A standalone approach to the
## campaign's real plate simulation. All traversal checkpoints are transient.
const PASSAGE := preload("crossfade.tscn")
const Coast = preload("coast.gd")
const Climber = preload("climber.gd")
const Hud = preload("hud.gd")
const PadInput := preload("res://v3/campaign/pad_input.gd")
const Score = preload("foley.gd")
const MARKS := [Vector3(0,0,-1),Vector3(0,0,-14.65),Vector3(0,1.65,-30),
	Vector3(0,1.65,-52),Vector3(0,3.45,-64),Vector3(0,3.45,-78),
	Vector3(0,5.15,-84),Vector3(0,5.68,-99)]
const Props = preload("props.gd")
const CRATES := Props.CHEST
const CAMP := Vector3(-1.4,7.25,-110.65)
const PAD := {JOY_BUTTON_A:KEY_SPACE,JOY_BUTTON_X:KEY_E,JOY_BUTTON_Y:KEY_R,JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_B:KEY_TAB,JOY_BUTTON_RIGHT_SHOULDER:KEY_Q}
var coast := Coast.new()
var winch := preload("winch.gd").new()
var breakaway := preload("breakaway.gd").new()
var lever_grip := 0.0
var body := CharacterBody3D.new()
var actor := Climber.new()
var kit := Climber.new()
var cam := Camera3D.new()
var hud := Hud.new()
var audio := Score.new()
var elapsed := 0.0
var checkpoint := 0
var yaw := 0.0
var pitch := -0.22
var shots := preload("cinematography.gd").new()
var grip := 0.0
var stooping := 0.0
var climb_anchor := Vector3.ZERO
var distance := 0.0
var grace := 0.0
var jump_time := 0.0
var tap := false
var pause := false
var pad := false
var controller: PadInput
var returning := false
var line := ""
var speak := 0.0
var reached := {}
var stepping := 0.0
var from_edge := Vector3.ZERO
var to_edge := Vector3.ZERO
var flood := 0.0
var spring := false
var wet := false
var fastened := false
var bridge := 0
var gate := 1.0
var drum := 0.0
var crumble := -1.0
var falls := 0
var fade := 0.0
var help := false
var kit_path: Array[Vector3] = []
var kit_climb := 0.0
var kit_lane := Vector3.ZERO
var leaving := false
var rig_time := 0.0
var aligning := false
var aligned := false
var offset := Vector2(-0.23,0.19)
var spot := Node3D.new()
var target := Node3D.new()
var promised := false
var last_tooth := -2.0
var ambient := true
var reduced := false

func _ready() -> void:
	controller = PadInput.new(self, hud, _set_paused.bind(true))
	get_window().title = "愛丁頓觀測隊　／　山雨之後"
	coast.build(self)
	winch.build(coast.capstan,coast.materials)
	breakaway.build(self,coast.materials)
	add_child(body)
	body.floor_snap_length = 0.33
	body.floor_max_angle = 0.81
	body.floor_constant_speed = true
	body.collision_layer = 2
	body.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	body.platform_floor_layers = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.275
	capsule.height = 1.79
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	body.add_child(actor)
	actor.dress(false)
	add_child(kit)
	kit.dress(true)
	add_child(cam)
	cam.current = true
	cam.near = 0.055
	cam.far = 440
	cam.fov = 53
	shots.setup(cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.run = self
	add_child(audio)
	audio.set_mood("principe_prep")
	audio._crossfade_music("departure_promise.ogg",-17,false,2)
	GameSettings.load_settings()
	reduced = GameSettings.reduced_motion
	coast.sight(target,spot)
	reset_position()
	if "--package-smoke" in OS.get_cmdline_user_args():
		print("PACKAGE_SMOKE ridge: trail, kit, camp")
		_return.call_deferred(false)
	say("基特　　別停！把片箱背緊，我在橋那頭接你。",5.5)

func reset_position() -> void:
	line = ""
	speak = 0
	if leaving:
		audio.set_mood("principe_prep")
		ambient = true
	leaving = false
	rig_time = 0
	cam.fov = 53
	aligning = false
	aligned = false
	target.hide()
	actor.pack.show()
	actor.show()
	offset = Vector2(-0.23,0.19)
	body.position = MARKS[checkpoint]+Vector3.UP*0.056
	body.velocity = Vector3.ZERO
	actor.rotation.y = 0
	distance = -body.position.z
	_ridge_sound()
	coast.daylight(distance)
	kit.position = Vector3(0.58,0,-10.94) if checkpoint==0 else body.position+Vector3(0.66,-0.056,0.68)
	kit.rotation.y = PI if checkpoint==0 else 0.0
	kit_path.clear()
	kit_climb = 0.0
	yaw = 0
	pitch = -0.22
	shots.reset(body.position.y)
	actor.reset_motion()
	kit.reset_motion()
	grip = 0
	stooping = 0
	stepping = 0
	grace = 0
	jump_time = 0
	tap = false
	crumble = -1.0
	breakaway.sample(crumble,reduced)
	last_tooth = -2.0
	winch.sample(elapsed-last_tooth,bridge==3)
	lever_grip = 0
	for i in coast.deck.size():
		coast.deck[i].show()
		coast.deck[i].position.y = 5.15
		coast.deck[i].rotation.x = 0
	_camera(0.0)

func say(message: String, seconds := 3.6) -> void:
	line = message
	speak = seconds

func _input(event: InputEvent) -> void:
	if returning: return
	controller.track(event)
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not pause:
		shots.look_input()
		yaw -= event.relative.x*0.004
		pitch = clampf(pitch-event.relative.y*0.003,-0.88,0.36)
		return
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode
	elif event is InputEventJoypadButton and event.pressed:
		key = PAD.get(event.button_index,KEY_NONE)
	else: return
	if key == KEY_ESCAPE:
		_set_paused(not pause)
	elif pause:
		if key == KEY_TAB: _return(false)
		if key == KEY_R:
			reset_position()
			pause = false
	elif aligning and aligned and (key == KEY_E or key == KEY_ENTER or key == KEY_SPACE):
		promised = key != KEY_SPACE
		if promised:
			actor.portrait.speak(actor.Portrait.PROMISE)
			kit.portrait.speak(kit.Portrait.REPLY)
		else:
			kit.portrait.speak(kit.Portrait.DECLINE)
		aligning = false
		target.hide()
		leaving = true
		rig_time = 0
		audio.set_mood("totality_hush")
		say("「聽到三下就過來。」「我會一直聽著。」" if promised else "基特　　先拍星。我也想知道它們會不會動。",3)
	elif key == KEY_SPACE: jump_time = 0.18
	elif key == KEY_E or key == KEY_ENTER: tap = true
	elif key == KEY_R and not leaving: reset_position()
	elif key == KEY_Q:
		yaw = 0.0
		pitch = -0.22
	hud.queue_redraw()

func _set_paused(value: bool) -> void:
	pause = value
	jump_time = 0
	tap = false
	help = false
	hud.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not returning:
		_set_paused(true)

func _axis(negative: Key, positive: Key) -> float:
	return float(Input.is_key_pressed(positive))-float(Input.is_key_pressed(negative))

func _physics_process(delta: float) -> void:
	if returning or pause: return
	var stick := Input.get_vector(&"v3_adjust_left",&"v3_adjust_right",&"ui_up",&"ui_down")
	var walk := Vector2(_axis(KEY_A,KEY_D)+_axis(KEY_LEFT,KEY_RIGHT),_axis(KEY_W,KEY_S)+_axis(KEY_UP,KEY_DOWN))
	if walk.is_zero_approx(): walk = stick
	var turn := Vector2(_axis(KEY_L,KEY_J),_axis(KEY_K,KEY_I))
	if Input.get_connected_joypads().size():
		var device: int = Input.get_connected_joypads()[0]
		var thumb := Vector2(Input.get_joy_axis(device,JOY_AXIS_LEFT_X),Input.get_joy_axis(device,JOY_AXIS_LEFT_Y))
		if thumb.length()>0.17:
			walk = thumb
			controller.use(device)
		var view := Vector2(Input.get_joy_axis(device,JOY_AXIS_RIGHT_X),Input.get_joy_axis(device,JOY_AXIS_RIGHT_Y))
		if view.length()>0.2:
			turn = -view
			controller.use(device)
		help = Input.is_joy_button_pressed(device,JOY_BUTTON_LEFT_SHOULDER)
	else: help = false
	help = help or Input.is_key_pressed(KEY_SHIFT)
	if not turn.is_zero_approx(): shots.look_input()
	yaw += turn.x*delta*2.2
	pitch = clampf(pitch+turn.y*delta*1.55,-0.88,0.36)
	move(walk.limit_length(),delta)
	tap = false
	hud.queue_redraw()

func move(input: Vector2, dt: float) -> void:
	elapsed += dt
	speak = maxf(0,speak-dt)
	fade = maxf(0,fade-dt*2.7)
	_weather(dt)
	if leaving:
		actor.show()
		rig_time += dt
		var answer := smoothstep(0.36,1.15,rig_time)
		var nod := sin(PI*smoothstep(0.93,1.64,rig_time))
		actor.expression = Vector4(0,0.13,0.45*answer,0) if promised else Vector4(0.09,0.39,0,0.44)
		kit.expression = Vector4(0.52*(1-answer),0,0.92*answer,0) if promised else Vector4(0.22,0.29,0,0.88)
		actor.look = Vector2(-0.34,-0.064-0.11*sin(rig_time*5.8)*exp(-rig_time))
		kit.look = Vector2(0.48 if promised else 0.42-0.34*answer,
			0.087-0.17*nod if promised else 0.065-0.27*sin(PI*smoothstep(0,2.3,rig_time)))
		_exchange_glance(0.0 if promised else smoothstep(0.21,0.74,rig_time))
		actor.pose(dt,0,false,0,0)
		kit.pose(dt,0,false,0,0)
		if promised:
			actor.signal_three(rig_time)
			kit.signal_three(rig_time-1.03)
		_camera(dt)
		if rig_time>=2.8: _return(true)
		return
	if aligning:
		_sight(input,dt)
		return
	if stepping>0:
		stepping = maxf(0,stepping-dt*1.06)
		var t := 1-stepping
		var reach := _plant(t)
		body.position = _climb_position(t)
		distance = -body.position.z
		actor.vertical = 0
		actor.pose(dt,0,false,reach,0)
		_mantle(actor,t,climb_anchor)
		_companion(dt)
		_camera(dt)
		return
	var floor_now := body.is_on_floor()
	if floor_now: grace=0.125
	else: grace=maxf(0,grace-dt)
	if tap: _action()
	if stepping>0 or leaving or aligning: return
	var dir := Vector3(input.x,0,input.y).rotated(Vector3.UP,yaw)
	var speed := 1.58 if help else 4.8
	var wish := dir*speed
	var force := dt*(29.0 if floor_now else 9.0)
	body.velocity.x = move_toward(body.velocity.x,wish.x,force)
	body.velocity.z = move_toward(body.velocity.z,wish.z,force)
	if in_rapid() and not help and floor_now:
		body.velocity.x -= 58*dt*flood
		if flood>0.7 and not wet:
			wet = true
			say("基特　　片匣進水了！到營地前，我們得想辦法。")
	if jump_time>0 and grace>0:
		body.velocity.y = 6.48
		jump_time = 0
		grace = 0
		if dir.length()>0.3 and not help:
			body.velocity.x = dir.x*4.88
			body.velocity.z = dir.z*4.88
		audio.play_sfx("slosh",-16,1.34)
	else:
		body.velocity.y -= 18.4*dt
	jump_time = maxf(0,jump_time-dt)
	var heading := actor.rotation.y
	if dir.length()>0.1:
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-dir.x,-dir.z),minf(1.0,dt*14))
	var before := body.position
	body.move_and_slide()
	distance = -body.position.z
	if not floor_now and body.is_on_floor() and actor.vertical< -2.0:
		shots.shake = minf(1.0,-actor.vertical/5.6)
		audio.play_sfx("plate_slide",-15,0.67)
	if distance>9.86 and distance<10.55 and body.position.y<0.0 and body.position.y> -1.12 and absf(body.position.x)<1.03 and body.velocity.y<0:
		_climb(11.0,0.0)
		say("基特　　抓到你了！別鬆手。")
	# Keep the catch plane below the lower road and its ramp on the way back.
	var catch_y := maxf(MARKS[checkpoint].y-2.8,-2.0)
	if distance<63:
		var road_y := 0.0 if distance<21 else 1.65+1.8*clampf((distance-56)/7,0,1)
		catch_y = minf(catch_y,road_y-0.1)
	if body.position.y<catch_y:
		falls += 1
		fade = 1
		reset_position()
		say("基特　　聽我的，別急。踩到斷口再跳。" if checkpoint<3 else "基特　　我替你接住了箱子。再來。")
		return
	if body.is_on_floor():
		for i in range(checkpoint+1,MARKS.size()):
			if distance >= -MARKS[i].z and body.position.y>=MARKS[i].y-0.18:
				checkpoint = i
		if distance>=88 and distance<97 and crumble<0:
			crumble = 0
			audio.play_sfx("split",-8,1.31)
			say("基特　　木板在裂！跑到底，別回頭！",2.4)
	var rate := Vector2(body.position.x-before.x,body.position.z-before.z).length()/dt
	actor.vertical = body.velocity.y
	actor.turn = lerpf(actor.turn,wrapf(actor.rotation.y-heading,-PI,PI)/maxf(dt*6.0,0.01),1-exp(-dt*11))
	var slope := 0.0
	if body.is_on_floor():
		var floor_normal := body.get_floor_normal()
		slope = atan2(floor_normal.dot(actor.basis.z),floor_normal.y)
	actor.grade = lerpf(actor.grade,slope,1-exp(-dt*13))
	stooping = maxf(0,stooping-dt*1.85)
	var stoop := sin(PI*stooping)
	var wheel := coast.capstan.position
	var hold := near_wheel() and bridge<3 and rate<0.4 and body.is_on_floor() and absf(wheel.x-body.position.x)<0.68 and absf(wheel.z+0.51-body.position.z)<0.84
	grip = move_toward(grip,float(hold),dt*4.0)
	if hold:
		var dock := Vector3(wheel.x,body.position.y,wheel.z+0.51)
		body.position = body.position.move_toward(dock,dt*2.4)
		actor.rotation.y = lerp_angle(actor.rotation.y,0,1-exp(-dt*11))
	var flinch := smoothstep(0.0,0.07,crumble)*(1.0-smoothstep(0.1,0.42,crumble))
	var glance := smoothstep(0.04,0.24,crumble)*(1.0-smoothstep(0.34,0.76,crumble))
	var strain := winch.pressure*grip
	actor.expression = Vector4(0.57*glance,0.52*strain,0,0.23*flinch)
	actor.look = Vector2(0.03+0.56*glance-0.25*strain,-grip*0.31-stoop*0.29-0.32*glance)
	var brace := maxf(0.45*grip+0.36*strain,0.54*flinch)
	actor.pose(dt,rate,not body.is_on_floor(),stoop,1.0 if help else brace)
	if grip>0:
		var angle: float = coast.capstan.get_node("Wheel").rotation.z
		for i in 2:
			var a := (0.75 if i else PI-0.75)+0.44*sin(angle+0.7*i)
			actor.reach_hand(i,wheel+Vector3(0.57*cos(a),0.57*sin(a),0.057),grip,true,Vector3(cos(a),sin(a),0))
	if stoop>0:
		actor.reach_hand(1,Props.SPRING+Vector3.UP*0.085,stoop)
	if actor.footfall:
		audio.play_sfx("dialogue_next",-13,0.8 if distance>87 else 0.55)
	_companion(dt)
	_camera(dt)
	_story()

func in_rapid() -> bool:
	return distance>40.25 and distance<43.75 and body.position.x<0

func near_lip() -> int:
	for d: int in [21,82]:
		if distance>=d-1.42 and distance<d and absf(body.position.x)<1.85:
			return d
	return 0

func _climb(edge: float, y: float) -> void:
	stepping = 1
	from_edge = body.position
	climb_anchor = Vector3(from_edge.x,y-0.143,-edge+0.135)
	to_edge = Vector3(from_edge.x,y+0.035,-edge-0.54)
	if edge>11:
		kit_path.clear()
		kit_lane = Vector3.RIGHT*(-0.68 if from_edge.x>0 else 0.68)
		kit_climb = 1.0
	body.velocity = Vector3.ZERO
	actor.rotation.y = 0
	audio.play_sfx("plate_slide",-9,0.78)

func near_wheel() -> bool:
	return body.position.distance_to(coast.capstan.position)<2.46

func _action() -> void:
	var lip := near_lip()
	if lip and body.is_on_floor():
		_climb(lip,1.65 if lip==21 else 5.15)
	elif not spring and body.position.distance_to(CRATES)<1.94:
		spring = true
		stooping = 1.0
		coast.cache.hide()
		audio.play_sfx("brass_tick")
		say("基特　　是備用發條！追蹤鏡能多撐一次陣風。")
	elif near_wheel() and bridge<3 and body.is_on_floor():
		if elapsed-last_tooth<0.46:
			return
		if absf(drum)<0.37:
			last_tooth = elapsed
			bridge+=1
			audio.play_sfx("plate_slide",-12,0.81)
			if bridge==3: say("基特　　掛住了！這次我走你後頭。")
		else:
			audio.play_sfx("gear_slip")
			say("基特　　等指針回到銅箍裡，我才接得住。",1.4)
	elif body.position.distance_to(CAMP)<2.9 and body.is_on_floor():
		if wet and not fastened:
			fastened = true
			say("基特　　用這條乾繩拉片匣。換片會多花一秒。",3)
			return
		aligning = true
		body.velocity = Vector3.ZERO
		target.show()
		actor.pack.hide()
		body.position = Vector3(-1.35,7.25,-110.22)
		actor.rotation.y = -1.13
		actor.reset_motion()
		kit.reset_motion()
		kit.visible = true
		kit.position = Vector3(-0.34,7.25,-110.19)
		kit.rotation.y = 0.97
		say("基特　　雨把反射鏡打歪了。看白紙上的光斑！",4)
		audio.play_sfx("plate_slide")
		_sight(Vector2.ZERO,0)

func _exchange_glance(avert: float) -> void:
	var eye := Vector3(0,0.094,-0.09)
	actor.eye_target = kit.head.to_global(eye)
	kit.eye_target = actor.head.to_global(eye).lerp(CAMP+Vector3.UP*0.88,avert)

func _sight(input: Vector2,dt: float) -> void:
	var question: float = kit.portrait.speech_time
	if aligned: _exchange_glance(0)
	kit.expression = Vector4(0.55+0.37*sin(PI*smoothstep(0.1,2.4,question)),0,0,0.27) if aligned else Vector4.ZERO
	kit.look = Vector2(0.32 if aligned else 0.0,0.09+0.055*sin(question*3.7)*exp(-question*0.72) if aligned else -0.14)
	kit.pose(dt,0,false,0,0)
	actor.pose(dt,0,false,0,0)
	shots.observe(cam,self,dt)
	if aligned: return
	offset += input*dt*(0.102 if help else 0.35)
	offset = offset.clamp(Vector2(-0.414,-0.3),Vector2(0.414,0.3))
	spot.position = Vector3(offset.x,-offset.y,0.021)
	if tap and dt>0:
		if offset.length()<=0.048:
			aligned = true
			kit.portrait.speak(kit.Portrait.QUESTION)
			audio.play_sfx("settle")
			say("基特　　等天全黑了，能不能借我看六秒？",300)
		else:
			audio.play_sfx("brass_tick",-11)
			say("基特　　還差一點。讓亮點落在銅環裡。",2)

func _weather(dt: float) -> void:
	flood = smoothstep(0.15,0.79,sin(elapsed*1.34))
	coast.rapids.animate(elapsed,flood,reduced)
	coast.materials.river.set_shader_parameter("seconds",elapsed)
	if not reduced:
		coast.materials.leaf.set_shader_parameter("seconds",elapsed)
	drum = sin(elapsed*(2.0+0.12*bridge))
	gate = move_toward(gate,1.0-bridge/3.0,dt*0.51)
	coast.swing.rotation.x = 1.43*gate
	coast.capstan.get_node("Wheel").rotation.z = -TAU*(1-gate)+drum*0.35
	var age := elapsed-last_tooth
	winch.sample(age,bridge==3)
	if age>=0.083 and age-dt<0.083:
		audio.play_sfx("pawl",-3 if bridge==3 else -5,0.86+0.063*bridge)
	if crumble>=0:
		crumble += dt
		breakaway.sample(crumble,reduced)
		for i in coast.deck.size():
			var t := maxf(0,crumble-breakaway.release_time(i))
			if t>0 and t<=dt and distance<101:
				audio.play_sfx("split",-6.0-0.84*i,0.79+0.077*((i*5)%7))
			# The split halves take over visually. The original collision
			# continues its fall so the crossing keeps its input timing.
			coast.deck[i].visible = t<0.024
			coast.deck[i].position.y = 5.15-minf(12,5*t*t)
			coast.deck[i].rotation.x = minf(1.35,t*t)
	_ridge_sound()
	coast.daylight(distance)

func _ridge_sound() -> void:
	if ambient and distance>82:
		ambient = false
		audio._fade_bed("birds",-72.0,3.5)
		audio._fade_bed("insects",-42.0,4.2)
		audio._crossfade_music("",-80,false,3)

func _climb_position(t: float) -> Vector3:
	var foot := climb_anchor.z+0.43
	var z := lerpf(lerpf(from_edge.z,foot,smoothstep(0,0.21,t)),to_edge.z,smoothstep(0.46,0.98,t))
	return Vector3(from_edge.x,lerpf(from_edge.y,to_edge.y,smoothstep(0.17,0.87,t)),z)

func _plant(t: float) -> float:
	return smoothstep(0,0.2,t)*(1-smoothstep(0.51,0.86,t))

func _mantle(who, t: float, anchor: Vector3) -> void:
	# The left knee leads. Keep the right hand loaded during the transfer,
	# then release the fingers before the arm swings back to running.
	for i in 2:
		var time := t-0.047*i
		var contact := smoothstep(0.0,0.2,time)*(1-smoothstep(0.41,0.72,time))
		who.reach_hand(i,anchor+Vector3(-0.238+0.476*i,0,0),contact,true,Vector3.FORWARD)

func _companion(dt: float) -> void:
	kit.eye_target = Vector3.ZERO
	kit.expression = Vector4.ZERO
	if checkpoint==0 and distance<12.3:
		var catch := smoothstep(6.3,9.7,distance)*(1.0-smoothstep(10.2,11.64,distance))
		kit.eye_target = actor.head.global_position
		kit.look = Vector2(-0.13,-0.12*catch+0.28*actor.air_mix)
		kit.expression = Vector4(0.48*catch,0.17,0,0)
		kit.pose(dt,0,false,0,0.21+0.53*catch)
		# Facing back down the trail, Kit's right shoulder is on the gap side.
		var support := kit.position+Vector3(-0.38,1.19+0.18*actor.air_mix,0.65)
		kit.reach_hand(1,support,0.35+0.65*catch,false)
		return
	var dest := kit.position
	var tend := distance>61.8 and distance<68.1 and (bridge<3 or elapsed-last_tooth<0.36)
	if tend:
		kit_path.clear()
		dest = winch.STANCE
	elif kit_climb>0:
		# Approach a separate section of the rung. A time-based pull-up must
		# finish even if the player stops just beyond the lip.
		dest = from_edge+kit_lane
		if kit_climb<1 or (stepping<0.32 and kit.position.distance_to(dest)<0.025):
			kit_climb = maxf(0,kit_climb-dt*1.21)
			var t := 1.0-kit_climb
			kit.position = _climb_position(t)+kit_lane
			kit.rotation.y = lerp_angle(kit.rotation.y,0,dt*16)
			kit.vertical = 0
			kit.pose(dt,0,false,_plant(t),0)
			_mantle(kit,t,climb_anchor+kit_lane)
			if kit_climb==0: kit_path.append(kit.position)
			return
	else:
		# Interpolate along the last metres of trail instead of alternating
		# between chasing a sample and standing still.
		if kit_path.is_empty() or kit_path[-1].distance_to(body.position)>0.025:
			kit_path.append(body.position)
		var remaining := 1.73
		var last := body.position
		for i in range(kit_path.size()-1,-1,-1):
			var next := kit_path[i]
			var span := last.distance_to(next)
			if span>=remaining:
				dest = last.move_toward(next,remaining)
				for j in i: kit_path.pop_front()
				break
			remaining -= span
			last = next
	var old := kit.position
	kit.position = old.move_toward(dest,dt*6.35)
	if tend:
		# Follow the ramp before cutting across the flat winch platform.
		kit.position.y = 1.65+1.8*clampf((-kit.position.z-56.0)/7.0,0,1)
	var step := kit.position-old
	var speed := Vector2(step.x,step.z).length()/dt
	var stationed := tend and kit.position.distance_to(winch.STANCE)<0.24
	if stationed:
		kit.rotation.y = lerp_angle(kit.rotation.y,PI*0.5,1.0-exp(-dt*15))
	elif speed>0.06:
		kit.rotation.y = lerp_angle(kit.rotation.y,atan2(-step.x,-step.z),minf(dt*12,1))
	else:
		kit.rotation.y = lerp_angle(kit.rotation.y,atan2(kit.position.x-body.position.x,kit.position.z-body.position.z),dt*4)
	kit.vertical = step.y/dt
	lever_grip = move_toward(lever_grip,float(stationed),dt*4.6)
	var effort := lever_grip*winch.pressure
	var relief := lever_grip*smoothstep(0.07,0.3,elapsed-last_tooth) if bridge==3 else 0.0
	var startle := smoothstep(0.05,0.19,crumble)*(1.0-smoothstep(0.28,0.64,crumble))
	kit.look = Vector2(-0.38*relief,-0.42*lever_grip-0.22*effort+0.46*relief-0.41*startle)
	kit.expression = Vector4(0.6*startle,0.29*lever_grip+0.54*effort,0.93*relief,0)
	if lever_grip>0:
		kit.eye_target = winch.palm().lerp(actor.head.global_position,relief)
	kit.pose(dt,speed,absf(kit.vertical)>2.4,0,0.32*lever_grip+0.52*effort+0.52*startle)
	if lever_grip>0:
		kit.reach_hand(1,winch.palm(),smoothstep(0,1,lever_grip),true,Vector3.LEFT,Vector3.DOWN)

func _camera(dt: float) -> void:
	shots.follow(self,dt)

func _story() -> void:
	for event in [[12,"基特　　還聽得見玻璃響。好，四張都在。"],[27,"基特　　左邊等水退。發條掉在右邊的斷階上了。"],[52,"基特　　還記得劍橋那扇窗嗎？當時我以為，走不到這裡。"],[61,"基特　　你轉絞盤，我來卡棘爪。聽聲音，要三下。"],[79,"基特　　鳥聲快聽不見了。太陽要被吃掉了。"],[101,"基特　　看，棚子還在！把箱子放在鏡架旁。"]]:
		if distance>event[0] and not reached.has(event[0]):
			reached[event[0]] = true
			say(event[1])

func _return(observe: bool) -> void:
	returning = true
	if observe:
		get_tree().set_meta("ridge_arrival",{"island_kit":"rack","cargo":"spring" if spring else "hood","wet_case":wet,"dry_line":fastened,"kit_word":0 if promised else 1})
	_leave.call_deferred()

func _leave() -> void:
	var tree := get_tree()
	if controller.device != null: tree.set_meta("ridge_input",controller.device)
	# Transfer only the immutable samples, never a player or the old scene.
	tree.set_meta("ridge_samples",{"rain":audio._rain_player.stream,"foley":audio._foley_bank})
	var err := tree.change_scene_to_packed(PASSAGE)
	if err == OK: return
	tree.remove_meta("ridge_samples")
	if tree.has_meta("ridge_arrival"): tree.remove_meta("ridge_arrival")
	returning = false
	if leaving:
		leaving = false
		aligning = true
		aligned = true
		say("無法前往觀測棚，請再選一次。")
