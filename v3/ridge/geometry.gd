extends RefCounted
## Triangles are grouped by material. Distances are in metres.
var batches := {}
var materials := {}
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 19190529

func mat(id: String, tint: String, rough := 0.68, metal := 0.0, tile := "") -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tile != "":
		m.albedo_texture = load("res://v3/ridge/" + tile + ".png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	materials[id] = m

func cloth(id: String, tex: Texture2D, normal: Texture2D, amount: float, tiles := 1.0) -> void:
	var m: StandardMaterial3D = materials[id]
	m.albedo_texture = tex
	m.normal_enabled = true
	m.normal_texture = normal
	m.normal_scale = amount
	m.uv1_scale = Vector3(tiles,tiles,tiles)

func batch(id: String) -> SurfaceTool:
	if not batches.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(materials[id])
		batches[id] = st
	return batches[id]

func flush(parent: Node3D, label := "Carving") -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for key in batches:
		var st: SurfaceTool = batches[key]
		st.index()
		if materials[key] is StandardMaterial3D and materials[key].normal_enabled:
			st.generate_tangents()
		st.commit(mesh)
	batches.clear()
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.name = label
	parent.add_child(part)
	return part

func point(st: SurfaceTool, p: Vector3, normal: Vector3, uv: Vector2, color: Color) -> void:
	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(uv)
	st.add_vertex(p)

func quad(id: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint := Color.WHITE, uv := Rect2(0,0,1,1)) -> void:
	var st := batch(id)
	# Clockwise from the exposed face.
	var n := (d-a).cross(b-a).normalized()
	var tl := uv.position
	var br := uv.end
	point(st, a, n, tl, tint)
	point(st, b, n, Vector2(br.x,tl.y), tint)
	point(st, c, n, br, tint)
	point(st, a, n, tl, tint)
	point(st, c, n, br, tint)
	point(st, d, n, Vector2(tl.x,br.y), tint)

func box(id: String, p: Vector3, size: Vector3, basis := Basis.IDENTITY, tint := Color.WHITE, tile := 0.0) -> void:
	var r := basis.x * size.x * 0.5
	var u := basis.y * size.y * 0.5
	var f := basis.z * size.z * 0.5
	for signum: float in [-1.0,1.0]:
		var h := f*signum
		var w := r*signum
		var v := u*signum
		var scale := size/tile if tile > 0 else Vector3.ONE
		quad(id,p-w+u+h,p+w+u+h,p+w-u+h,p-w-u+h,tint,Rect2(0,0,scale.x,scale.y))
		quad(id,p+w+u+h,p+w+u-h,p+w-u-h,p+w-u+h,tint,Rect2(0,0,scale.z,scale.y))
		quad(id,p-r+v-h,p+r+v-h,p+r+v+h,p-r+v+h,tint,Rect2(0,0,scale.x,scale.z))

func beam(id: String, a: Vector3, b: Vector3, width: float, depth := 0.0) -> void:
	var dir := (b-a).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT
	var z := dir.cross(up).normalized()
	box(id,(a+b)*0.5,Vector3(a.distance_to(b),width,depth if depth>0 else width),Basis(dir,z.cross(dir),z),Color.WHITE,1.4)

# A sequence of elliptical cross sections. Each row gives height, radii, offsets.
func loft(id: String, origin: Vector3, rings: Array, sides := 12, grain := 0.0, rot := Basis.IDENTITY) -> void:
	var st := batch(id)
	var last := []
	for j in rings.size():
		var row: Array = rings[j]
		var ring := []
		var previous: Array = rings[maxi(j-1,0)]
		var following: Array = rings[mini(j+1,rings.size()-1)]
		var dy := maxf(0.001,following[0]-previous[0])
		for k in sides+1:
			var t := TAU * float(k%sides)/sides
			var co := cos(t)
			var si := sin(t)
			var noise := 1.0+grain*sin(3*t+j)*cos(5*t-0.6*j)
			var x := float(row[3]) if row.size() >= 4 else 0.0
			var z := float(row[4]) if row.size() >= 5 else 0.0
			var pos := origin+rot*Vector3(x+co*row[1]*noise,row[0],z+si*row[2]*noise)
			var slope: float = (co*co*(following[1]-previous[1])+si*si*(following[2]-previous[2]))/dy
			var normal := rot*Vector3(co*row[2],-slope*maxf(row[1],row[2]),si*row[1]).normalized()
			var shade := clampf(0.97+0.7*(noise-1),0.5,1.0)
			ring.append([pos,normal,Vector2(float(k)/sides,1.0-float(j)/(rings.size()-1)),Color(shade,shade,shade)])
			if j and k:
				for vertex: Array in [last[k-1],last[k],ring[k],last[k-1],ring[k],ring[k-1]]:
					point(st,vertex[0],vertex[1],vertex[2],vertex[3])
		last = ring

func oval(id: String, p: Vector3, size: Vector3, rot := Basis.IDENTITY, sides := 10) -> void:
	var levels := []
	for j in 7:
		var a := -PI*0.5 + j*PI/6
		var r := maxf(0.005,cos(a))
		levels.append([size.y*sin(a),size.x*r,size.z*r])
	loft(id,p,levels,sides,0.04,rot)
