extends "geometry.gd"
## Water runs west, from +X toward the open bay. The split landing on
## the high path hides the channel that resurfaces on the low bridge.
var ford: MeshInstance3D
var spray: ShaderMaterial
var water: ShaderMaterial

func build(stage: Node3D, weather: Texture2D) -> void:
	water = ShaderMaterial.new()
	water.shader = preload("cascade.gdshader")
	spray = ShaderMaterial.new()
	spray.shader = preload("spindrift.gdshader")
	for m in [water,spray]:
		m.set_shader_parameter("weather",weather)
	materials.water = water
	materials.spray = spray
	# Two chutes over the broken sill and a smaller seam on the left.
	_fall(stage,Vector3(4.09,4.48,-9.05),-0.62,2.04,[
		[-1.86,1.46,1.0],[-0.18,0.36,0.76],[0.42,0.81,0.93],[1.41,0.16,0.81]])
	_channel(2.37,1.76,-0.65,3.84)
	_drop(Vector3(1.76,-0.65,-9.05),-6.16,1.41,-1.91,3.82)
	_flush_water(stage,"LowerFan").position.z = -9.05
	_fall(stage,Vector3(7.04,7.42,-42),1.71,1.56,[
		[-1.78,0.59,0.87],[-0.98,1.67,1.0],[0.86,0.85,1.07]])
	_channel(0.24,-5.03,0.0,3.5)
	_drop(Vector3(-5.03,0,-42),-8.36,1.8,-1.75,3.5)
	_splash(Vector3(-1.04,0,0),3.26,0.48)
	ford = _flush_water(stage,"Floodway")
	ford.position = Vector3(0,1.65,-42)
	# A long secondary drop behind the boards gives the final run scale.
	_fall(stage,Vector3(6.12,10.31,-91.8),-6.12,3.12,[
		[-2.37,0.32,0.84],[-1.78,0.75,1.05],[-0.89,1.46,1.0],[0.79,0.38,0.85],[1.55,0.61,1.13]])

func animate(elapsed: float, flood: float, reduced: bool) -> void:
	# The flood signal is the same one that pushes the player. Neither
	# the source nor the far bank should slide when the river rises.
	ford.position.y = 1.65 + lerpf(-0.054,0.214,flood)
	water.set_shader_parameter("seconds",elapsed)
	spray.set_shader_parameter("seconds",0.0 if reduced else elapsed)

func _flush_water(stage: Node3D, label: String) -> MeshInstance3D:
	var part := flush(stage,label)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = 1.7
	return part

func _fall(stage: Node3D, lip: Vector3, pool: float, reach: float, streams: Array) -> void:
	for stream: Array in streams:
		var spread: float = stream[2]*reach
		_drop(lip,pool,spread,stream[0],stream[1])
		var center := Vector3(lip.x-spread,pool,stream[0]+0.5*stream[1])
		_splash(center,stream[1],1.0)
	_flush_water(stage,"Chute"+str(roundi(-lip.z))).position.z = lip.z

func _drop(lip: Vector3, pool: float, reach: float, left: float, width: float) -> void:
	# Each ribbon has its own horizontal launch speed and a ballistic
	# trajectory. Adjacent columns within a ribbon share all their vertices.
	var count := ceili(width/0.29)
	var duration := sqrt(2.0*(lip.y-pool)/9.8)
	for i in count:
		var z := left + i*width/count
		var spread := reach*rng.randf_range(0.90,1.09)
		var band := width/count*rng.randf_range(0.92,1.23)
		var start := rng.randf_range(-0.17,0.17)
		var seed_z := rng.randf_range(-0.24,0.24)
		_ribbon(Vector3(lip.x,lip.y,z),duration,spread,band,start,seed_z)
		if i%2==0:
			_ribbon(Vector3(lip.x-0.06,lip.y,z+0.2*band),duration,spread*1.15,0.19*band,start+0.3,seed_z+0.17)
		# A thin veil of entrained spray separates from the main stream.
		for j in ceili(16*duration):
			var t := rng.randf_range(0.21,0.99)
			var x := lip.x-spread*t-rng.randf_range(0.04,0.29)
			_particle(Vector3(x,lip.y-4.9*t*t*duration*duration,z+seed_z*t),0.5)

func _ribbon(lip: Vector3, duration: float, reach: float, width: float, phase: float, drift: float) -> void:
	var st := batch("water")
	var previous := PackedVector3Array()
	var n := maxi(3,ceili(width/0.059))
	for j in range(-3,27):
		var t := j/25.0
		var row := PackedVector3Array()
		for k in n+1:
			var z := lip.z + width*float(k)/n
			var spout := reach + 0.047*sin(13.1*z) + 0.022*sin(33.5*z)
			var y := -4.9*pow(duration*maxf(0.0,t),2) + 0.05*sin(7.5*z+t*6.0)
			var x := -t*spout + 0.044*sin(13*t+z*18.0)
			var fan := t*(0.097*sin(z*21.0+t*12.0)+0.08*cos(9.0*t+phase*6.0))
			row.append(Vector3(lip.x+x,lip.y+y,z+drift*t+fan))
			if j> -3 and k:
				# Blue stores distance across a single ribbon and alpha is
				# progress down the drop. Tear the margins before the core.
				var f := 0.09+0.67*smoothstep(0.56,1.0,t)
				var normal := (row[k-1]-previous[k-1]).cross(previous[k]-previous[k-1]).normalized()
				var left := Color(f,1,float(k-1)/n,clampf(t,0,1))
				var right := Color(f,1,float(k)/n,clampf(t,0,1))
				var uv := Vector2(z,phase+duration*t)
				var dx := Vector2(width/n,0)
				var dy := Vector2(0,duration/25)
				point(st,previous[k-1],normal,uv-dx-dy,left)
				point(st,previous[k],normal,uv-dy,right)
				point(st,row[k],normal,uv,right)
				point(st,previous[k-1],normal,uv-dx-dy,left)
				point(st,row[k],normal,uv,right)
				point(st,row[k-1],normal,uv-dx,left)
		previous = row

func _channel(start: float, finish: float, height: float, width: float) -> void:
	var n := ceili((start-finish)*5.0)
	var step := (start-finish)/n
	for i in n:
		var x := start-step*i
		for j in 24:
			var z := width*(j/24.0-0.5)
			var crest := 0.12+0.68*(1.0-smoothstep(0,0.98,minf(start-x,x-finish)))
			quad("water",Vector3(x,height,z),Vector3(x,height,z+width/24),
				Vector3(x-step,height,z+width/24),Vector3(x-step,height,z),
				Color(crest,0,0),Rect2(z,(start-x)*0.32,width/24,step*0.32))

func _splash(center: Vector3, width: float, strength: float) -> void:
	for i in ceili(76*width*strength):
		var p := center+Vector3(rng.randf_range(-0.28,0.19),0.04,width*rng.randf_range(-0.56,0.56))
		_particle(p,float(i%5==0))

func _particle(p: Vector3, kind: float) -> void:
	var st := batch("spray")
	var data := Color(rng.randf(),rng.randf(),kind)
	for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
		point(st,p,Vector3.UP,uv,data)
