extends RefCounted
## Demonstration slides for the joint meeting. All diagrams, samples and cross-
## examination are invented. Only labelled historical results use probable errors.

const RADII := [[-2, 2], [-3, 3], [-5, 5], [2, 3], [-5, -2], [3, 5]]
const PAIRS := ["甲", "乙", "丙", "丁", "戊", "己"]
const MODELS := ["比例放大", "徑向偏折", "兩者並存"]
# Separation changes in enlarged screen divisions, never arcseconds.
const SAMPLES := [
	[8.0, 12.0, 20.0, 2.0, 6.0, 4.0],
	[12.0, 8.0, 4.8, -2.0, -3.6, -1.6],
	[10.0, 10.0, 12.4, 0.0, 1.2, 1.2]
]
const MARGINS := [
	[2.1, 0.5, 1.0, 2.1, 0.6, 3.0],
	[0.6, 2.1, 7.7, 0.2, 5.0, 0.7],
	[2.1, 2.1, 0.8, 0.4, 0.6, 3.0]
]
const HALF_WIDTHS := [2, 2, 3, 7]
const WELLS := ["甲　比對", "甲　日食", "乙　比對", "乙　日食"]
const ARCHIVE := ["索布拉爾　四吋鏡", "普林西比　歷史報告", "索布拉爾　天體照相儀", "你的觀測簿", "會場的星距玻片"]
const ORDER := [2,3,0,4,1]
const FILES := ["主證", "輔證", "保留", "模擬"]
const RULERS := ["或然 ± 0.12″", "或然 ± 0.30″", "模擬 ± 1σ", "模擬 ± 2σ", "缺測"]
const EXHIBITS := ["星距跨日", "甲乙星像", "兩地史料", "星距同側", "本局手簿", "焦面光路"]
const QUESTIONS := [
	["只是整張片放大吧？", "同一張玻片，若有一段變長，", "另一段卻變短，還像放大嗎？", "請將兩段星距並排投影。"],
	["為何擱下那一批？", "先遮住偏折數字，只比星像。", "再用光路演示，讓大家看懂", "為何還要擔心比例尺。"],
	["又多了一個測站？", "把當年公布的兩地結果", "和你帶來的手簿並排。", "讓聽眾看清兩者的來源。"]
]
const LAMP := Color("ffdc9e")
const CYAN := Color("90d9dc")
const WINE := Color("5d2022")
const INK := Color("352317")
const SEAL := Color("8c3121")
const DARK := Color("0c1721")
const EDGE := Color("946643")
const LINE := Color("42626d")
const PANEL := Rect2(65, 141, 939, 579)
const PAGE := Rect2(1020, 141, 513, 579)

var s: Dictionary


func _init(seed_number: int, facts: Dictionary) -> void:
	s = {"step":0, "round":0, "seed":posmod(seed_number, 6), "at":0, "model":0,
		"pins":[], "widths":[1, 1, 1, 1], "foci":[1, 0], "files":[-1,-1,-1,-1,-1],
		"rulers":[-1,-1,-1], "note":"", "reading":facts.get("reading", {"n":0}).duplicate(),
		"dispatch":facts.get("dispatch", "both"), "erratum":facts.get("erratum", "plate")}
	_set_slide()


func _set_slide() -> void:
	s.at = (s.seed + s.step) % 6 if s.step < 3 else 0
	if s.step == 5:
		s.at = ORDER[0]
	s.projected = false
	s.model = (s.step + 1 + s.seed % 2) % 3
	s.pins = []
	s.note = ""


func title() -> String:
	return ["同一塊玻璃", "向外的星光", "兩種效應", "遮住儀器銘牌", "焦面離開了玻璃", "揭開封套", "不同的誤差尺", "會場追問", "留在幕上的圖"][s.step]


func objective() -> String:
	if s.projected:
		return "兩張玻片已同時投出。說明眼前的證據，再聽下一位發言。"
	if s.step < 3:
		return "夾住跨日、同側星距各一段，換上兩段都能單獨辨認的圖解。"
	match s.step:
		3: return "把雙線夾在半亮處，量出甲乙兩鏡在兩張片上的星像半寬。"
		4: return "重建兩鏡的光路，讓星像半寬與校準星距都符合投影。"
		5: return "按證據來源和儀器狀態，把五張紀錄分入四格。"
		6: return "復原兩地史料的或然誤差。本局另畫兩倍標準差，缺測則留白。"
		7: return "按提問夾上兩張有關的玻片，再將它們一起投向銀幕。"
	return "選擇留在幕上的最後一張圖，讓聽眾接著提問。"


func hint() -> String:
	match s.step:
		0: return "比例放大會使所有星距變長。留心誤差範圍內是否還容得下第二種圖解。"
		1: return "偏折讓靠近日心的星移得較多，同側兩星反而靠近。挑誤差小的兩段。"
		2: return "兩個效應可以相抵。用一段近乎不變的同側星距，配一段清楚的跨日星距。"
		3: return "每幅的亮度曲線都以峰頂為準。讓左右雙線與曲線的交點剛好碰上橫虛線。"
		4: return "兩邊失焦都會糊。先讓半寬符合，再看校準星距相對於原來的 100 格增減。"
		5: return "歷史報告以四吋鏡為主。失焦疑慮另留存，玩家手簿和教學玻片都屬模擬。"
		6: return "左列原值標明兩筆或然誤差。模擬圖只用本局的 σ，沒有讀數就選缺測。"
		7: return ["取同一幕的跨日與同側星距。等比例放大無法把其中一段縮短。",
			"只展示成像品質和焦距變化，別用偏折數值作為擱置的理由。",
			"歷史報告與玩家模擬分列。手簿缺測也應展示，不能補填史料。"][s.round]
	return "儀器與誤差都已查過。這次由你決定要讓聽眾記住哪一幕。"


func controls() -> Array:
	if s.projected:
		return [[KEY_ENTER, "答覆"]]
	var keys := [[KEY_LEFT, "前一段"], [KEY_RIGHT, "下一段"], [KEY_SPACE, "夾取／卸下"], [KEY_TAB, "換圖解"]]
	match s.step:
		3: keys = [[KEY_LEFT, "縮窄"], [KEY_RIGHT, "放寬"], [KEY_SPACE, "下一幅"], [KEY_TAB, "上一幅"]]
		4: keys = [[KEY_LEFT, "縮短"], [KEY_RIGHT, "加長"], [KEY_SPACE, "換鏡"]]
		5, 6:
			keys = [[KEY_LEFT, "上一筆"], [KEY_RIGHT, "下一筆"], [KEY_SPACE, "換格" if s.step == 5 else "換尺"], [KEY_TAB, "反向"]]
		7: keys = [[KEY_LEFT, "前一張"], [KEY_RIGHT, "下一張"], [KEY_SPACE, "夾取／卸下"]]
		8: return [[KEY_LEFT, "焦面光路"], [KEY_RIGHT, "誤差尺"], [KEY_ENTER, "留在幕上"]]
	return keys + [[KEY_ENTER, "投影" if s.step == 7 else "查驗"]]


func evidence() -> Dictionary:
	return {"hearing":"optics" if s.at == 0 else "precision"}


func press(key: Key) -> bool:
	s.note = ""
	var move := int(key == KEY_RIGHT) - int(key == KEY_LEFT)
	var turn := int(key == KEY_SPACE) - int(key == KEY_TAB)
	if s.step == 8:
		if move:
			s.at = int(move > 0)
		return key == KEY_ENTER
	if key == KEY_ENTER:
		s.note = _fault()
		if s.note == "":
			if s.step == 7 and not s.projected:
				s.projected = true
				return false
			if s.step == 7 and s.round < 2:
				s.round += 1
			else:
				s.step += 1
			_set_slide()
		return false
	if s.projected:
		return false
	if s.step < 3 or s.step == 7:
		if move:
			s.at = posmod(s.at + move, 6)
		elif key == KEY_TAB and s.step < 3:
			s.model = (s.model + 1) % 3
		elif key == KEY_SPACE:
			if s.at in s.pins:
				s.pins.erase(s.at)
			elif s.pins.size() < 2:
				s.pins.append(s.at)
			else:
				s.note = "兩枚夾子已滿。先卸下一枚。"
	elif s.step == 3:
		if move:
			s.widths[s.at] = clampi(s.widths[s.at] + move, 1, 9)
		else:
			s.at = posmod(s.at + turn, 4)
	elif s.step == 4:
		if move:
			s.foci[s.at] = clampi(s.foci[s.at] + move, -3, 3)
		elif key == KEY_SPACE:
			s.at = 1 - s.at
	else:
		var entries: Array = s.files if s.step == 5 else s.rulers
		if move:
			if s.step == 5:
				s.at = ORDER[posmod(ORDER.find(s.at) + move, ORDER.size())]
			else:
				s.at = posmod(s.at + move, entries.size())
		elif turn:
			var count := FILES.size() if s.step == 5 else RULERS.size()
			entries[s.at] = posmod(entries[s.at] + turn + int(entries[s.at] == -1 and turn == -1), count)
	return false


# A star at signed radius x moves k*x + g/x. Subtract the two displacements
# to cancel a common translation. k and g are fixed by each demonstration slide.
func _span(i: int, model: int) -> float:
	var a: float = RADII[i][0]
	var b: float = RADII[i][1]
	var k: float = [2, 0, 1][model]
	var g: float = [0, 12, 6][model]
	return k * (b - a) + g * (1.0 / b - 1.0 / a)


func _fits(i: int, model: int) -> bool:
	return absf(_span(i, model) - SAMPLES[s.step][i]) <= MARGINS[s.step][i]


func _focus_distance(i: int) -> int:
	# Either sign is possible on the teaching bench. This is not a historical
	# measurement of the sign or magnitude of the change in focal length.
	return 100 if i == 0 else (104 if s.seed % 2 else 96)


func _fault() -> String:
	if s.step < 3:
		if s.pins.size() != 2 or (s.pins[0] < 3) == (s.pins[1] < 3):
			return "請各夾一段跨日和同側星距。"
		for i in s.pins:
			if not _fits(i, s.model):
				return "%s 段超出所選圖解的範圍。" % PAIRS[i]
			for m in 3:
				if m != s.model and _fits(i, m):
					return "%s 段仍容得下另一種圖解。" % PAIRS[i]
		if s.step == 2:
			for point in RADII[s.pins[0]]:
				if point in RADII[s.pins[1]]:
					return "兩段用了同一顆星。請分開。"
	elif s.step == 3:
		for i in 4:
			if s.widths[i] != HALF_WIDTHS[i]:
				return "%s 的雙線還沒碰到半亮處。" % WELLS[i]
	elif s.step == 4:
		for i in 2:
			if s.widths[2 * i] + 2 * absi(s.foci[i]) != s.widths[2 * i + 1]:
				return "%s 鏡的光斑大小不合。" % PAIRS[i]
			if 100 + 2 * s.foci[i] != _focus_distance(i):
				return "%s 鏡雖然一樣糊，星距卻不符。" % PAIRS[i]
	elif s.step == 5:
		if s.files.has(-1):
			return "還有紀錄沒歸檔。"
		if s.files[3] != 3 or s.files[4] != 3:
			return "請把本局與示意玻片移出史料。"
		if s.files[2] != 2:
			return "乙鏡的焦距仍有疑慮。另存備查。"
		if s.files[0] != 0 or s.files[1] != 1:
			return "誰的或然誤差較小，報告更倚重？"
	elif s.step == 6:
		if s.rulers[0] != 0 or s.rulers[1] != 1:
			return "請用史料原列的兩筆或然誤差。"
		if s.rulers[2] != (4 if s.reading.n == 0 else 3):
			return "缺測請留白。" if s.reading.n == 0 else "本局請展示兩倍標準差。"
	elif s.step == 7:
		if s.pins.size() != 2:
			return "還需要兩張玻片一起說明。"
		var pair: Array = [[0, 3], [1, 5], [2, 4]][s.round]
		if not (pair[0] in s.pins and pair[1] in s.pins):
			return ["要能看出一段變長，一段變短。", "避開結果，從星像追查到光路。", "需要分清楚歷史和本局的來源。"][s.round]
	return ""


func render(ui, age: float) -> void:
	ui.draw_rect(PANEL.grow(5), Color("090b10"))
	ui.draw_texture_rect(ui.OAK, PANEL, false, Color("80634b"))
	ui.draw_rect(PANEL.grow(-6), EDGE, false, 2)
	ui.draw_rect(PANEL.grow(-14), DARK)
	ui.draw_rect(PANEL.grow(-18), LINE, false, 1)
	for p in [Vector2(77,153), Vector2(992,153), Vector2(77,708), Vector2(992,708)]:
		ui.draw_circle(p, 6, EDGE, true, -1, true)
		ui.draw_line(p - Vector2(3,2), p + Vector2(3,2), LAMP, 1.5)
	ui._text(105, 192, "L O N D O N     /     6   N O V .   1 9 1 9", 18, LAMP, ui.LATIN)
	var section: String = ["星距示意　／　第一片", "星距示意　／　第二片", "星距示意　／　第三片",
		"索布拉爾　／　星像示意", "索布拉爾　／　光路示意", "來源與用途", "日緣偏折角　／　角秒",
		"聯席會議　／　虛構質詢", "聯席會議　／　留影"][s.step]
	ui._center(817, 192, section, 21, CYAN)
	ui.draw_line(Vector2(104,208), Vector2(963,208), LINE, 1)
	_page(ui)
	match s.step:
		0, 1, 2: _star_slide(ui, age)
		3: _inspection(ui)
		4: _bench(ui)
		5: _archive(ui)
		6: _errors(ui)
		7: _hearing(ui)
		8: _leave(ui)


func _page(ui) -> void:
	ui.draw_rect(Rect2(1028,149,513,579), Color("050611ae"))
	ui.draw_texture_rect(ui.PAPER, PAGE, false, Color("f5e5c5"))
	ui.draw_rect(PAGE.grow(-11), Color(EDGE,0.72), false, 1)
	ui._text(1056, 191, "P R O C E E D I N G S", 18, INK, ui.LATIN)
	ui._text(1390, 191, "%02d / 09" % (s.step + 1), 20, SEAL, ui.MONO)
	for i in 9:
		ui.draw_rect(Rect2(1056 + i * 49, 206, 42, 5), SEAL if i == s.step else (INK if i < s.step else Color(INK,0.22)))
	var words: Array
	match s.step:
		0: words = ["「只是放大了吧？」", "日心兩邊各一星，叫作跨日。", "兩顆都在一邊，叫作同側。", "記下兩星距離變了幾格。"]
		1: words = ["「怎會變短？」", "越靠近日心，偏折越明顯。", "若近星追上遠星，兩星之間", "的距離就會縮短。"]
		2: words = ["「兩件事一起呢？」", "比例與偏折可能互相抵消。", "這次還要避開共有的星，", "讓兩段各自作證。"]
		3: words = ["先別看數字", "艾許比把兩塊銘牌蓋起來。", "取曲線上亮度減半的地方，", "量它離星心有幾格。"]
		4: words = ["「焦點跑去哪了？」", "直立金線是玻璃。光束若在", "玻璃前後聚焦，星像都會糊。", "再查校準星距，就能分方向。"]
		5: words = ["把封套打開", "甲是四吋鏡，乙是天體照相儀。", "當年報告倚重較精確的結果，", "焦距有疑慮的一組另存備查。"]
		6: words = ["「誤差都一樣嗎？」", "兩地原報告列的是或然誤差。", "你的手簿用模擬標準差 σ。", "兩把尺的數字不能混算。"]
		7: words = QUESTIONS[s.round]
		_: words = ["銀幕上的餘光", "基特把手放在幻燈機的把手上。", "「最後一張我先不收。你想讓", "　大家看著哪幅圖談下去？」"]
	ui._text(1055, 263, words[0], 34, INK)
	for i in 3:
		ui._text(1056, 311 + 37*i, words[i + 1], 23, INK)
	for y: int in [409,635]:
		ui.draw_line(Vector2(1056,y), Vector2(1495,y), Color(EDGE,0.72), 1)
	var note: String = s.note
	if note.is_empty():
		note = ["一段只能符合一個圖解。", "負數代表兩星正在靠近。", "兩段不可以共用同一顆星。",
			"雙線在虛線上截住曲線。", "校準星距原為 100 格。", "先查成像，再揭示讀數。",
			"史料和模擬分開展示。", "投影前可以卸下重選。", "這個決定不改變讀數。"][s.step]
	ui._center(1276, 683, note, 22, SEAL if s.note != "" else INK)


func _notes(ui, label: String, lines: Array) -> void:
	ui._text(1056, 452, label, 25, SEAL)
	for i in lines.size():
		ui._text(1056, 496 + i * 37, lines[i], 22, INK)


func _sun(ui, c: Vector2, r: float, age: float) -> void:
	for i in range(8,0,-1):
		ui.draw_circle(c, r * (1.0 + i * 0.112), Color(LAMP,0.041), true, -1, true)
	for i in 88:
		var axis := Vector2.from_angle(TAU * i / 88.0)
		var size := 1.15 + 0.26 * pow(cos(i * 0.39), 2) + 0.11 * sin(i * 3.7 + age * 0.48)
		ui.draw_line(c + r * axis, c + r * size * axis, Color(LAMP,0.36), 1.2, true)
	ui.draw_circle(c, r+1.6, LAMP, true, -1, true)
	ui.draw_circle(c, r, Color("070d15"), true, -1, true)


func _star_slide(ui, age: float) -> void:
	var at: int = s.at
	var pts: Array = RADII[at]
	var c := Vector2(533, 301)
	for i in 79:
		var p := Vector2(108 + (i*273) % 851, 222 + ((i * i + i * 71) % 129))
		ui.draw_circle(p, 0.9 + 0.3 * (i%3), Color(CYAN, 0.18 + 0.065 * (i % 6)))
	ui.draw_line(c + Vector2(-420,0), c + Vector2(420,0), Color(LINE,0.8), 1)
	_sun(ui, c, 30.0, age)
	ui.draw_line(c + Vector2(pts[0] * 72, -55), c + Vector2(pts[1] * 72,-55), LAMP, 2)
	for x: int in [-5,-3,-2,2,3,5]:
		var p := c + Vector2(x * 72,0)
		var selected: bool = x in pts
		var before := p + Vector2(0, -13)
		var after := p + Vector2(2.0 * _span_position(x), 13)
		var ink: Color = CYAN if selected else LINE
		ui.draw_circle(before, 6, ink, false, 2, true)
		ui.draw_line(before + Vector2(0,7), after, Color(ink,0.6), 1.5, true)
		ui._spark(after, 6.5 if selected else 3.8, LAMP if selected else Color(CYAN,0.6))
		if selected:
			ui.draw_line(p - Vector2(0,55), p - Vector2(0,25), LAMP, 2)
		ui._center(p.x, 355, "%+d" % x, 20, LAMP if selected else CYAN, ui.MONO)
	ui._center(533, 388, "空圈為原位　·　亮點為移位後　·　數字表示離日心的方向與距離", 20, ui.CREAM)
	ui._text(121, 430, "星對", 21, CYAN)
	ui._center(365, 430, "星距變化 ± 容差", 21, CYAN)
	for m in 3:
		var col: int = 557 + 155 * m
		if s.model == m:
			ui.draw_rect(Rect2(col - 73,405,146,277), Color(LAMP,0.09))
			ui.draw_rect(Rect2(col - 73,405,146,277), LAMP, false, 1.5)
		ui._center(col, 430, MODELS[m], 21, LAMP if s.model == m else CYAN)
	for i in 6:
		var y := 468 + 39 * i
		_row(ui, y, i == at, i in s.pins)
		ui._text(124, y, "%s　%s" % [PAIRS[i],"跨日" if i < 3 else "同側"], 22, ui.CREAM)
		ui._center(364, y, "%+.1f ± %.1f" % [SAMPLES[s.step][i], MARGINS[s.step][i]], 21, LAMP, ui.MONO)
		for m in 3:
			var inspect: bool = i == at or i in s.pins
			var hit: bool = inspect and _fits(i,m)
			ui._center(557 + 155*m, y, "%+.1f" % _span(i,m), 21, CYAN if hit else (Color("abaeb3") if inspect else ui.CREAM), ui.MONO)
			if hit:
				ui.draw_line(Vector2(512 + 155*m,y+5), Vector2(602 + 155*m,y+5), CYAN, 2)
	var held := []
	for i in s.pins:
		held.append(PAIRS[i])
	_notes(ui, "幕上圖解　·　" + MODELS[s.model], [
		"%s 段　星位 %+d 與 %+d" % [PAIRS[at],pts[0],pts[1]],
		"選中的星對會標出可行圖解。",
		"底線表示仍在容差內。",
		"已夾起　" + ("、".join(held) if held.size() else "尚無")])


func _span_position(x: int) -> float:
	# The rays visualize the same separation recorded on the glass.
	return [2.0 * x, 12.0 / x, x + 6.0 / x][s.step]


func _row(ui, y: int, active: bool, pinned: bool) -> void:
	if active:
		ui.draw_rect(Rect2(104,y-28,858,36), Color("2c4553"))
		ui.draw_rect(Rect2(104,y-28,858,36), Color(CYAN,0.7), false, 1.3)
	if pinned:
		ui.draw_rect(Rect2(97,y-25,14,30), EDGE)
		ui.draw_rect(Rect2(100,y-25,8,24), LAMP)


func _cloud(ui, c: Vector2, half_width: float) -> void:
	# A Gaussian disc with an unmistakable soft edge.
	for j in range(26,0,-1):
		var u := j * 0.103
		var alpha := 0.015 + 0.23 * exp(-0.63 * u * u)
		ui.draw_circle(c, half_width * u, Color(CYAN, alpha), true, -1, true)
	ui.draw_circle(c, half_width * 0.65, Color(ui.CREAM,0.7), true, -1, true)


func _inspection(ui) -> void:
	for i in 4:
		var x := 114 + (i % 2) * 427
		var y := 229 + (i >> 1) * 205
		var active: bool = s.at == i
		var tint: Color = LAMP if active else CYAN
		var frame := Rect2(x,y,412,192)
		ui.draw_rect(frame, Color("162a37") if active else Color("0a121c"))
		ui.draw_rect(frame, tint if active else LINE, false, 2)
		ui._text(x + 19,y + 35,WELLS[i],23,tint)
		ui._text(x + 290,y + 35,"半寬 %d 格" % s.widths[i],20,tint)
		var c := Vector2(x+82,y+112)
		ui.draw_circle(c, 57, Color("060b12"), true,-1,true)
		ui.draw_arc(c,59,0,TAU,64,EDGE,3,true)
		_cloud(ui, c, HALF_WIDTHS[i]*2.9)
		var peak := Vector2(x+273,y+59)
		var axis := peak + Vector2(0,106)
		ui.draw_line(axis - Vector2(113,0), axis + Vector2(113,0), LINE, 1.5)
		ui.draw_dashed_line(peak + Vector2(-114,53), peak + Vector2(114,53), LAMP, 1.7, 5)
		var curve := PackedVector2Array()
		for j in range(-114,115,2):
			var u: float = j / (11.0 * HALF_WIDTHS[i])
			curve.append(axis + Vector2(j, -106.0 * exp(-0.69314718 * u * u)))
		ui.draw_polyline(curve, CYAN, 2.5, true)
		for side: int in [-1,1]:
			var off := Vector2(side * 11 * s.widths[i], 0)
			ui.draw_line(peak + off - Vector2(0,3), axis + off + Vector2(0,6), tint, 2)
			ui.draw_circle(peak + off + Vector2(0,53), 4, tint)
	ui._center(532,676,"左為星像放大圖　·　右為穿過星心的亮度　·　虛線在峰高的一半",21,ui.CREAM)
	_notes(ui,"半亮處的半寬",["甲鏡　%d 格　到　%d 格" % [s.widths[0],s.widths[1]],
		"乙鏡　%d 格　到　%d 格" % [s.widths[2],s.widths[3]],"比對片在左，日食片在右。","此處用示意星像，非原片。"])


func _rays(ui, base: Vector2, scale: float, adjustment: int) -> void:
	var lens := base + Vector2(130, 0) * scale
	var glass := base + Vector2(455,0) * scale
	var focus := glass + Vector2(adjustment * 35, 0) * scale
	var extent := base + Vector2(578,0) * scale
	var thickness := 11.0 * scale
	var shape := PackedVector2Array()
	for j in 34:
		var a := j * TAU / 34
		shape.append(lens + Vector2(thickness * cos(a), 61*scale*sin(a)))
	ui.draw_colored_polygon(shape, Color(CYAN,0.36))
	ui.draw_polyline(shape, CYAN, 1.8, true)
	ui.draw_dashed_line(base, extent, LINE, 1.5, 6)
	for j: int in [-2,-1,1,2]:
		var dy := j * 24 * scale
		var inlet := lens + Vector2(0,dy)
		var outlet := extent - Vector2(0, dy * (extent.x - focus.x) / (focus.x - lens.x))
		var beam := PackedVector2Array([base + Vector2(0,dy),inlet,focus,outlet])
		ui.draw_polyline(beam, Color(LAMP,0.09), 8, true)
		ui.draw_polyline(beam, Color(LAMP,0.89), 1.5, true)
	ui.draw_line(glass - Vector2(0,61)*scale, glass + Vector2(0,61)*scale, LAMP, 4, true)
	ui._spark(focus, 5, CYAN)


func _bench(ui) -> void:
	for i in 2:
		var y := 228 + i * 211
		var frame := Rect2(108,y,852,198)
		var tone: Color = LAMP if s.at == i else CYAN
		ui.draw_rect(frame, Color("182b37") if s.at == i else Color("0a121c"))
		ui.draw_rect(frame, tone if s.at == i else LINE, false, 2)
		ui._text(128,y+35,"%s 鏡　　 焦距調整　%+d" % [PAIRS[i],s.foci[i]],23,tone)
		ui._text(494,y+35,"投影紀錄　半寬 %d　星距 %d" % [s.widths[2*i+1],_focus_distance(i)],22,ui.CREAM)
		_rays(ui, Vector2(136,y+115), 0.88, s.foci[i])
		var blur: int = s.widths[2*i] + 2 * absi(s.foci[i])
		var centre := Vector2(712,y+113)
		ui.draw_circle(centre, 49, Color("050c14"))
		ui.draw_arc(centre,50,0,TAU,64,EDGE,2,true)
		_cloud(ui, centre, blur*2.0)
		ui._text(793,y+89,"光路預期",20,CYAN)
		ui._text(793,y+126,"半寬　%d" % blur,23,tone)
		ui._text(793,y+164,"星距 %d" % (100 + 2*s.foci[i]),23,tone)
	ui._center(534,676,"教學模型　·　焦距調整每格改變星距 2 格，正負方向皆會散焦。",21,ui.CREAM)
	_notes(ui, "重建　·　%s 鏡" % PAIRS[s.at],["校準星對用來查比例變化。",
		"焦距加長，星距跟著變長。","光斑卻只顯示失焦的程度。","示意方向與格數不屬史料。"])


func _source() -> String:
	var detail := "片號" if s.erratum == "plate" else "時刻"
	return detail + ("　·　原件與更正" if s.dispatch == "both" else "　·　更正件")


func _player() -> String:
	if s.reading.n == 0:
		return "沒有可用讀數"
	return "%d 張　%.2f″　σ = %.2f″" % [s.reading.n,s.reading.value,s.reading.sigma]


func _archive(ui) -> void:
	var record := ["甲鏡　1.98″ ± 0.12″　或然誤差", "1.61″ ± 0.30″　或然誤差", "乙鏡　約 0.93″　焦距可能改變", _player(), "教學用的放大格數"]
	for row in 5:
		var i: int = ORDER[row]
		var y := 229 + 87*row
		var frame := Rect2(109,y,850,78)
		var active: bool = i == s.at
		ui.draw_rect(frame, Color("294452") if active else Color("12232e"))
		ui.draw_rect(frame, LAMP if active else LINE, false, 1.5)
		ui.draw_rect(Rect2(109,y,8,78), LAMP if active else EDGE)
		ui._text(138,y+32,ARCHIVE[i],24,ui.CREAM)
		ui._text(138,y+63,record[i],21,CYAN)
		for k in 4:
			var x := 593 + k*88
			var chosen: bool = s.files[i] == k
			ui.draw_rect(Rect2(x,y+14,76,50), LAMP if chosen else LINE, chosen, -1 if chosen else 1)
			ui._center(x+38,y+47,FILES[k],21,INK if chosen else ui.CREAM)
	ui._center(534,684,"主證與輔證列入歷史報告　·　保留項仍公開　·　模擬另冊",21,ui.CREAM)
	var tag: String = FILES[s.files[s.at]] if s.files[s.at] >= 0 else "未歸檔"
	_notes(ui, "手中紀錄　·　" + tag, [ARCHIVE[s.at],record[s.at],"前一封來電",_source()])


func _ruler(ui, x: float, y: float, width: float, centre: float, spread: float, limit: float, low: float, tint: Color) -> void:
	var step := width / (limit - low)
	var a := Vector2(x,y)
	ui.draw_line(a, a + Vector2(width,0), LINE, 2)
	for i in 21:
		var p := a + Vector2(i*width/20,0)
		ui.draw_line(p,p+Vector2(0,10 if i % 5 == 0 else 5),LINE,1.5)
	var c := a + Vector2((centre-low)*step,0)
	if spread > 0:
		var reach := Vector2(spread*step,0)
		ui.draw_line(c - reach,c + reach,Color(tint,0.19),18,true)
		ui.draw_line(c - reach,c + reach,tint,3,true)
		for side: int in [-1,1]:
			var edge := c + reach * side
			ui.draw_line(edge-Vector2(0,15),edge+Vector2(0,15),tint,2)
	ui.draw_circle(c,6,tint,true,-1,true)


func _errors(ui) -> void:
	var labels := ["四吋鏡　1.98″ ± 0.12″","普林西比　1.61″ ± 0.30″",_player()]
	for i in 3:
		var y := [231,367,534][i] as int
		var border: Color = LAMP if s.at == i else LINE
		var mark: Color = CYAN if i < 2 else LAMP
		var idx: int = s.rulers[i]
		ui.draw_rect(Rect2(110,y,850,122),Color("192d39") if s.at == i else Color("0b131d"))
		ui.draw_rect(Rect2(110,y,850,122),border,false,2)
		ui._text(132,y+35,("史料　" if i < 2 else "模擬　") + labels[i],22,mark)
		ui._center(820,y+36,"未裝尺" if idx < 0 else RULERS[idx],22,ui.CREAM)
		var chosen := ""
		if i < 2:
			var spread: float = [0.12,0.30][idx] if idx in [0,1] else 0.0
			_ruler(ui,153,y+77,493,[1.98,1.61][i],spread,2.5,0.5,mark)
			ui._text(139,y+110,"0.5",17,ui.CREAM,ui.MONO)
			ui._text(628,y+110,"2.5",17,ui.CREAM,ui.MONO)
			chosen = "史料請用或然誤差" if idx >= 2 else ("± %.2f″" % spread if spread else "先選誤差尺")
		elif s.reading.n:
			var sigma: float = s.reading.sigma
			var mean: float = s.reading.value
			var spread: float = sigma * (idx - 1) if idx in [2,3] else 0.0
			var reach := maxf(3.0*sigma, 0.5)
			_ruler(ui,153,y+77,493,mean,spread,mean+reach,mean-reach,mark)
			ui._text(132,y+110,"%.2f" % (mean - reach),17,ui.CREAM,ui.MONO)
			ui._text(622,y+110,"%.2f" % (mean + reach),17,ui.CREAM,ui.MONO)
			chosen = "± %.2f″" % spread if spread else "本局請用模擬尺"
		else:
			ui._text(136,y+85,"手簿沒有數值，保留空行。",22,ui.CREAM)
			chosen = "留白" if idx == 4 else "無讀數可畫"
		ui._center(820,y+85,chosen,20,mark)
	ui.draw_line(Vector2(106,512),Vector2(959,512),EDGE,2)
	ui._center(534,687,"下方另用本局刻度　·　不同誤差定義，勿直接比較橫線長短。",20,ui.CREAM)
	_notes(ui, "手簿　·　模擬",[_player(),"有讀數就展示兩倍標準差。","這只是呈現範圍，","能否下結論還要看資料品質。"])


func _exhibit(ui, i: int, c: Vector2) -> void:
	if i in [0,3]:
		var a := c + Vector2(-76,-19)
		var b := c + Vector2(76,-19)
		var end := 100.0 if i == 0 else 53.0
		var shift := 0.0 if i == 0 else 33.0
		ui.draw_line(a,b,LINE,2)
		for point in [a,b]:
			ui.draw_circle(point,5,CYAN,false,2.0,true)
		var left := c + Vector2(shift-end,19)
		var right := c + Vector2(shift+end,19)
		ui.draw_line(left,right,LAMP,2)
		ui._spark(left,5,LAMP)
		ui._spark(right,5,LAMP)
		if i == 0:
			_sun(ui,c,12,0)
		else:
			_sun(ui,c-Vector2(107,0),12,0)
	elif i == 1:
		for spot in 4:
			var p := c + Vector2((spot % 2) * 102 - 49, (spot >> 1)*44 - 21)
			ui.draw_circle(p,22,Color("040a11"))
			_cloud(ui,p,HALF_WIDTHS[spot]*1.38)
	elif i == 2:
		_ruler(ui,c.x-96,c.y-18,192,1.98,0.12,2.5,0.5,CYAN)
		_ruler(ui,c.x-96,c.y+18,192,1.61,0.30,2.5,0.5,CYAN)
	elif i == 4:
		ui.draw_texture_rect(ui.PAPER,Rect2(c.x-99,c.y-37,198,78),false,Color("efddb5"))
		ui._center(c.x,c.y-6,"模擬　%d 張" % s.reading.n,20,INK)
		var mark := "缺測" if s.reading.n == 0 else "%.2f″ ± %.2f″" % [s.reading.value,s.reading.sigma]
		ui._center(c.x,c.y+25,mark,19,SEAL)
	else:
		_rays(ui,c - Vector2(114,0),0.395,s.foci[1])


func _hearing(ui) -> void:
	if s.projected:
		_project(ui)
		return
	var details := ["兩星分開　+12 格","乙鏡由 3 格擴至 7 格","兩地的或然誤差","兩星靠近　−2 格","本局的模擬讀數","校準星距也改變"]
	for i in 6:
		var x := 107 + (i % 3) * 288
		var y := 230 + (i / 3) * 191
		var frame := Rect2(x,y,273,175)
		var picked: bool = i in s.pins
		ui.draw_rect(frame, Color("293e4a") if s.at == i else Color("0a111b"))
		ui.draw_rect(frame,LAMP if s.at == i else LINE,false,2)
		ui._center(x+137,y+31,EXHIBITS[i],22,LAMP if s.at == i else ui.CREAM)
		_exhibit(ui,i,Vector2(x+137,y+90))
		ui._center(x+137,y+159,details[i],19,CYAN)
		if picked:
			ui.draw_rect(Rect2(x+12,y-3,23,43),EDGE)
			ui.draw_rect(Rect2(x+16,y-3,15,34),LAMP)
	ui._center(530,637,"選自第二片星距示意、盲檢紀錄與誤差尺。",21,ui.CREAM)
	ui._center(530,673,"質詢　%d / 3　　　已夾起　%d / 2" % [s.round+1,s.pins.size()],22,LAMP)
	var mounted := ["上格　未裝片","下格　未裝片"]
	var names := ["上格","下格"]
	for i in s.pins.size():
		mounted[i] = names[i] + "　" + EXHIBITS[s.pins[i]]
	_notes(ui,"幻燈機　·　並排放映",[mounted[0],mounted[1],"把問題拆成兩件事。","哪兩張合起來才說得清楚？"])


func _leave(ui) -> void:
	var screen := Rect2(194,252,682,325)
	ui.draw_rect(screen.grow(15),Color("060b11"))
	ui.draw_rect(screen.grow(8),EDGE,false,4)
	ui.draw_rect(screen, Color("1c3641"))
	ui.draw_rect(screen.grow(-8),Color(CYAN,0.45),false,1.5)
	if s.at == 0:
		ui._center(535,310,"焦面與底片　·　示意",29,LAMP)
		_rays(ui,Vector2(252,409),0.98,s.foci[1])
		ui._center(535,530,"星像散開時，還能確定比例尺嗎？",24,ui.CREAM)
	else:
		ui._center(535,309,"歷史報告　·　或然誤差",29,LAMP)
		for i in 2:
			var y := 376 + 86*i
			ui._text(240,y,["四吋鏡","普林西比"][i],23,ui.CREAM)
			_ruler(ui,362,y-8,267,[1.98,1.61][i],[0.12,0.30][i],2.5,0.5,CYAN)
			ui._text(652,y,["1.98″ ± 0.12″","1.61″ ± 0.30″"][i],21,CYAN)
		ui._center(535,534,"玩家手簿另列，不與歷史結果合算。",23,ui.CREAM)
	for direction: int in [-1,1]:
		for j in 8:
			var x := 534 + direction * (359 + j * 11)
			var end := 605 - 41*sin(j*0.58)
			var fabric := WINE.lerp(Color("240f17"),0.47+0.4*cos(j*1.9))
			ui.draw_rect(Rect2(x-6,217,12,end-217),fabric)
			ui.draw_line(Vector2(x-6,end),Vector2(x+6,end),EDGE,4)
	for i in 15:
		var c := Vector2(128 + 58*i,628 + 15*cos(i*1.55))
		ui.draw_circle(c,20,Color("05090f"),true,-1,true)
		ui.draw_circle(c+Vector2(0,36),34,Color("05090f"),true,-1,true)
	ui.draw_rect(Rect2(91,681,887,15),Color("05090f"))
	_notes(ui,"幕上留著　·　" + ("光路" if s.at == 0 else "誤差尺"),
		["甲鏡保持清晰，乙鏡散焦。","歷史資料留在原來的卷宗。","你留下的手簿",_player()])


func _project(ui) -> void:
	var response: Array = [
		["不能只靠放大", "相同比例放大，所有星距都會變長。", "近星移得較多，才看得到同側的星互相靠近。"],
		["先檢查星像，再看讀數", "同一具鏡的星像明顯散開，焦距與比例都可能改變。", "保留這一組供查驗，並交代沒有採用的理由。"],
		["兩種紀錄分開放", "當年報告採用了兩地的結果。手簿保存的是玩家的模擬。", "手簿既不能增加一個測站，也不能替史料縮小誤差。"]
	][s.round]
	ui._center(534,264,response[0],32,LAMP)
	for i in 2:
		var x := 329 + i * 411
		var item: int = s.pins[i]
		ui.draw_rect(Rect2(x-189,291,378,212),Color("1e3946"))
		ui.draw_rect(Rect2(x-189,291,378,212),EDGE,false,2)
		_exhibit(ui,item,Vector2(x,378))
		ui._center(x,467,EXHIBITS[item],25,ui.CREAM)
	ui._center(534,573,response[1],25,ui.CREAM)
	ui._center(534,621,response[2],25,CYAN)
	_notes(ui,"你的答覆　·　情境創作",["記下兩張玻片的來源。",EXHIBITS[s.pins[0]],EXHIBITS[s.pins[1]],"接著交還發言席。"])
