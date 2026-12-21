extends RefCounted
## January, Cambridge. The star positions are projected from the expedition
## catalogue. All scratched plates and offsets are Kit's practice material.

const Catalogue := preload("res://v3/astronomy/star_catalogue.gd")
enum { ORIENT, WALK, REPAIR, FIT, ANCHORS, PACK }
const COUNT := 13
const CENTRE := Vector2(407, 431)
const ARC_SCALE := 120.0
const NAMES := ["翻面的描圖", "尋回斷線", "玻璃上的指紋", "外圈的證詞", "長基線", "只剩一格"]
const ROUNDS := [3, 3, 3, 3, 1, 1]
const LAMP := Color("ffdd96")
const TEAL := Color("84d4d4")
const AMBER := Color("cf9551")
const RUST := Color("fb9572")
const UNDER := Color("101b26")
const STROKE := Color("67808e70")
const MODEL_RADIUS := [1.12, 1.45, 1.9, 2.5, 3.3, 4.5, 5.8]
const RESIDUALS := [0.012, -0.016, 0.007, 0.0, -0.012, 0.013, -0.004]
const TRIALS := [[0, 3], [4, 0], [8, -2]]
const TOLERANCE := 0.046

# Immutable projections, rebuilt at construction, independent of the save.
var _points: Array[Vector2] = []
var _mags: Array[float] = []
var s: Dictionary


func _init(seed_number: int, _facts: Dictionary) -> void:
	var stars := Catalogue.load_catalogue()
	var sun: Dictionary = stars.sun
	_points.resize(COUNT)
	_mags.resize(COUNT)
	for star: Dictionary in stars.stars:
		if not star.has("plate_number"):
			continue
		var idx := int(star.plate_number) - 1
		var point := Catalogue.project_to_plate_mm(star.ra_deg, star.dec_deg, sun.ra_deg, sun.dec_deg, 1.0)
		_points[idx] = -point * rad_to_deg(1.0) * ARC_SCALE
		_mags[idx] = star.v_mag
	s = {"seed": posmod(seed_number, 12), "stage": ORIENT, "round": 0, "refs": [],
		"tool": 0, "mistakes": 0, "picks": [], "done": false}
	_setup()


func _setup() -> void:
	var r: int = s.round
	s.done = false
	s.inspecting = false
	s.feedback = ""
	s.axis = 0
	s.detail = false
	s.turn = 0
	s.cursor = posmod(3 * r + s.seed, COUNT)
	s.picks = []
	match s.stage:
		ORIENT:
			s.turn = posmod([3, 15, 7][r] + s.seed % 4, 24)
			s.flipped = r > 0
			s.glass = 1
		WALK:
			s.turn = [0, 1, 3][r]
		REPAIR:
			s.screws = [[4, -3, 0, 0], [-3, 4, -4, 0], [2, -4, 3, -3]][r].duplicate()
			if s.seed % 2:
				s.screws[0] = -s.screws[0]
		FIT:
			s.bend = [0, 1, 3][r]
			s.stretch = [-2, 0, 2][r]
			s.axis = 1 if r == 0 else 0


func title() -> String:
	var label: String = NAMES[s.stage]
	if s.stage == REPAIR and s.inspecting:
		label = "挑出壞星像"
	return "%s　%d / 3" % [label, s.round + 1] if ROUNDS[s.stage] > 1 else label


func objective() -> String:
	match s.stage:
		ORIENT:
			return ["旋轉描圖，讓每顆金星落進藍圈。", "翻到另一面，再用轉盤對準畢宿星團。", "調整片距、正反面與角度，疊合整片星空。"][s.round]
		WALK:
			return "依描圖的編號順序，在左側星圖連出同一條線。"
		REPAIR:
			return "圈出 %d 顆與參考圖不相符的星像，再封存。" % faults().size() if s.inspecting else "調整螺桿，讓四個金十字都落在藍圈中央。"
		FIT:
			return "調整模型，讓金線通過所有藍色測量範圍。"
		ANCHORS:
			return "找兩顆亮度足夠、相距至少八個太陽半徑的星。"
	return "選一件帶上船的工具。基特會保管另一件。"


func hint() -> String:
	if s.done:
		return "本頁已記入觀測簿，翻頁繼續。"
	match s.stage:
		ORIENT:
			return ["先看最亮的兩顆星，它們排成一支斜指針。", "轉動不會改變左右手性。翻一次面，再對照靠得很近的星對。", "先讓星對朝對方向。如果越靠邊差得越多，試試換片距。"][s.round]
		WALK:
			return "把右側的北針轉到朝上，找到最長的邊，再按順序標記。可逐點撤銷。"
		REPAIR:
			if s.inspecting:
				return "逐顆查看放大鏡。沒入圈的、拖成線的、只剩空圈的都要剔除。"
			return "四角同向偏是平移，繞中心偏是角度，向裡或向外偏是倍率。逐一消去。"
		FIT:
			return "先看最右邊的遠星，伸縮會放大它的偏差。再用最左邊的近星定偏折。"
		ANCHORS:
			return "星等數字越小越亮。試著把線拉到星圖左上和右下，兩端都要夠亮。"
	return "尋星圈幫忙找目標，磨砂對位片幫忙比對。這次沒有標準答案。"


func evidence() -> Dictionary:
	return {"cambridge_tool": "finder" if s.tool == 0 else "overlay", "cambridge_plate": s.refs.duplicate(),
		"cambridge_rechecks": s.mistakes}


func controls() -> Array:
	if s.done:
		return [[KEY_ENTER, "翻頁"]]
	var keys := [[KEY_LEFT, "左轉"], [KEY_RIGHT, "右轉"]]
	match s.stage:
		ORIENT:
			if s.round > 0:
				keys.append([KEY_SPACE, "翻面"])
			if s.round == 2:
				keys.append([KEY_TAB, "換片距"])
			keys.append([KEY_T, "比對線"])
		WALK, ANCHORS:
			return _selection_keys("轉描圖" if s.stage == WALK else "濾暗星")
		REPAIR:
			if s.inspecting:
				return _selection_keys("切換片")
			keys += [[KEY_TAB, "換螺桿"], [KEY_SPACE, "看偏差"]]
		FIT:
			keys = [[KEY_LEFT, "減少"], [KEY_RIGHT, "增加"], [KEY_SPACE, "看殘差"]]
			if s.round == 2:
				keys.append([KEY_TAB, "換參數"])
		PACK:
			return [[KEY_LEFT, "尋星圈"], [KEY_RIGHT, "對位片"], [KEY_ENTER, "合上箱子"]]
	return keys + [[KEY_ENTER, "核對"]]


func _selection_keys(label: String) -> Array:
	return [[KEY_LEFT, "前一星"], [KEY_RIGHT, "下一星"], [KEY_SPACE, "標記"], [KEY_TAB, label],
		[KEY_T, "撤一筆"], [KEY_ENTER, "核對"]]


func glass_index() -> int:
	return 1 if s.round < 2 else (0 if s.seed % 2 else 2)


func trail() -> Array:
	var paths := [[10, 4, 5], [11, 0, 9, 1], [5, 7, 1, 12, 4]]
	if s.seed % 2 == 0:
		paths = [[5, 1, 8], [9, 10, 4, 1], [11, 8, 1, 3, 5]]
	return paths[s.round]


func knobs() -> int:
	return 2 + s.round


func faults() -> Array:
	return [[1], [4, 10], [0, 5, 9]][s.round] if s.seed % 2 else [[4], [1, 11], [9, 0, 8]][s.round]


func training() -> Array:
	return TRIALS[s.round]


func _win(line: String) -> void:
	s.feedback = line
	s.done = true


func _retry(line: String) -> void:
	s.feedback = line
	s.mistakes += 1


func press(key: Key) -> bool:
	if s.done:
		if key == KEY_ENTER:
			s.round += 1
			if s.round >= ROUNDS[s.stage]:
				s.round = 0
				s.stage += 1
			_setup()
		return false
	var step := int(key == KEY_RIGHT) - int(key == KEY_LEFT)
	s.feedback = ""
	match s.stage:
		ORIENT:
			if step:
				s.turn = posmod(s.turn + step, 24)
			elif key == KEY_SPACE and s.round > 0:
				s.flipped = not s.flipped
			elif key == KEY_TAB and s.round == 2:
				s.glass = (s.glass + 1) % 3
			elif key == KEY_T:
				s.detail = not s.detail
			elif key == KEY_ENTER:
				if _matched() == COUNT:
					_win(["星對吻合。鉛筆的凹痕在背面。", "翻過玻璃，紙上的東西才回到原位。", "角度、面向、比例。三件事都得記下來。"][s.round])
				else:
					_retry("還有 %d 顆沒套準。看看邊緣的星對。" % (COUNT - _matched()))
		WALK, ANCHORS:
			_pick(key, step)
		REPAIR:
			if s.inspecting:
				_pick(key, step)
			elif step:
				s.screws[s.axis] = clampi(s.screws[s.axis] + step, -6, 6)
			elif key == KEY_TAB:
				s.axis = (s.axis + 1) % knobs()
			elif key == KEY_SPACE:
				s.detail = not s.detail
			elif key == KEY_ENTER:
				if s.screws == [0, 0, 0, 0]:
					s.inspecting = true
					s.detail = false
					s.feedback = "片框已鎖定。還有些星像不太對勁。"
				else:
					_retry("片框仍有偏差。先讓四角的合力歸零。")
		FIT:
			if step:
				if s.axis == 0:
					s.bend = clampi(s.bend + step, 0, 8)
				else:
					s.stretch = clampi(s.stretch + step, -4, 4)
			elif key == KEY_TAB and s.round == 2:
				s.axis = 1 - s.axis
			elif key == KEY_SPACE:
				s.detail = not s.detail
			elif key == KEY_ENTER:
				if _fit_count() == MODEL_RADIUS.size():
					_win(["玻璃整片變大，也能讓星看似往外跑。", "這次只動了內圈，遠星幾乎不受影響。", "兩種變化可以共存。要留遠星當證人。"][s.round])
				else:
					_retry("還有 %d 個觀測區間落在線外。" % (MODEL_RADIUS.size() - _fit_count()))
		PACK:
			if step:
				s.tool = 0 if step < 0 else 1
			elif key == KEY_ENTER:
				return true
	return false


func _pick(key: Key, step: int) -> void:
	var limit: int = 2
	if s.stage == WALK:
		limit = trail().size()
	elif s.stage == REPAIR:
		limit = faults().size()
	if step:
		s.cursor = posmod(s.cursor + step, COUNT)
	elif key == KEY_TAB:
		if s.stage == WALK:
			s.turn = (s.turn + 1) % 4
		else:
			s.detail = not s.detail
	elif key == KEY_T and not s.picks.is_empty():
		s.cursor = s.picks.pop_back()
	elif key == KEY_SPACE:
		if s.picks.has(s.cursor):
			s.picks.erase(s.cursor)
		elif s.picks.size() < limit:
			s.picks.append(s.cursor)
		else:
			s.feedback = "格子已滿。可再按已標的星取消，或撤一筆。"
	elif key == KEY_ENTER:
		if s.picks.size() < limit:
			s.feedback = "還差 %d 顆。用標記鍵將星放進空格。" % (limit - s.picks.size())
		elif s.stage == WALK:
			for i in limit:
				if s.picks[i] != trail()[i]:
					_retry("從第 %d 點開始岔開了。逐筆撤回再試。" % (i + 1))
					return
			_win(["第一道折角接上了。紙邊還有兩段。", "沿著星走，北方換了位置也認得路。", "完整的描圖交回基特。他攤開三張練習片。"][s.round])
		elif s.stage == REPAIR:
			var found := 0
			for choice in s.picks:
				found += int(faults().has(choice))
			if found == limit:
				_win(["原來是一滴乾掉的墨。還好你多看了一次。", "一顆拖了尾，一顆被刮掉。兩顆都該註記。", "三種瑕疵都留下記錄，沒有偷偷擦掉。"][s.round])
			else:
				_retry("只抓到 %d 處。再切換兩張片看星心。" % found)
		elif _mags[s.picks[0]] > 5.6 or _mags[s.picks[1]] > 5.6:
			_retry("至少一端太暗。請選星等不超過 5.60 的星。")
		elif _span() < 8.0:
			_retry("兩星太近了。讓分規跨過星圖中心。")
		else:
			s.refs = [s.picks[0] + 1, s.picks[1] + 1]
			_win("基特把兩個編號縫在裝星圖的布袋上。")


func _span() -> float:
	return _points[s.picks[0]].distance_to(_points[s.picks[1]]) / (ARC_SCALE * 0.262845)


func _turned(v: Vector2) -> Vector2:
	var paper := Vector2(-v.x if s.flipped else v.x, v.y)
	return paper.rotated(s.turn * TAU / 24.0) * (1.0 + 0.095 * (s.glass - glass_index()))


func _matched() -> int:
	var n := 0
	for p in _points:
		n += int(_turned(p).distance_to(p) < 3.0)
	return n


func _mount(p: Vector2) -> Vector2:
	return p.rotated(deg_to_rad(s.screws[2] * 1.5)) * (1.0 + 0.028 * s.screws[3]) + Vector2(s.screws[0], s.screws[1]) * 4.0


func _theory(r: float, bend: int, stretch: int) -> float:
	return (bend * 1.75 / 8.0) / r + stretch * 0.035 * r


func _reading(i: int) -> float:
	return _theory(MODEL_RADIUS[i], training()[0], training()[1]) + RESIDUALS[i]


func _fit_count() -> int:
	var n := 0
	for i in MODEL_RADIUS.size():
		n += int(absf(_reading(i) - _theory(MODEL_RADIUS[i], s.bend, s.stretch)) <= TOLERANCE)
	return n


func render(ui, _age: float) -> void:
	var x := 986 if s.stage == FIT else 775
	ui.draw_rect(Rect2(x, 143, 1522 - x, 581), Color("08111cea"))
	ui.draw_line(Vector2(x, 143), Vector2(x, 724), AMBER, 2.0)
	ui._text(x + 35, 186, "CAMBRIDGE     /     PLATE  %02d" % (1 + _page()), 18, LAMP, ui.LATIN)
	for i in 14:
		var pos := Vector2(x + 36 + i * 28, 210)
		ui.draw_line(pos, pos + Vector2(19, 0), LAMP if i <= _page() else STROKE, 3.0)
	if s.stage != FIT:
		_face(ui)
	match s.stage:
		ORIENT:
			_orientation(ui)
		WALK:
			_walk(ui)
		REPAIR:
			if s.inspecting:
				_inspect(ui)
			else:
				_mounting(ui)
		FIT:
			_chart(ui)
		ANCHORS:
			_references(ui)
		PACK:
			_case(ui)
	var note: String = s.feedback
	if note.is_empty():
		note = ["艾許比　「你肯定紙沒有放反嗎？」", "基特　「沿著我畫的線，找回那塊缺角。」",
			"基特　「你能看出我動過哪些地方嗎？」", "練習數據，與遠征讀數分開。", "遠星可以幫忙找出整片的伸縮。", "基特　「兩個都拿，船長會收雙份運費。」"][s.stage]
	ui.draw_line(Vector2(x + 33, 650), Vector2(1488, 650), STROKE, 1.0)
	ui._text(x + 35, 696, note, 21 if s.stage == FIT else 23,
		TEAL if s.done else (RUST if not s.feedback.is_empty() else LAMP))


func _page() -> int:
	return s.stage * 3 + s.round if s.stage < PACK else 13


func _face(ui) -> void:
	var c := CENTRE
	for ring in [[285, "1c1512"], [282, "b1844d"], [280, "5f4126"], [270, "251d19"],
			[267, "d2ae6b"], [264, "10212e"], [248, "0c1824"], [210, "091522"]]:
		ui.draw_circle(c, ring[0], Color(ring[1]), true, -1.0, true)
	for i in 144:
		var d := Vector2.from_angle(i * TAU / 144)
		ui.draw_line(c + d * 269, c + d * (280 if i % 6 == 0 else 274), Color("e4c384b0"), 1.0, true)
	for i in 4:
		var d := Vector2.from_angle(i * PI / 2 - PI / 2)
		var stud := c + d.rotated(PI / 4) * 275
		ui.draw_circle(stud, 6.5, Color("352418"), true, -1.0, true)
		ui.draw_circle(stud, 4.6, AMBER, true, -1.0, true)
		ui.draw_line(stud - d * 3.3, stud + d * 3.3, ui.INK, 1.5, true)
		ui._center(c.x + d.x * 246, c.y + d.y * 246 + 7, "NWSE"[i], 16, LAMP, ui.LATIN)
	for i in 119:
		var v := Vector2.from_angle(i * 37.71) * sqrt(fposmod(i * 0.3581, 1.0)) * 239.0
		ui.draw_circle(c + v, 0.7 + 0.35 * sin(i * 1.92), Color("b4c4dd57"))
	for r in range(1, 8):
		ui.draw_arc(c, r * 31.54, 0, TAU, 128, Color("9cc1da22"), 1.0, true)
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12)
		ui.draw_line(c + d * 33, c + d * 232, Color("9cc1da22"), 1, true)
	ui.draw_circle(c, 31.5, Color("27323d"), true, -1, true)
	ui.draw_arc(c, 31.5, 0, TAU, 72, Color("d9b1768a"), 1.4, true)
	ui.draw_circle(c, 2.5, LAMP)


func _light(ui, at: Vector2, radius: float, tint: Color) -> void:
	ui.draw_circle(at, radius * 2.8, Color(tint, tint.a * 0.08), true, -1, true)
	ui.draw_circle(at, radius * 1.65, Color(tint, tint.a * 0.19), true, -1, true)
	for d in [Vector2.RIGHT, Vector2.DOWN]:
		ui.draw_line(at - d * radius * 1.93, at + d * radius * 1.93, Color(tint, tint.a * 0.55), 1.1, true)
	ui.draw_circle(at, radius, tint, true, -1, true)


func _radius(i: int) -> float:
	return clampf(8.5 - _mags[i] * 0.97, 1.5, 5.1)


func _orientation(ui) -> void:
	for i in COUNT:
		var star := CENTRE + _points[i]
		var moving := CENTRE + _turned(_points[i])
		if s.detail:
			ui.draw_line(star, moving, Color(TEAL, 0.45), 1.3, true)
		ui.draw_arc(star, _radius(i) + 4, 0, TAU, 40, TEAL, 1.6, true)
		_light(ui, moving, _radius(i), LAMP)
	var d := Vector2.UP.rotated(s.turn * TAU / 24.0)
	ui.draw_colored_polygon(PackedVector2Array([CENTRE + d * 252, CENTRE + d * 269 + d.orthogonal() * 8,
		CENTRE + d * 269 - d.orthogonal() * 8]), LAMP)
	ui._text(811, 273, ["第一張　·　燈下的星", "第二張　·　反寫的字", "第三張　·　放大的紙"][s.round], 33)
	var lines := [["描圖紙滑過燈箱，右角還壓著一枚硬幣。", "轉動銅圈，讓金色星點落進對照圖的藍環。"],
		["兩顆星怎麼也轉不到同一邊。", "基特翻開紙角，露出一個反寫的「北」。"],
		["「抄圖用的透鏡，誰動過它的高度？」", "沿邊緣看一圈，試三個固定片距。"]]
	for i in 2:
		ui._text(811, 333 + i * 42, lines[s.round][i], 25)
	for i in 3:
		var lamp := Vector2(901 + i * 212, 492)
		var available: bool = i <= s.round
		var tint: Color = LAMP if available else Color("786850")
		ui.draw_arc(lamp, 62, 0, TAU, 80, tint, 1.6, true)
		for j in 32:
			var ray := Vector2.from_angle(j * TAU / 32)
			ui.draw_line(lamp + ray * 54, lamp + ray * 60, tint, 1.2)
		var readings := ["%d°" % posmod(s.turn * 15 + 45 + s.round * 75, 360),
			"背" if s.flipped else "正", ["I", "II", "III"][s.glass]]
		ui._center(lamp.x, lamp.y + 10, readings[i] if available else "—", 26, tint)
		ui._center(lamp.x, 598, ["轉盤", "紙面", "片距"][i], 22, tint)
	ui._text(1302, 272, "%d / 13" % _matched(), 25, TEAL, ui.MONO)


func _mark(ui, i: int) -> void:
	var star := CENTRE + _points[i]
	if s.picks.has(i):
		ui.draw_arc(star, 13, 0, TAU, 42, LAMP, 2.0, true)
		if s.stage == WALK:
			ui._center(star.x, star.y - 18, str(s.picks.find(i) + 1), 18, LAMP, ui.MONO)
	if s.cursor == i:
		for j in 4:
			var a := PI * 0.5 * j
			ui.draw_arc(star, 20, a - 0.54, a + 0.54, 15, TEAL, 2.5, true)


func _connect(ui, path: Array, color: Color) -> void:
	for i in range(1, path.size()):
		var a := CENTRE + _points[path[i - 1]]
		var b := CENTRE + _points[path[i]]
		ui.draw_line(a, b, color, 1.5, true)


func _walk(ui) -> void:
	_connect(ui, s.picks, AMBER)
	for i in COUNT:
		_light(ui, CENTRE + _points[i], _radius(i), ui.CREAM)
		_mark(ui, i)
	var path := trail()
	ui._text(811, 264, ["折角", "越過天頂", "回折的五點"][s.round], 32)
	ui._text(1043, 264, "由 1 開始，按編號連星。", 24, TEAL)
	var card := Rect2(812, 293, 668, 277)
	ui.draw_texture_rect(ui.PAPER, card, false, Color("e7d7b7"))
	var angle: float = s.turn * PI / 2.0
	var center := card.get_center()
	var bounds := Rect2(_points[path[0]].rotated(angle), Vector2.ZERO)
	for n in path:
		bounds = bounds.expand(_points[n].rotated(angle))
	var factor := minf(440.0 / bounds.size.x, 190.0 / bounds.size.y)
	var last := Vector2.ZERO
	for i in path.size():
		var n: int = path[i]
		var dot := center + (_points[n].rotated(angle) - bounds.get_center()) * factor
		if i > 0:
			ui.draw_line(last, dot, Color("694a32"), 1.5, true)
		ui.draw_circle(dot, _radius(n) + 1.0, ui.INK, true, -1, true)
		ui._center(dot.x + 18, dot.y - 7, str(i + 1), 20, ui.INK, ui.MONO)
		last = dot
	var hub := Vector2(1423, 360)
	var north := Vector2.UP.rotated(angle)
	ui.draw_arc(hub, 29, 0, TAU, 50, ui.INK, 1.0, true)
	ui.draw_colored_polygon(PackedVector2Array([hub + north * 24, hub - north * 9 + north.orthogonal() * 6,
		hub - north * 9 - north.orthogonal() * 6]), ui.INK)
	ui._center(hub.x + north.x * 43, hub.y + north.y * 43 + 6, "N", 16, ui.INK, ui.LATIN)
	ui._text(812, 620, "星 %02d　　星等 %.2f" % [s.cursor + 1, _mags[s.cursor]], 24)
	ui._text(1263, 620, "已連 %d / %d" % [s.picks.size(), path.size()], 23, TEAL)


func _mounting(ui) -> void:
	for i in COUNT:
		var pos := CENTRE + _points[i]
		ui.draw_arc(pos, 6.0, 0, TAU, 32, Color(TEAL, 0.67), 1.1, true)
		_light(ui, CENTRE + _mount(_points[i]), _radius(i), LAMP)
	var pins := [Vector2(-129, -129), Vector2(129, -129), Vector2(129, 129), Vector2(-129, 129)]
	for pin: Vector2 in pins:
		var gold := CENTRE + _mount(pin)
		var ref := CENTRE + pin
		ui.draw_arc(ref, 9, 0, TAU, 40, TEAL, 2.4, true)
		ui.draw_line(ref - Vector2(3, 0), ref + Vector2(3, 0), TEAL, 2)
		for v in [Vector2.RIGHT, Vector2.UP]:
			ui.draw_line(gold - v * 11, gold + v * 11, LAMP, 2.4, true)
		if s.detail:
			ui.draw_line(ref, gold, RUST, 2, true)
			ui.draw_circle(gold, 3.0, RUST)
	ui._text(811, 276, ["滑動的片匣", "被撞過的片角", "潮濕的紙框"][s.round], 33)
	ui._text(811, 326, ["四個十字往同一側跑。先調橫向，再調縱向。", "若一邊向上、一邊向下，試轉角度螺桿。", "四角同時向外或向內偏，得動倍率螺桿。"][s.round], 24)
	for i in knobs():
		var y := 392 + 64 * i
		var active: bool = s.axis == i
		var tint: Color = LAMP if active else Color("a8b5ba")
		ui._text(817, y + 9, ["橫移", "縱移", "旋轉", "倍率"][i], 25, tint)
		var shift: int = s.screws[i] + [-1, 1, 2, 1][i]
		for n in range(-8, 9):
			var x := 1192 + 25 * n
			ui.draw_line(Vector2(x, y - (14 if n % 4 == 0 else 6)), Vector2(x, y + 8), tint, 1.1)
		ui.draw_line(Vector2(992, y + 8), Vector2(1392, y + 8), tint, 1.2)
		ui.draw_circle(Vector2(1192 + 25 * shift, y), 8 if active else 5, TEAL if active else tint, true, -1, true)
		ui._text(1432, y + 9, "%+d" % shift, 22, tint, ui.MONO)


func _defect(i: int) -> int:
	var order := faults().find(i)
	if order < 0:
		return 0
	return [[1], [2, 3], [2, 1, 3]][s.round][order]


func _emulsion(ui, pos: Vector2, radius: float, kind: int, scale: float) -> void:
	if kind == 3:
		return
	var at := pos + (Vector2(11, -7) * scale if kind == 1 else Vector2.ZERO)
	if kind == 2:
		var tail := Vector2(-15, 11) * scale
		ui.draw_line(at, at + tail, Color(LAMP, 0.38), 2.5 * scale, true)
		ui.draw_line(at, at + tail * 0.68, Color(LAMP, 0.79), 1.5 * scale, true)
	_light(ui, at, radius * scale, LAMP)


func _inspect(ui) -> void:
	for i in COUNT:
		var pos := CENTRE + _points[i]
		if s.detail:
			_light(ui, pos, _radius(i), TEAL)
		else:
			ui.draw_arc(pos, 7.0, 0, TAU, 30, Color(TEAL, 0.86), 1.6, true)
			_emulsion(ui, pos, _radius(i), _defect(i), 1.0)
		_mark(ui, i)
	ui._text(811, 271, "檢視星 %02d" % (s.cursor + 1), 33)
	ui._text(1195, 270, "已圈 %d / %d" % [s.picks.size(), faults().size()], 24, TEAL)
	var c := Vector2(978, 464)
	for ring in [[150, "604729"], [146, "d5af73"], [143, "211e1f"], [132, "0d1621"]]:
		ui.draw_circle(c, ring[0], Color(ring[1]), true, -1, true)
	for d in [Vector2.RIGHT, Vector2.UP]:
		ui.draw_line(c - 128 * d, c + 128 * d, STROKE, 1.0)
	ui.draw_arc(c, 40, 0, TAU, 64, TEAL, 1.8, true)
	if s.detail:
		_light(ui, c, _radius(s.cursor) * 5.5, TEAL)
	else:
		_emulsion(ui, c, _radius(s.cursor), _defect(s.cursor), 5.5)
	ui._text(1161, 372, "原描圖" if s.detail else "練習片", 31, LAMP)
	ui._text(1161, 425, "對照藍圈，留下圓整", 24)
	ui._text(1161, 464, "且居中的星。", 24)
	ui._text(1161, 540, "只標出偏心、拖尾", 24, TEAL)
	ui._text(1161, 579, "或消失的星。", 24, TEAL)


func _graph_pos(r: float, value: float) -> Vector2:
	return Vector2(176 + (r - 1.0) * 145.0, 521 - clampf(value, -0.91, 2.70) * 112.0)


func _chart(ui) -> void:
	ui.draw_rect(Rect2(84, 144, 871, 579), Color("091622f0"))
	ui._text(124, 189, "觀測值與金線的差　″" if s.detail else "星像沿半徑移動的距離　″", 23, LAMP)
	for i in range(-1, 6):
		var y := _graph_pos(1, i * 0.5).y
		ui.draw_line(Vector2(176, y), Vector2(901, y), STROKE if i != 0 else Color("9ab3be"), 1.3)
		ui._text(102, y + 7, "%+.1f" % (i * 0.5), 20, ui.CREAM, ui.MONO)
	for i in range(1, 7):
		var x := _graph_pos(i, 0).x
		ui.draw_line(Vector2(x, 218), Vector2(x, 624), STROKE, 1.0)
		ui._center(x, 658, str(i), 21, ui.CREAM, ui.MONO)
	ui._center(531, 703, "星到太陽中心的距離　／　太陽半徑", 23, LAMP)
	var curve := PackedVector2Array()
	for i in 101:
		var r := 1.0 + i * 0.05
		curve.append(_graph_pos(r, 0.0 if s.detail else _theory(r, s.bend, s.stretch)))
	ui.draw_polyline(curve, LAMP, 2.6, true)
	for i in MODEL_RADIUS.size():
		var radius: float = MODEL_RADIUS[i]
		var observed := _reading(i)
		var trial := _theory(radius, s.bend, s.stretch)
		var point := _graph_pos(radius, observed - trial if s.detail else observed)
		var predicted := _graph_pos(radius, 0.0 if s.detail else trial)
		var ok := absf(observed - trial) <= TOLERANCE
		if not ok:
			ui.draw_line(point, predicted, Color(RUST, 0.68), 1.5, true)
		var tint: Color = TEAL if ok else Color("b5cce5")
		var extent := TOLERANCE * 112.0
		ui.draw_line(point - Vector2(0, extent), point + Vector2(0, extent), tint, 2.5)
		for j in [-1, 1]:
			var tip := point + Vector2(0, j * extent)
			ui.draw_line(tip + Vector2(-7, 0), tip + Vector2(7, 0), tint, 2.0)
		ui.draw_circle(point, 3.0, tint)
	ui._text(1024, 269, ["伸展的玻璃", "太陽旁的星", "夾在一起的偏差"][s.round], 33)
	var lines := [["假設整片玻璃均勻伸展。", "離中心越遠，位移越大。"],
		["試算傍日星光的偏折。", "離中心越近，位移越大。"],
		["基特把兩種變化寫在同一頁。", "先看外圈，再調內圈。"]]
	for i in 2:
		ui._text(1024, 322 + i * 38, lines[s.round][i], 24)
	for i in 2:
		var y := 440 + 71 * i
		var tint: Color = LAMP if i == s.axis else Color("a1abb4")
		if i == s.axis:
			ui.draw_line(Vector2(1024, y - 28), Vector2(1024, y + 10), LAMP, 3.5)
		ui._text(1042, y, ["日緣偏折", "每半徑伸縮"][i], 24, tint)
		var reading: float = s.bend * 1.75 / 8.0 if i == 0 else s.stretch * 0.035
		ui._text(1290, y, "%+.3f″" % reading, 26, tint)
	ui._text(1024, 603, "落入區間　%d / 7" % _fit_count(), 26, TEAL)


func _references(ui) -> void:
	_connect(ui, s.picks, LAMP)
	for i in COUNT:
		var dot := CENTRE + _points[i]
		if not s.detail or _mags[i] <= 5.6:
			_light(ui, dot, _radius(i), ui.CREAM)
		else:
			ui.draw_arc(dot, 3.5, 0, TAU, 22, STROKE, 1.0, true)
		_mark(ui, i)
	ui._text(811, 270, "哪兩顆適合定比例？", 33)
	ui._text(811, 331, "基特只打算在紙上戳兩個定位孔。", 25)
	ui._text(811, 373, "選兩顆星等 ≤ 5.60 的亮星，兩孔離得越遠越好。", 23)
	ui._text(811, 446, "星 %02d　　星等 %.2f" % [s.cursor + 1, _mags[s.cursor]], 28,
		TEAL if _mags[s.cursor] <= 5.6 else RUST)
	for i in 2:
		var name := "未選"
		if s.picks.size() > i:
			name = "第 %02d 星" % (s.picks[i] + 1)
		ui._text(821 + 285 * i, 526, "孔 %s　%s" % ["AB"[i], name], 25, LAMP)
	var gap := _span() if s.picks.size() == 2 else 0.0
	ui.draw_line(Vector2(821, 573), Vector2(1411, 573), STROKE, 5.0)
	ui.draw_line(Vector2(821, 573), Vector2(821 + gap * 49, 573), TEAL, 5.0)
	ui.draw_line(Vector2(1213, 559), Vector2(1213, 585), LAMP, 2.5)
	ui._text(812, 619, "跨度　%.2f　／　至少 8 個太陽半徑" % gap, 23)


func _case(ui) -> void:
	var c := CENTRE
	for i in COUNT:
		_light(ui, c + _points[i], _radius(i), ui.CREAM)
	for n in s.refs:
		var p := c + _points[n - 1]
		if s.tool == 0:
			for r in [19, 31]:
				ui.draw_arc(p, r, 0, TAU, 56, TEAL, 1.6, true)
			for j in 4:
				var d := Vector2.from_angle(j * PI / 2)
				ui.draw_line(p + d * 23, p + d * 38, LAMP, 1.7)
		else:
			ui.draw_arc(p, 14, 0, TAU, 56, TEAL, 1.3, true)
	if s.tool == 1:
		ui.draw_circle(c, 231, Color("6c9bad2b"), true, -1.0, true)
		for i in COUNT:
			var v := _points[i]
			_light(ui, c + v + v.normalized() * 7, _radius(i), Color(TEAL, 0.77))
	ui._text(811, 278, "基特為你留了一格。", 33)
	ui._text(811, 333, "星 %02d 和星 %02d 的位置已經縫好。" % s.refs, 25)
	for j in 2:
		var y := 419 + 137 * j
		if s.tool == j:
			ui.draw_line(Vector2(819, y - 35), Vector2(819, y + 63), LAMP, 4)
		ui._text(845, y, ["黃銅尋星圈", "磨砂對位片"][j], 32, TEAL if s.tool == j else ui.CREAM)
		ui._text(845, y + 46, ["觀測時多幾道記號，方便在雲隙裡找星。", "比對時預先開啟疊影，幫你看兩片的差別。"][j], 24, LAMP)
