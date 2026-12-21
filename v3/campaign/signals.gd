extends RefCounted
## Fictional equal-cell Morse copies, unrelated to either expedition's real telegrams.
## Registration works on the edges. No measurement is generated or altered here.

const MORSE := ["-----", ".----", "..---", "...--", "....-", ".....", "-....", "--...", "---..", "----."]
const PINS := [[0, 3, 10, 15, 19], [0, 4, 8, 16, 19], [0, 2, 7, 13, 19]]
const STATIONS := ["普林西比", "索布拉爾"]
const COLUMNS := ["片號", "時刻"]
const SPARE := Color("b58c57")
const INK := Color("35271e")
const OXBLOOD := Color("932818")
const TURQUOISE := Color("a7d9d1")
const LACQUER := Color("173536")
const BOARD := Rect2(63, 138, 935, 583)

var s: Dictionary


func _init(seed_number: int, _facts: Dictionary) -> void:
	var copy := posmod(floori(seed_number / 2.0), 2)
	var error_col := posmod(seed_number, 2)
	var wire := ["2736", "4918"]
	var duplicate: String = wire[copy]
	duplicate[error_col * 2 + 1] = "5" if copy else "1"
	wire.append(duplicate)
	s = {"seed": seed_number, "copy": copy, "error_col": error_col, "wire": wire,
		"batch": 0, "original": 0, "column": 0, "both": true,
		"pages": [], "message": "", "stage": "splice"}
	_load_strip()


func _load_strip() -> void:
	s.strip = 1
	s.offset = [[0, 3], [0, -2, 3], [0, 2, -3]][s.batch].duplicate()
	s.reversed = [[false, false], [false, true, false], [false, false, true]][s.batch].duplicate()
	if posmod(s.seed + s.batch, 2) != 0:
		s.offset[1] *= -1
	s.stage = "splice"


func slip() -> String:
	return s.wire[s.batch]


func _station() -> String:
	return STATIONS[s.batch] if s.batch < 2 else STATIONS[s.copy] + "轉抄件"


func title() -> String:
	match s.stage:
		"splice":
			return "斷掉的紙帶　·　" + _station()
		"read":
			return "譯電輪　·　" + _station()
		"proof":
			return "抄送倫敦之前"
	return "一張更正單"


func objective() -> String:
	match s.stage:
		"splice":
			return "沿金線對齊紙邊的三角缺口，再將斷帶接回。"
		"read":
			return "把點劃與轉輪對照，將缺失的數字逐一拓印。"
		"proof":
			return "比對轉抄件與同站底稿，圈出被抄錯的一欄。"
	return "選擇只送更正單，或附兩站底稿一併發出。"


func hint() -> String:
	match s.stage:
		"splice":
			return "金線對著紙帶的每個缺口。若兩端對齊卻仍有孔錯位，先把那條紙帶掉頭。"
		"read":
			return "紅框是要譯的數字，對照輪心的五個記號。每個數字都由五個點或劃組成。"
		"proof":
			return "看最下方轉抄件的站名，找到同一站的原始演練稿，只更動兩者有出入的一欄。"
	return "夾上兩隊底稿能保留來由。只送更正，則讓收報員先知道哪裡抄錯。"


func controls() -> Array:
	match s.stage:
		"splice":
			var keys := [[KEY_LEFT, "左移"], [KEY_RIGHT, "右移"]]
			if s.offset.size() > 2:
				keys.append([KEY_SPACE, "換紙帶"])
			return keys + [[KEY_T, "掉頭"], [KEY_ENTER, "接合"]]
		"read":
			return [[KEY_LEFT, "逆轉"], [KEY_RIGHT, "順轉"], [KEY_SPACE, "拓印"], [KEY_TAB, "移框"], [KEY_ENTER, "入簿"]]
		"proof":
			return [[KEY_LEFT, "上一站"], [KEY_RIGHT, "下一站"], [KEY_SPACE, "換欄"], [KEY_ENTER, "蓋更正章"]]
	return [[KEY_LEFT, "更正單"], [KEY_RIGHT, "附底稿"], [KEY_ENTER, "交發"]]


func evidence() -> Dictionary:
	return {"erratum": "plate" if s.error_col == 0 else "time",
		"dispatch": "both" if s.both else "amendment", "recovered": s.pages.size()}


func press(key: Key) -> bool:
	s.message = ""
	var turn := int(key == KEY_RIGHT) - int(key == KEY_LEFT)
	match s.stage:
		"splice":
			if turn:
				s.offset[s.strip] = clampi(s.offset[s.strip] + turn, -3, 3)
			elif key == KEY_SPACE and s.offset.size() > 2:
				s.strip = 3 - s.strip
			elif key == KEY_T:
				s.reversed[s.strip] = not s.reversed[s.strip]
			elif key == KEY_ENTER:
				for j in range(1, s.offset.size()):
					if _matches(j) != PINS[s.batch].size():
						s.strip = j
						s.message = "有缺口沒對準，檢查亮邊的紙帶。"
						return false
				_prepare_wheel()
		"read":
			if turn:
				s.wheel = posmod(s.wheel + turn, 10)
			elif key == KEY_TAB:
				s.field = posmod(s.field + 1, 4)
			elif key == KEY_SPACE:
				_print_digit()
			elif key == KEY_ENTER:
				if s.transcript.has(-1):
					s.field = s.transcript.find(-1)
					s.message = "留白處還要拓印一個數字。"
				else:
					var written := ""
					for n in s.transcript:
						written += str(n)
					s.pages.append(written)
					if s.batch < 2:
						s.batch += 1
						_load_strip()
					else:
						s.stage = "proof"
		"proof":
			if turn:
				s.original = 1 - s.original
			elif key == KEY_SPACE:
				s.column = 1 - s.column
			elif key == KEY_ENTER:
				if s.original != s.copy:
					s.message = "印章停住了，先看兩張的來電站。"
				elif _value(s.original, s.column) == _value(2, s.column):
					s.message = "這兩處相同。哪一欄出了岔子？"
				else:
					s.stage = "send"
		"send":
			if turn:
				s.both = turn > 0
			elif key == KEY_ENTER:
				return true
	return false


func _slot(row: int, point: int) -> int:
	return (19 - point if s.reversed[row] else point) + s.offset[row]


func _matches(row: int) -> int:
	var count := 0
	for p in PINS[s.batch]:
		count += int(PINS[s.batch].has(_slot(row, p)))
	return count


func _prepare_wheel() -> void:
	s.stage = "read"
	s.wheel = posmod(s.seed + s.batch * 3, 10)
	s.transcript = [-1, -1, -1, -1]
	# Fewer printed numerals survived on the later slips.
	if s.batch == 0:
		s.transcript[1] = int(slip()[1])
		s.transcript[2] = int(slip()[2])
	elif s.batch == 1:
		s.transcript[3] = int(slip()[3])
	s.field = 0


func _print_digit() -> void:
	var code: String = MORSE[int(slip()[s.field])]
	var stamp: String = MORSE[s.wheel]
	if code != stamp:
		var i := 0
		while code[i] == stamp[i]:
			i += 1
		s.message = "第 %d 格沒有貼合，再轉一點。" % (i + 1)
		return
	s.transcript[s.field] = s.wheel
	for i in range(1, 5):
		var j := posmod(s.field + i, 4)
		if s.transcript[j] < 0:
			s.field = j
			return
	s.message = "四格都已印好，可以入簿了。"


func _value(row: int, col: int) -> String:
	var num: String = s.pages[row].substr(col * 2, 2)
	return num if col == 0 else "09:" + num


func render(ui, age: float) -> void:
	ui.draw_texture_rect(ui.OAK, BOARD, false, Color("60452d"))
	ui.draw_rect(BOARD.grow(-7), SPARE, false, 2)
	ui.draw_rect(BOARD.grow(-13), LACQUER)
	ui.draw_rect(BOARD.grow(-19), Color("749b86"), false, 1)
	ui.draw_rect(Rect2(1018, 138, 516, 583), Color("090f18e5"))
	ui._text(1052, 187, "劍橋　／　演練電文", 25, ui.GOLD)
	ui._text(1053, 226, "片號、時刻及譯電機構皆為示意。", 22, ui.CREAM)
	ui.draw_line(Vector2(1054, 254), Vector2(1496, 254), SPARE, 1.5)
	for pt in [Vector2(92, 167), Vector2(969, 167), Vector2(92, 692), Vector2(969, 692)]:
		ui.draw_circle(pt, 6, SPARE, true, -1, true)
		ui.draw_line(pt - Vector2(4, 2), pt + Vector2(4, 2), INK, 1.6)
	match s.stage:
		"splice":
			_draw_strips(ui, age)
		"read":
			_draw_wheel(ui)
		"proof":
			_draw_proof(ui)
		"send":
			_draw_send(ui)
	if not s.message.is_empty():
		ui.draw_rect(Rect2(1032, 621, 487, 83), ui.NIGHT)
		ui._center(1275, 675, s.message, 23, ui.RED)


func _paragraph(ui, lines: Array) -> void:
	for i in lines.size():
		ui._text(1054, 311 + 44 * i, lines[i], 23, ui.CREAM)


func _mark(ui, centre: Vector2, dot: bool, color: Color, size: float) -> void:
	if dot:
		ui.draw_circle(centre, size * 0.245, color, true, -1, true)
	else:
		ui.draw_line(centre - Vector2(size*0.42, 0), centre + Vector2(size*0.42, 0), color, size*0.32, true)


func _code(ui, centre: Vector2, digit: int, pitch: float, color: Color) -> void:
	for j in 5:
		_mark(ui, centre + Vector2((j-2)*pitch, 0), MORSE[digit][j] == ".", color, pitch*0.85)


func _paper(ui, box: Rect2) -> void:
	ui.draw_rect(Rect2(box.position + Vector2(5, 6), box.size), Color(0.01, 0.02, 0.02, 0.6))
	ui.draw_texture_rect(ui.PAPER, box, false, Color("f4dfb7"))


func _strip_x(slot: int) -> float:
	return 217.0 + slot * 33.0


func _draw_strips(ui, age: float) -> void:
	var count: int = s.offset.size()
	var letters := ["A", "B", "C"]
	ui._center(531, 206, "RELAY     /     %02d     ·     %s" % [s.batch + 1, "P" if _station().begins_with("普") else "S"], 21, ui.GOLD, ui.LATIN)
	for row in count:
		var y := 279.0 + row * 117.0
		var box := Rect2(_strip_x(s.offset[row])-18, y-30, 663, 71)
		_paper(ui, box)
		if row == s.strip:
			ui.draw_rect(box.grow(4), ui.GOLD, false, 3)
			ui.draw_rect(box.grow(8), Color(ui.GOLD, 0.45 + 0.2*sin(age*2)), false, 1)
		for j in 20:
			var x := _strip_x(_slot(row, j))
			ui.draw_circle(Vector2(x, y+31), 3.5, LACQUER)
			if PINS[s.batch].has(j):
				ui.draw_colored_polygon(PackedVector2Array([Vector2(x-9,y-30), Vector2(x+9, y-30), Vector2(x,y-12)]), LACQUER)
			if (j + s.batch) % count == row:
				var code: String = MORSE[int(slip()[j / 5])]
				_mark(ui, Vector2(x,y+6), code[j%5] == ".", INK, 25)
		ui._text(893, y+71, letters[row], 19, ui.GOLD if row == s.strip else ui.CREAM, ui.LATIN)
	for k in PINS[s.batch]:
		var x := _strip_x(k)
		ui.draw_line(Vector2(x, 223), Vector2(x, 279+(count-1)*117+38), Color("8e451998"), 1.7)
		for row in count:
			var y := 279.0 + row * 117.0
			ui.draw_line(Vector2(x,y-51), Vector2(x,y-16), ui.GOLD, 2.1)
	var line := PackedVector2Array()
	for i in 80:
		line.append(Vector2(126+i*10.1, 614.0-8.0*cos(i*0.4)))
	ui.draw_polyline(line, Color(SPARE, 0.49), 1.2, true)
	ui._center(530, 669, "紙邊的五個三角缺口要在同一列。", 23, ui.CREAM)
	var scene := [
		["基特　「水滲進了郵袋。」", "演練底稿被撕成幾條窄帶。", "把下方的缺口對準上方的金線。"],
		["又一條紙帶，這回有三層。", "鉛筆記號沾了水，頭尾也混了。", "試著換帶，再把其中一條掉頭。"],
		["第三份上有轉報站的戳記。", "艾許比的紙條夾在後面。", "「請和同站的底稿逐字比過。」"]]
	_paragraph(ui, scene[s.batch])
	for i in count:
		var y := 478 + 55 * i
		var active: bool = s.strip == i
		var found := _matches(i)
		ui._text(1056, y, letters[i] + ("　固定帶" if i == 0 else ("　移動中" if active else "　待用帶")), 23, ui.GOLD if active else ui.COOL)
		for j in 5:
			ui.draw_circle(Vector2(1301+38*j, y-8), 9, TURQUOISE if j < found else Color("334945"), true, -1, true)
	ui._text(1055, 670, "對齊後，接回逐格抄下的點劃。", 22, ui.GOLD)


func _draw_wheel(ui) -> void:
	var full: bool = not s.transcript.has(-1)
	_paper(ui, Rect2(112, 193, 836, 99))
	for i in 4:
		var x := 218 + 208*i
		var selected: bool = i == s.field
		if selected:
			ui.draw_rect(Rect2(x-99, 198, 197, 88), OXBLOOD, false, 3.5)
		ui._center(x, 225, COLUMNS[i / 2] + ("　十" if i%2 == 0 else "　個"), 19, INK)
		_code(ui, Vector2(x, 260), int(slip()[i]), 34, OXBLOOD if selected else INK)
	var centre := Vector2(334, 498)
	for ring in [[183, "372b1a"], [178, "b58c57"], [171,"735036"], [159,"172420"], [113,"daa65a"], [105,"191e1c"]]:
		ui.draw_circle(centre, ring[0], Color(ring[1]), true, -1, true)
	for i in 10:
		var ray := Vector2.from_angle((i-s.wheel)*TAU/10.0 - PI/2)
		var p := centre + ray * 136
		if i == s.wheel:
			ui.draw_circle(p, 21, ui.GOLD, true, -1, true)
		ui._center(p.x, p.y+10, str(i), 29, INK if i == s.wheel else ui.CREAM, ui.MONO)
		for j in 6:
			var v := ray.rotated(j*TAU/60.0)
			ui.draw_line(centre + v*168, centre + v*(155 if j==0 else 162), ui.GOLD, 1.2)
	ui.draw_colored_polygon(PackedVector2Array([centre+Vector2(-10,-187), centre+Vector2(10,-187), centre+Vector2(0,-162)]), ui.RED)
	ui._center(centre.x, centre.y-13, str(s.wheel), 50, ui.GOLD, ui.MONO)
	_code(ui, centre+Vector2(0,30), s.wheel, 32, TURQUOISE)
	ui._center(736, 362, "抄　件　　%02d" % (s.batch+1), 24, ui.GOLD)
	for i in 4:
		var x := 577 + i*85
		var y := 397
		var shown: int = s.transcript[i]
		ui.draw_rect(Rect2(x, y, 76, 92), ui.GOLD if i == s.field else Color("d4c3a1"))
		ui._center(x+38, y+64, "·" if shown < 0 else str(shown), 50, INK, ui.MONO)
	ui._center(745, 544, "四格齊備" if full else "轉到相同的五個記號", 24, ui.COOL)
	ui._center(745, 613, _station(), 25, ui.GOLD)
	_paragraph(ui, ["基特　「一個數字，五個記號。」", "轉動黃銅輪，和紅框裡的點劃比對。", "相同時拓印，再找下一個空格。"])
	for i in 10:
		var x := 1072 + (i / 5)*229
		var y := 448 + (i % 5)*42
		var tint: Color = ui.GOLD if i == s.wheel else ui.COOL
		ui._text(x, y, str(i), 24, tint, ui.MONO)
		_code(ui, Vector2(x+106, y-8), i, 26, tint)
	ui._text(1056, 674, "前兩位是片號，後兩位是分鐘。", 23, ui.GOLD)


func _draw_proof(ui) -> void:
	_paper(ui, Rect2(111, 188, 840, 476))
	ui._center(530, 248, "兩地來電　　校勘簿", 31, INK)
	ui.draw_line(Vector2(150, 265), Vector2(912, 265), INK, 1.5)
	ui._text(158, 308, "抄本來源", 22, INK)
	for j in 2:
		ui._center(575+215*j, 308, COLUMNS[j], 22, INK)
	for i in 3:
		var y := 370 + i*88
		var tag: String = STATIONS[i] + "底稿" if i < 2 else STATIONS[s.copy] + "轉抄件"
		ui._text(157, y, tag, 26, INK)
		for j in 2:
			var x := 575 + 215*j
			var focus: bool = (s.original == i or i == 2) and s.column == j
			if focus:
				ui.draw_rect(Rect2(x-84, y-42, 168, 61), OXBLOOD, false, 2)
			ui._center(x, y, _value(i,j), 31, OXBLOOD if focus else INK, ui.MONO)
		ui.draw_line(Vector2(151,y+28), Vector2(911,y+28), Color(INK, 0.37), 1.1)
	ui._text(158, 625, "收件處　劍橋　　　以上為演練紀錄", 22, INK)
	_paragraph(ui, ["「兩隊拍的本來就是不同的片。」", "艾許比在轉抄件上點了點。", "「先對站名，再看哪個數字變了。」"])
	ui._text(1055, 469, "核對底稿　" + STATIONS[s.original], 27, ui.GOLD)
	ui._text(1055, 534, "選定欄位　" + COLUMNS[s.column], 27, ui.COOL)
	ui._text(1055, 666, "轉抄件只改錯處。底稿保持原樣。", 22, ui.GOLD)


func _draw_send(ui) -> void:
	var j: int = s.error_col
	var n: int = s.copy
	_paper(ui, Rect2(116, 194, 827, 454))
	ui._center(529, 254, "更　正　單", 34, INK)
	ui.draw_line(Vector2(165, 271), Vector2(895, 271), INK, 1.6)
	ui._text(171, 330, "劍橋　致　倫敦　　　演練第 03 號", 24, INK)
	ui._text(171, 397, STATIONS[n] + "轉抄件　·　" + COLUMNS[j], 30, INK)
	ui._text(174, 477, _value(2,j), 43, INK, ui.MONO)
	ui.draw_line(Vector2(168, 460), Vector2(310, 448), OXBLOOD, 3)
	ui._text(363, 473, "應為", 29, INK)
	ui._text(477, 477, _value(n,j), 43, OXBLOOD, ui.MONO)
	for r in [66, 73]:
		ui.draw_arc(Vector2(804, 453), r, 0, TAU, 96, OXBLOOD, 2, true)
	ui._center(804, 464, "已核", 32, OXBLOOD)
	ui._text(171, 585, "附　普林西比及索布拉爾底稿各一紙" if s.both else "急發　先報更正，底稿留劍橋備查", 25, INK)
	_paragraph(ui, ["基特拿起兩份演練底稿。", "「倫敦缺一個數字。", "　也許他們還會問，你憑什麼改？」"])
	for i in 2:
		var y := 470 + 102*i
		var active: bool = s.both == bool(i)
		if active:
			ui.draw_line(Vector2(1058, y-30), Vector2(1058, y+41), ui.GOLD, 4)
		ui._text(1078, y, ["只發更正單", "附兩站底稿"][i], 28, ui.GOLD if active else ui.CREAM)
		ui._text(1078, y+38, ["先讓倫敦知道哪一欄有誤。", "一併交出供人核對的原記錄。"][i], 21, ui.COOL)
	ui._text(1055, 680, "這段演練不改動你的日食讀數。", 22, ui.GOLD)
