extends "geometry.gd"
## North is -Z. Route distances are measured from the first survey peg.
var stage: Node3D
var ground := StaticBody3D.new()
var swing := AnimatableBody3D.new()
var deck := []
var cache: MeshInstance3D
var props := preload("props.gd").new()
var capstan := Node3D.new()
var forest := preload("rainforest.gd").new()
var rapids := preload("rapids.gd").new()
var bay: StandardMaterial3D
var light := DirectionalLight3D.new()
var env := Environment.new()
var sea_fill := DirectionalLight3D.new()
var tent_key := OmniLight3D.new()
var sky_rim := OmniLight3D.new()

func build(root: Node3D) -> void:
	stage = root
	stage.add_child(ground)
	var noise := FastNoiseLite.new()
	noise.seed = 529
	noise.frequency = 0.023
	noise.fractal_octaves = 5
	var grain := noise.get_seamless_image(384,384)
	grain.generate_mipmaps()
	var weather := ImageTexture.create_from_image(grain)
	var stone := ShaderMaterial.new()
	stone.shader = preload("basalt.gdshader")
	stone.set_shader_parameter("stone",preload("basalt.png"))
	stone.set_shader_parameter("weather",weather)
	materials.rock = stone
	mat("bark","b5b997",0.86,0,"timber")
	mat("paving","ffffff",0.48,0,"trail")
	mat("plank","f7e0c1",0.45,0,"timber")
	var wind := ShaderMaterial.new()
	wind.shader = preload("canopy.gdshader")
	wind.set_shader_parameter("leaf",preload("banana.png"))
	materials.leaf = wind
	mat("bone","ebd4a1")
	mat("white","f1e5c7")
	mat("ochre","ffb334")
	mat("red","cf4224")
	mat("roof","a84529")
	mat("teal","194643")
	mat("iron","2e3231",0.34,0.46)
	mat("line","b89664")
	mat("brass","efa944",0.29,0.65)
	mat("fern","709839")
	rapids.build(stage,weather)
	materials.water = rapids.water
	var river := rapids.water.duplicate() as ShaderMaterial
	river.set_shader_parameter("river",true)
	materials.river = river
	forest.materials = materials
	cloth("paving",preload("trail.png"),preload("res://v3/acts/act3_principe/brown-mud-normal.jpg"),0.8,1)
	cloth("plank",preload("timber.png"),preload("res://v3/acts/act1_cambridge/assets/wooden_planks_nor_gl_2k.jpg"),0.57)
	for id in ["bone","red","white","roof"]:
		cloth(id,preload("res://v3/acts/act3_principe/roof-linen-diffuse.jpg"),preload("res://v3/acts/act3_principe/rough-linen-normal.png"),1.22)
	_sky()
	_trail()
	_trestles()
	props.trestles(self)
	_house(Vector3(9,7.25,-112))
	_station()
	_details()
	flush(stage,"Plantation")
	forest.flush(stage,"Banks")
	forest.plant(stage)
	props.supplies(self)
	_ravine()

func _ravine() -> void:
	# The camera can look straight down through both damaged bridges.
	# Continue the falls into a deep, shadowed river, with a basalt bed.
	for i in 56:
		var z := 13.0-2.75*i
		for side in [-1,1]:
			var x := -9.0 if side<0 else 5.6
			rock(Vector3(x+rng.randf_range(-1.0,1.0),-9.1,z),Vector3(4.7,rng.randf_range(4.2,5.6),3.3),0.55)
		for j in 3:
			rock(Vector3(rng.randf_range(-8.0,5.0),-7.6,z+j),Vector3(1.45,rng.randf_range(0.7,2.4),1.6),0.72)
	quad("river",Vector3(-8,-6,-133),Vector3(6,-6,-133),Vector3(6,-6,14),Vector3(-8,-6,14),Color("4b7e84"))
	flush(stage,"Ravine")


func daylight(d: float) -> void:
	# Daylight goes cool as the shadow approaches. The canvas stays warm.
	var dusk := smoothstep(80,112,d)
	light.light_energy = lerpf(2.34,0.62,dusk)
	light.light_color = Color("ffdfad").lerp(Color("cadcff"),dusk)
	sea_fill.light_energy = lerpf(0.44,0.14,dusk)
	bay.albedo_color = Color("fff7ec").lerp(Color("808fae"),dusk)
	env.ambient_light_energy = lerpf(0.51,0.26,dusk)
	env.ambient_light_color = Color("b6d6df").lerp(Color("c7d9ed"),dusk)
	env.volumetric_fog_density = lerpf(0.0032,0.0008,dusk)
	light.light_volumetric_fog_energy = lerpf(1.08,0.28,dusk)
	env.fog_light_color = Color("89acc2").lerp(Color("546784"),dusk)

func _sky() -> void:
	var world := WorldEnvironment.new()
	world.environment = env
	stage.add_child(world)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9fcae2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c7d9ed")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.045
	env.adjustment_saturation = 0.93
	env.tonemap_white = 3.5
	env.ssao_enabled = true
	env.ssao_radius = 0.48
	env.ssao_intensity = 2.1
	env.ssao_detail = 0.73
	env.fog_enabled = true
	env.fog_density = 0.0039
	env.fog_sun_scatter = 0.12
	env.fog_height = -2.5
	env.fog_height_density = 0.14
	env.fog_light_color = Color("89acc2")
	env.fog_sky_affect = 0
	# Sun through the trees on the ocean side. Keep the panorama itself
	# clear. Local fog catches backlight only at the falls and in the gully.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_length = 42.0
	env.volumetric_fog_detail_spread = 2.1
	env.volumetric_fog_albedo = Color("d7f4f3")
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_anisotropy = 0.47
	env.volumetric_fog_ambient_inject = 0.32
	env.volumetric_fog_temporal_reprojection_amount = 0.72
	env.glow_enabled = true
	env.glow_intensity = 0.19
	env.glow_hdr_threshold = 1.21
	_drift(Vector3(2.2,0.02,-9),Vector3(7.4,4.3,6.6),0.19)
	_drift(Vector3(5.43,2.08,-42),Vector3(6.8,4.1,7.4),0.16)
	_drift(Vector3(-4.56,1.36,-42),Vector3(5.8,2.6,5.8),0.11)
	_drift(Vector3(3.16,1.73,-92),Vector3(9.8,9.4,12.6),0.12)
	light.rotation_degrees = Vector3(-39,-123,0)
	light.shadow_enabled = true
	light.light_angular_distance = 0.74
	light.directional_shadow_max_distance = 57
	light.shadow_normal_bias = 0.85
	light.shadow_bias = 0.035
	stage.add_child(light)
	# Cool skylight lifts the shaded sides of the actors.
	# Only the sun casts a shadow map.
	sea_fill.rotation_degrees = Vector3(-17,51,0)
	sea_fill.light_volumetric_fog_energy = 0.0
	sea_fill.light_color = Color("b2d9fa")
	sea_fill.light_specular = 0.16
	sea_fill.light_cull_mask = 2
	stage.add_child(sea_fill)
	mat("bay","ffffff",1,0,"bay")
	bay = materials.bay
	bay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bay.disable_fog = true
	bay.texture_repeat = false
	daylight(0)
	var n := 112
	for i in n:
		var a := float(i)/n
		var b := float(i+1)/n
		var l := Vector3(sin(a*TAU-0.923),0,-cos(a*TAU-0.923))*190
		var r := Vector3(sin(b*TAU-0.923),0,-cos(b*TAU-0.923))*190
		var u := float(i%(n/2))/(n/2)
		var du := 2.0/n
		if i >= n/2:
			# Keep the volcanic needle out of the western return of the panorama.
			# The reverse arc opens onto the water seen through the winch.
			var end := 1.0-u-du
			u = (1.0-u)*(1.0-0.81*u)
			du = end*(0.19+0.81*end)-u
		quad("bay",l+Vector3.UP*114,r+Vector3.UP*114,r-Vector3.UP*132,l-Vector3.UP*132,Color.WHITE,Rect2(u,0,du,1))
		# Close the cylinder above and below the view without a hard cutoff.
		for h: float in [114,-132]:
			var v := 0.0 if h>0 else 1.0
			var pole := Vector3.UP*h*1.6
			var tint := Color("95ccef") if h>0 else Color("133b40")
			var st := batch("bay")
			point(st,l+Vector3.UP*h,Vector3.DOWN,Vector2(u,v),Color.WHITE)
			point(st,r+Vector3.UP*h,Vector3.DOWN,Vector2(u+du,v),Color.WHITE)
			point(st,pole,Vector3.DOWN,Vector2(u+du*0.5,v),tint)
	var horizon := flush(stage,"DistantBay")
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _drift(p: Vector3, span: Vector3, density: float) -> void:
	var bank := FogVolume.new()
	bank.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	bank.position = p
	bank.size = span
	var fog := FogMaterial.new()
	fog.density = density
	fog.edge_fade = 0.72
	fog.albedo = Color("d2f8fb")
	fog.emission = Color(0.047,0.078,0.082)
	bank.material = fog
	stage.add_child(bank)

func solid(body: PhysicsBody3D, p: Vector3, size: Vector3, tilt := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = p
	c.rotation.x = tilt
	body.add_child(c)

func path(x: float, w: float, start: float, finish: float, h: float, rise := 0.0, wood := false) -> void:
	var length := finish-start
	var tilt := atan2(rise,length)
	var basis := Basis(Vector3.RIGHT,tilt)
	var span := Vector3(w,0.24,sqrt(length*length+rise*rise))
	var p := Vector3(x,h+rise*0.5,-(start+finish)*0.5)-basis.y*0.12
	solid(ground,p,span,tilt)
	if wood:
		var count := ceili(span.z/0.285)
		for i in count:
			var local := span.z*((i+0.5)/count-0.5)
			var shade := rng.randf_range(0.67,1)
			box("plank",p+basis.z*local,Vector3(w+rng.randf_range(-0.1,0.1),0.23,span.z/count-0.018),basis*Basis(Vector3.UP,rng.randf_range(-0.016,0.016)),Color(shade,shade,shade),1.9)
		for side: int in [-1,1]:
			box("plank",p+basis.x*w*0.38*side-basis.y*0.18,Vector3(0.123,0.2,span.z),basis,Color.WHITE,2)
	else:
		box("rock",p-basis.y*6.1,Vector3(w-0.07,12,span.z),basis,Color.WHITE,3.35)
		box("paving",p,span,basis,Color.WHITE,3.24)
		for side: int in [-1,1]:
			for i in ceili(length*0.8):
				var edge := p+Vector3(side*w/2,-0.59,-length/2+i*1.25)
				edge.y += rise*(0.5-i*1.25/length)
				rock(edge,Vector3(0.51,0.63,0.77),0.21)

func rock(p: Vector3, radius: Vector3, twist: float) -> void:
	var w := radius.x
	var h := radius.y
	var d := radius.z
	var rotation := Basis(Vector3.UP,rng.randf_range(-twist,twist))*Basis(Vector3.BACK,rng.randf_range(-0.17,0.17))
	var cut := rng.randf_range(0.32,0.77)
	var ledge := rng.randf_range(0.63,0.94)
	var lean := rng.randf_range(-0.13,0.16)*w
	loft("rock",p,[[-h,w*0.82,d*0.73],[-0.68*h,w*0.91,d],
		[-0.41*h,w*0.84,d*0.86],[0.12*h,w,d*0.97,lean,0],
		[cut*h,w*0.94,d*0.9,lean,0],[0.89*h,w*ledge,d*0.75,lean,-0.08*d],
		[h,w*0.46,d*0.44,lean,0],[h*1.016,0.001,0.001,lean,0]],10,0.154,rotation)

func _trail() -> void:
	path(0,5.8,-6,5,0)
	path(0,2.35,5,7.8,0,0,true)
	path(0,2.35,10.25,13.8,0,0,true)
	path(0,6.2,13.8,21,0)
	path(1.4,6.3,21,29,1.65)
	# Two trails run around a washed-out terrace. Both reconnect at the crane.
	path(0,12,29,35,1.65)
	path(-3.6,2.65,35,49,1.65,0,true)
	path(3.4,3.6,35,39,1.65,0.85)
	path(3.4,3.6,41.5,44.6,2.5)
	path(3.4,3.6,46.9,49,2.5,-0.85)
	path(0,12,49,56,1.65)
	path(-0.6,5.3,56,63,1.65,1.8)
	path(0,6,63,68,3.45)
	path(0,6,76,82,3.45)
	path(0,4,82,88,5.15)
	path(0,5.6,97,105,5.15,2.1)
	path(2,22,105,125,7.25)
	# Side walls and irregular edges leave the valley open on the left.
	for i in 45:
		var d := i*3.0-6
		var x := 7.9 if d>=26 and d<=57 else 5.4
		if d>99: x += minf((d-99)*1.6,11)
		if absf(d-72)<6: x+=3.3
		if d>=20 and d<27: x+=1.4
		var y := 0.065*d
		var high := rng.randf_range(4.8,8.9)
		# Recess the three springheads. Deliberate gaps between the faces
		# leave the lip and trajectory of each fall free of stray boulders.
		var gap := minf(absf(d-9),minf(absf(d-42),absf(d-92)))
		var back := 3.45*(1.0-smoothstep(2.0,6.0,gap))
		rock(Vector3(x+1.4+back,y-2.6,-d),Vector3(3.3,high,3.7),0.27)
		rock(Vector3(x+3+back,y-7,-d),Vector3(4.2,9.4,4.5),0.29)
		if gap>3.5:
			for j in 4:
				var pos := Vector3(x-1.19+0.25*j+back,y-2.5+j*1.92,-d+rng.randf_range(-0.64,0.64))
				var size := Vector3(rng.randf_range(0.87,1.32),rng.randf_range(1.0,1.58),rng.randf_range(1.63,2.62))
				rock(pos,size,0.32)
				if j>0 and (i+j)%3==0:
					forest.mantle(pos+Vector3(-size.x*0.81,size.y*0.69,0),rng.randf_range(0.57,1.37),rng.randf_range(0.67,2.45))
		if i%7==6 and not forest.batches.is_empty():
			forest.flush(stage,"HangingGarden"+str(i))
		if d<105:
			solid(ground,Vector3(x+2.3,y,-d),Vector3(7,7,3.1))
	for d: float in [21,82]:
		var y := 1.65 if d==21 else 5.15
		box("plank",Vector3(0,y-0.24,-d+0.09),Vector3(3.8,0.16,0.19),Basis.IDENTITY,Color.WHITE,2.4)
		for i in [-1,1]:
			box("ochre",Vector3(i*1.21,y-0.27,-d+0.2),Vector3(0.235,0.23,0.031))
	for side: int in [-1,1]:
		for d: float in [5,7.65,10.43,13.64]:
			var foot := Vector3(1.1*side,0,-d)
			box("plank",foot+Vector3.UP*0.21,Vector3(0.13,1.36,0.13),Basis.IDENTITY,Color.WHITE,1)
			for j in 4:
				box("line",foot+Vector3.UP*(0.7+0.035*j),Vector3(0.15,0.028,0.15))
			if d in [5,10.43]:
				rope(foot+Vector3.UP*0.74,foot+Vector3(0,0.74,-2.72),0.16)
			else:
				rope(foot+Vector3.UP*0.76,foot+Vector3(-side*0.18,0.18,-0.19),0.13)
		for d: float in [34,48,77,86,99,106]:
			var h := 1.65 if d<60 else (3.45 if d<80 else (5.15 if d<99 else (5.68 if d==99 else 7.25)))
			var x := -3.6 if d<60 else 0.0
			post(Vector3(x+side*(1.13 if d<60 else 1.5),h,-d))
	for d: float in [7.8,10.25]:
		var signum := 1 if d<9 else -1
		for i in 8:
			var t := Vector3(rng.randf_range(-1,1),-0.093,-d)
			beam("plank",t,t+Vector3(0.07,-rng.randf_range(0,0.22),-signum*rng.randf_range(0.08,0.49)),0.056)
	# A weathered deadfall at the fork forms a real island in the gully.
	rock(Vector3(0,-1,-42),Vector3(1.32,5.15,5.9),0.03)
	solid(ground,Vector3(0,1.5,-42),Vector3(2.5,6,11.5))

func post(p: Vector3) -> void:
	beam("plank",p-Vector3.UP*0.25,p+Vector3.UP*1.65,0.091)
	quad("red",p+Vector3.UP*1.62,p+Vector3(0.69,1.55,0.14),p+Vector3(0.57,1.32,0.18),p+Vector3.UP*1.24)
	box("bone",p+Vector3.UP*1.29,Vector3(0.101,0.06,0.101))

func rope(a: Vector3, b: Vector3, dip: float) -> void:
	var prev := a
	for i in range(1,13):
		var t := i/12.0
		var next := a.lerp(b,t)-Vector3.UP*4*dip*t*(1-t)
		beam("line",prev,next,0.032)
		prev = next

func _trestles() -> void:
	flush(stage,"Cliff")
	swing.sync_to_physics = false
	stage.add_child(swing)
	swing.position = Vector3(0,3.45,-68)
	for i in 28:
		box("plank",Vector3(0,-0.08,-(i+0.5)*8/28),Vector3(2.26,0.16,0.269),Basis.IDENTITY,Color.WHITE,2.2)
	for s: int in [-1,1]:
		box("iron",Vector3(s*0.86,-0.21,-4),Vector3(0.13,0.19,8))
		for i in 5:
			beam("plank",Vector3(s,0,-i*2),Vector3(s,0.82,-i*2),0.086)
			if i: rope(Vector3(s,0.8,-i*2),Vector3(s,0.8,-i*2+2),0.12)
	solid(swing,Vector3(0,-0.1,-4),Vector3(2.25,0.2,8))
	flush(swing,"Lift")
	swing.rotation.x = 1.43
	stage.add_child(capstan)
	capstan.position = Vector3(-1.65,4.48,-66)
	box("plank",Vector3(0,-0.55,-0.29),Vector3(0.29,1.33,0.3))
	flush(capstan,"Stand")
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	capstan.add_child(wheel)
	for i in 24:
		var dir := Vector3(cos(i*PI/12),sin(i*PI/12),0)
		var edge := dir*0.57
		beam("plank",edge,edge.rotated(Vector3.BACK,PI/12),0.064)
		var lining := edge+Vector3.BACK*0.033
		beam("brass",lining,lining.rotated(Vector3.BACK,PI/12),0.015)
		if i%4==0:
			beam("iron",Vector3.ZERO,dir*0.72,0.049)
			beam("plank",dir*0.602,dir*0.75,0.059)
			oval("brass",dir*0.74,Vector3.ONE*0.038)
			oval("brass",edge+Vector3.BACK*0.045,Vector3.ONE*0.024)
	loft("iron",Vector3.ZERO,[[-0.28,0.096,0.096],[-0.04,0.116,0.116],[0.055,0.116,0.116],[0.07,0.09,0.09]],24,0,Basis(Vector3.RIGHT,PI/2))
	oval("brass",Vector3.BACK*0.074,Vector3(0.082,0.082,0.038),Basis.IDENTITY,18)
	flush(wheel)
	_hardware(wheel)
	for i in 9:
		var slab := StaticBody3D.new()
		stage.add_child(slab)
		slab.position = Vector3(0,5.15,-88.5-i)
		# All details ride the same falling panel as its collision surface.
		# Keep the walking plane level and vary only the cut ends and grain.
		for j in 4:
			var at := 0.375-j*0.25
			var cut := sin(i*11.7+j*4.3)
			var shade := 0.82+0.11*cos(i*3.11+j*2.52)
			box("plank",Vector3(0.024*cut,-0.09,at),Vector3(1.96+0.051*cut,0.18,0.225),
				Basis(Vector3.UP,0.008*cut),Color(shade,shade,shade),1.84)
			for side: float in [-1,1]:
				var pin := Vector3(side*0.76,0.001,at+0.023*cut)
				box("iron",pin,Vector3(0.032,0.005,0.035),Basis(Vector3.UP,cut))
		for side: float in [-1,1]:
			box("plank",Vector3(0.76*side,-0.255,0),Vector3(0.12,0.16,0.997),Basis.IDENTITY,Color("a99178"),1.6)
			box("iron",Vector3(0.76*side,-0.27,0.387),Vector3(0.134,0.165,0.069))
			oval("brass",Vector3(0.831*side,-0.275,0.387),Vector3(0.012,0.021,0.021),Basis.IDENTITY,6)
		solid(slab,Vector3(0,-0.1,0),Vector3(1.96,0.2,1))
		flush(slab)
		deck.append(slab)

func _house(p: Vector3) -> void:
	box("white",p+Vector3.UP*2.33,Vector3(7.6,4.66,8.8))
	solid(ground,p+Vector3.UP*2.33,Vector3(7.6,4.66,8.8))
	for s: int in [-1,1]:
		box("roof",p+Vector3(2.23*s,5.2,0),Vector3(4.85,0.23,10.6),Basis(Vector3.BACK,-s*0.34))
		for tile in 69:
			beam("roof",p+Vector3(0,6.09,-5.24+tile*0.154),p+Vector3(4.53*s,4.52,-5.24+tile*0.154),0.086)
	for i in 5:
		var a := p+Vector3(-3.13+1.57*i,0,4.46)
		box("teal",a+Vector3.UP*2.25,Vector3(0.98,2.27,0.19))
		for k in 17:
			box("iron",a+Vector3(0,1.25+k*0.125,0.108),Vector3(0.92,0.045,0.053))
		box("bone",a+Vector3.UP*1.09,Vector3(1.19,0.15,0.41))
	for j in 6:
		var a := p+Vector3(-3.86+j*1.54,0,5.44)
		beam("plank",a,a+Vector3.UP*4.03,0.145)
	box("roof",p+Vector3(0,4.1,5.06),Vector3(8.5,0.19,2.42),Basis(Vector3.RIGHT,0.28))

func _station() -> void:
	var camp := Vector3(-2.1,7.25,-113)
	for s: int in [-1,1]:
		box("bone",camp+Vector3(s*2.25,3.12,0),Vector3(4.94,0.06,6),Basis(Vector3.BACK,-s*0.36))
		for z: float in [-2.83,2.83]:
			var p := camp+Vector3(s*4.48,0,z)
			beam("plank",p,p+Vector3.UP*2.26,0.082)
			rope(p+Vector3.UP*2.26,p+Vector3(s*1.2,0,signf(z)*0.85),0.09)
	for x in [-4.02,4.02]:
		box("white",camp+Vector3(x,1.07,-2.93),Vector3(0.88,2.14,0.05))
		beam("plank",camp+Vector3(x,0,-2.87),camp+Vector3(x,2.3,-2.87),0.112)
	for z: float in [-2.88,0,2.88]:
		for side in [-1,1]:
			beam("plank",camp+Vector3(0,3.94,z),camp+Vector3(side*4.5,2.17,z),0.094)
	beam("plank",camp+Vector3(0,3.94,2.95),camp+Vector3(0,3.94,-2.95),0.16)
	for j in 5:
		var p := camp+Vector3(2.3+0.79*(j%2),0.32+0.62*floor(j/2.0),-1.33)
		box("plank",p,Vector3(0.77,0.59,0.7),Basis.IDENTITY,Color.WHITE,1)
		for s in [-1,1]:
			box("iron",p+Vector3(s*0.26,0,0),Vector3(0.036,0.6,0.71))
	# The last daylight grazes the back of the caps through the open tent.
	# A lower reflection from the canvas reaches both faces under the brims.
	tent_key.position = Vector3(-1.12,9.21,-111.05)
	tent_key.omni_range = 3.7
	tent_key.light_size = 0.42
	tent_key.light_energy = 0.86
	tent_key.light_specular = 0.23
	tent_key.light_color = Color("ffdeb8")
	stage.add_child(tent_key)
	sky_rim.position = Vector3(-0.16,9.61,-108.51)
	sky_rim.omni_range = 4.65
	sky_rim.light_size = 0.31
	sky_rim.light_energy = 2.08
	sky_rim.light_specular = 0.25
	sky_rim.light_color = Color("badfff")
	sky_rim.light_cull_mask = 2
	stage.add_child(sky_rim)
	var rig := preload("res://v3/assets/models/principe_rig_a.glb").instantiate() as Node3D
	stage.add_child(rig)
	rig.position = Vector3(-3.6,7.25,-112)
	solid(ground,Vector3(-1.44,7.88,-112),Vector3(4.48,1.36,0.94))


func _hardware(wheel: Node3D) -> void:
	var axis := Basis(Vector3.RIGHT,PI*0.5)
	# A winding drum is keyed to the handwheel, behind its bearing.
	loft("iron",Vector3.ZERO,[[-0.76,0.155,0.155],[-0.735,0.226,0.226],
		[-0.714,0.226,0.226],[-0.71,0.163,0.163],[-0.46,0.163,0.163],
		[-0.456,0.226,0.226],[-0.43,0.226,0.226],[-0.42,0.117,0.117],[-0.23,0.1,0.1]],24,0,axis)
	var last := Vector3.ZERO
	for j in 161:
		var a := TAU*j/20.0
		var strand := Vector3(0.181*cos(a),0.181*sin(a),-0.694+0.00143*j)
		if j: beam("line",last,strand,0.027)
		last = strand
	for j in 12:
		var a := PI*j/6.0
		var bearing := Vector3(cos(a),sin(a),0)
		var tip := bearing*0.139+Vector3.BACK*0.063
		beam("brass",tip,tip.rotated(Vector3.BACK,PI/6.0),0.022)
		if j%2==0:
			box("iron",bearing*0.112+Vector3.BACK*0.057,Vector3(0.096,0.063,0.031),Basis(Vector3.BACK,a))
			oval("brass",bearing*0.109+Vector3.BACK*0.082,Vector3(0.014,0.014,0.012),axis,6)
	loft("iron",Vector3.ZERO,[[0.1,0.048,0.048],[0.126,0.048,0.048],[0.129,0.003,0.003]],6,0,axis)
	flush(wheel,"Drum")
	beam("line",Vector3(0.181,0,-0.685),Vector3(0.27,3.12,-1.65),0.029)
	flush(capstan,"HoistLine")

func sight(target: Node3D, spot: Node3D) -> void:
	stage.add_child(target)
	target.position = Vector3(-1.55,8.57,-110.76)
	target.add_child(spot)
	box("plank",Vector3(0,0,-0.05),Vector3(1.07,0.84,0.07),Basis.IDENTITY,Color.WHITE,1.4)
	box("white",Vector3(0,0,-0.01),Vector3(0.917,0.71,0.015))
	for s: int in [-1,1]:
		beam("brass",Vector3(s*0.481,-1.32,-0.05),Vector3(s*0.481,0.48,-0.05),0.034)
		for k in 2:
			var turn := Basis(Vector3.BACK,k*PI*0.5)
			box("iron",turn*Vector3(s*0.175,0,0),Vector3(0.212,0.003,0.002),turn)
			for i in range(1,12):
				box("iron",turn*Vector3(s*0.025*i,0,0.003),Vector3(0.002,0.012 if i%4 else 0.031,0.002),turn)
	for i in 64:
		var edge := Vector3(0.053,0,0.009).rotated(Vector3.BACK,i*TAU/64)
		beam("brass",edge,edge.rotated(Vector3.BACK,TAU/64),0.009)
	flush(target,"Screen")
	mat("sun","ffefae")
	materials.sun.emission_enabled = true
	materials.sun.emission = Color("ffe28d")
	materials.sun.emission_energy_multiplier = 4.5
	oval("sun",Vector3.ZERO,Vector3(0.035,0.035,0.003),Basis.IDENTITY,24)
	flush(spot,"Light")
	var bounce := OmniLight3D.new()
	bounce.light_color = Color("ffeab3")
	bounce.omni_range = 0.276
	bounce.position.z = 0.062
	bounce.light_energy = 0.32
	spot.add_child(bounce)

# Ground cover follows the actual terrace heights. Fractured outcrops hide
# the retaining wall silhouette without extending the walkable collision.
func _details() -> void:
	for section in [[-4,5,0,2.89,0],[14,21,0,3.09,0],[21,29,1.4,3.15,1.65],
			[29,35,0,5.96,1.65],[49,56,0,5.96,1.65],[63,68,0,2.89,3.45],
			[76,82,0,2.92,3.45],[82,88,0,1.93,5.15],[105,118,2,10.6,7.25]]:
		for side: int in [-1,1]:
			for j in (section[1]-section[0])*6:
				var edge := Vector3(section[2]+side*(section[3]-rng.randf_range(0,0.76)),section[4],-section[0]-j/6.0)
				var l := rng.randf_range(0.13,0.54)
				for k in 7:
					var dir := Vector3(sin(k*2.4),0,cos(k*2.4))
					var foot := edge+dir*0.13
					var tip := edge+Vector3.UP*rng.randf_range(0.25,1.26)*l+dir*0.37
					var w := dir.cross(Vector3.UP)*rng.randf_range(0.013,0.046)
					quad("fern",foot-w,tip+Vector3.UP*0.027,tip,foot+w,Color.WHITE.darkened(rng.randf_range(0.0,0.58)))
				if j%4==0:
					rock(edge-Vector3.UP*0.14,Vector3(0.35,rng.randf_range(0.19,0.39),0.41),0.67)
				if j%7==0: forest.rosette(edge,rng.randf_range(0.29,0.83))
	for i in 42:
		var z := rng.randf_range(-107,-101)
		var p := Vector3(rng.randf_range(-8.33,-3.04),rng.randf_range(-1.1,4.8),z)
		rock(p,Vector3(1.83,2.31,1.88),0.53)
		forest.rosette(p+Vector3.UP*2.25,rng.randf_range(0.93,2.23))
	forest.flush(stage,"Verge")
	# Broken basalt rims below the sources, with vegetation on the banks.
	for lip: Vector3 in [Vector3(4.09,4.48,-9.05),Vector3(7.04,7.42,-42),Vector3(6.12,10.31,-91.8)]:
		rock(lip+Vector3(2.48,-5.53,0),Vector3(2.54,5.44,3.15),0.08)
		rock(lip+Vector3(1.51,-0.97,0),Vector3(1.73,0.91,2.79),0.09)
		for side: int in [-1,1]:
			var foot := lip+Vector3(-0.29,-4.87,side*3.47)
			rock(foot,Vector3(1.49,5.37,1.43),0.12)
			for j in 6:
				var p := foot+Vector3(-0.62,-3.97+j*1.62,rng.randf_range(-0.23,0.35))
				rock(p,Vector3(0.72,1.31,1.29),0.43)
				forest.mantle(p+Vector3(-0.43,0.69,0),rng.randf_range(0.62,1.34),1.63)
		forest.flush(stage,"Spring"+str(roundi(-lip.z)))
	# Irregular rims under the decks break the straight wall at each landing.
	for face in [[13.8,0,0,3.1],[21,1.65,1.4,3.15],[41.5,2.5,3.4,1.8],
			[46.9,2.5,3.4,1.8],[49,1.65,0,6],[76,3.45,0,3],[82,5.15,0,2],[97,5.15,0,2.8]]:
		for j in ceili(face[3]*2.3):
			var p := Vector3(face[2]-face[3]+0.45+j*0.85,face[1]-1.3,-face[0]-0.19)
			var climb: bool = face[0] in [21,82] and absf(p.x)<1.91
			if climb: p.z-=0.68
			rock(p,Vector3(0.73,1.14,0.74),0.39)
			if not climb and j%2==0:
				forest.mantle(p+Vector3(0,0.82,0.63),0.64,1.32)
	forest.mantle(Vector3(0,4.1,-41.75),1.31,0.0)
	# Add broken lips behind the jets and a bank at the first impact.
	# Keep the water visible from the downstage side of the jump.
	for lip: Vector3 in [Vector3(4.09,4.48,-9.05),Vector3(7.04,7.42,-42),Vector3(6.12,10.31,-91.8)]:
		rock(lip+Vector3(1.96,-0.58,0),Vector3(1.77,0.61,2.96),0.05)
		rock(lip+Vector3(3.46,0.06,0),Vector3(2.29,1.73,3.56),0.17)
		for j in 7:
			var crown := lip+Vector3(rng.randf_range(1.67,2.94),rng.randf_range(0.3,0.98),j*0.82-2.52)
			forest.rosette(crown,rng.randf_range(0.84,1.69))
		for side: int in [-1,1]:
			var ledge := lip+Vector3(0.39,-0.18,2.36*side)
			rock(ledge,Vector3(0.86,0.76,0.86),0.13)
			forest.mantle(ledge+Vector3(-0.34,0.55,0),1.09,1.2)
	for j in 8:
		rock(Vector3(2.86,-1.61,-10.87+0.51*j),Vector3(1.09,rng.randf_range(0.86,1.19),0.54),0.36)
	for j in 6:
		var edge := Vector3(0.62,2.28+0.29*sin(1.55*j),-37.81-1.45*j)
		rock(edge,Vector3(0.87,0.76,1.48),0.35)
		forest.mantle(edge+Vector3(0.69,0.53,0),0.69,0.97)
	# Mooring piles below the crane and the last run of boards.
	for side: int in [-1,1]:
		for d: float in [68,76,88,97]:
			var p := Vector3(side*1.17,(3.51 if d<85 else 5.24),-d)
			beam("plank",p+Vector3.UP*0.45,p-Vector3.UP*7.5,0.21)
			beam("plank",p-Vector3.UP*0.24,p+Vector3(-side*2.34,-3.7,0),0.16)
			for i in 4:
				box("line",p+Vector3.UP*(0.1+0.066*i),Vector3(0.245,0.052,0.245))
		var tower := Vector3(1.38*side,3.45,-67.65)
		beam("plank",tower,tower+Vector3.UP*4.4,0.265)
		beam("plank",tower+Vector3.UP*2.9,tower+Vector3(0.72*side,0,2.05),0.17)
		beam("iron",tower+Vector3.UP*4.09,tower+Vector3(-2.76*side,4.09,0),0.155)
		rope(tower+Vector3.UP*4.3,tower+Vector3(0.98*side,0.06,3.95),0.21)
