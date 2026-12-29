extends "geometry.gd"
## Three storeys of growth: fern banks, palms, then the broad crowns over
## the ravine. All distances are local to the same survey as coast.gd.

func plant(stage: Node3D) -> void:
	rng.seed = 3151919
	# Keep the western view to the volcanic needle open at the first jump.
	# Taller crowns frame the forks, with the tallest trunks below the trail.
	var section := 0
	for tree in [
			[-4.4,-5,2,11.6], [3.48,-1,3.7,8.1], [4.25,-1,13.9,10.5],
			[-4.6,-5,16,12.4], [3.8,0,19.6,8.6], [-3.45,-5,26.7,14.9],
			[5.7,1,28.3,10.5], [-7,-3.5,35.5,12.1], [7.45,1,37.1,11.9],
			[6.06,1,47.4,9.64], [-6.9,-4.4,52.4,15.8], [4.78,0.7,58.0,13.7],
			[-5.5,-4,60.3,16.5], [4.6,1,69.1,11.8], [-4.7,-3,77.56,15.3],
			[4.48,1,80.8,12.2], [3.36,3.6,86.3,9.72], [4.3,3,98.72,13.7],
			[-4.94,-1,102.31,15.8], [13,6,107,12], [-8.24,6,117.43,9.5]]:
		var base := Vector3(tree[0],tree[1],-tree[2])
		_tree(base,tree[3])
		if tree[2]>=(section+1)*16.0:
			flush(stage,"Overstorey"+str(section))
			section+=1
	if not batches.is_empty(): flush(stage,"Overstorey"+str(section))
	for band in 6:
		_bank(band)
		flush(stage,"Grove"+str(band))
	for i in 16:
		rosette(Vector3(i*1.34-8,7,-119),rng.randf_range(1.55,3.1))
	flush(stage,"Cacao")

func _bank(band: int) -> void:
	for j in 15:
		var d := band*18.0+j*1.2-1.5+rng.randf_range(-0.33,0.33)
		if absf(d-9)<4.2 or absf(d-72)<4.1 or absf(d-92.5)<4.7: continue
		var y := 0.0 if d<21 else 1.65
		y += 1.8*smoothstep(56,63,d)+(1.7 if d>=82 else 0.0)+2.1*smoothstep(97,105,d)
		for side: int in [-1,1]:
			var x := side*2.96
			if d>=21 and d<29: x+=1.6
			if d>=29 and d<56: x=5.96*side
			if d>=35 and d<49:
				if side<0 or absf(d-42)<2.62: continue
				x=5.31
			if d>=56 and d<63: x-=0.6
			if d>82 and d<88: x=2.03*side
			if d>62 and d<68 and side<0: continue
			if side<0 and (absf(d-21)<3.2 or absf(d-82)<3.2 or d<5.5): continue
			var p := Vector3(x,y-0.14,-d)
			var size := rng.randf_range(0.63,1.35)
			if side>0 or j%3!=0:
				rosette(p,size)
				_feather(p+Vector3(-0.19*side,0.13,0.29),rng.randf()*TAU,size*0.87,0.26,11)
			if (j+band)%5==0:
				var h := rng.randf_range(2.33,5.53)
				# Let the camera pass under the crown on the high steps
				# and the final uphill run, even with the companion in frame.
				if (d>32 and d<50) or d>96: h=maxf(h,4.9)
				var root := p+Vector3(0,-0.75,0)
				var crown := p+Vector3(side*rng.randf_range(-0.34,0.56),h,0.61)
				_cane(root,crown,Vector3(-0.44*side,0.17,-0.18),0.16,0.082)
				_palm(crown,rng.randf_range(1.76,3.12))
			if j%6==2: _spikes(p-Vector3.RIGHT*0.26*side)
	# The deep bank is a different layer, visible through the crowns on turns.
	for j in 9:
		var d := band*18+j*2.0
		var base := Vector3(-rng.randf_range(8.5,17.6),-7.9,-d)
		var crown := base+Vector3(0.69,rng.randf_range(2.6,7.14)+0.064*d,-0.34)
		_cane(base,crown,Vector3(0.5,0.1,-0.51),0.24,0.12)
		_palm(crown,3.66)

# Curved tapered stem, oriented across the tangent. Bark grain follows length.
func _cane(a: Vector3, b: Vector3, bend: Vector3, r: float, end: float) -> void:
	var count := 9 if r>0.095 else 5
	var st := batch("bark")
	var axis := (b-a).normalized()
	var cross := Vector3.RIGHT if absf(axis.x)<0.85 else Vector3.FORWARD
	var u := axis.cross(cross).normalized()
	var v := axis.cross(u)
	var previous := PackedVector3Array()
	var segments := 7 if r>0.09 else 5
	for j in segments+1:
		var t := float(j)/segments
		var center := a.lerp(b,t)+bend*sin(PI*t)
		var radius := lerpf(r,end,t)*(1.0+0.055*sin(t*23.0))
		var ring := PackedVector3Array()
		for k in count+1:
			var angle := TAU*(k%count)/count
			var normal := u*cos(angle)-v*sin(angle)
			ring.append(center+normal*radius)
			if k and j:
				var uv := Vector2(t*a.distance_to(b)*0.64,float(k)/count)
				var du := Vector2(a.distance_to(b)*0.64/segments,0)
				var dv := Vector2(0,1.0/count)
				var shade := Color("78644d").lerp(Color("d6d4b9"),t)
				var prev := (ring[k-1]-center).normalized()
				point(st,previous[k-1],prev,uv-du-dv,shade)
				point(st,previous[k],normal,uv-du,shade)
				point(st,ring[k],normal,uv,shade)
				point(st,previous[k-1],prev,uv-du-dv,shade)
				point(st,ring[k],normal,uv,shade)
				point(st,ring[k-1],prev,uv-dv,shade)
		previous = ring

func _tree(p: Vector3, h: float) -> void:
	var bend := Vector3(-0.43*signf(p.x),0,0.41)
	var fork := p+Vector3(rng.randf_range(-0.65,0.75),h*0.68,0.24)
	_cane(p,fork,bend,0.49,0.23)
	for i in 4:
		var spread := Vector3(cos(i*2.4),0,sin(i*2.4))
		_cane(p+Vector3.UP*1.86,p+spread*1.29,spread*0.24,0.23,0.072)
	for j in 6:
		var a := j*2.4+p.z
		var radial := Vector3(cos(a),0,sin(a))
		var branch := fork+radial*rng.randf_range(1.3,3.2)+Vector3.UP*rng.randf_range(1.18,3.32)
		_cane(fork,branch,Vector3(0.22,-0.64,-0.07),0.18,0.053)
		for k in 6:
			var twig := branch+Vector3(cos(k*2.4),rng.randf_range(-0.18,1.01),sin(k*2.4))*1.11
			_cane(branch,twig,Vector3.DOWN*0.19,0.045,0.014)
			for i in 10:
				var s := rng.randf_range(0.61,1.36)
				var yaw := i*2.4+a
				_blade(twig,yaw,s,s*0.225,rng.randf_range(-0.56,0.53),_tone(),3)
		if j%2==0:
			_trailer(branch,h*0.39)
	# Lianas join the branch crotches and trail down the trunk.
	_cane(fork,p.lerp(fork,0.43),Vector3(-1.08*signf(p.x),-0.41,0.42),0.037,0.018)
	rosette(p.lerp(fork,0.67)+bend*0.9,1.55)

func _trailer(at: Vector3, length: float) -> void:
	var tip := at+Vector3(0.26,-length,0.31)
	var bend := Vector3(-0.28,0.14,0.23)
	_cane(at,tip,bend,0.023,0.005)
	for i in ceili(length*6):
		var t := i/(length*6)
		var p := at.lerp(tip,t)+bend*sin(t*PI)
		var s := rng.randf_range(0.14,0.44)*(1.0-0.48*t)
		_blade(p,2.4*i,s,0.27*s,-0.83,_tone(),3)

func mantle(p: Vector3, size: float, length: float) -> void:
	rosette(p,size)
	for i in 4:
		var a := i*1.19+1.38
		_feather(p,a,size*rng.randf_range(0.86,1.33),rng.randf_range(-0.72,0.16),12)
	if length>0.0: _trailer(p,length)

func _tone() -> Color:
	var c := Color("518e94").lerp(Color("f9ee7c"),rng.randf())
	return c.darkened(rng.randf_range(0.0,0.23))

func rosette(p: Vector3, size: float) -> void:
	for i in 8:
		var yaw := i*2.4+p.z+rng.randf_range(-0.27,0.27)
		var l := rng.randf_range(0.68,1.23)*size
		_blade(p,yaw,l,l*rng.randf_range(0.097,0.214),-0.47+i*0.19,_tone(),8)

func _blade(p: Vector3, yaw: float, l: float, width: float, lift: float, tint: Color, n: int) -> void:
	var dir := Vector3(cos(yaw),0,sin(yaw))
	var across := dir.cross(Vector3.UP)
	var st := batch("leaf")
	var last := p
	var prev := [p,p]
	var turn := rng.randf_range(-0.46,0.46)
	for i in range(1,n+1):
		var t := float(i)/n
		var now := p+l*(dir*t+across*(turn*0.45*t*t)+Vector3.UP*(lift*t+0.36*sin(t*PI)))
		var w := width*pow(sin(t*3.14),0.64)
		var along := now-last
		var c0 := tint
		var c1 := tint
		c0.a = (i-1.0)/n
		c1.a = t
		for k in 2:
			var side := 1.0 if k else -1.0
			var rib := across*side+Vector3.UP*(-0.32+turn*side*t)
			var edge := now+rib*w*rng.randf_range(0.87,1.0)
			var normal := rib.cross(along).normalized()*side
			var s := 0.5+0.48*side
			var v := 1.0-t
			var old := v+1.0/n
			# Same winding on the two halves of the folded leaf.
			if k:
				point(st,last,normal,Vector2(0.5,old),c0)
				point(st,now,normal,Vector2(0.5,v),c1)
				point(st,edge,normal,Vector2(s,v),c1)
				point(st,last,normal,Vector2(0.5,old),c0)
				point(st,edge,normal,Vector2(s,v),c1)
				point(st,prev[k],normal,Vector2(s,old),c0)
			else:
				point(st,last,normal,Vector2(0.5,old),c0)
				point(st,prev[k],normal,Vector2(s,old),c0)
				point(st,edge,normal,Vector2(s,v),c1)
				point(st,last,normal,Vector2(0.5,old),c0)
				point(st,edge,normal,Vector2(s,v),c1)
				point(st,now,normal,Vector2(0.5,v),c1)
			prev[k] = edge
		last = now

func _palm(p: Vector3, size: float) -> void:
	for i in 11:
		_feather(p,i*2.4+p.z,size*rng.randf_range(0.74,1.18),-0.63+i*0.121,16)

func _feather(p: Vector3, yaw: float, l: float, lift: float, n: int) -> void:
	var out := Vector3(cos(yaw),0,sin(yaw))
	var across := out.cross(Vector3.UP)
	var root := p
	var tint := _tone()
	for j in range(1,n+1):
		var t := float(j)/n
		var next := p+l*(out*t+Vector3.UP*(0.39*sin(t*2.77)+lift*t))
		var mid := root.lerp(next,0.48)
		var w := 0.011*l*(1.0-0.63*t)*across
		tint.a = t
		quad("leaf",root-w,next-w,next+w,root+w,tint,Rect2(0.49,0,0.025,1))
		for s: int in [-1,1]:
			var size := l*(0.046+sin(PI*t)*0.161)
			var tip := mid+size*(across*s+0.59*out-Vector3.UP*(0.41+0.22*sin(j*2.37+s)))
			var fold := mid.lerp(tip,0.55)+Vector3.UP*size*0.17
			var delta := (next-root)*0.39
			quad("leaf",root,next,fold+delta,fold-delta,tint,Rect2(0.34,0.43,0.25,0.48))
			quad("leaf",fold-delta,fold+delta,tip,tip-0.11*delta,tint,Rect2(0.34,0,0.25,0.43))
		root = next

func _spikes(p: Vector3) -> void:
	for j in 4:
		var tip := p+Vector3(rng.randf_range(-0.37,0.36),rng.randf_range(0.54,1.12),rng.randf_range(-0.31,0.36))
		beam("fern",p,tip,0.013)
		for i in 6:
			var root := tip-Vector3.UP*0.049*i
			var dir := Vector3(0.068*(1-2*(i%2)),0.085,0.031)
			var basis := Basis(Vector3.BACK,-signf(dir.x)*0.75)
			oval("red",root+dir*0.5,Vector3(0.033,0.078,0.032),basis,5)
			oval("ochre",root+dir,Vector3(0.017,0.037,0.018),basis,5)
