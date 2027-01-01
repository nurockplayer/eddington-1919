extends RefCounted
## Each target selects a control on an instrument. Where the instrument has
## a mechanical action, hand it back to the same command as the keyboard.

static func hit(id: String, a, p: Vector2) -> Dictionary:
	var s: Dictionary = a.s
	if id == "hearing" and s.step == 7 and s.projected:
		return _choices(p, Rect2(1056, 474, 439, 56), 72)
	if s.get("done", false) or s.get("solved", false) or s.get("projected", false):
		return {}
	match id:
		"cambridge":
			if s.stage == a.WALK or s.stage == a.ANCHORS or (s.stage == a.REPAIR and s.inspecting):
				var best := 24.0
				var star := -1
				for i in a.COUNT:
					var gap := p.distance_to(a.CENTRE + a._points[i])
					if gap < best:
						best = gap
						star = i
				if star >= 0:
					return _target(_box(a.CENTRE + a._points[star], 32), {"cursor":star}, KEY_SPACE)
			elif s.stage == a.PACK:
				return _choices(p, Rect2(814, 384, 662, 104), 137)
		"voyage":
			if a.mode() == "pilotage" and not s.narrows.home:
				if s.narrows.row == a.HOME:
					var lights := Rect2(1048, 450, 443, 100)
					if lights.has_point(p):
						return _target(lights, {}, KEY_SPACE)
				else:
					var best := {}
					var near := INF
					for aim in [-1, 0, 1]:
						var spot: Rect2 = a.pilot_frame(aim)
						if spot.has_point(p):
							var gap := p.distance_squared_to(spot.get_center())
							if gap < near:
								near = gap
								best = _target(spot, {"narrows": a.pilot_aimed(aim)})
					if not best.is_empty():
						return best
			if a.mode() == "choice":
				for i in a._options().size():
					var card: Rect2 = a.choice_frame(i)
					if card.has_point(p):
						return _target(card, {"pick":i})
			if a.mode() == "trim":
				var angle := clampf(a._moment() * 0.026, -0.13, 0.13)
				for i in s.crates.size():
					var pos := Vector2(534, 482) + Vector2((i - floori(s.crates.size()*0.5))*116, 0).rotated(angle)
					var box := Rect2(pos.x - 51, pos.y - 118 - (28 if i == s.picked else 0), 102, 113)
					if box.has_point(p):
						return _target(box, {"cursor":i}, KEY_SPACE)
		"island":
			if s.step < 4:
				for i in s.positions.size():
					var y: float = 467 + (i - (s.positions.size() - 1) * 0.5) * 86
					if Rect2(193, y-32, 434, 64).has_point(p):
						var n := clampi(roundi((p.x-410)/62), -3, 3)
						var positions: Array = s.positions.duplicate()
						positions[i] = n
						return _target(_box(Vector2(410+62*n, y), 51), {"at":i,"positions":positions,"remark":""})
			elif s.step < 8:
				var mounts: Array = a.BEAMS[s.step-4].mounts
				for i in mounts.size():
					var box := _box(a._point(mounts[i]), 58)
					if box.has_point(p):
						return _target(box, {"at":i}, KEY_SPACE)
			elif s.step < 12:
				for i in s.positions.size():
					var pair: Array = s.positions[i]
					var w: float = 816.0 / a.SKY[s.step - 8].light.length()
					var box := Rect2(130 + pair[0]*w, 454 + 62*i, (pair[1]-pair[0])*w, 44)
					if box.has_point(p):
						var mode := 1 if p.x < box.position.x+20 else (2 if p.x > box.end.x-20 else 0)
						return _target(box, {"at":i, "mode":mode})
			else:
				for i in 2:
					var box := Rect2(121+428*i, 238, 386, 403)
					if box.has_point(p):
						return _target(box, {"at":i})
		"laboratory":
			for i in a.DIALS[s.case]:
				var y: float = 249 + i*63
				if Rect2(1010,y-20,340,40).has_point(p):
					var n := clampi(roundi((p.x - 1180)/20), -8, 8)
					var dials: Array = s.dials.duplicate()
					dials[i] = n
					return _target(_box(Vector2(1180+n*20, y), 25), {"cursor":i, "dials":dials, "blink":false, "note":""})
		"variables":
			if s.stage == a.CLOUD and Rect2(164,238,810,403).has_point(p):
				var i := clampi(roundi((p.x-189)*15/760.0),0,15)
				return _target(Rect2(171+i*760.0/15.0,238,36,403), {"cursor":i}, KEY_SPACE)
			if s.stage == a.CALENDAR:
				for i in 6:
					var box := Rect2(108, 249+67*i, 870, 56)
					if box.has_point(p):
						return _target(box, {"cursor":i}, KEY_SPACE)
		"signals":
			if s.stage == "splice":
				for i in range(1,s.offset.size()):
					var box := Rect2(a._strip_x(s.offset[i])-18, 249+117*i, 663,71)
					if box.has_point(p):
						return _target(box, {"strip":i})
			if s.stage == "read":
				for i in 4:
					var box := Rect2(119+i*208,198,197,88)
					if box.has_point(p):
						return _target(box, {"field":i})
				var c := Vector2(334,498)
				if p.distance_to(c) < 103:
					return _target(_box(c,144), {}, KEY_SPACE)
				for i in 10:
					var v := Vector2.from_angle((i-s.wheel)*TAU/10.0-PI/2)
					var box := _box(c+v*136,54)
					if box.has_point(p):
						return _target(box, {"wheel":i})
		"hearing":
			if s.step == 7:
				for i in 6:
					var box := Rect2(107+(i%3)*288,230+(i/3)*191,273,175)
					if box.has_point(p):
						return _target(box, {"at":i}, KEY_SPACE)
			elif s.step == 5:
				for row in 5:
					for k in 4:
						var box := Rect2(593+k*88,243+87*row,76,50)
						if box.has_point(p):
							var i: int = a.ORDER[row]
							var files: Array = s.files.duplicate()
							files[i] = k
							return _target(box, {"at":i,"files":files,"note":""})
		_:
			var picture: Rect2 = a.LARGE if a.enlarged else a.FRAME
			if picture.has_point(p):
				if a.picking_print() and not a.enlarged:
					var tile := int(p.x >= picture.get_center().x) + 2 * int(p.y >= picture.get_center().y)
					if tile < a.impressions.size():
						return _target(picture, {"cursor":tile}, KEY_SPACE if tile == a.s.cursor else KEY_NONE)
					return {}
				return _target(picture, {}, KEY_SPACE)
			if a.enlarged:
				return {}
			for i in a.pages[s.page][6].size():
				var box := Rect2(915,563+54*i,612,47)
				if box.has_point(p):
					return _target(box, {"cursor":i})
	return {}


static func _choices(p: Vector2, frame: Rect2, gap: float) -> Dictionary:
	for i in 2:
		if frame.has_point(p):
			return _target(frame, {}, KEY_LEFT if not i else KEY_RIGHT)
		frame.position.y += gap
	return {}


static func _target(frame: Rect2, changes: Dictionary, key: Key = KEY_NONE) -> Dictionary:
	return {"frame":frame, "changes":changes, "key":key}


static func _box(center: Vector2, side: float) -> Rect2:
	return Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)
