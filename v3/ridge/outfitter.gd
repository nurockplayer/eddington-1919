extends "geometry.gd"
## A leather plate carrier with a hard core, shaped flap and a rolled oilskin.
## The negative carrier stays attached to the torso until the optics are set up.

func prepare(helper: bool) -> void:
	mat("skin","c18a6d" if helper else "ab7254",0.68)
	mat("nail","dcaa8d" if helper else "c88c73",0.4)
	mat("cotton","c2d1c4" if helper else "f5dfba")
	mat("cuff","97a99e" if helper else "e6cda0")
	mat("vest","485050")
	mat("trouser","4c5450" if helper else "705743")
	mat("welt","c89c61")
	mat("binding","50312a")
	mat("leather","b3ac95",0.43,0,"saddle")
	mat("strap","fff1d8",0.46,0,"saddle")
	mat("case","fff7dc",0.5,0,"saddle")
	mat("sole","281e18")
	mat("brass","efbd70",0.28,0.66)
	mat("felt","aa8458" if not helper else "59574a")
	mat("cloth","3c585b" if not helper else "862d22")
	mat("hem","789391" if not helper else "bd6652")
	mat("roll","c6a065")
	mat("tape","dbcca9")
	mat("ink","2a322e")
	var linen := preload("res://v3/acts/act3_principe/roof-linen-diffuse.jpg")
	var threads := preload("res://v3/acts/act3_principe/rough-linen-normal.png")
	for fabric in ["felt","vest","cotton","cuff","roll","cloth","trouser"]:
		var weave := 1.92 if fabric in ["cotton","vest","trouser"] else 0.91
		cloth(fabric,linen,threads,0.48 if fabric=="felt" else 0.76,weave)
		materials[fabric].roughness = 0.88 if fabric=="felt" else 0.77
		materials[fabric].texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		materials[fabric].rim_enabled = true
		materials[fabric].rim = 0.115
		materials[fabric].rim_tint = 0.71
	for hide in ["leather","strap","case"]:
		cloth(hide,preload("saddle.png"),preload("res://v3/journal/assets/brown_leather_nor_gl_1k.jpg"),0.48,0.92)
		materials[hide].roughness_texture = preload("res://v3/journal/assets/brown_leather_rough_1k.jpg")
		materials[hide].roughness = 0.94
		materials[hide].metallic_specular = 0.17
	materials.leather.albedo_color = Color("946e58")
	materials.brass.normal_enabled = true
	materials.brass.normal_texture = preload("res://v3/acts/act2_voyage/assets/metal_nor_gl.jpg")
	materials.brass.normal_scale = 0.25

# Rounded corners and stitched raised piping on the broad panel facing the camera.
func panel(id: String, centre: Vector3, half: Vector3, radius: float, seam: bool) -> void:
	var front := centre+Vector3.BACK*half.z
	var back := centre-Vector3.BACK*half.z
	var a := Vector3.ZERO
	var st := batch(id)
	var last := Vector2.ZERO
	for k in 25:
		var corner := int(k%24/6)
		var angle := (corner+float(k%6)/5.0)*PI/2
		var n := Vector2(cos(angle),sin(angle))
		var inner := Vector2(half.x-radius,half.y-radius)
		var point2 := inner*Vector2(1 if corner in [0,3] else -1,1 if corner<2 else -1)+n*radius
		var p := Vector3(point2.x,point2.y,0)
		var uv := point2/Vector2(half.x,half.y)*0.5+Vector2(0.5,0.5)
		if k>0:
			quad(id,back+a,back+p,front+p,front+a,Color("bfa384"),Rect2(0,0,p.distance_to(a)*3.4,half.z*5))
			point(st,front,Vector3.BACK,Vector2(0.5,0.5),Color.WHITE)
			point(st,front+p,Vector3.BACK,uv,Color.WHITE)
			point(st,front+a,Vector3.BACK,last,Color.WHITE)
			point(st,back,Vector3.FORWARD,Vector2(0.5,0.5),Color.WHITE)
			point(st,back+a,Vector3.FORWARD,last,Color.WHITE)
			point(st,back+p,Vector3.FORWARD,uv,Color.WHITE)
			if seam:
				beam("binding",front+a,front+p,0.007)
				var count := floori(p.distance_to(a)/0.012)
				for i in count:
					var u := a.lerp(p,(i+0.22)/count)
					var v := a.lerp(p,(i+0.78)/count)
					var inset := Vector3(1-0.007/half.x,1-0.007/half.y,1)
					beam("welt",front+u*inset+Vector3.BACK*0.001,front+v*inset+Vector3.BACK*0.001,0.0014)
		a = p
		last = uv

func buckle(at: Vector3, width: float) -> void:
	for s in [-1,1]:
		box("brass",at+Vector3(s*width,0,0),Vector3(0.005,0.038,0.005))
		box("brass",at+Vector3(0,s*0.018,0),Vector3(2*width,0.005,0.005))
	box("brass",at+Vector3(0,0,0.004),Vector3(0.004,0.037,0.004))

func carrier(parent: Node3D) -> MeshInstance3D:
	# Coordinates local to the harness so the load can lag behind a landing.
	panel("case",Vector3(0,0.002,0),Vector3(0.186,0.17,0.093),0.032,true)
	panel("leather",Vector3(0,0.12,0.001),Vector3(0.193,0.062,0.099),0.024,true)
	panel("case",Vector3(0,0.092,0.102),Vector3(0.193,0.09,0.007),0.043,true)
	panel("strap",Vector3(0,-0.078,0.108),Vector3(0.098,0.052,0.017),0.019,true)
	panel("leather",Vector3(0,-0.05,0.127),Vector3(0.097,0.026,0.005),0.018,false)
	oval("brass",Vector3(0,-0.062,0.136),Vector3(0.009,0.009,0.004))
	var roll_axis := Basis(Vector3.BACK,PI/2)
	var roll := Vector3(0,-0.217,0.048)
	var rings := []
	for i in 37:
		var x := i*0.013-0.234
		var r := 0.071+0.003*sin(i*1.54)-0.012*exp(-pow((absf(x)-0.128)/0.026,2))
		rings.append([x,r,r*0.94,0.007*sin(i*0.21)])
	loft("roll",roll,rings,24,0.063,roll_axis)
	for s: int in [-1,1]:
		var x := s*0.128
		var end := roll+Vector3(s*0.234,0,0)
		oval("roll",end,Vector3(0.013,0.067,0.062))
		var prev := end+Vector3(s*0.014,0,0)
		for i in 56:
			var t := float(i)/55
			var p := end+Vector3(s*0.014,0.064*t*cos(t*19),0.058*t*sin(t*19))
			if i: beam("binding",prev,p,0.0032)
			prev = p
		loft("leather",roll+Vector3(x,0,0),[[-0.016,0.068,0.064],[0.016,0.068,0.064]],24,0.01,roll_axis)
		box("leather",Vector3(x,0,0.116),Vector3(0.034,0.378,0.01))
		box("leather",Vector3(x,0.184,0.012),Vector3(0.034,0.01,0.218))
		buckle(Vector3(x,-0.011,0.128),0.021)
		for i in 4:
			oval("sole",Vector3(x,0.02+i*0.015,0.122),Vector3(0.0026,0.0026,0.0014))
		for y in [0.152,-0.14]:
			oval("brass",Vector3(x,y,0.123),Vector3(0.006,0.006,0.003))
		box("strap",Vector3(0.052*s,0.206,0),Vector3(0.018,0.039,0.023),Basis(Vector3.BACK,0.36*s))
	beam("leather",Vector3(-0.049,0.224,0),Vector3(0.049,0.224,0),0.019,0.026)
	# A brass compass case and engraved eight-point star on the flap.
	var c := Vector3(0,0.092,0.11)
	oval("brass",c,Vector3(0.053,0.053,0.009),Basis.IDENTITY,20)
	oval("ink",c+Vector3.BACK*0.005,Vector3(0.044,0.044,0.006),Basis.IDENTITY,20)
	for i in 8:
		var axis := Basis(Vector3.BACK,i*PI/4)
		var length := 0.041 if i%2==0 else 0.026
		var o := c+Vector3.BACK*0.012
		quad("brass",o+axis.x*0.006,o+axis.y*length,o-axis.x*0.006,o)
	var bag := flush(parent,"PlateCarrier")
	bag.position = Vector3(0,0.35,0.216)
	return bag

# The lower turns sag towards the knot, the last one rolls back on itself.
func _wrap() -> void:
	var prev := []
	var st := batch("cloth")
	for j in 17:
		var line := []
		var t := j/16.0
		for k in 57:
			var a := TAU*(k%56)/56
			var front := maxf(0,cos(a-0.23))
			var drape := 0.077*front*front+0.022*maxf(0,-cos(a))
			var y := 0.577+0.039*t-drape*(1-0.79*t)+0.004*sin(a*2+t*5)
			var fold := 5.8*PI*t+sin(a*2.0+t*2.0)+0.64*sin(3*a)
			var r := 0.135-0.047*t+0.006*cos(fold)+0.004*sin(a*4+t)
			if j==16: r = 0.065
			var p := Vector3(r*sin(a),y,-(r+0.017*front)*cos(a))
			var n := Vector3(sin(a),0.44+0.82*sin(fold),-cos(a)).normalized()
			var value := 0.88+0.12*cos(fold)
			line.append([p,n,Vector2(k/56.0,-0.19*t),Color(value,value,value)])
			if j and k:
				for v: Array in [prev[k-1],prev[k],line[k],prev[k-1],line[k],line[k-1]]:
					point(st,v[0],v[1],v[2],v[3])
		prev = line

func _tail(side: float) -> void:
	var prev := []
	var st := batch("cloth")
	for j in 13:
		var t := float(j)/12.0
		var line := []
		for k in 9:
			var u := k/4.0-1.0
			var width := 0.012+0.023*sin(t*2.52)
			var pleat := 4.6*u+1.7*t
			var x := 0.038+t*side*0.038-0.032*t+u*width
			var y := 0.515-(0.15-0.034*side)*t+0.026*absf(u-0.3*side)*t*t
			var z := -0.153+0.008*side-0.012*sin(t*PI)+0.007*cos(pleat)
			var p := Vector3(x,y,z)
			var n := Vector3(-0.7*sin(pleat),0.13*cos(t*PI),-1).normalized()
			var shade := 0.86-0.1*cos(pleat)
			line.append([p,n,Vector2(u*0.06,t*0.24),Color(shade,shade,shade)])
			if j and k:
				for v: Array in [prev[k-1],line[k-1],line[k],prev[k-1],line[k],prev[k]]:
					point(st,v[0],v[1],v[2],v[3])
				if j==11: beam("hem",line[k-1][0]+Vector3.FORWARD*0.001,line[k][0]+Vector3.FORWARD*0.001,0.002)
		prev = line

func wardrobe(parent: Node3D, helper: bool) -> void:
	_wrap()
	for s: float in [-1,1]: _tail(s)
	loft("cloth",Vector3(0.039,0.516,-0.149),[[-0.024,0.015,0.012],[-0.018,0.026,0.02],
		[-0.01,0.028,0.022],[0.003,0.025,0.02],[0.012,0.029,0.022],[0.021,0.016,0.013],
		[0.023,0.002,0.002]],22,0.08,Basis(Vector3.BACK,-0.43))
	if helper:
		panel("leather",Vector3(-0.113,0.144,0.148),Vector3(0.12,0.091,0.047),0.025,true)
		panel("strap",Vector3(-0.113,0.177,0.198),Vector3(0.12,0.058,0.008),0.033,true)
		buckle(Vector3(-0.113,0.126,0.212),0.015)
	flush(parent,"Neckerchief")

# The section is a flattened oval with a raised welt on each edge. Carry
# the same width axis over the shoulder to prevent a twist at the summit.
func _sling(anchors: Array[Vector3]) -> void:
	var path: Array[Vector3] = []
	for i in range(anchors.size()-1):
		var cuts := maxi(3,ceili(anchors[i].distance_to(anchors[i+1])/0.014))
		for k in cuts:
			path.append(anchors[i].cubic_interpolate(anchors[i+1],anchors[maxi(0,i-1)],
				anchors[mini(i+2,anchors.size()-1)],float(k)/cuts))
	path.append(anchors.back())
	var st := batch("leather")
	var prev := []
	var seam := []
	var distance := 0.0
	for i in path.size():
		if i: distance += path[i].distance_to(path[i-1])
		var along := path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]
		var out := along.cross(Vector3.RIGHT).normalized()
		var across := out.cross(along).normalized()
		var row := []
		for j in 21:
			var a := TAU*j/20.0
			var x := signf(sin(a))*pow(absf(sin(a)),0.48)
			var y := signf(cos(a))*pow(absf(cos(a)),0.48)
			var p := path[i]+across*x*0.019+out*y*0.0046
			var n := (across*x*x*x*0.42+out*y*y*y).normalized()
			var tone := Color.WHITE.darkened(0.27*smoothstep(0.86,0.99,absf(x)))
			row.append([p,n,Vector2(j/20.0*0.27,distance*2.7),tone])
			if i and j:
				for q: Array in [prev[j-1],prev[j],row[j],prev[j-1],row[j],row[j-1]]:
					point(st,q[0],q[1],q[2],q[3])
		prev = row
		var next := []
		for j in 2:
			var start := path[i]+across*(2*j-1)*0.0148+out*0.0046
			if i:
				var a: Vector3 = seam[j]
				var steps := maxi(1,roundi(a.distance_to(start)/0.0065))
				for k in steps:
					beam("welt",a.lerp(start,float(k)/steps),a.lerp(start,(k+0.64)/steps),0.00074)
			next.append(start)
		seam = next


func tunic(parent: Node3D, helper: bool) -> Array:
	var rings := [[0.076,0.143,0.111],[0.098,0.173,0.128],[0.141,0.175,0.127],[0.158,0.185,0.132],[0.17,0.178,0.123],[0.184,0.172,0.12],[0.202,0.18,0.126],[0.235,0.168,0.12],[0.272,0.172,0.124],[0.34,0.19,0.138],[0.425,0.206,0.145],[0.49,0.224,0.129],[0.532,0.204,0.107],[0.557,0.162,0.085],[0.576,0.094,0.066]]
	loft("leather",Vector3.ZERO,[[0.084,0.193,0.144],[0.098,0.194,0.146],[0.14,0.189,0.143],[0.144,0.186,0.141]],38,0.01)
	box("brass",Vector3(0,0.116,-0.145),Vector3(0.059,0.038,0.011))
	box("binding",Vector3(0,0.116,-0.151),Vector3(0.047,0.025,0.007))
	for side in [-1,1]:
		if helper and side==1: break
		var anchors: Array[Vector3] = []
		for j in range(2,13):
			var row: Array = rings[j]
			var t := smoothstep(0.134,0.56,row[0])
			var x: float = lerpf(-0.133,0.139,t) if helper else (0.09+0.046*t)*side
			var z: float = -0.014-row[2]*sqrt(maxf(0,1-pow(x/row[1],2)))
			var pos := Vector3(x,row[0],z)
			anchors.append(pos)
			if j==10:
				box("brass",pos+Vector3(0,0,-0.01),Vector3(0.043,0.021,0.009))
		var sx: float = anchors.back().x
		anchors.append_array([Vector3(sx,0.556,-0.061),Vector3(sx,0.569,-0.032),
			Vector3(sx,0.573,0.003),Vector3(sx,0.565,0.055),Vector3(sx,0.536,0.105),
			Vector3(sx,0.461,0.147),Vector3(-0.162 if helper else side*0.095,0.155,0.133)])
		_sling(anchors)
	# Raised button stand. The worn edge of the facing shows between straps.
	for j in range(3,12):
		var below: Array = rings[j-1]
		var above: Array = rings[j]
		var a := Vector3(0,below[0],-below[2]-0.002)
		var b := Vector3(0,above[0],-above[2]-0.002)
		beam("cotton" if helper else "vest",a,b,0.024,0.004)
		beam("cuff" if helper else "cloth",a+Vector3(0.011,0,-0.002),b+Vector3(0.011,0,-0.002),0.0016)
	for j in [3,6,8,9,10]:
		var r: Array = rings[j]
		oval("brass",Vector3(0,r[0],-r[2]-0.002),Vector3.ONE*0.007)
	flush(parent,"FieldShirt")
	return rings
