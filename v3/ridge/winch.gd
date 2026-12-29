extends "geometry.gd"
## The pawl sits behind the handwheel. Its wooden handle projects towards
## the operator, clear of the six revolving spokes.
const PIVOT := Vector3(0.76,0.11,-0.105)
const HANDLE := Vector3(0.248,-0.012,0.185)
const STANCE := Vector3(-0.21,3.45,-65.73)
var lever := Node3D.new()
var pressure := 0.0

func build(capstan: Node3D, paints: Dictionary) -> void:
	materials = paints
	var axle := Basis(Vector3.RIGHT,PI/2)
	for i in 36:
		var angle := i*TAU/36
		var near := Vector3(0.491,0,-0.105).rotated(Vector3.BACK,angle)
		beam("iron",near,near.rotated(Vector3.BACK,TAU/36),0.038,0.056)
		box("brass",near+near.normalized()*0.024,Vector3(0.052,0.034,0.038),Basis(Vector3.BACK,angle-0.35))
		if i%6==0: beam("iron",near,Vector3(near.x,near.y,0),0.044)
	flush(capstan.get_node("Wheel"),"Ratchet")
	var base := Vector3(PIVOT.x,-0.975,PIVOT.z-0.115)
	box("iron",base,Vector3(0.32,0.11,0.36))
	beam("plank",base,PIVOT+Vector3(0,0.084,-0.115),0.144)
	beam("iron",base+Vector3.UP*0.1,Vector3(0,-0.21,-0.22),0.045)
	for side: float in [-1,1]:
		oval("brass",base+Vector3(side*0.114,0.06,0.1),Vector3.ONE*0.019)
	loft("brass",PIVOT,[[-0.09,0.046,0.046],[0.045,0.046,0.046],[0.051,0.036,0.036]],16,0,axle)
	flush(capstan,"Bearing")
	lever.name = "Pawl"
	capstan.add_child(lever)
	lever.position = PIVOT
	beam("iron",Vector3(-0.241,0.023,0),Vector3(HANDLE.x,HANDLE.y,0),0.052)
	beam("brass",Vector3(-0.23,0.025,0),Vector3(-0.255,-0.034,0),0.044)
	loft("brass",HANDLE,[[-0.204,0.024,0.024],[0.1,0.024,0.024]],14,0,axle)
	loft("plank",HANDLE,[[-0.089,0.024,0.024],[-0.08,0.032,0.032],[0.072,0.032,0.032],[0.076,0.024,0.024]],16,0,axle)
	oval("brass",HANDLE+Vector3.BACK*0.095,Vector3(0.037,0.037,0.016))
	flush(lever,"Catch")
	sample(1.0,false)

func sample(age: float, locked: bool) -> void:
	# A short downstroke followed by one damped bounce. On the last tooth
	# the pawl stays seated while Kit lets go and the drawbridge settles.
	var push := smoothstep(0,0.083,age)
	var release := smoothstep(0.16,0.4,age)
	pressure = push*(1.0-release)
	var bounce := sin(45.0*age)*exp(-age*9.0)
	lever.rotation.z = 0.32-0.47*(push if locked else pressure)+0.1*bounce

func palm() -> Vector3:
	return lever.to_global(HANDLE+Vector3.UP*0.035)
