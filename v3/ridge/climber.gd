extends Node3D
## Articulated figures. Local forward is -Z. Legs are two-link chains with
## the stride driven by metres travelled rather than absolute game time.
const G = preload("geometry.gd")
var g := G.new()
var hips := Node3D.new()
var chest := Node3D.new()
var head := Node3D.new()
var thighs := []
var calves := []
var arms := []
var forearms := []
var boots := []
var pack: MeshInstance3D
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
	g.mat("skin","b77352" if kit else "bf805d",0.58)
	g.mat("cheek","97533c")
	g.mat("brow","39221b")
	g.mat("iris","241918")
	g.mat("eye","d3baa1")
	g.mat("hair","683020" if kit else "38281e")
	g.mat("locks","85432c" if kit else "503627")
	g.mat("cotton","e4d4ad" if kit else "ece1cc")
	g.mat("cuff","c5b598")
	g.mat("vest","3b4141")
	g.mat("trouser","555047" if kit else "684f3f")
	g.mat("seam","423126")
	g.mat("leather","44291e",0.43)
	g.mat("strap","733d21",0.55)
	g.mat("case","e29b26",0.44)
	g.mat("case_edge","b1681d")
	g.mat("sole","201b1b")
	g.mat("brass","edb451",0.28,0.62)
	g.mat("felt","c9ad7d")
	var linen := preload("res://v3/acts/act3_principe/roof-linen-diffuse.jpg")
	var threads := preload("res://v3/acts/act3_principe/rough-linen-normal.png")
	for fabric in ["felt","trouser","vest","cotton","cuff","case","case_edge"]:
		g.cloth(fabric,linen,threads,1.4,0.55)
	g.cloth("strap",preload("res://v3/journal/assets/brown_leather_albedo_1k.jpg"),preload("res://v3/journal/assets/brown_leather_nor_gl_1k.jpg"),0.95,0.38)
	g.materials.strap.albedo_color = Color("ffcc92")
	g.materials.cotton.albedo_color = Color("fff8e7")
	add_child(hips)
	hips.add_child(chest)
	chest.add_child(head)
	head.position.y = 0.63
	g.loft("trouser",Vector3.ZERO,[[-0.055,0.11,0.09],[0.01,0.178,0.127],[0.12,0.167,0.115],[0.165,0.14,0.10]],18,0.065)
	g.loft("leather",Vector3.ZERO,[[0.1,0.174,0.122],[0.145,0.17,0.121]],20)
	g.box("brass",Vector3(0,0.12,-0.122),Vector3(0.055,0.03,0.01))
	g.flush(hips)
	g.loft("cotton" if kit else "vest",Vector3.ZERO,[[0.08,0.16,0.117],[0.12,0.178,0.13],[0.16,0.17,0.115],[0.22,0.155,0.113],[0.25,0.16,0.122],[0.34,0.19,0.138],[0.425,0.207,0.145],[0.49,0.213,0.12],[0.54,0.19,0.106],[0.59,0.075,0.073]],20,0.045)
	g.loft("skin",Vector3.ZERO,[[0.52,0.079,0.077],[0.67,0.065,0.071]],14)
	g.loft("cotton",Vector3.ZERO,[[0.55,0.12,0.11],[0.605,0.089,0.093],[0.608,0.071,0.07]],16)
	for side: float in [-1.0,1.0]:
		var strap := "leather" if kit else "strap"
		var top := Vector3(side*0.135,0.575,-0.017)
		var mid := Vector3(side*0.132,0.405,-0.122)
		g.beam(strap,top,mid,0.017,0.038)
		g.beam(strap,mid,Vector3(side*0.09,0.14,-0.11),0.018,0.036)
		g.beam(strap,top,Vector3(side*0.15,0.48,0.103),0.018,0.034)
		g.beam(strap,Vector3(side*0.15,0.48,0.103),Vector3(side*0.068,0.13,0.123),0.023,0.036)
		g.box("brass",mid,Vector3(0.043,0.024,0.013))
	for h in 5:
		g.oval("brass",Vector3(0,0.2+0.066*h,-0.124-0.006*h),Vector3.ONE*0.008)
	g.flush(chest)
	if not kit:
		g.box("case",Vector3(0,0.337,0.2),Vector3(0.399,0.39,0.169))
		g.box("case_edge",Vector3(0,0.482,0.204),Vector3(0.409,0.105,0.184))
		g.box("case",Vector3(0,0.489,0.209),Vector3(0.413,0.103,0.185))
		g.box("strap",Vector3(0,0.573,0.217),Vector3(0.122,0.018,0.022))
		for side: float in [-1.0,1.0]:
			var x := side*0.12
			g.box("strap",Vector3(side*0.055,0.55,0.217),Vector3(0.019,0.047,0.022))
			g.box("leather",Vector3(x,0.34,0.302),Vector3(0.038,0.4,0.014))
			g.box("leather",Vector3(x,0.538,0.212),Vector3(0.039,0.009,0.187))
			g.box("brass",Vector3(x,0.4,0.315),Vector3(0.054,0.052,0.011))
			g.box("strap",Vector3(x,0.398,0.323),Vector3(0.036,0.028,0.005))
			for y: float in [0.16,0.511]:
				g.box("leather",Vector3(0.181*side,y,0.293),Vector3(0.043,0.04,0.021))
				g.oval("brass",Vector3(0.18*side,y,0.308),Vector3.ONE*0.007)
		g.box("leather",Vector3(0,0.238,0.292),Vector3(0.139,0.076,0.008))
		g.box("brass",Vector3(0,0.238,0.298),Vector3(0.123,0.054,0.005))
		for k in 6:
			g.box("leather",Vector3(-0.041+0.016*k,0.238,0.302),Vector3(0.01,0.015 if k%2 else 0.024,0.002))
		for k in 12:
			g.box("cuff",Vector3(-0.18+0.032*k,0.448,0.306),Vector3(0.019,0.002,0.003))
		pack = g.flush(chest,"GlassPlates")
	_face()
	for side: float in [-1.0,1.0]:
		_limbs(side)
	pose(0,0,false,0,0)

func _face() -> void:
	g.loft("skin",Vector3.ZERO,[[-0.021,0.037,0.042,0,-0.063],[0,0.065,0.069,0,-0.041],[0.044,0.084,0.089,0,-0.017],[0.095,0.093,0.102],[0.13,0.092,0.104],[0.17,0.085,0.096],[0.211,0.049,0.055]],22)
	g.loft("skin",Vector3(0,0.047,-0.104),[[0,0.017,0.016],[0.017,0.016,0.021],[0.062,0.009,0.006]])
	g.oval("cheek",Vector3(0,0.027,-0.109),Vector3(0.028,0.004,0.005))
	for s: float in [-1.0,1.0]:
		g.oval("skin",Vector3(s*0.093,0.077,0.012),Vector3(0.017,0.032,0.018))
		g.oval("eye",Vector3(s*0.037,0.091,-0.094),Vector3(0.019,0.006,0.006))
		g.oval("iris",Vector3(s*0.036,0.091,-0.099),Vector3(0.006,0.006,0.003))
		g.oval("brow",Vector3(s*0.039,0.108,-0.096),Vector3(0.026,0.006,0.006),Basis(Vector3.BACK,s*0.12))
	g.oval("hair",Vector3(0,0.148,0.02),Vector3(0.105,0.099,0.119),Basis.IDENTITY,18)
	for i in 84:
		var a := i*2.39996
		var b := acos(1.0-1.54*i/84.0)
		var off := Vector3(cos(a)*sin(b)*0.093,cos(b)*0.094+0.139,sin(a)*sin(b)*0.113+0.019)
		if off.z < -0.025 and off.y < 0.161: continue
		var tuft := Vector3(0.028,0.036,0.025) if kit else Vector3(0.022,0.036,0.018)
		g.oval("hair" if i%4 else "locks",off,tuft,Basis(Vector3.RIGHT,0.65+sin(a)*0.6)*Basis(Vector3.BACK,-0.44),6)
	if not kit:
		var tilt := Basis(Vector3.RIGHT,0.11)
		g.loft("felt",Vector3.ZERO,[[0.141,0.116,0.132],[0.154,0.19,0.212],[0.163,0.193,0.215],[0.173,0.123,0.139],[0.196,0.119,0.132],[0.26,0.107,0.122],[0.273,0.09,0.1],[0.274,0.002,0.002]],30,0.026,tilt)
		g.loft("leather",Vector3.ZERO,[[0.168,0.128,0.145],[0.202,0.122,0.136]],30,0.013,tilt)
		g.box("brass",Vector3(0.067,0.179,0.124),Vector3(0.032,0.025,0.008),Basis(Vector3.UP,0.51))
	g.flush(head)

func _limbs(s: float) -> void:
	var thigh := joint(hips,Vector3(s*0.091,0,0))
	var calf := joint(thigh,Vector3(0,-0.434,0))
	var boot := joint(calf,Vector3(0,-0.438,0))
	thighs.append(thigh)
	calves.append(calf)
	boots.append(boot)
	g.loft("trouser",Vector3.ZERO,[[-0.486,0.04,0.05],[-0.441,0.074,0.082],[-0.402,0.072,0.075],[-0.38,0.084,0.087],[-0.31,0.082,0.091],[-0.15,0.099,0.114],[-0.037,0.102,0.121],[0.049,0.079,0.092]],16,0.09)
	g.flush(thigh)
	g.loft("trouser",Vector3.ZERO,[[-0.174,0.06,0.067],[-0.139,0.09,0.084],[-0.1,0.078,0.082],[-0.07,0.086,0.084],[0,0.07,0.077],[0.03,0.067,0.066]],14,0.11)
	g.loft("leather",Vector3.ZERO,[[-0.459,0.055,0.059],[-0.396,0.061,0.07],[-0.367,0.056,0.066],[-0.273,0.069,0.076],[-0.179,0.079,0.082],[-0.152,0.076,0.079]],14,0.044)
	for y in [-0.17,-0.36]:
		g.loft("strap",Vector3(0,y,0),[[0,0.084 if y > -0.2 else 0.065,0.085 if y > -0.2 else 0.074],[0.022,0.082 if y > -0.2 else 0.064,0.084 if y > -0.2 else 0.073]])
	g.flush(calf)
	g.loft("sole",Vector3.ZERO,[[-0.089,0.064,0.14,0,-0.066],[-0.064,0.075,0.161,0,-0.066]],16)
	g.loft("leather",Vector3.ZERO,[[-0.068,0.073,0.157,0,-0.065],[-0.025,0.072,0.149,0,-0.06],[0.01,0.063,0.101,0,-0.022],[0.053,0.053,0.064]],16)
	for k in 3:
		g.box("strap",Vector3(0,0.022-k*0.013,-0.068-k*0.027),Vector3(0.082,0.009,0.011))
	g.flush(boot)
	var arm := joint(chest,Vector3(0.204*s,0.49,0))
	var elbow := joint(arm,Vector3(0,-0.318,0))
	arms.append(arm)
	forearms.append(elbow)
	g.loft("cotton",Vector3.ZERO,[[-0.349,0.053,0.061],[-0.287,0.076,0.086],[-0.254,0.071,0.075],[-0.234,0.077,0.084],[-0.22,0.064,0.071],[-0.141,0.072,0.081],[-0.08,0.08,0.09],[0.012,0.079,0.087],[0.044,0.058,0.067],[0.065,0.015,0.021]],14,0.091)
	g.flush(arm)
	g.loft("skin",Vector3.ZERO,[[-0.304,0.031,0.039],[-0.242,0.033,0.034],[-0.117,0.048,0.057],[-0.075,0.052,0.059],[0,0.051,0.057]])
	g.loft("cuff",Vector3.ZERO,[[-0.069,0.067,0.071],[-0.05,0.073,0.078],[-0.016,0.07,0.075],[0.025,0.061,0.067]],12,0.075)
	g.oval("skin",Vector3(0,-0.333,-0.003),Vector3(0.033,0.069,0.047))
	for i in 4:
		g.oval("skin",Vector3(-s*0.012,-0.389+absf(i-1.8)*0.007,-0.032+i*0.02),Vector3(0.016,0.041,0.012),Basis(Vector3.BACK,-s*0.45),7)
	g.oval("skin",Vector3(-s*0.016,-0.344,-0.045),Vector3(0.019,0.039,0.017),Basis(Vector3.BACK,-s*0.6))
	g.flush(elbow)

func pose(delta: float, speed: float, air: bool, reach: float, brace: float) -> void:
	breath += delta
	var run := clampf(speed/4.6,0,1)
	phase += delta*speed*TAU/lerpf(1.45,3.25,run)
	var wave := sin(phase)
	hips.position.y = 0.95-0.048*run*absf(wave)-0.18*reach-0.12*brace+0.003*sin(3*breath)
	chest.rotation = Vector3(-0.065-0.25*run-0.52*reach-0.23*brace,0.2*wave*run,0.047*run*cos(phase))
	head.rotation.x = -chest.rotation.x*0.72
	head.rotation.y = -chest.rotation.y+0.072*sin(1.6*breath)
	for i in 2:
		var s := 2.0*i-1.0
		var swing := s*wave*run
		var flex := 0.28+run*maxf(0,-s*cos(phase))*1.05+reach*0.92+brace*0.6
		var lift := 0.51*swing+0.5*flex
		if air:
			lift = 0.45+0.65*s
			flex = 0.93
		thighs[i].rotation.x = lift
		calves[i].rotation.x = -flex
		boots[i].rotation.x = (flex-lift)*0.77-0.19*run
		arms[i].rotation = Vector3(-0.28-swing*0.79,0,s*(0.15+0.12*run))
		forearms[i].rotation.x = 0.37+run*0.83
		if air:
			arms[i].rotation = Vector3(0.5+s*0.79,0,s*0.74)
			forearms[i].rotation.x = 0.56
		if reach>0:
			arms[i].rotation.x = lerpf(arms[i].rotation.x,2.03 if i else 1.2,reach)
			forearms[i].rotation.x = 0.22
