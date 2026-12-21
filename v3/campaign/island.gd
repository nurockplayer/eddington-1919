extends RefCounted
## The apprentice's calibration bench at Sundy. These are schematic workshop
## exercises, deliberately independent of the real eclipse clock and plates.

const RAILS := [
	{"bias":Vector2i(-6, 4), "ratios":[Vector2i(3, 0), Vector2i(0, 2)], "start":[-1, 1]},
	{"bias":Vector2i(5, -5), "ratios":[Vector2i(3, 0), Vector2i(0, 2), Vector2i(1, 1)], "start":[1, -1, -1]},
	{"bias":Vector2i(-7, 4), "ratios":[Vector2i(3, 0), Vector2i(0, 2), Vector2i(2, 2), Vector2i(-1, 1)], "start":[-2, 0, -1, 2]},
	{"bias":Vector2i(-4, 3), "ratios":[Vector2i(2, -2), Vector2i(3, 3), Vector2i(0, 2), Vector2i(1, 0)], "start":[-1, 1, -1, -1]},
]

# Entry and receiver rows. A vane can be set to either diagonal or folded flat.
const BEAMS := [
	{"lamps":[4], "ports":[1], "stops":[Vector2i(6, 4)],
	 "mounts":[Vector2i(2, 4), Vector2i(2, 1), Vector2i(7, 1)], "start":[1, 2, 1]},
	{"lamps":[1], "ports":[4], "stops":[Vector2i(2, 1), Vector2i(6, 4), Vector2i(3, 2)],
	 "mounts":[Vector2i(1, 1), Vector2i(1, 4), Vector2i(4, 4), Vector2i(4, 2), Vector2i(8, 2), Vector2i(8, 4)],
	 "start":[2, 0, 1, 2, 0, 1]},
	{"lamps":[0, 2], "ports":[3, 1], "stops":[Vector2i(5, 0), Vector2i(8, 2), Vector2i(2, 3), Vector2i(4, 1)],
	 "mounts":[Vector2i(3, 0), Vector2i(3, 2), Vector2i(3, 3), Vector2i(7, 2), Vector2i(7, 1), Vector2i(5, 3), Vector2i(8, 1)],
	 "start":[0, 1, 2, 0, 1, 0, 1]},
	{"lamps":[1, 5], "ports":[4, 2], "stops":[Vector2i(2, 1), Vector2i(6, 3), Vector2i(4, 5), Vector2i(7, 4), Vector2i(9, 0)],
	 "mounts":[Vector2i(1, 1), Vector2i(1, 3), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 5),
		Vector2i(5, 0), Vector2i(5, 3), Vector2i(8, 0), Vector2i(8, 4)],
	 "start":[2, 0, 1, 0, 1, 1, 0, 2, 0]},
]

# Clear light in tenths per second. Marks are half-open intervals [open, close).
const SKY := [
	{"light":"1111111" + "77788887" + "111111111", "goals":[50], "wind":[], "start":[[2, 8]]},
	{"light":"111111" + "8888888" + "222222" + "999999999" + "11111",
	 "goals":[50, 73], "wind":[], "start":[[4, 13], [15, 22]]},
	{"light":"1111" + "9999999999" + "1111111" + "88888888" + "111111",
	 "goals":[73, 50], "wind":[9, 17, 29], "start":[[2, 10], [24, 32]]},
	{"light":"11111" + "8888888" + "33333" + "999999999" + "22222" + "78888887" + "111111",
	 "goals":[50, 73, 50], "wind":[1, 13, 21, 27, 39], "start":[[2, 9], [13, 23], [25, 35]]},
]

const TASKS := [
	["雨後的木樁", "基特拿走一桶積水，木架歪了。", "右移甲錘，氣泡往東走。", "右移乙錘，氣泡往南走。"],
	["一條斜撐", "掛上定天鏡，北腳陷進泥裡。", "丙錘會同時帶動東西、南北。", "試著用它補兩邊的零頭。"],
	["潮水回頭", "雨篷吸飽了水，斜拉索繃緊了。", "丙往東南，丁卻往西南。", "兩錘同移，東西偏差也會變。"],
	["重錘落下", "最後裝上沉甸甸的發條箱。", "兩條斜軌都會帶偏另一軸。", "先找南北，再收東西的尾數。"],
	["一束燈火", "「把燈借我，等不到天晴了。」", "把鏡片斜放，燈光就會轉彎。", "折平鏡片，光能直穿銅環。"],
	["雨水越過窗框", "架上的木楔擋住了直路。", "試從收光孔往回看。", "哪一對鏡片能繞過那枚木楔？"],
	["兩道光相逢", "基特又點了一盞藍燈。", "金光進 A，藍光進 B。", "兩束光能在空鏡座交叉。"],
	["夾縫裡的路", "艾許比把最後幾根斜撐鎖緊。", "兩盞燈要同時照亮各自的孔。", "接通一條路，再替另一束讓路。"],
	["雨停的那一刻", "基特把早上的透光紀錄攤開。", "柱越高，每秒留下的星光越多。", "藥膜受霧，雲秒不能超過三秒。"],
	["兩次短暫放晴", "「換片匣也要花時間啊。」", "兩片之間至少空出四秒。", "先拍外圈，再留長空檔拍內圈。"],
	["樹梢來風", "紅線是陣風，開著擋板會震動。", "沙包只夠壓住一張片的機座。", "哪一段好天氣躲不開風？"],
	["三張片的排練", "「來，這回我只替你數秒。」", "依序排好外圈、內圈、外圈。", "貼著紅線收片，仍來得及。"],
	["最後一片黃銅", "箱底只剩一片乾燥的黃銅。", "兩種零件都能車，卻只夠一種。", "「告訴我，你最怕錯過什麼？」"],
]

const TIPS := [
	"甲錘每格東西差 3，乙錘每格南北差 2。先讓氣泡落在任一條中線。",
	"只有丙錘能把南北的奇數變成偶數。它每格也會改變東西差 1。",
	"南北偏差為奇數時，只有丁錘能改變奇偶。甲錘只管東西。",
	"要消掉南北的奇數，乙錘要落在奇數刻度。最後可用丁錘補東西的偏差。",
	"光線往右撞上右端較高的鏡片會往上走。第二面一樣斜，光就能再往右走。",
	"試從左邊往下走，接近第二枚木楔前往上，最後一對鏡片再把光送下去。",
	"金光要先往下，讓藍光水平穿過金光的直線，抵達右邊再轉向。",
	"讓金光先向下，再從上緣越過障礙。下方藍光只要在中途往上轉一次。",
	"先把整段移到高柱上，再切換至收片端，把淨光調到至少 5 秒。",
	"試把兩張片分到兩個峰。第二張需要接近整個高峰，換片的四秒要留在谷底。",
	"第一張需要 7.3 秒淨光，避不開峰中的風。把沙包移到這一張再調整邊界。",
	"中峰有風，末峰的風在尾端。可以在陣風那一秒開始前收起最後一張。",
	"短暫放晴時快換片架能搶時間。擔心手忙腳亂來不及校正，可選穩速軸套。",
]

# A lamp test answers every premature lock. The rig itself never moves.
const SLIPS := [
	"鎖扣一收，架腳又陷了一點。",
	"斜撐吱了一聲，掛鏡歪向一邊。",
	"濕索一彈，雨篷潑下一片水。",
	"發條箱一沉，燈斑跑出靶心。",
]
# How the last rig was balanced decides which chore Kit has time to finish.
# Both are only starting positions, and the player may change either of them.
const SPREAD := 6
const FIRST_VANE := [0, 1, 1, 1]
const FIRST_BAG := {10:0, 11:1}

const TEAL := Color("143139")
const BRASS := Color("986735")
const WALNUT := Color("523821")
const INK := Color("322016")
const RUBY := Color("852e1e")
const GREEN := Color("124f4d")
const CLIP := Color("09121b")
const TABLE := Rect2(66, 140, 926, 581)
const PAD := Rect2(1014, 140, 515, 581)
const MARK := ["甲", "乙", "丙", "丁"]
const SLOT := ["整段", "開板端", "收片端"]
var s: Dictionary


func _init(seed_number: int, _facts: Dictionary) -> void:
	s = {"seed":seed_number, "step":0, "at":0, "mode":0, "anchor":-1,
		"positions":[], "remark":"", "checked":0}
	_setup()


func _setup() -> void:
	var n: int = s.step
	s.at = 0
	s.mode = 0
	s.anchor = -1
	s.remark = ""
	if n < 4:
		s.positions = RAILS[n].start.duplicate()
		if posmod(s.seed + n, 2) == 0:
			s.positions[0] = -s.positions[0]
	elif n < 8:
		s.positions = BEAMS[n - 4].start.duplicate()
		var mount := posmod(s.seed, s.positions.size())
		s.positions[mount] = (s.positions[mount] + 1) % 3
	elif n < 12:
		s.positions = SKY[n - 8].start.duplicate(true)
	else:
		s.positions = []
	if n >= 4 and n < 8 and s.get("brace", "") == "near":
		s.positions[0] = FIRST_VANE[n - 4]
	elif FIRST_BAG.has(n) and s.get("brace", "") == "wide":
		s.anchor = FIRST_BAG[n]
	s.tried = []
	s.last = s.positions.duplicate()
	s.prior = []


func title() -> String:
	if s.step < 4:
		return "雨後架台　·　配重"
	if s.step < 8:
		return "雨後架台　·　試光"
	if s.step < 12:
		return "雨後架台　·　演練"
	return "雨後架台　·　取捨"


func objective() -> String:
	if s.step == 3:
		return "氣泡回中心再鎖緊。四錘離零點共六格以上，基特先壓好沙包。不到六格，他先擺好一面鏡。"
	if s.step < 4:
		return "滑動配重，把水平儀的氣泡調回十字中心，再鎖緊。"
	if s.step < 8:
		return "旋轉鏡片或放平讓光直穿。把燈光送到右方同字母的孔。"
	if s.step < 12:
		return "排好曝光區間。淨光達標、雲秒不超過 3，每次換片留 4 秒。"
	return "選好一種配件，帶到全食觀測。"


func hint() -> String:
	return TIPS[s.step]


func controls() -> Array:
	if s.step < 4:
		return [[KEY_LEFT, "左移"], [KEY_RIGHT, "右移"], [KEY_SPACE, "換配重"], [KEY_TAB, "上一錘"], [KEY_T, "復位"], [KEY_ENTER, "鎖緊"]]
	if s.step < 8:
		return [[KEY_LEFT, "上座"], [KEY_RIGHT, "下座"], [KEY_SPACE, "轉鏡"], [KEY_TAB, "反轉"], [KEY_T, "復位"], [KEY_ENTER, "驗光"]]
	if s.step < 12:
		return [[KEY_LEFT, "早一秒"], [KEY_RIGHT, "晚一秒"], [KEY_SPACE, "換端點"], [KEY_TAB, "換片"],
			[KEY_T, "移沙包" if s.step >= 10 else "復位"], [KEY_ENTER, "試拍"]]
	return [[KEY_LEFT, "快換片架"], [KEY_RIGHT, "穩速軸套"], [KEY_ENTER, "裝配"]]


func evidence() -> Dictionary:
	return {"island_kit":"rack" if s.at == 0 else "bearing"}


func press(key: Key) -> bool:
	var delta := int(key == KEY_RIGHT) - int(key == KEY_LEFT)
	s.remark = ""
	if s.step == 12:
		if delta:
			s.at = 1 if delta > 0 else 0
		return key == KEY_ENTER
	if key == KEY_ENTER:
		s.checked += 1
		s.remark = _fault()
		if s.remark == "":
			if s.step == 3:
				s.brace = "wide" if _spread() >= SPREAD else "near"
			s.step += 1
			_setup()
		return false
	if key == KEY_T and s.step < 10:
		record_move()
		var known: Array = s.get("tried", [])
		_setup()
		s.tried = known
		s.remark = "器材已放回原位。"
		return false
	if s.step < 4:
		record_move()
		if delta:
			var stop: int = clampi(s.positions[s.at] + delta, -3, 3)
			if stop == s.positions[s.at]:
				s.remark = "%s錘已經頂到軌道盡頭。" % MARK[s.at]
			s.positions[s.at] = stop
			record_move()
		elif key in [KEY_TAB, KEY_SPACE]:
			s.at = posmod(s.at + (1 if key == KEY_SPACE else -1), s.positions.size())
	elif s.step < 8:
		if delta:
			s.at = posmod(s.at + delta, s.positions.size())
		elif key in [KEY_TAB, KEY_SPACE]:
			s.positions[s.at] = posmod(s.positions[s.at] + (1 if key == KEY_SPACE else -1), 3)
	else:
		_slide(delta, key)
	return false


func _slide(delta: int, key: Key) -> void:
	if key == KEY_TAB:
		s.at = (s.at + 1) % s.positions.size()
		s.mode = 0
	elif key == KEY_SPACE:
		s.mode = (s.mode + 1) % 3
	elif key == KEY_T:
		s.anchor = -1 if s.anchor == s.at else s.at
	elif delta:
		var limit: int = SKY[s.step - 8].light.length()
		var pair: Array = s.positions[s.at]
		var a: int = pair[0] + (delta if s.mode != 2 else 0)
		var b: int = pair[1] + (delta if s.mode != 1 else 0)
		if a >= 0 and b <= limit and b > a:
			s.positions[s.at] = [a, b]
		else:
			s.remark = "已到邊界。切換到另一端試試。"


func _balance(positions: Array = s.positions) -> Vector2i:
	var rig: Dictionary = RAILS[s.step]
	var offset: Vector2i = rig.bias
	for i in positions.size():
		offset += rig.ratios[i] * int(positions[i])
	return offset


# The mouse sets positions directly, so moves are noticed by comparison.
# Saves made before these fields existed simply begin with an empty page.
func record_move() -> void:
	var last: Array = s.get("last", [])
	var tried: Array = s.get("tried", [])
	if last.size() == s.positions.size() and last != s.positions:
		for i in last.size():
			if last[i] != s.positions[i] and not tried.has(i):
				tried.append(i)
		s.prior = last
	s.tried = tried
	s.last = s.positions.duplicate()


func _spread() -> int:
	var total := 0
	for stop in s.positions:
		total += absi(int(stop))
	return total


static func _way(v: Vector2i, gap := "　") -> String:
	var words := PackedStringArray()
	if v.x != 0:
		words.append("%s %d" % ["東" if v.x > 0 else "西", absi(v.x)])
	if v.y != 0:
		words.append("%s %d" % ["南" if v.y > 0 else "北", absi(v.y)])
	return gap.join(words)


func _beam(lamp: int) -> Dictionary:
	var plan: Dictionary = BEAMS[s.step - 4]
	var tip := Vector2i(-1, plan.lamps[lamp])
	var velocity := Vector2i.RIGHT
	var points := [tip]
	while true:
		tip += velocity
		points.append(tip)
		if tip.x < 0 or tip.x >= 10 or tip.y < 0 or tip.y >= 6:
			break
		if plan.stops.has(tip):
			return {"points":points, "lit":false, "stop":true}
		var i: int = plan.mounts.find(tip)
		if i >= 0 and s.positions[i] != 2:
			velocity = Vector2i(velocity.y, velocity.x) * (-1 if s.positions[i] == 0 else 1)
	# Reversible, lossless turns cannot form a closed orbit from a boundary ray.
	return {"points":points, "lit":tip == Vector2i(10, plan.ports[lamp]), "stop":false}


func _meter(i: int) -> Dictionary:
	var sky: Dictionary = SKY[s.step - 8]
	var pair: Array = s.positions[i]
	var light := 0
	var wind := false
	for tick in range(pair[0], pair[1]):
		light += int(sky.light[tick])
		wind = wind or sky.wind.has(tick)
	var fog: int = 10 * (pair[1] - pair[0]) - light
	var issue := ""
	if i > 0 and pair[0] - s.positions[i - 1][1] < 4:
		issue = "來不及換片"
	elif wind and s.anchor != i:
		issue = "風震"
	elif fog > 30:
		issue = "霧光過多"
	elif light < sky.goals[i]:
		issue = "光量不足"
	return {"light":light, "fog":fog, "issue":issue}


func _fault() -> String:
	if s.step < 4:
		var lean := _balance()
		return "" if lean == Vector2i.ZERO else SLIPS[s.step]
	if s.step < 8:
		for i in BEAMS[s.step - 4].lamps.size():
			var beam := _beam(i)
			if not beam.lit:
				return "%s 光被木楔遮住了。" % "AB"[i] if beam.stop else "%s 光錯過收光孔。" % "AB"[i]
	else:
		for i in s.positions.size():
			var issue: String = _meter(i).issue
			if issue != "":
				return "第 %d 張　·　%s" % [i + 1, issue]
	return ""


func render(ui, age: float) -> void:
	var step: int = s.step
	ui.draw_rect(TABLE.grow(5), CLIP)
	ui.draw_texture_rect(ui.OAK, TABLE, false, Color("8b7153"))
	ui.draw_rect(TABLE.grow(-5), BRASS, false, 2)
	ui.draw_rect(TABLE.grow(-16), CLIP)
	ui.draw_rect(TABLE.grow(-20), Color("233639"), false, 2)
	for at in [Vector2(78, 152), Vector2(980, 152), Vector2(78, 709), Vector2(980, 709)]:
		_screw(ui, at)
	ui._text(105, 191, "R O Ç A   S U N D Y     /     1 9 1 9", 18, ui.GOLD, ui.LATIN)
	var heading := ["配重台　／　示意", "油燈試光板　／　示意", "透光紀錄　／　模擬", "營地工坊　／　示意"]
	ui._center(816, 191, heading[step >> 2], 21, ui.COOL)
	ui.draw_line(Vector2(103, 206), Vector2(954, 206), Color(BRASS, 0.7), 1)
	_page(ui)
	if step < 4:
		_level(ui, age)
	elif step < 8:
		_glass(ui, age)
	elif step < 12:
		_rehearse(ui)
	else:
		_parts(ui)


func _screw(ui, at: Vector2) -> void:
	ui.draw_circle(at, 7.5, WALNUT, true, -1, true)
	ui.draw_circle(at + Vector2(-0.4, -0.7), 6.0, ui.GOLD, true, -1, true)
	ui.draw_line(at - Vector2(3, 3), at + Vector2(3, 3), WALNUT, 2, true)


func _page(ui) -> void:
	var line: Array = TASKS[s.step]
	ui.draw_rect(Rect2(1022, 147, 515, 581), Color("0b090ab0"))
	ui.draw_texture_rect(ui.PAPER, PAD, false, Color("f5e1b8"))
	ui.draw_rect(PAD.grow(-10), Color(WALNUT, 0.55), false, 1)
	ui._text(1050, 190, "F I E L D   B O O K", 18, INK, ui.LATIN)
	ui._text(1375, 191, "%02d / 13" % (s.step + 1), 21, RUBY, ui.MONO)
	for i in 13:
		var x: float = 1050.0 + i * 32 + (i >> 2) * 9
		ui.draw_rect(Rect2(x, 205, 26, 5), GREEN if i < s.step else (RUBY if i == s.step else Color(WALNUT, 0.22)))
	ui._text(1049, 264, line[0], 37, INK)
	for i in 3:
		ui._text(1051, 309 + i * 37, line[i + 1], 24, INK)
	for y in [407, 636]:
		ui.draw_line(Vector2(1051, y), Vector2(1491, y), Color(WALNUT, 0.62), 1)
	var note: String = s.remark
	var pen := RUBY
	if note.is_empty():
		pen = GREEN
		if s.step == 12:
			note = "配件會跟著你進入全食。"
		elif _fault().is_empty():
			note = ["兩軸歸零，可以鎖緊。", "燈光已入孔，可以驗光。", "曝光安排妥當，可以試拍。"][int(s.step) >> 2]
		else:
			note = _aside()
	ui._center(1270, 684, note, 24, pen)


func _aside() -> String:
	var step: int = s.step
	if step < 4:
		var prior: Array = s.get("prior", [])
		if prior.is_empty():
			return "左右推一格，看氣泡往哪裡走。"
		var old := _balance(prior)
		var now := _balance()
		if old == now:
			return "氣泡沒有離開原來的位置。"
		var gain := old.length_squared() - now.length_squared()
		return "氣泡往%s，%s。" % [_way(now - old, "、"), "近了" if gain > 0 else ("遠了" if gain < 0 else "一樣遠")]
	var brace: String = s.get("brace", "")
	if step < 8:
		if brace == "near" and s.positions[0] == FIRST_VANE[step - 4]:
			return "第 01 座鏡，基特已經擺好。"
		if brace == "wide" and step == 4:
			return "沙包會留給有風的那次演練。"
		return "亮環是目前操作的鏡座。"
	if brace == "wide" and FIRST_BAG.has(step) and s.anchor == FIRST_BAG[step]:
		return "基特已先壓好沙包，仍可移動。"
	return "看高柱找出放晴的時段。"


# Like a curved vial, the scale tightens towards its rim. Even the largest
# reachable error stays on the glass and every notch still moves the bubble.
static func _vial(lean: Vector2) -> Vector2:
	return lean.normalized() * 106.0 * log(1.0 + lean.length() / 4.0) / log(9.0)


func _level(ui, age: float) -> void:
	var lean := _balance()
	var step: int = s.step
	var ratios: Array = RAILS[step].ratios
	var count := ratios.size()
	var tested: bool = lean != Vector2i.ZERO and s.remark == SLIPS[step]
	var c := Vector2(802, 426)
	for band in [[143, WALNUT], [140, ui.GOLD], [137, BRASS], [131, CLIP], [126, Color("2c2118") if tested else TEAL]]:
		ui.draw_circle(c, band[0], band[1], true, -1, true)
	for i in 60:
		var v := Vector2.from_angle(i * TAU / 60)
		ui.draw_line(c + v * 124, c + v * (111 if i % 5 == 0 else 119), Color(ui.GOLD, 0.77), 1.6, true)
	for units in [3, 8, 18]:
		ui.draw_arc(c, _vial(Vector2(units, 0)).x, 0, TAU, 96, Color(ui.COOL, 0.25), 1.1, true)
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		ui.draw_line(c - axis * 109, c + axis * 109, Color(ui.COOL, 0.6), 1.5, true)
		for units in [-18, -12, -8, -5, -3, -2, -1, 1, 2, 3, 5, 8, 12, 18]:
			var at: Vector2 = c + _vial(axis * units)
			ui.draw_line(at - axis.orthogonal() * 4, at + axis.orthogonal() * 4, ui.COOL, 1)
	ui._center(c.x, 263, "北", 22, ui.GOLD)
	ui._center(c.x, 609, "南", 22, ui.GOLD)
	ui._center(c.x - 155, 433, "西", 20, ui.GOLD)
	ui._center(c.x + 156, 433, "東", 20, ui.GOLD)
	var tint: Color = ui.COOL if lean == Vector2i.ZERO else ui.GOLD
	if tested:
		_target(ui, c, lean)
	else:
		var bubble := c + _vial(Vector2(lean))
		var prior: Array = s.get("prior", [])
		if not prior.is_empty():
			var ghost := c + _vial(Vector2(_balance(prior)))
			if ghost.distance_to(bubble) > 4:
				ui.draw_circle(ghost, 11, Color(ui.CREAM, 0.3), false, 1.3, true)
				ui.draw_line(ghost, bubble, Color(ui.CREAM, 0.4), 1.6, true)
		ui.draw_circle(c, 17, ui.GOLD, false, 1.5, true)
		# The taut, rain-soaked guy rope keeps the bubble trembling.
		if step == 2 and lean != Vector2i.ZERO:
			bubble.x += sin(age * 1.7) * 2.5
		ui.draw_circle(bubble, 12, Color(tint, 0.32), true, -1, true)
		ui.draw_circle(bubble, 11, tint, false, 2, true)
		ui.draw_circle(bubble - Vector2(4, 5), 2.6, ui.CREAM, true, -1, true)
		_reach(ui, c, lean)
	ui._text(110, 253, "配重滑軌", 23, ui.GOLD)
	if step == 3:
		var total := _spread()
		ui._text(330, 253, "離零點共 %d 格　·　%s" % [total, "先壓沙包" if total >= SPREAD else "先擺一面鏡"], 20, ui.COOL)
	for k in range(-3, 4):
		ui._center(224 + 62 * (k + 3), 284, "%+d" % k if k else "0", 19, ui.CREAM, ui.MONO)
	var knobs := []
	for i in count:
		var y := 467 + (i - (count - 1) * 0.5) * 86
		var selected: bool = s.at == i
		var ratio: Vector2i = ratios[i]
		# Diagonal rails visibly slope. Straight ones act on a single axis.
		var slope: float = ratio.y / 62.0 if ratio.x != 0 else 0.0
		var x := 224.0 + 62 * (int(s.positions[i]) + 3)
		var knob := Vector2(x, y + (x - 410) * slope)
		knobs.append(knob)
		if selected:
			ui.draw_rect(Rect2(107, y - 37, 528, 74), TEAL)
			ui.draw_rect(Rect2(107, y - 37, 4, 74), ui.GOLD)
		ui._center(156, y + 10, MARK[i], 29, ui.GOLD if selected else ui.CREAM)
		var left := Vector2(201, y - 209 * slope)
		var right := Vector2(617, y + 207 * slope)
		for band in [[0, 16, WALNUT], [-5.5, 3, BRASS], [5, 2, ui.GOLD]]:
			var drop := Vector2(0, band[0])
			ui.draw_line(left + drop, right + drop, band[2], band[1], true)
		for slot in 7:
			var hole := 224 + slot * 62
			ui.draw_circle(Vector2(hole, y + (hole - 410) * slope), 4.5, CLIP, true, -1, true)
		ui.draw_rect(Rect2(knob - Vector2(22, 21), Vector2(44, 45)), WALNUT)
		ui.draw_rect(Rect2(knob - Vector2(20, 22), Vector2(40, 42)), ui.GOLD if selected else Color("b28e61"))
		ui.draw_rect(Rect2(knob + Vector2(-20, 14), Vector2(40, 6)), BRASS)
		_screw(ui, knob - Vector2(0, 2))
		if selected:
			_triangle(ui, knob - Vector2(0, 26), Vector2.DOWN, 6, ui.COOL)
	if step == 2:
		var rope := PackedVector2Array()
		for i in 13:
			var u := i / 12.0
			rope.append((knobs[2] + Vector2(0, 24)).lerp(knobs[3] - Vector2(0, 22), u) + Vector2(0, sin(u * PI) * 5))
		ui.draw_polyline(rope, Color(ui.COOL, 0.55), 2, true)
	var words := PackedStringArray()
	if lean.x != 0:
		words.append("偏%s %d" % ["東" if lean.x > 0 else "西", absi(lean.x)])
	if lean.y != 0:
		words.append("偏%s %d" % ["南" if lean.y > 0 else "北", absi(lean.y)])
	var place: String = "正中" if words.is_empty() else "　　".join(words)
	ui._center(527, 676, ("試光燈斑　　　" if tested else "氣泡　　　") + place, 25, tint)
	_findings(ui, ratios)


# Seven possible resting places for the selected weight. Which end belongs to
# which direction stays unknown until the player has pushed it once.
func _reach(ui, c: Vector2, lean: Vector2i) -> void:
	var ratio: Vector2i = RAILS[s.step].ratios[s.at]
	var here: int = s.positions[s.at]
	var known: bool = s.get("tried", []).has(s.at)
	var track := PackedVector2Array()
	for k in range(-3, 4):
		track.append(c + _vial(Vector2(lean + ratio * (k - here))))
	ui.draw_polyline(track, Color(ui.CREAM, 0.34), 1.3, true)
	for i in 7:
		var next := known and absi(i - 3 - here) == 1
		ui.draw_circle(track[i], 4.2 if next else 2.7, ui.GOLD if next else Color(ui.CREAM, 0.65), true, -1, true)
	for end in [0, 6]:
		if end - 3 == here:
			continue
		var away := track[1 if end == 0 else 5].direction_to(track[end])
		var tag := track[end] + away * 17
		tag = c + (tag - c).limit_length(112)
		ui.draw_circle(tag, 11, Color(CLIP, 0.85), true, -1, true)
		ui._center(tag.x, tag.y + 6, ("左" if end == 0 else "右") if known else "？", 17, ui.GOLD if known else ui.CREAM)


# The same lamp and receiver the player will route by mirror in the next task.
func _target(ui, c: Vector2, lean: Vector2i) -> void:
	var spot := c + _vial(Vector2(lean))
	ui.draw_circle(c, 7, CLIP, true, -1, true)
	ui.draw_circle(c, 7, ui.GOLD, false, 2, true)
	ui._center(c.x - 24, c.y + 29, "A", 20, ui.GOLD, ui.LATIN)
	var lamp := c + Vector2(0, -118)
	for thickness in [10.0, 5.0, 1.6]:
		ui.draw_line(lamp, spot, Color(ui.GOLD, 0.8 if thickness < 2 else 0.12), thickness, true)
	for i in range(5, 0, -1):
		ui.draw_circle(spot, i * 3.6, Color(ui.GOLD, 0.17), true, -1, true)
	ui.draw_circle(spot, 4, ui.CREAM, true, -1, true)
	ui.draw_circle(lamp, 6, ui.GOLD, true, -1, true)


# Earlier notes stay on the page. After the rope or the crate changes the rig,
# the player finds out which of them can no longer be trusted.
func _findings(ui, ratios: Array) -> void:
	ui._text(1051, 449, "右移一格，氣泡往", 23, INK)
	var before: Array = RAILS[s.step - 1].ratios if s.step > 0 else []
	if s.step > 0:
		ui._text(1336, 448, "上回的筆記", 19, Color(INK, 0.75))
	var tried: Array = s.get("tried", [])
	for i in ratios.size():
		var y := 490 + 40 * i
		var known := tried.has(i)
		var ratio: Vector2i = ratios[i]
		var pen := GREEN if s.at == i else INK
		if s.at == i:
			ui.draw_rect(Rect2(1050, y - 28, 441, 37), Color(GREEN, 0.12))
		ui._text(1066, y, MARK[i] + "錘", 23, pen)
		if known:
			var d := Vector2(ratio).normalized()
			var hub := Vector2(1138, y - 9)
			ui.draw_line(hub - d * 11, hub + d * 6, pen, 2, true)
			_triangle(ui, hub + d * 12, d, 5, pen)
			ui._text(1165, y, _way(ratio), 23, pen)
		else:
			ui._text(1165, y, "推一格試試", 21, Color(INK, 0.72))
		if s.step == 0:
			continue
		if i >= before.size():
			ui._text(1336, y, "新掛上", 19, Color(INK, 0.75))
			continue
		var changed: bool = known and before[i] != ratio
		var old := _way(before[i])
		ui._text(1336, y, old, 19, RUBY if changed else Color(INK, 0.75))
		if changed:
			ui.draw_line(Vector2(1332, y - 7), Vector2(1428 if before[i].x != 0 and before[i].y != 0 else 1380, y - 7), RUBY, 1.8, true)
			ui._text(1438, y, "變了", 19, RUBY)
		elif known:
			ui._text(1438, y, "仍準", 19, GREEN)


func _triangle(ui, tip: Vector2, direction: Vector2, radius: float, tint: Color) -> void:
	var tail := tip - direction * radius * 1.6
	var across := direction.orthogonal() * radius
	ui.draw_colored_polygon(PackedVector2Array([tip, tail + across, tail - across]), tint)


func _point(cell: Vector2i) -> Vector2:
	return Vector2(179.0 + cell.x * 76, clampf(254.0 + cell.y * 72, 215, 651))


func _glass(ui, age: float) -> void:
	var plan: Dictionary = BEAMS[s.step - 4]
	for i in 10:
		ui.draw_line(_point(Vector2i(i, 0)), _point(Vector2i(i, 5)), Color(ui.COOL, 0.1), 1)
	for row in 6:
		ui.draw_line(_point(Vector2i(0, row)), _point(Vector2i(9, row)), Color(ui.COOL, 0.1), 1)
		for col in 10:
			ui.draw_circle(_point(Vector2i(col, row)), 2.3, Color(ui.COOL, 0.23), true, -1, true)
	for at: Vector2i in plan.stops:
		var p := _point(at)
		ui.draw_rect(Rect2(p - Vector2(25, 25), Vector2(50, 50)), WALNUT)
		ui.draw_rect(Rect2(p - Vector2(23, 23), Vector2(46, 46)), BRASS, false, 2)
		for side in [-1, 1]:
			var d := Vector2(14, side * 14)
			ui.draw_line(p - d, p + d, Color(ui.RED, 0.9), 3, true)
	for i in plan.mounts.size():
		var p := _point(plan.mounts[i])
		ui.draw_circle(p, 27, TEAL, true, -1, true)
		ui.draw_circle(p, 26, BRASS, false, 2, true)
		if s.at == i:
			ui.draw_arc(p, 32, 0, TAU, 72, ui.GOLD, 2.8, true)
			for j in 4:
				var d := Vector2.from_angle(j * PI * 0.5)
				ui.draw_line(p + d * 28, p + d * 35, ui.GOLD, 3, true)
	for i in plan.lamps.size():
		var beam := _beam(i)
		var points := PackedVector2Array()
		for cell: Vector2i in beam.points:
			points.append(_point(cell))
		var color: Color = ui.GOLD if i == 0 else ui.COOL
		for thickness in [12.0, 6.0, 2.0]:
			ui.draw_polyline(points, Color(color, 2.0 / thickness if thickness == 2.0 else 0.09), thickness, true)
		for j in range(1, points.size() - 1):
			if j % 3 == 1:
				var along := points[j - 1].direction_to(points[j])
				_triangle(ui, points[j] - along * 32, along, 4.0, color)
		if not GameSettings.reduced_motion:
			var progress := fposmod(age * 2.9, points.size() - 1.0)
			var k := floori(progress)
			var bead := points[k].lerp(points[k + 1], progress - k)
			ui.draw_circle(bead, 3.3, ui.CREAM, true, -1, true)
		var port := _point(Vector2i(10, plan.ports[i]))
		for p in [points[0], port]:
			var lit: bool = p == points[0] or beam.lit
			ui.draw_circle(p, 18, color if lit else CLIP, true, -1, true)
			ui.draw_circle(p, 18, color, false, 2, true)
			ui._center(p.x, p.y + 7, "AB"[i], 20, INK if lit else color, ui.LATIN)
		if not beam.lit:
			ui.draw_circle(points[-1], 5, ui.RED, true, -1, true)
		ui._text(1053, 452 + i * 48, "燈 %s" % "AB"[i], 24, INK)
		var note := "已入孔" if beam.lit else ("木楔遮光" if beam.stop else "尚未入孔")
		ui._text(1195, 452 + i * 48, note, 24, GREEN if beam.lit else RUBY)
	for i in plan.mounts.size():
		var p := _point(plan.mounts[i])
		var mode: int = s.positions[i]
		if mode != 2:
			var d := Vector2(16, -16 if mode == 0 else 16)
			ui.draw_line(p - d, p + d, BRASS, 8, true)
			ui.draw_line(p - d, p + d, ui.CREAM, 3.6, true)
		else:
			ui.draw_circle(p, 20, Color(ui.COOL, 0.35), false, 1.2, true)
		if s.at == i:
			ui._text(1053, 562, "鏡座 %02d" % (i + 1), 25, INK)
			ui._text(1195, 562, ["右端較高", "左端較高", "放平直通"][mode], 25, GREEN)
	ui._text(1053, 610, "斜鏡轉九十度，空環讓光直行。", 22, INK)
	ui._center(526, 688, "左邊是試光燈　　×  木楔　　右邊是收光孔", 22, ui.CREAM)


func _rehearse(ui) -> void:
	var sky: Dictionary = SKY[s.step - 8]
	var duration: int = sky.light.length()
	var width := 816.0 / duration
	var origin := 130.0
	var rule := 405.0
	var n: int = s.positions.size()
	var current: Array = s.positions[s.at]
	var clip := Rect2(origin + current[0] * width, 236, (current[1] - current[0]) * width, 173)
	ui.draw_rect(clip, Color(ui.GOLD, 0.13))
	for tick in range(0, duration + 1):
		var x := origin + tick * width
		if tick % 5 == 0:
			ui.draw_line(Vector2(x, 241), Vector2(x, 623), Color(ui.COOL, 0.13), 1)
			ui._center(x, 435, str(tick), 18, ui.CREAM, ui.MONO)
		elif tick == duration:
			if duration % 5 >= 3:
				ui._center(x, 435, str(tick), 18, ui.CREAM, ui.MONO)
		if tick == duration:
			break
		var h := int(sky.light[tick]) * 16
		var wash := Rect2(x + 1, rule - h, width - 2, h)
		var color: Color = ui.GOLD if h >= 110 else ui.COOL
		ui.draw_rect(wash, Color(color, 0.63 if h >= 110 else 0.21))
		ui.draw_rect(Rect2(wash.position, Vector2(width - 2, 3)), color)
	ui.draw_line(Vector2(origin, rule), Vector2(946, rule), ui.CREAM, 1.6)
	for edge in [clip.position.x, clip.end.x]:
		ui.draw_line(Vector2(edge, 242), Vector2(edge, rule), ui.GOLD, 2)
	for tick in sky.wind:
		var x: float = origin + (tick + 0.5) * width
		ui.draw_line(Vector2(x, 233), Vector2(x, 629), Color(ui.RED, 0.86), 1.8)
		_triangle(ui, Vector2(x, 239), Vector2.DOWN, 8, ui.RED)
	for i in n:
		var y := 476 + i * 62
		var pair: Array = s.positions[i]
		var bad: String = _meter(i).issue
		var active: bool = s.at == i
		var tint: Color = ui.COOL if bad.is_empty() else ui.RED
		ui._center(106, y + 7, str(i + 1), 22, ui.GOLD if active else ui.CREAM, ui.MONO)
		ui.draw_line(Vector2(origin, y), Vector2(946, y), Color(ui.CREAM, 0.34), 1)
		var start: float = origin + pair[0] * width
		var end: float = origin + pair[1] * width
		var box := Rect2(start, y - 16, end - start, 32)
		ui.draw_rect(box, TEAL)
		ui.draw_rect(box, Color(tint, 0.27) if active else Color(tint, 0.14))
		ui.draw_rect(box, tint if active else Color(tint, 0.55), false, 2.0)
		if i + 1 < n:
			var wait := minf(width * 4.0, 946.0 - end)
			if wait > 0:
				ui.draw_rect(Rect2(end, y - 10, wait, 20), Color(BRASS, 0.43))
				for k in 4:
					var line := end + (k + 0.5) * width
					if line < 946:
						ui.draw_line(Vector2(line - 4, y + 7), Vector2(line + 4, y - 7), ui.GOLD, 1.3)
		if active:
			if s.mode != 2:
				_triangle(ui, Vector2(start, y), Vector2.RIGHT, 7, ui.GOLD)
			if s.mode != 1:
				_triangle(ui, Vector2(end, y), Vector2.LEFT, 7, ui.GOLD)
		if end - start >= 76:
			ui._center((start + end) * 0.5, y + 8, "%d s" % (pair[1] - pair[0]), 19, ui.CREAM, ui.MONO)
		if s.anchor == i:
			ui.draw_circle(Vector2(106, y), 19, ui.GOLD, false, 2, true)
	var at := "調整第 %d 張的%s　　%d → %d 秒" % [s.at + 1, SLOT[s.mode], current[0], current[1]]
	ui._center(523, 677, at, 24, ui.GOLD)
	ui._text(1050, 447, "片　　 淨光 / 目標　　雲秒　　狀態", 21, INK)
	for i in n:
		var data := _meter(i)
		var y := 485 + i * 41
		if s.at == i:
			ui.draw_rect(Rect2(1046, y - 26, 450, 36), Color(GREEN, 0.12))
		ui._text(1056, y, "%d" % (i + 1), 22, INK, ui.MONO)
		ui._text(1104, y, "%.1f / %.1f" % [data.light * 0.1, sky.goals[i] * 0.1], 20, INK, ui.MONO)
		ui._text(1264, y, "%.1f" % (data.fog * 0.1), 20, INK, ui.MONO)
		var ok: bool = data.issue.is_empty()
		ui._text(1350, y, "可拍" if ok else data.issue, 22, GREEN if ok else RUBY)
	if sky.wind.is_empty():
		ui._text(1051, 612, "斜紋是換片時間，本次不耗底片。", 22, INK)
	else:
		var bag := "尚未壓上沙包" if s.anchor < 0 else "沙包壓在第 %d 張" % (s.anchor + 1)
		ui._text(1051, 612, "紅線為風　·　" + bag, 22, INK)


func _parts(ui) -> void:
	for i in 2:
		var c := Vector2(314 + i * 428, 417)
		var active: bool = s.at == i
		var tint: Color = ui.GOLD if active else Color("877966")
		var rect := Rect2(c.x - 193, 238, 386, 403)
		ui.draw_rect(rect, TEAL if active else Color("101c25"))
		ui.draw_rect(rect, tint, false, 2)
		for corner in [rect.position + Vector2(15, 15), rect.end - Vector2(15, 15)]:
			_screw(ui, corner)
		if i == 0:
			for j in 3:
				var origin := c + Vector2(-145 + j * 36, -81 + j * 15)
				var plate := Rect2(origin, Vector2(216, 142))
				ui.draw_rect(plate, WALNUT)
				ui.draw_rect(plate, BRASS, false, 5)
				ui.draw_rect(plate.grow(-8), CLIP)
				ui.draw_rect(plate.grow(-14), Color(ui.COOL, 0.26), false, 1)
				ui.draw_line(origin + Vector2(22, 113), origin + Vector2(116, 22), Color(ui.COOL, 0.22), 3, true)
				ui.draw_line(origin + Vector2(38, 113), origin + Vector2(132, 22), Color(ui.COOL, 0.14), 1.5, true)
				ui.draw_rect(Rect2(origin.x + 76, origin.y - 16, 64, 20), tint)
				_screw(ui, origin + Vector2(108, -6))
			ui.draw_rect(Rect2(c.x - 157, c.y + 87, 317, 19), BRASS)
			ui.draw_rect(Rect2(c.x - 157, c.y + 88, 317, 4), tint)
			for side in [-1, 1]:
				_screw(ui, c + Vector2(side * 146, 97))
		else:
			for k in 32:
				var d := Vector2.from_angle(TAU * k / 32)
				ui.draw_line(c + d * 100, c + d * 119, BRASS, 11, true)
			for band in [[106, WALNUT], [103, tint], [99, BRASS], [92, CLIP], [67, tint],
					[63, BRASS], [52, WALNUT], [45, CLIP], [34, Color("64675e")], [29, TEAL]]:
				ui.draw_circle(c, band[0], band[1], true, -1, true)
			for k in 12:
				var p := c + Vector2.from_angle(TAU * k / 12.0) * 80
				ui.draw_circle(p, 10, Color("8b9693"), true, -1, true)
				ui.draw_circle(p - Vector2(3, 3), 4, ui.CREAM, true, -1, true)
			ui.draw_arc(c, 59, -PI * 0.89, -PI * 0.33, 46, ui.CREAM, 2.5, true)
			_screw(ui, c)
		ui._center(c.x, 604, ["快換片架", "穩速軸套"][i], 30, tint)
	ui._center(526, 684, "一片黃銅　·　只能做一件", 23, ui.CREAM)
	ui._text(1051, 459, "快換片架", 27, GREEN if s.at == 0 else INK)
	ui._text(1051, 501, "換一張片從 4 秒縮短到 2.5 秒。", 23, INK)
	ui._text(1051, 561, "穩速軸套", 27, GREEN if s.at == 1 else INK)
	ui._text(1051, 603, "追蹤偏移帶來的額外拖影減半。", 23, INK)
