extends "geometry.gd"
## The second trestle tears apart behind the runner. Every fragment is a
## closed-form function of absolute time since the first crack, so pause,
## retry and replay sample identical poses. No fragment has collision.
##
## Kinds (crossing.gd counts exactly these four):
##   BEAM     snapped half-boards with a ragged, fibrous end
##   CHIP     short wedges knocked loose where the board split
##   SPLINTER long torn spikes that lever off the cut before flying free
##   PIN      iron spikes, brass washers and, on odd panels, a cut lashing
const PLANKS := 9
enum Piece { BEAM, CHIP, SPLINTER, PIN }
const GRAVITY := 9.8
## Panel geometry from coast.gd _trestles(): centre z = -88.5 - i, deck top 5.15.
const DECK_Y := 5.15
const DECK_Z := -88.5
const LIFE := 3.4
const FLOOR := -9.0
var pieces: Array[Dictionary] = []

## Same schedule trail.gd uses to drop coast.deck[i].
func release_time(panel: int) -> float:
	return 0.62 + panel * 0.225

func _hash(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)

func build(root: Node3D, paints: Dictionary) -> void:
	materials = paints
	pieces.clear()
	var cord := "line"
	for i in PLANKS:
		var centre := Vector3(0, DECK_Y - 0.09, DECK_Z - i)
		var release := release_time(i)
		# Two board halves, one per side, so the panel visibly snaps in the middle.
		for side: float in [-1.0, 1.0]:
			var k := float(i * 13) + (side + 1.0) * 2.0
			var a := _hash(k + 0.1)
			var b := _hash(k + 3.7)
			var c := _hash(k + 9.3)
			var length := 0.77 + 0.11 * a
			_beam_shape(length, side, a, b)
			_add(root, "Breakaway%d_beam%s" % [i, "L" if side < 0 else "R"], Piece.BEAM, {
				"start": release + 0.012 * c,
				"origin": centre + Vector3(side * (0.98 - length * 0.5), 0.0, (c - 0.5) * 0.033),
				# Halves fold down and out like a trapdoor, then tumble.
				"velocity": Vector3(side * (0.9 + 1.2 * b), 0.35 + 0.6 * c, (a - 0.5) * 1.4),
				"axis": Vector3(0.15 * c, 0.25 * (a - 0.5), side).normalized(),
				"spin": -(1.6 + 1.8 * a),
				"tilt": Basis(Vector3.UP, (b - 0.5) * 0.3),
				"hold": 0.0, "tear": 0.0, "drag": 0.35, "shadow": true,
			})
		# Torn chips and splinters leave from the four board joints.
		for j in 3:
			var kind := Piece.CHIP if j == 0 else Piece.SPLINTER
			var k := float(i * 31 + j * 7 + 40)
			var a := _hash(k + 0.1)
			var b := _hash(k + 3.7)
			var c := _hash(k + 9.3)
			var side := -1.0 if (i + j) % 2 == 0 else 1.0
			if kind == Piece.CHIP:
				_chip_shape(a)
			else:
				_splinter_shape(0.32 + 0.34 * a, b)
			var at := 0.375 - float(int(c * 3.99)) * 0.25
			_add(root, "Breakaway%d_%s%d" % [i, "chip" if j == 0 else "splinter", j], kind, {
				"start": release - 0.04 + 0.05 * j,
				"origin": centre + Vector3(side * (0.12 + 0.62 * a), 0.06, at),
				"velocity": Vector3(side * (1.2 + 2.1 * c), 1.5 + 2.4 * b, (a - 0.5) * 2.4),
				"axis": Vector3(0.4 + b, side * c, 1.0 - a).normalized(),
				"spin": 6.0 + 7.0 * c,
				"tilt": Basis(Vector3.UP, a * TAU),
				# Splinters peel up from the cut before snapping free.
				"hold": 0.0 if kind == Piece.CHIP else 0.07 + 0.08 * b,
				"tear": 0.0 if kind == Piece.CHIP else side * (0.7 + 0.5 * c),
				"drag": 1.1 if kind == Piece.CHIP else 0.8,
				"shadow": false,
			})
		# Hardware: a spike and washer, or a cut lashing on odd panels.
		var k := float(i * 17 + 90)
		var a := _hash(k + 0.1)
		var b := _hash(k + 3.7)
		var c := _hash(k + 9.3)
		var side := 1.0 if i % 2 == 0 else -1.0
		var lashing := i % 2 == 1
		if lashing:
			_lashing_shape(cord, a)
		else:
			_pin_shape(a)
		_add(root, "Breakaway%d_%s" % [i, "lashing" if lashing else "pin"], Piece.PIN, {
			"start": release + 0.02,
			"origin": centre + Vector3(side * 0.76, -0.1 if lashing else 0.02, 0.387 - 0.5 * c),
			"velocity": Vector3(side * (0.5 + 0.8 * c), 0.4 + (0.3 if lashing else 1.9) * b, (a - 0.5) * 0.9),
			"axis": Vector3(1.0 - a, 0.3, side * b).normalized(),
			"spin": (1.2 + 1.0 * a) if lashing else (9.0 + 6.0 * c),
			"tilt": Basis.IDENTITY,
			"hold": 0.18 if lashing else 0.0,
			"tear": 0.45 * side if lashing else 0.0,
			"drag": 1.6 if lashing else 0.25,
			"shadow": false,
		})

func _add(root: Node3D, label: String, kind: int, data: Dictionary) -> void:
	var part := flush(root, label)
	part.visible = false
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if data["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	data["node"] = part
	data["kind"] = kind
	pieces.append(data)

## Half a board: the outer end square-cut, the inner end shredded into fibres.
func _beam_shape(length: float, side: float, a: float, b: float) -> void:
	for j in 4:
		var width := length + 0.05 * sin(j * 4.0 + b)
		box("plank", Vector3(0,0,0.375-j*0.25), Vector3(width,0.17,0.225),
			Basis.IDENTITY, Color("d5c6b3"), 1.84)
	box("plank",Vector3(side*0.21,-0.165,0),Vector3(0.12,0.16,0.997),Basis.IDENTITY,Color("a99178"),1.6)
	var tip := -side * length * 0.5
	for f in 5:
		var z := -0.36 + f * 0.18
		var reach := 0.06 + 0.2 * _hash(a * 10.0 + f)
		var twist := (_hash(b * 7.0 + f) - 0.5) * 0.5
		box("plank", Vector3(tip - side * reach * 0.5, 0.02 * (f % 2), z), Vector3(reach, 0.06 + 0.05 * (f % 2), 0.12),
			Basis(Vector3.UP, twist) * Basis(Vector3.BACK, side * 0.12 * (f % 3)))
	box("iron", Vector3(side * length * 0.32, 0.09, 0.39), Vector3(0.035, 0.008, 0.04))
	box("iron", Vector3(side * length * 0.32, 0.09, -0.36), Vector3(0.035, 0.008, 0.04))

func _chip_shape(a: float) -> void:
	box("plank", Vector3.ZERO, Vector3(0.16 + 0.1 * a, 0.07, 0.1), Basis(Vector3.UP, 0.4))
	box("plank", Vector3(0.07, 0.01, 0.03), Vector3(0.09, 0.04, 0.05), Basis(Vector3.FORWARD, 0.3))

## A spike that narrows in three steps and bends slightly along the grain.
func _splinter_shape(length: float, b: float) -> void:
	var x := 0.0
	var w := 0.07
	var h := 0.035
	for s in 3:
		var seg := length * (0.45 - 0.1 * s)
		box("plank", Vector3(x + seg * 0.5, 0.0, 0.0), Vector3(seg, h, w), Basis(Vector3.FORWARD, (b - 0.5) * 0.1 * s))
		x += seg * 0.92
		w *= 0.6
		h *= 0.72

func _pin_shape(a: float) -> void:
	box("iron", Vector3.ZERO, Vector3(0.03, 0.16 + 0.05 * a, 0.03))
	box("iron", Vector3(0.0, -0.1, 0.0), Vector3(0.018, 0.05, 0.018))
	oval("brass", Vector3(0.0, 0.085, 0.0), Vector3(0.042, 0.012, 0.042), Basis.IDENTITY, 8)

## A frayed rope end still knotted to a lump of torn stringer.
func _lashing_shape(cord: String, a: float) -> void:
	box("plank", Vector3.ZERO, Vector3(0.13, 0.15, 0.2))
	var prev := Vector3(0.0, -0.05, 0.0)
	for s in 5:
		var next := prev + Vector3(0.04 * sin(s * 1.7 + a * 5.0), -0.16, 0.03 * cos(s * 2.3))
		beam(cord, prev, next, 0.026)
		prev = next
	for f in 3:
		beam(cord, prev, prev + Vector3(0.04 * (f - 1), -0.07, 0.02 * f), 0.008)

## Negative crumble returns everything instantly. Otherwise poses are a pure
## function of crumble: a short tear about the cut, then ballistic flight with
## exponential horizontal drag, independent spin, and removal off-screen.
func sample(crumble: float, reduced: bool) -> void:
	for p: Dictionary in pieces:
		var part: MeshInstance3D = p["node"]
		var kind: int = p["kind"]
		var start: float = p["start"]
		var t := crumble - start
		if crumble < 0.0 or t < 0.0 or t >= LIFE or (reduced and kind != Piece.BEAM):
			part.visible = false
			if crumble<0.0: part.transform = Transform3D.IDENTITY
			continue
		var origin: Vector3 = p["origin"]
		var velocity: Vector3 = p["velocity"]
		var axis: Vector3 = p["axis"]
		var spin: float = p["spin"]
		var tilt: Basis = p["tilt"]
		var hold: float = p["hold"]
		var tear: float = p["tear"]
		var drag: float = p["drag"]
		if reduced:
			spin *= 0.4
		var peel := Basis(Vector3.BACK, tear * smoothstep(0.0, 1.0, minf(1.0, t / maxf(hold, 0.001)))) if hold > 0.0 else Basis.IDENTITY
		var pos := origin
		var turn := Basis.IDENTITY
		if t > hold:
			var f := t - hold
			var carry := (1.0 - exp(-drag * f)) / drag
			pos += Vector3(velocity.x * carry, velocity.y * f - 0.5 * GRAVITY * f * f, velocity.z * carry)
			turn = Basis(axis, spin * f)
		if pos.y < FLOOR:
			part.visible = false
			continue
		part.visible = true
		part.transform = Transform3D(turn * peel * tilt, pos)
