extends "geometry.gd"
## A leather plate carrier with a hard core, shaped flap and a rolled oilskin.
## The negative carrier stays attached to the torso until the optics are set up.

func prepare(helper: bool) -> void:
	mat("skin","ba8369" if helper else "ac765b",0.55)
	mat("nail","dcaa8d" if helper else "ae705b",0.43)
	mat("cotton","b2c2b7" if helper else "e0d5bd")
	mat("cuff","a5b5a9" if helper else "cfbda1")
	mat("vest","575a51")
	mat("trouser","4c5450" if helper else "7b6b52")
	mat("welt","c89c61")
	mat("binding","50312a")
	mat("leather","b3ac95",0.43,0,"saddle")
	mat("boot","8ca294",0.43,0,"saddle")
	mat("strap","fff1d8",0.46,0,"saddle")
	mat("case","fff7dc",0.5,0,"saddle")
	mat("sole","281e18")
	mat("brass","efbd70",0.28,0.66)
	mat("felt","aa8458" if not helper else "59574a")
	mat("cloth","466971" if not helper else "9b3e30")
	mat("hem","789391" if not helper else "bd6652")
	mat("roll","c6a065")
	mat("tape","dbcca9")
	mat("ink","2a322e")
	materials.skin.subsurf_scatter_enabled = true
	materials.skin.subsurf_scatter_strength = 0.13
	materials.skin.metallic_specular = 0.27
	var linen := preload("res://v3/acts/act3_principe/roof-linen-diffuse.jpg")
	var threads := preload("res://v3/acts/act3_principe/rough-linen-normal.png")
	for fabric in ["felt","vest","cotton","cuff","roll","cloth","trouser"]:
		# UVs on the clothes are in metres, so the thread count stays constant.
		var weave: float = {"felt":0.91,"roll":2.2,"cotton":5.0,"cuff":5.0,"cloth":3.7}.get(fabric,3.3)
		var bolt := linen
		match fabric:
			"cotton","cuff": bolt = preload("shirting.jpg")
			"vest","trouser": bolt = preload("twill.jpg")
			"cloth": bolt = preload("foulard.jpg")
		cloth(fabric,bolt,threads,0.32 if fabric=="cloth" else 0.48,weave)
		materials[fabric].roughness = 0.88 if fabric=="felt" else 0.77
		materials[fabric].texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		materials[fabric].rim_enabled = true
		materials[fabric].rim = 0.115
		materials[fabric].rim_tint = 0.71
	for hide in ["leather","strap","case","boot"]:
		cloth(hide,preload("saddle.png"),preload("res://v3/journal/assets/brown_leather_nor_gl_1k.jpg"),0.48,0.92)
		materials[hide].roughness_texture = preload("res://v3/journal/assets/brown_leather_rough_1k.jpg")
		materials[hide].roughness = 0.94
		materials[hide].metallic_specular = 0.17
	materials.leather.albedo_color = Color("82958a")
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

# --- Tailoring -------------------------------------------------------------
# Limbs use one convention: angle 0 faces away from the body, PI/2 is the
# back, PI the inside and 3PI/2 the front. The left side is a mirror image.
const FRONT := PI*1.5

# Consecutive points nearly always share a height, so keep the last slice.
var cut_rows := []
var cut_height := INF
var cut := Vector4.ZERO
var fold_source := []
var fold_height := INF
var fold_active := []

# Rows are height, half width, half depth, sideways and backward offsets.
func section(rows: Array, y: float) -> Vector4:
	if y==cut_height and is_same(rows,cut_rows): return cut
	cut_rows = rows
	cut_height = y
	var i := 0
	while i<rows.size()-2 and y>rows[i+1][0]: i += 1
	var at := func(k: int) -> Vector4:
		var r: Array = rows[clampi(k,0,rows.size()-1)]
		return Vector4(r[1],r[2],r[3] if r.size()>3 else 0.0,r[4] if r.size()>4 else 0.0)
	var t0: float = rows[i][0]
	var t1: float = rows[i+1][0]-t0
	var before: float = rows[i-1][0]-t0 if i else -t1
	var after: float = rows[i+2][0]-t0 if i+2<rows.size() else t1*2
	cut = at.call(i).cubic_interpolate_in_time(at.call(i+1),at.call(i-1),at.call(i+2),
		clampf((y-t0)/t1,0,1),t1,before,after)
	return cut

# Each fold runs from one angle and height to another, followed by its width
# and depth in metres. One flank is steep and the other rolls off, like cloth
# hanging from a point of tension.
func crease(a: float, y: float, radius: float, folds: Array) -> float:
	if y!=fold_height or not is_same(folds,fold_source):
		fold_source = folds
		fold_height = y
		fold_active = folds.filter(func(f: Array) -> bool:
			return y>minf(f[1],f[3])-3*f[4] and y<maxf(f[1],f[3])+3*f[4])
	var total := 0.0
	for f: Array in fold_active:
		var width: float = f[4]
		var run := Vector2((f[2]-f[0])*radius,f[3]-f[1])
		var p := Vector2((wrapf(a-(f[0]+f[2])*0.5,-PI,PI)+(f[2]-f[0])*0.5)*radius,y-f[1])
		var t := clampf(p.dot(run)/run.length_squared(),0,1)
		var q := p.distance_to(run*t)/width
		if q>3: continue
		var flank := clampf(run.cross(p)/(run.length()*width),-1.4,1.4)
		total += f[5]*(0.35+2.6*t*(1-t))*exp(-q*q)*(1+0.8*flank)
	return total

# The left and right garments hang differently.
func vary(folds: Array, s: float) -> Array:
	var result := []
	for i in folds.size():
		var f: Array = folds[i].duplicate()
		var shift := 0.008*sin(i*2.4+s*1.3)
		f[1] += shift*0.5
		f[3] += shift
		f[5] *= 1+0.3*sin(i*1.7+s*2.0)
		result.append(f)
	return result

# Relief takes the angle and height and returns metres outwards and upwards.
func place(rows: Array, relief: Callable, s: float, a: float, y: float, lift := 0.0) -> Vector3:
	var c := section(rows,y)
	var r: Vector2 = relief.call(a,y)
	return Vector3(s*(c.z+cos(a)*(c.x+r.x+lift)),y+r.y,c.w+sin(a)*(c.y+r.x+lift))

func tube(id: String, rows: Array, s: float, sides: int, cuts: int, relief: Callable) -> void:
	var rings := []
	for j in cuts+1:
		var y := lerpf(rows[0][0],rows[-1][0],float(j)/cuts)
		var c := section(rows,y)
		var ring := PackedVector3Array()
		for k in sides:
			var a := TAU*k/sides
			var r: Vector2 = relief.call(a if s>0 else PI-a,y)
			ring.append(Vector3(s*c.z+cos(a)*(c.x+r.x),y+r.y,c.w+sin(a)*(c.y+r.x)))
		rings.append(ring)
	shell(id,rings,true)

func smooth(_a: float, _y: float) -> Vector2:
	return Vector2.ZERO

# Normals come from the finished surface. The hollows are shaded a little to
# hold the folds together in flat daylight.
func shell(id: String, rings: Array, closed := false, flip := false) -> void:
	var st := batch(id)
	var n: int = rings[0].size()
	var last := []
	var climb := 0.0
	var girth := 0.0
	var middle: PackedVector3Array = rings[rings.size()/2]
	for k in range(1,n): girth += middle[k].distance_to(middle[k-1])
	for j in rings.size():
		var ring: PackedVector3Array = rings[j]
		var below: PackedVector3Array = rings[maxi(0,j-1)]
		var above: PackedVector3Array = rings[mini(j+1,rings.size()-1)]
		if j: climb += ring[0].distance_to(below[0])
		var line := []
		for k in n+int(closed):
			var i := k%n
			var ahead := (i+1)%n if closed else mini(i+1,n-1)
			var behind := (i+n-1)%n if closed else maxi(i-1,0)
			var normal := (above[i]-below[i]).cross(ring[ahead]-ring[behind]).normalized()
			if flip: normal = -normal
			var hollow := ((above[i]+below[i]+ring[ahead]+ring[behind])*0.25-ring[i]).dot(normal)
			var shade := clampf(0.95-hollow*90,0.62,1.0)
			var tint := Color(shade,shade,shade)
			if id in ["cotton","vest","trouser","cuff","cloth","skin"]:
				tint *= exposure_tint(id,ring[i],normal)
			line.append([ring[i],normal,Vector2(girth*k/n,-climb),tint])
			if k and j:
				var order := [last[k-1],last[k],line[k],last[k-1],line[k],line[k-1]]
				if flip: order.reverse()
				for v: Array in order: point(st,v[0],v[1],v[2],v[3])
		last = line

# Drying edges, salt and silt stay attached to the cut cloth as it bends.
# Positions are local to each pattern piece, before the skeleton is bound.
var rain := FastNoiseLite.new()

func exposure_tint(id: String, p: Vector3, normal: Vector3) -> Color:
	var patch := rain.get_noise_3dv(p*1240.0)
	var fleck := rain.get_noise_3dv(p*5700.0)
	var grain := patch*0.6+fleck*0.4
	var damp := 0.0
	var dirt := 0.0
	match id:
		"skin":
			var flush_skin := exp(-pow((p.y+0.367)/0.011,2)) + 0.3*maxf(-normal.y,0)
			return Color(0.98+grain*0.04,0.96+grain*0.08-flush_skin*0.09,0.95+grain*0.09-flush_skin*0.1)
		"cotton":
			var shoulder := smoothstep(-0.19,-0.045,p.y+patch*0.13)
			damp = 0.22*shoulder+0.09*smoothstep(-0.15,0.42,patch)
			dirt = 0.22*smoothstep(0.19,0.65,grain)*(1.0-shoulder)
		"cloth":
			damp = 0.24*smoothstep(-0.45,0.31,patch)+0.12*maxf(-normal.y,0)
		"vest":
			var rain_line := smoothstep(0.31,0.52,p.y+0.115*patch)
			damp = 0.26*rain_line+0.08*maxf(0,grain)
			dirt = 0.11*smoothstep(0.08,0.4,grain)
		"trouser":
			var knee := exp(-pow((p.y+0.43+patch*0.085)/0.095,2))*maxf(-normal.z,0)
			dirt = 0.38*knee+0.28*smoothstep(0.48,0.6,-p.y+patch*0.06)
			damp = 0.12*smoothstep(-0.1,0.43,patch)
		"cuff":
			dirt = 0.21*smoothstep(-0.38,0.27,grain)
			damp = 0.09
		_:
			damp = 0.18*smoothstep(-0.18,0.48,patch)+0.12*maxf(normal.y,0)
	var value := clampf(1.0-damp+grain*0.07,0.5,1.0)
	return Color(value-dirt*0.66,value-dirt*0.92,value-dirt)

func disc(id: String, at: Vector3, axis: Vector3, radius: float, height: float) -> void:
	var side := axis.cross(Vector3.UP if absf(axis.y)<0.9 else Vector3.RIGHT).normalized()
	var turn := Basis(side,axis,side.cross(axis))
	loft(id,at,[[0,radius,radius],[height*0.55,radius,radius],[height,radius*0.86,radius*0.86],
		[height+0.0008,0.0004,0.0004]],20,0,turn)

# A bent wire frame with a tongue, facing forwards.
func clasp(at: Vector3, half: Vector2, wire: float) -> void:
	for s in [-1,1]:
		box("brass",at+Vector3(s*half.x,0,0),Vector3(wire,half.y*2+wire,wire))
		box("brass",at+Vector3(0,s*half.y,0),Vector3(half.x*2+wire,wire,wire))
	box("brass",at+Vector3(half.x*0.42,0,-wire*0.6),Vector3(half.x*1.3,wire*0.7,wire*0.7))

# --- Torso -----------------------------------------------------------------
# Lean waist, ribs carried slightly forwards and a sloping shoulder line.
const TORSO := [[0.02,0.166,0.119,0,0.006],[0.07,0.159,0.113,0,0.004],[0.115,0.146,0.105,0,0.002],
	[0.17,0.143,0.105,0,-0.001],[0.25,0.153,0.112,0,-0.004],[0.34,0.169,0.121,0,-0.003],
	[0.42,0.177,0.122,0,0.002],[0.48,0.174,0.112,0,0.01],[0.52,0.156,0.097,0,0.017],
	[0.545,0.128,0.083,0,0.02],[0.565,0.099,0.071,0,0.02],[0.585,0.077,0.064,0,0.016]]
# The belt gathers cloth at the waist. The load drags it from the armpits.
const TORSO_FOLDS := [
	[5.95,0.152,4.95,0.188,0.009,0.007425],[5.8,0.214,4.98,0.176,0.008,0.00567],
	[3.45,0.148,4.42,0.17,0.009,0.0081],[3.6,0.186,4.3,0.209,0.008,0.0054],
	[5.9,0.435,5.16,0.352,0.011,0.00675],[3.5,0.43,4.25,0.34,0.012,0.007425],
	[5.95,0.385,5.4,0.292,0.011,0.006075],[3.4,0.36,3.98,0.262,0.011,0.00675],
	[4.76,0.264,5.4,0.236,0.007,0.00405],[4.66,0.262,4.06,0.241,0.007,0.00378],
	[0.45,0.166,1.35,0.19,0.01,0.0081],[2.75,0.162,1.85,0.207,0.01,0.0081],
	[0.35,0.4,1.25,0.32,0.013,0.0081],[2.8,0.41,1.95,0.335,0.013,0.0081]]
var waistcoat := false

func _torso_relief(a: float, y: float) -> Vector2:
	var front := maxf(0,-sin(a))
	var back := maxf(0,sin(a))
	var side := absf(cos(a))
	var r := crease(a,y,0.15,TORSO_FOLDS)
	r += 0.0075*front*exp(-pow((y-0.405)/0.055,2)-pow((side-0.42)/0.26,2))
	r += 0.008*back*exp(-pow((y-0.425)/0.065,2)-pow((side-0.45)/0.25,2))
	r -= 0.007*back*exp(-pow(side/0.16,2))*smoothstep(0.1,0.2,y)
	# Broad planes at the chest and back keep the ribcage from reading as a barrel.
	r += 0.007*pow(sin(2*a),2)*smoothstep(0.12,0.3,y)*(1-smoothstep(0.46,0.54,y))
	return Vector2(r,0)

func _wrap_torso(a: float, y: float, lift: float) -> Vector3:
	return place(TORSO,_torso_relief,1.0,a,y,lift+(0.005 if waistcoat else 0.0))

# Project a tailor's mark onto the front or back of the finished garment.
func on(x: float, y: float, lift: float, behind := false) -> Vector3:
	var a := acos(clampf(x/section(TORSO,y).x,-0.98,0.98))
	var p := _wrap_torso(a if behind else TAU-a,y,lift)
	p.x = x
	return p

# A strap bridges the hollows between folds instead of dipping into them.
func strap_on(x: float, y: float, behind := false) -> Vector3:
	return (on(x,y-0.019,0.0145,behind)+on(x,y,0.0145,behind)+on(x,y+0.019,0.0145,behind))/3.0

func neckline(y: float) -> float:
	return 0.08*pow(clampf((y-0.335)/0.22,0,1),0.85)

# Waistcoat for the observer. Kit wears a pullover shirt of the same cut.
func bodice(helper: bool) -> String:
	waistcoat = not helper
	var rings := []
	for j in range(-1,53):
		var y := lerpf(0.036,0.575 if waistcoat else 0.583,maxi(j,0)/52.0)
		var hem := 1-smoothstep(0.036,0.1,y)
		var gap := 0.0
		if waistcoat: gap = asin((neckline(y)+0.026*hem)/section(TORSO,y).x)
		var ring := PackedVector3Array()
		var cuts := 64
		for k in cuts+int(waistcoat):
			var a := FRONT+gap+(TAU-2*gap)*k/cuts
			var p := _wrap_torso(a,y,0.006*hem if j>=0 else -0.003)
			if waistcoat:
				p.y += hem*(0.014-0.034*maxf(0,-sin(a))*exp(-pow((absf(p.x)-0.042)/0.048,2)))
			ring.append(p)
		rings.append(ring)
	var id := "vest" if waistcoat else "cotton"
	shell(id,rings,not waistcoat)
	return id

# The shirt front inside the waistcoat opening.
func shirt_front() -> void:
	var rings := []
	for j in 26:
		var y := lerpf(0.3,0.584,j/25.0)
		var ring := PackedVector3Array()
		for k in 25:
			var x := (k/24.0-0.5)*1.5
			ring.append(place(TORSO,_torso_relief,1.0,FRONT+x,y,-0.002+0.0012*sin(k*2.1+3*y)))
		rings.append(ring)
	shell("cotton",rings)

func _lapel(s: float) -> void:
	var rings := []
	for j in 31:
		var t := j/30.0
		var y := lerpf(0.338,0.545,t)
		var width := 0.004+0.046*pow(minf(t/0.66,1),0.8)
		if t>0.66: width = lerpf(0.022,0.034,smoothstep(0.7,0.86,t))
		var ring := PackedVector3Array()
		for k in 6:
			var u := minf(k/4.0,1)
			var rise: float = [0.0,0.005,0.0055,0.005,0.0045,0.001][k]
			ring.append(on(s*(neckline(y)-0.002+u*width),y,rise))
		rings.append(ring)
		if j:
			var before: PackedVector3Array = rings[j-1]
			beam("binding",before[4],ring[4],0.0013)
	shell("vest",rings,false,s<0)

func _welt_pocket(x: float, y: float, half: float, slope: float) -> void:
	var rings := []
	for j in 4:
		var ring := PackedVector3Array()
		for k in 9:
			var u := k/4.0-1
			ring.append(on(x+u*half,y+slope*u+[-0.007,-0.006,0.006,0.007][j],[0,0.0045,0.0045,0][j]))
		rings.append(ring)
	shell("vest",rings)
	for k in 8: beam("binding",rings[3][k],rings[3][k+1],0.0016)

# Open collar leaves fall outside the neckerchief and rest on the lapels.
func _collar() -> void:
	var rings := []
	for j in 8:
		var u := maxf(0,(j-1)/6.0)
		var ring := PackedVector3Array()
		for k in 45:
			var around := k/22.0-1
			var a := PI*0.5+around*(PI-0.42-0.1*u)
			var front := smoothstep(0.45,1.0,absf(around))
			var stand := Vector3(0.085*cos(a),0.583-0.024*front,0.013+0.0765*sin(a))
			# Keep the collar inside the leather strap's inner edge. The points
			# turn down over the lapels while the sides clear the shoulder.
			var fall := _wrap_torso(a,0.573-0.071*pow(front,1.4),0.011)
			if absf(fall.x)>0.079:
				var x := signf(fall.x)*(0.079+0.018*tanh((absf(fall.x)-0.079)/0.018))
				var shift := absf(fall.x)-absf(x)
				fall.x = x
				fall.z += shift*sin(a)*0.62
			var p := stand.lerp(fall,u)+Vector3.UP*0.011*sin(PI*u)*(1-0.35*front)
			ring.append(p if j else p+Vector3(0,-0.012,0))
		rings.append(ring)
	rings.reverse()
	shell("cotton",rings)
	for k in 44:
		beam("cuff",rings[0][k],rings[0][k+1],0.0014)
		# A line of topstitching follows the turn of the collar points.
		var a: Vector3 = rings[0][k].lerp(rings[1][k],0.43)
		var b: Vector3 = rings[0][k+1].lerp(rings[1][k+1],0.43)
		for stitch in 4:
			beam("cuff",a.lerp(b,stitch/4.0),a.lerp(b,(stitch+0.7)/4.0),0.00046)

func _belt() -> void:
	var rings := []
	for q: Array in [[0.099,0.002],[0.099,0.0075],[0.102,0.009],[0.115,0.0095],[0.128,0.009],[0.131,0.0075],[0.131,0.002]]:
		var ring := PackedVector3Array()
		for k in 56: ring.append(_wrap_torso(TAU*k/56,q[0],q[1]))
		rings.append(ring)
	shell("leather",rings,true)
	for k in 56:
		for y in [0.1025,0.1275]:
			beam("welt",_wrap_torso(TAU*k/56,y,0.0094),_wrap_torso(TAU*(k+0.55)/56,y,0.0094),0.0011)
	clasp(on(0,0.115,0.013),Vector2(0.021,0.0195),0.0042)
	# The tongue passes through the keeper and turns down at its end.
	for x in [0.034,0.074]:
		box("leather",on(x,0.115,0.0125),Vector3(0.009,0.037,0.005),Basis(Vector3.UP,-x*3.4))
	for i in 4: oval("sole",on(0.036+i*0.012,0.115,0.0105),Vector3(0.0018,0.0018,0.0012))

# Gathered silk: an oval section with pleats that wander along its length.
func _wrap(turn: int) -> void:
	var rings := []
	for j in 27:
		var v := TAU*j/26
		var ring := PackedVector3Array()
		for k in 64:
			var a := TAU*k/64
			var front := pow(maxf(0,-sin(a+0.12)),2)
			var pleat := 0.0021*cos(5*v+2.2*sin(a+turn)+1.7*a)+0.0013*cos(9*v-3*a+turn)
			var out := (0.0085+pleat)*cos(v)
			var r := 0.0775+0.005*turn+0.002*sin(3*a+turn)+out
			var y := 0.591-0.012*turn-front*(0.021+0.012*turn)+(0.0145+pleat*1.4)*sin(v)*(1-0.28*front)
			y += 0.0044*sin(2*a+0.9*turn)+0.0017*cos(5*a+v)
			r += 0.003*cos(3*a+turn)*sin(v)+0.0018*sin(7*a-2*v)
			ring.append(Vector3(cos(a)*r,y,0.011+sin(a)*(r-0.006)))
		rings.append(ring)
	shell("cloth",rings,true)

# Kit's ends hang free. The observer tucks a full ascot into the waistcoat.
func _tail(side: float) -> void:
	var rings := []
	for j in 25:
		var t := j/24.0
		var ring := PackedVector3Array()
		for k in 21:
			var u := k/10.0-1
			var p: Vector3
			var pleat := cos(u*9.5+side+1.6*t+0.7*sin(4*t))
			if waistcoat:
				var y := 0.541-0.196*t
				var half := minf(0.013+0.036*sin(PI*minf(1,t*1.25+0.12)),neckline(y)+0.003)
				p = on(side*0.004*(1-t)+u*half,y,-0.002+0.014*pow(1-t,0.7)*(1-0.55*u*u)+0.0034*pleat*(1-0.5*t))
				p.z = minf(p.z,-0.084)
			else:
				var x := 0.012+side*0.031*t+u*(0.009+0.024*sin(t*2.35))
				var y := 0.534-(0.142-0.027*side)*t+0.02*absf(u-0.3*side)*t*t
				p = on(x,y,0.011+0.007*sin(PI*t)+0.0035*pleat+0.003*(side+1))
				p.z = minf(p.z,-0.08-0.03*t)
			ring.append(p)
		rings.append(ring)
	rings.reverse()
	shell("cloth",rings)
	if not waistcoat:
		for k in 20: beam("hem",rings[1][k],rings[1][k+1],0.002)

func wardrobe(parent: Node3D, helper: bool) -> void:
	_collar()
	for turn in 2: _wrap(turn)
	if helper:
		for s: float in [-1,1]: _tail(s)
	else:
		_tail(1)
	if helper:
		panel("leather",Vector3(-0.113,0.144,0.163),Vector3(0.12,0.091,0.047),0.025,true)
		panel("strap",Vector3(-0.113,0.177,0.213),Vector3(0.12,0.058,0.008),0.033,true)
		buckle(Vector3(-0.113,0.126,0.227),0.015)
	flush(parent,"Neckerchief")
	# The knot pulls every pleat towards the hollow of the throat.
	var knot := [[-0.02,0.009,0.007],[-0.015,0.015,0.011],[-0.004,0.0175,0.0135],[0.008,0.0165,0.0125],[0.016,0.011,0.009],[0.02,0.003,0.003]]
	var pull := func(a: float, y: float) -> Vector2: return Vector2(0.0016*cos(6*a+90*y)+0.001*sin(3*a),0)
	tube("cloth",knot,1.0,40,16,pull)
	flush(parent,"Knot").transform = Transform3D(Basis(Vector3.BACK,-0.38),Vector3(0.008,0.549,-0.079))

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
			var p := path[i]+across*x*0.0165+out*y*0.0042
			var n := (across*x*x*x*0.42+out*y*y*y).normalized()
			var wear := 0.5 + 0.5*rain.get_noise_3dv(p*1250.0)
			var tone := Color.WHITE.darkened(0.28*smoothstep(0.86,0.99,absf(x)))
			tone = tone.darkened(0.22*wear)
			tone = tone.lerp(Color("ffcc90"),0.55*wear*smoothstep(0.73,0.9,absf(x)))
			row.append([p,n,Vector2(j/20.0*0.27,distance*2.7),tone])
			if i and j:
				for q: Array in [prev[j-1],prev[j],row[j],prev[j-1],row[j],row[j-1]]:
					point(st,q[0],q[1],q[2],q[3])
		prev = row
		var next := []
		for j in 2:
			var start := path[i]+across*(2*j-1)*0.0128+out*0.0042
			if i:
				var a: Vector3 = seam[j]
				var steps := maxi(1,roundi(a.distance_to(start)/0.0065))
				for k in steps:
					beam("welt",a.lerp(start,float(k)/steps),a.lerp(start,(k+0.64)/steps),0.00074)
			next.append(start)
		seam = next

func tunic(parent: Node3D, helper: bool) -> void:
	waistcoat = not helper
	_belt()
	for side in [-1,1]:
		if helper and side==1: break
		var anchors: Array[Vector3] = []
		for j in 11:
			var y := lerpf(0.134,0.527,j/10.0)
			var t := smoothstep(0.134,0.56,y)
			var x: float = lerpf(-0.12,0.122,t) if helper else (0.086+0.034*t)*side
			# Clear the outward roll of the sleeve cap at the front of the shoulder.
			anchors.append(strap_on(x,y)+Vector3.FORWARD*0.008*smoothstep(0.48,0.527,y))
			if j==8: clasp(anchors.back()+Vector3(0,0,-0.006),Vector2(0.02,0.012),0.0038)
		var sx: float = anchors.back().x
		anchors.append_array([Vector3(sx,0.551,-0.031),Vector3(sx,0.56,0.014),Vector3(sx,0.553,0.059)])
		for y in [0.522,0.47,0.4,0.28,0.155]:
			anchors.append(strap_on(lerpf(-0.12 if helper else side*0.09,sx,smoothstep(0.155,0.5,y)),y,true))
		_sling(anchors)
	if waistcoat:
		for s: float in [-1,1]:
			_lapel(s)
			_welt_pocket(s*0.049,0.193,0.023,s*0.004)
		# Watch chain from the third button to the left pocket.
		var past := on(0.004,0.246,0.008)
		for i in range(1,29):
			var t := i/28.0
			var link := on(lerpf(0.004,-0.056,t),0.246-0.046*t-0.022*sin(PI*t),0.0075)
			if i%2: beam("brass",past,link,0.0034,0.0014)
			else: beam("brass",past,link,0.0014,0.0034)
			past = link
	# The worn edge of the button stand.
	var top := 0.336 if waistcoat else 0.52
	for i in 18:
		var y := lerpf(0.137,top,i/18.0)
		var next := lerpf(0.137,top,(i+1)/18.0)
		beam("binding" if waistcoat else "cuff",on(0.013,y,0.0008),on(0.013,next,0.0008),0.0022)
	for i in 5:
		var y := lerpf(0.152,top-0.012,i/4.0)
		disc("sole" if waistcoat else "tape",on(0,y,0.0005),Vector3.FORWARD,0.0068,0.0034)
		beam("ink",on(-0.002,y,0.0047),on(0.002,y,0.0047),0.0012)
	flush(parent,"FieldShirt")

# --- Trousers and boots ----------------------------------------------------
const PELVIS := [[-0.09,0.012,0.02,0,0.012],[-0.076,0.035,0.05,0,0.014],[-0.04,0.085,0.078,0,0.013],
	[0,0.145,0.105,0,0.009],[0.035,0.159,0.1125,0,0.006],[0.07,0.153,0.109,0,0.004],[0.1,0.142,0.101,0,0.003],[0.116,0.134,0.095,0,0.002]]
const PELVIS_FOLDS := [[4.74,-0.052,5.75,0.008,0.011,0.006],[4.68,-0.05,3.75,0.002,0.011,0.0065],
	[4.8,-0.03,5.6,0.035,0.01,0.004],[4.6,-0.026,3.65,0.04,0.01,0.0045],[4.79,-0.045,4.79,0.09,0.005,0.0035],
	[1.57,-0.06,0.6,-0.03,0.013,0.006],[1.57,-0.056,2.6,-0.02,0.013,0.006],[1.57,-0.07,1.57,0.1,0.006,-0.005]]

func seat(parent: Node3D) -> void:
	tube("trouser",PELVIS,1.0,56,18,func(a: float, y: float) -> Vector2:
		return Vector2(crease(a,y,0.14,PELVIS_FOLDS)+0.007*maxf(0,sin(a))*exp(-pow((absf(cos(a))-0.5)/0.3,2)-pow((y+0.02)/0.05,2)),0))
	flush(parent,"Pelvis")

const SHAFT := [[-0.466,0.0475,0.064,0,-0.014],[-0.445,0.0465,0.057,0,-0.008],[-0.415,0.0445,0.05,0,0.001],
	[-0.38,0.044,0.048,0,0.005],[-0.33,0.0485,0.0535,0,0.009],[-0.27,0.056,0.062,0,0.012],
	[-0.21,0.0625,0.069,0,0.012],[-0.17,0.0655,0.0715,0,0.009],[-0.148,0.067,0.073,0,0.008]]
const SHAFT_FOLDS := [[4.71,-0.43,6.1,-0.405,0.007,0.005],[4.6,-0.41,3.2,-0.388,0.007,0.005],
	[1.57,-0.402,0.2,-0.382,0.007,0.0045],[1.5,-0.384,3.1,-0.366,0.007,0.0045],[4.9,-0.392,6.2,-0.362,0.008,0.0035],
	[2.9,-0.3,1.6,-0.27,0.012,0.003],[0.3,-0.25,1.4,-0.225,0.012,0.003],[1.57,-0.45,1.57,-0.15,0.004,0.0022]]

func boot_shaft(a: float, y: float) -> Vector2:
	return Vector2(crease(a,y,0.055,SHAFT_FOLDS),0)

# Woollen puttees overlap upwards from the ankle.
func puttee(a: float, y: float) -> Vector2:
	var lap := fposmod(y/0.043-a/TAU,1.0)
	return Vector2(0.001+0.0055*smoothstep(0,0.12,lap)*(1-0.75*lap)+0.0009*sin(4*a+60*y),0)

# Lacing or tapes attached to the shin, on top of the skinned leather.
func shin_details(parent: Node3D, s: float) -> void:
	if waistcoat:
		_laces(SHAFT,boot_shaft,s,[-0.372,-0.346,-0.32,-0.294,-0.268,-0.242,-0.216,-0.192])
		var strap := [[-0.178,0.0665,0.0735,0,0.0095],[-0.176,0.0695,0.0765,0,0.0095],[-0.158,0.0705,0.0775,0,0.0085],[-0.156,0.0675,0.0745,0,0.0085]]
		tube("leather",strap,s,36,6,smooth)
		var at := place(strap,smooth,s,5.7,-0.167,0.002)
		var flat := Basis(Vector3.UP,-s*0.98)
		for q in [-1,1]:
			box("brass",at+flat*Vector3(q*0.013,0,0),Vector3(0.003,0.027,0.003),flat)
			box("brass",at+Vector3(0,q*0.012,0),Vector3(0.028,0.003,0.003),flat)
	else:
		var tie := [[-0.172,0.067,0.074,0,0.01],[-0.17,0.0715,0.078,0,0.01],[-0.158,0.072,0.0785,0,0.009],[-0.156,0.068,0.0745,0,0.009]]
		tube("felt",tie,s,32,6,smooth)
	flush(parent,"ShinKit")

func _laces(rows: Array, relief: Callable, s: float, heights: Array) -> void:
	for i in heights.size():
		var y: float = heights[i]
		for q: float in [-1,1]:
			var eye := place(rows,relief,s,FRONT+q*0.29,y,0.0015)
			disc("brass",eye,Vector3(s*q*0.29,0,-1).normalized(),0.0035,0.0014)
			if i==heights.size()-1: continue
			var middle := place(rows,relief,s,FRONT,(y+heights[i+1])*0.5,0.0045+0.0012*q)
			beam("ink",eye,middle,0.0034)
			beam("ink",middle,place(rows,relief,s,FRONT-q*0.29,heights[i+1],0.002),0.0034)

# A last with a low toe, a full ball and a narrow heel.
const LAST := [[-0.072,0.0445,0.131,0,-0.063],[-0.06,0.0475,0.1355,0,-0.0635],[-0.046,0.047,0.132,0,-0.061],
	[-0.033,0.0445,0.12,0,-0.05],[-0.02,0.042,0.103,0,-0.035],[-0.005,0.04,0.0865,0,-0.0215],
	[0.012,0.039,0.073,0,-0.012],[0.035,0.0395,0.061,0,-0.005],[0.058,0.04,0.055,0,-0.001]]
const VAMP := [[3.9,-0.022,5.5,-0.016,0.005,0.003],[4.0,-0.036,5.4,-0.03,0.005,0.0022],
	[3.6,0.004,4.7,0.02,0.007,0.003],[5.8,0.0,4.8,0.014,0.007,0.003],[0.4,0.02,1.5,0.03,0.007,0.003],[2.8,0.018,1.7,0.034,0.007,0.003]]

func upper(a: float, y: float) -> Vector2:
	var low := 1-smoothstep(-0.05,0.0,y)
	var c := section(LAST,y)
	var z := c.w+c.y*sin(a)
	var r := 0.0055*low*(exp(-pow(wrapf(a-5.25,-PI,PI)/0.5,2))+0.7*exp(-pow(wrapf(a-4.15,-PI,PI)/0.45,2)))
	r -= 0.0045*low*(exp(-pow(wrapf(a-0.75,-PI,PI)/0.5,2))+exp(-pow(wrapf(a-2.4,-PI,PI)/0.5,2)))
	r += 0.0018*smoothstep(-0.13,-0.134,z)+0.0014*smoothstep(0.022,0.028,z)*(1-smoothstep(0.0,0.004,y))
	return Vector2(r+crease(a,y,0.07,VAMP),0)

func shoe(s: float) -> void:
	tube("boot",LAST,s,48,26,upper)
	_laces(LAST,upper,s,[-0.014,0.002,0.02,0.04])
	var rings := []
	var edge := func(k: float, out: float, y: float) -> Vector3:
		var a := TAU*k/56
		var p := place(LAST,upper,s,a if s>0 else PI-a,-0.064,out)
		# A separate heel, a raised waist and a little spring under the toe.
		var lift := 0.013*smoothstep(0.02,0.014,p.z)*smoothstep(-0.062,-0.03,p.z)+0.007*smoothstep(-0.13,-0.2,p.z)
		p.y = y+(lift if y<-0.08 else 0.0)
		return p
	for q: Array in [[-0.043,-0.0885],[-0.002,-0.089],[0.003,-0.0865],[0.004,-0.0745],[0.0075,-0.073],[0.0075,-0.0665],[-0.002,-0.0645]]:
		var ring := PackedVector3Array()
		for k in 56: ring.append(edge.call(k,q[0],q[1]))
		rings.append(ring)
	shell("sole",rings,true)
	for k in 56: beam("welt",edge.call(k,0.0045,-0.0652),edge.call(k+0.6,0.0045,-0.0652),0.0014)

# --- Hands -----------------------------------------------------------------
# Thenar and heel of the hand on the inside, tendons fanning to the knuckles.
const PALM := [[-0.046,0.005,0.028],[-0.041,0.0105,0.0365],[-0.03,0.0138,0.041],[-0.01,0.0148,0.0415],
	[0.01,0.0156,0.0385],[0.03,0.016,0.0305],[0.045,0.018,0.028],[0.065,0.022,0.0295]]
const TENDONS := [[-0.8,-0.032,-0.3,0.04,0.0038,0.0017],[-0.24,-0.034,-0.1,0.04,0.0036,0.0017],
	[0.24,-0.033,0.12,0.04,0.0036,0.0015],[0.8,-0.028,0.36,0.036,0.0036,0.0013],[0.55,-0.012,-0.1,0.018,0.0035,0.0011]]

func palm_relief(a: float, y: float) -> float:
	var r := crease(a,y,0.034,TENDONS)
	var mound := func(at: float, height: float, wide: float, tall: float) -> float:
		return exp(-pow(wrapf(a-at,-PI,PI)/wide,2)-pow((y-height)/tall,2))
	r += 0.0105*mound.call(3.95,0.012,0.62,0.023)+0.005*mound.call(2.35,0.014,0.55,0.026)
	r += 0.0035*mound.call(PI,-0.031,1.1,0.008)-0.0035*mound.call(PI,-0.008,0.6,0.013)
	for j in 4: r += 0.0042*mound.call([-0.8,-0.24,0.24,0.8][j],[-0.031,-0.034,-0.032,-0.027][j],0.17,0.0075)
	return r

# Both ends are rounded about their joint, so a closed fist has no gap.
func phalanx(s: float, length: float, w: float) -> void:
	tube("skin",[[-length-w*0.96,w*0.24,w*0.24],[-length-w*0.7,w*0.7,w*0.68],[-length,w,w*0.97],
		[-length+0.011,w*0.9,w*0.88],[-length*0.4,w*0.95,w*0.92],[-0.004,w*1.03,w],[0.008,w*0.8,w*0.85]],s,14,14,
		func(a: float, y: float) -> Vector2:
			return Vector2(0.0009*maxf(0,cos(a))*sin(y*2600)*exp(-pow((y+length)/0.004,2))-0.0012*maxf(0,-cos(a))*exp(-pow((y+length*0.42)/0.0016,2)),0))

func fingertip(s: float, length: float, w: float) -> void:
	var rows := [[-length*1.1,w*0.02,w*0.02,-w*0.26],[-length*1.075,w*0.42,w*0.46,-w*0.25],[-length,w*0.68,w*0.74,-w*0.2],
		[-length*0.84,w*0.8,w*0.83,-w*0.1],[-length*0.62,w*0.8,w*0.8],[-length*0.49,w*0.89,w*0.86],
		[-length*0.3,w*0.84,w*0.83],[-length*0.06,w*0.95,w*0.93],[w*0.62,w*0.7,w*0.7],[w*0.94,w*0.16,w*0.16]]
	var pad := func(a: float, y: float) -> Vector2:
		var inside := maxf(0,-cos(a))
		return Vector2(w*0.13*inside*exp(-pow((y+length*0.84)/0.008,2))-0.001*inside*exp(-pow((y+length*0.5)/0.0016,2)),0)
	tube("skin",rows,s,14,18,pad)
	_nail(rows,s,0.0,0.92,-length*1.05,-length*0.74)

func thumb(s: float) -> void:
	var rows := [[-0.069,0.0003,0.0003],[-0.0665,0.0052,0.0055],[-0.058,0.0092,0.0086],[-0.047,0.0104,0.0094],
		[-0.036,0.0098,0.0092],[-0.029,0.011,0.0106],[-0.014,0.0122,0.0122],[0,0.0142,0.0152],[0.012,0.012,0.013],[0.02,0.004,0.004]]
	tube("skin",rows,s,16,20,func(a: float, y: float) -> Vector2:
		return Vector2(0.0016*maxf(0,sin(a))*exp(-pow((y+0.052)/0.01,2))-0.001*maxf(0,sin(a))*exp(-pow((y+0.031)/0.0018,2)),0))
	_nail(rows,s,FRONT,0.88,-0.0655,-0.05)

func _nail(rows: Array, s: float, facing: float, half: float, tip: float, root: float) -> void:
	var rings := []
	for j in 7:
		var ring := PackedVector3Array()
		var t := j/6.0
		for k in 9:
			var u := k/4.0-1
			var y := lerpf(tip,root,t)+(root-tip)*0.22*u*u*(1 if j<3 else -1)*absf(t-0.5)*2
			ring.append(place(rows,smooth,s,facing+u*half,y,0.0007*(1-u*u*0.8)))
		rings.append(ring)
	shell("nail",rings,false,s<0)

# A trench watch worn on the outside of the left wrist.
func trench_watch(parent: Node3D, s: float) -> void:
	tube("strap",[[-0.262,0.0245,0.0312],[-0.26,0.0272,0.0338],[-0.244,0.0278,0.0344],[-0.242,0.0252,0.0318]],s,30,5,smooth)
	var face := Vector3(s*0.027,-0.251,0)
	var out := Vector3(s,0,0)
	disc("brass",face,out,0.0185,0.0068)
	disc("tape",face+out*0.0062,out,0.0152,0.0014)
	for i in 12:
		var d := Vector3(0,cos(i*TAU/12),sin(i*TAU/12))
		beam("ink",face+out*0.0084+d*0.0115,face+out*0.0084+d*0.0138,0.0011)
	beam("ink",face+out*0.0088,face+out*0.0088+Vector3(0,0.0075,0.003),0.0014)
	beam("ink",face+out*0.0088,face+out*0.0088+Vector3(0,0.004,-0.0105),0.001)
	oval("brass",face+Vector3(s*0.003,0,-0.0205),Vector3(0.0028,0.0028,0.0032))
	flush(parent,"Watch")
