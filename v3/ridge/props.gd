extends "geometry.gd"
## Expedition equipment and timber supports. The spring lifts out of the
## fitted tray. All the rest of the box stays behind on the terrace.
const CHEST := Vector3(4.26,2.5,-43.55)
const SPRING := CHEST+Vector3(-0.13,0.499,0)
const TEAK := Color("6f4c33")             # oiled teak
const TEAK_EDGE := Color("8d6644")        # rubbed corners and lid lip
const TEAK_WORN := Color("a9835c")        # handle wells and the front sill
const STENCIL := Color("e9dcbf")

func supplies(coast) -> void:
	materials = coast.materials
	rng.seed = 1919
	var p := CHEST
	var w := 0.76
	var d := 0.54
	var h := 0.5
	# Carcass: four dovetailed walls and a floor, not a solid block, so the
	# interior reads as empty once the spring is taken.
	box("plank",p+Vector3.UP*0.02,Vector3(w,0.04,d),Basis.IDENTITY,TEAK,0.97)
	for s: float in [-1,1]:
		box("plank",p+Vector3(0,h*0.5,s*(d*0.5-0.017)),Vector3(w,h,0.034),Basis.IDENTITY,TEAK,0.97)
		box("plank",p+Vector3(s*(w*0.5-0.017),h*0.5,0),Vector3(0.034,h,d-0.068),Basis.IDENTITY,TEAK,0.97)
	# Two board seams per face, one plank slightly proud (hand-made, swollen).
	for y: float in [0.17,0.335]:
		var proud := rng.randf_range(0.0,0.004)
		for s: float in [-1,1]:
			box("plank",p+Vector3(0,y,s*(d*0.5+0.002+proud)),Vector3(w-0.03,0.006,0.004),Basis.IDENTITY,TEAK*0.72,1)
	# Rubbed lip around the opening and a worn front sill.
	for s: float in [-1,1]:
		box("plank",p+Vector3(0,h+0.006,s*(d*0.5-0.017)),Vector3(w+0.006,0.014,0.04),Basis.IDENTITY,TEAK_EDGE,1)
		box("plank",p+Vector3(s*(w*0.5-0.017),h+0.006,0),Vector3(0.04,0.014,d-0.06),Basis.IDENTITY,TEAK_EDGE,1)
	box("plank",p+Vector3(0,0.03,d*0.5+0.006),Vector3(w-0.1,0.05,0.01),Basis.IDENTITY,TEAK_WORN,1)
	# Interior: baize-lined well for the spring plus an empty instrument tray
	# with three cradles (the chronometers already went up to the station).
	box("teal",p+Vector3(-0.13,0.399,0),Vector3(0.44,0.2,d-0.08))
	box("plank",p+Vector3(0.095,0.27,0),Vector3(0.016,0.46,d-0.08),Basis.IDENTITY,TEAK_EDGE)
	for k in 3:
		var c := p+Vector3(0.24,0.25,-0.16+0.16*k)
		box("teal",c,Vector3(0.21,0.012,0.13))
		oval("teal",c+Vector3.UP*0.008,Vector3(0.055,0.004,0.055),Basis.IDENTITY,8)
	# Iron corner brackets with clenched nail heads: the 1919 hard-wear look.
	for sx: float in [-1,1]:
		for sz: float in [-1,1]:
			for y: float in [0.035,h-0.035]:
				var corner := p+Vector3(sx*(w*0.5+0.003),y,sz*(d*0.5+0.003))
				box("iron",corner-Vector3(sx*0.04,0,0),Vector3(0.085,0.06,0.005),Basis.IDENTITY)
				box("iron",corner-Vector3(0,0,sz*0.04),Vector3(0.005,0.06,0.085),Basis.IDENTITY)
				oval("brass",corner+Vector3(-sx*0.06,0,sz*0.004),Vector3.ONE*0.008,Basis.IDENTITY,6)
				oval("brass",corner+Vector3(sx*0.004,0,-sz*0.06),Vector3.ONE*0.008,Basis.IDENTITY,6)
	# Rope beckets in iron cleats on the ends (carry handles), worn pale wood
	# beneath where hands grip.
	for sx: float in [-1,1]:
		var side := p+Vector3(sx*(w*0.5+0.004),0.36,0)
		box("plank",side+Vector3(sx*0.001,-0.02,0),Vector3(0.004,0.09,0.2),Basis.IDENTITY,TEAK_WORN,1)
		for sz: float in [-1,1]:
			box("iron",side+Vector3(sx*0.012,0.03,sz*0.08),Vector3(0.024,0.05,0.028))
		var last := side+Vector3(sx*0.028,0.03,-0.08)
		for i in range(1,9):
			var t := i/8.0
			var at := side+Vector3(sx*(0.028+0.05*sin(t*PI)),0.03-0.06*sin(t*PI),-0.08+0.16*t)
			beam("line",last,at,0.018)
			last = at
	# Lid: opened past vertical, resting on two leather check straps.
	var hinge := p+Vector3(0,h,-d*0.5)
	var lid := Basis(Vector3.RIGHT,-1.95)
	var lt := 0.045
	box("plank",hinge+lid*Vector3(0,lt*0.5,d*0.5),Vector3(w,lt,d),lid,TEAK,0.97)
	box("plank",hinge+lid*Vector3(0,lt+0.004,d*0.5),Vector3(w-0.06,0.006,d-0.06),lid,TEAK_EDGE,1)
	box("teal",hinge+lid*Vector3(0,-0.003,d*0.5),Vector3(w-0.07,0.006,d-0.07),lid)
	# Brass compass rose matches the plate carrier.
	var centre := hinge+lid*Vector3(0,-0.008,d*0.5)
	for i in 12:
		var rot := lid*Basis(Vector3.UP,i*TAU/12)
		var tip := centre+rot.z*(0.134 if i%3==0 else 0.097)
		quad("brass",centre,centre+rot.x*0.023+rot.z*0.044,tip,centre-rot.x*0.023+rot.z*0.044)
	# Butt hinges, each with three brass screws.
	for sx: float in [-1,1]:
		var knuckle := hinge+Vector3(sx*0.24,0.005,-0.006)
		loft("brass",knuckle,[[-0.045,0.011,0.011],[0.045,0.011,0.011]],8,0,Basis(Vector3.BACK,PI*0.5))
		box("brass",knuckle+Vector3(0,-0.03,-0.004),Vector3(0.085,0.05,0.004))
		box("brass",knuckle+lid*Vector3(0,0.0,0.03),Vector3(0.085,0.004,0.05),lid)
		for k in 3:
			oval("iron",knuckle+Vector3(-0.03+0.03*k,-0.035,-0.007),Vector3.ONE*0.006,Basis.IDENTITY,5)
		# Check strap from wall to lid.
		beam("bark",p+Vector3(sx*0.33,h-0.03,-d*0.5+0.03),hinge+lid*Vector3(sx*0.33,-0.01,0.2),0.022,0.004)
	# Hasp, staple and an open brass padlock hanging from it.
	var hasp := hinge+lid*Vector3(0,lt+0.006,d-0.05)
	box("brass",hasp,Vector3(0.05,0.004,0.11),lid)
	var staple := p+Vector3(0,h-0.07,d*0.5+0.008)
	box("brass",staple,Vector3(0.07,0.06,0.006))
	loft("brass",staple+Vector3(0,0.012,0.008),[[-0.012,0.014,0.006],[0.012,0.014,0.006]],8,0,Basis(Vector3.RIGHT,PI*0.5))
	var lock := staple+Vector3(0.0,-0.085,0.03)
	box("brass",lock,Vector3(0.05,0.055,0.02),Basis(Vector3.UP,0.25))
	oval("iron",lock+Vector3(0,-0.006,0.011),Vector3(0.006,0.01,0.003),Basis.IDENTITY,5)
	beam("iron",lock+Vector3(-0.016,0.028,0),staple+Vector3(-0.012,0.0,0.018),0.007)
	# Draw-bolt catches on the front corners.
	for sx: float in [-1,1]:
		var cat := p+Vector3(sx*0.27,h-0.05,d*0.5+0.006)
		box("brass",cat,Vector3(0.05,0.07,0.008))
		beam("brass",cat+Vector3(0,0.03,0.006),cat+Vector3(0,0.06,0.006),0.012)
	# White broad arrow on the front.
	var front := p+Vector3(0,0.21,d*0.5+0.004)
	box("white",front+Vector3(0,0.035,0),Vector3(0.36,0.018,0.002),Basis.IDENTITY,STENCIL)
	box("white",front+Vector3(0,-0.005,0),Vector3(0.26,0.012,0.002),Basis.IDENTITY,STENCIL)
	for s: float in [-1,1]:
		box("white",front+Vector3(s*0.018,-0.06,0),Vector3(0.012,0.06,0.002),Basis(Vector3.BACK,s*0.45),STENCIL)
	box("white",front+Vector3(0,-0.07,0),Vector3(0.012,0.07,0.002),Basis.IDENTITY,STENCIL)
	flush(coast.stage,"InstrumentChest")
	coast.cache = _spring(coast.stage,SPRING)

## Mainspring out of a clock-drive: blued-steel arbor, brass barrel cap and
## a polished ribbon coil with a punched hook end. Its own MeshInstance so the
## game can hide it alone.
func _spring(parent: Node3D, at: Vector3) -> MeshInstance3D:
	var ribbon := 0.055
	var last := Vector3.ZERO
	var turns := 6.5
	var steps := int(turns*24)
	for j in steps+1:
		var a := TAU*j/24.0
		var r := 0.022+0.00436*a
		var pos := at+Vector3(cos(a),0,sin(a))*r
		if j:
			quad("brass",last,pos,pos+Vector3.UP*ribbon,last+Vector3.UP*ribbon)
			beam("brass",last+Vector3.UP*ribbon,pos+Vector3.UP*ribbon,0.006)
		last = pos
	# Hooked outer end with a rivet, bent up a finger's height to be grabbed.
	var tail := last+Vector3.FORWARD*0.045
	beam("brass",last+Vector3.UP*ribbon*0.5,tail+Vector3.UP*ribbon*0.5,0.01,ribbon)
	oval("iron",tail+Vector3(0,ribbon*0.5,0.002),Vector3.ONE*0.009,Basis.IDENTITY,6)
	beam("brass",tail+Vector3.UP*ribbon*0.5,tail+Vector3(0.025,0.07,-0.01),0.01,0.03)
	# Arbor with square key.
	loft("iron",at,[[0.0,0.016,0.016],[0.07,0.016,0.016],[0.072,0.01,0.01]],8)
	box("iron",at+Vector3.UP*0.085,Vector3(0.012,0.026,0.012))
	oval("brass",at+Vector3.UP*0.003,Vector3(0.035,0.004,0.035),Basis.IDENTITY,10)
	return flush(parent,"ClockSpring")

## Additive dressing for the swing bridge, capstan stand and board walks.
## Call after coast._trestles(): every mesh is a new sibling, so the Lift's,
## Stand's and Wheel's existing meshes, sizes and names stay as they are.
func trestles(coast) -> void:
	materials = coast.materials
	rng.seed = 6829
	_lift(coast.swing)
	_stand(coast.capstan)
	_bents(coast.stage)

func _lift(swing: Node3D) -> void:
	# Fish plates and rivets where each stanchion meets the iron stringer.
	for s: int in [-1,1]:
		for i in 5:
			var foot := Vector3(s*0.93,-0.2,-i*2.0)
			box("iron",foot,Vector3(0.012,0.2,0.24))
			for k in 4:
				oval("brass",foot+Vector3(s*0.008,-0.05+0.1*floori(k/2.0),-0.07+0.14*(k%2)),Vector3.ONE*0.011,Basis.IDENTITY,6)
			# Splice whipping where the hand line meets each stanchion.
			for j in 3:
				box("line",Vector3(s,0.76+0.025*j,-i*2.0),Vector3(0.115,0.016,0.115))
		# Stringer rivet line along the whole span.
		for k in 16:
			oval("iron",Vector3(s*0.86,-0.12,-0.25-k*0.5),Vector3(0.016,0.008,0.016),Basis.IDENTITY,6)
	# Cross braces under the deck: X pairs between stanchions.
	for i in 4:
		var z0 := -i*2.0
		var z1 := z0-2.0
		beam("iron",Vector3(-0.86,-0.3,z0),Vector3(0.86,-0.3,z1),0.03,0.012)
		beam("iron",Vector3(0.86,-0.3,z0),Vector3(-0.86,-0.3,z1),0.03,0.012)
		oval("brass",Vector3(0,-0.3,(z0+z1)*0.5),Vector3.ONE*0.018,Basis.IDENTITY,6)
	# Lifting bridle at the free end: two eye bolts and a chain-plate.
	for s: int in [-1,1]:
		var eye := Vector3(s*0.86,-0.02,-7.85)
		loft("iron",eye,[[0,0.03,0.03],[0.06,0.03,0.03]],8)
		oval("iron",eye+Vector3.UP*0.09,Vector3(0.04,0.04,0.01),Basis.IDENTITY,8)
	flush(swing,"LiftIron")

func _stand(capstan: Node3D) -> void:
	# Sole timber on the rock, two raking braces and iron cheek plates at the
	# axle head. Positioned behind z=-0.105 (ratchet plane) and outside the
	# 0.75 m wheel disc, so neither grab nor spokes are crossed.
	var foot := Vector3(0,-1.02,-0.29)
	box("plank",foot,Vector3(0.36,0.12,0.9),Basis.IDENTITY,Color("9c7c5c"),1.2)
	for s: float in [-1,1]:
		beam("plank",foot+Vector3(0,0.06,s*0.4),Vector3(0,-0.32,-0.29+s*0.15),0.11)
		box("iron",foot+Vector3(0,0.065,s*0.38),Vector3(0.2,0.006,0.12))
		for k in 2:
			oval("iron",foot+Vector3(-0.06+0.12*k,0.075,s*0.38),Vector3(0.022,0.012,0.022),Basis.IDENTITY,6)
		# Cheek plates clasp the post round the axle.
		box("iron",Vector3(s*0.15,-0.05,-0.29),Vector3(0.008,0.28,0.32))
		for k in 4:
			oval("brass",Vector3(s*0.156,-0.13+0.16*floori(k/2.0),-0.4+0.22*(k%2)),Vector3.ONE*0.013,Basis.IDENTITY,6)
	# Rust streaks run down the post under the plates.
	for s: float in [-1,1]:
		box("roof",Vector3(s*0.146,-0.32,-0.23),Vector3(0.002,0.26,0.025),Basis.IDENTITY,Color(0.55,0.35,0.25))
	flush(capstan,"StandIron")

func _bents(stage: Node3D) -> void:
	# Timber bents under the three board walks: two legs, a cap beam, one
	# diagonal and through-bolts. The walk's collision is the
	# existing path() slab.
	var walks := [[0.0,2.35,5.0,7.8,0.0],[0.0,2.35,10.25,13.8,0.0],[-3.6,2.65,35.0,49.0,1.65]]
	for walk: Array in walks:
		var x: float = walk[0]
		var half: float = walk[1]*0.42
		var top: float = walk[4]-0.33
		var start: float = walk[2]
		var finish: float = walk[3]
		var count := maxi(2,int((finish-start)/2.4)+1)
		for i in count:
			var d := lerpf(start+0.35,finish-0.35,float(i)/(count-1))
			var foot := top-rng.randf_range(4.6,5.3)
			for s: float in [-1,1]:
				var leg := Vector3(x+s*half,0,-d)
				beam("plank",leg+Vector3(s*0.08,foot,0),leg+Vector3(0,top,0),0.13)
				oval("iron",leg+Vector3(0,top-0.12,0.07),Vector3.ONE*0.016,Basis.IDENTITY,6)
			box("plank",Vector3(x,top,-d),Vector3(half*2+0.3,0.14,0.16),Basis.IDENTITY,Color("8b6f52"),1.4)
			var sgn := 1.0 if i%2==0 else -1.0
			beam("plank",Vector3(x-sgn*half,top-0.1,-d+0.07),Vector3(x+sgn*(half+0.06),foot+0.35,-d+0.07),0.08,0.05)
			# Flood line: mud stain on the lower legs from the morning's rain.
			for s: float in [-1,1]:
				box("bark",Vector3(x+s*half+s*0.016,top-0.93,-d),Vector3(0.14,0.5,0.14),Basis.IDENTITY,Color(0.42,0.36,0.3))
	flush(stage,"Bents")
