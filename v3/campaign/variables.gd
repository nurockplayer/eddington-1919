extends RefCounted
## Kit's fictional comparison-star log. Epoch zero is 20:00 on 1 February.
## Only the winter and autumn observing books contain measured points.
## Predicted minima on the loan calendar never get copied into those books.

enum { CLOUD, WINTER, WATCH, SEASON, DATE, CALENDAR, PROMISE }
const PERIOD := 451
const TITLES := ["同落的兩顆星", "把冬夜折起來", "船上的懷錶", "隔著一片海", "日期撕掉了", "空白的三夜", "基特的名字"]
const OBJECTIVES := [
	"圈出兩顆星一起變暗的兩筆，保留真正的變光。",
	"調整折疊週期，讓二月各夜的低谷靠在一起。",
	"用四次報時，校準懷錶的初差和每兩小時的走差。",
	"加上九月的觀測，逐分鐘縮小週期誤差。",
	"試排五個日期，找出散頁上的星光屬於哪一夜。",
	"標出谷底落在望遠鏡借出時段裡的三夜。",
	"基特合上筆記本。你願意為這份紀錄做什麼？"]
const GUIDES := [
	"金線是「灰雀」，藍線是穩定的比較星。藍線也驟降時，雲擋住了兩顆星。",
	"橫軸是每次循環的位置。看最深的谷底，讓藍點和金線的谷底靠攏，再核對整條曲線。",
	"先調初差，讓最上排的金線回到中線。再調每兩小時的走差，看最後一排。",
	"同一個週期在冬夜看來差不多，隔半年就差很多。找兩種顏色同時貼近金線的設定。",
	"先看金線的深谷。逐夜移動散頁，讓藍點的深谷跟著掉進去。",
	"每一列是一夜。空心圓是預測的谷底，紅色斜紋是有人借走儀器的時段。",
	"兩份約定都尊重他的原始紀錄，也都保留那三段空白。"]
const YELLOW := Color("f4c782")
const CYAN := Color("89dcd9")
const SALMON := Color("fc9175")
const WHITE := Color("f7edce")
const DIM := Color("97aaba")
const LINE := Color("7190a34f")
const NIGHTS := [212, 215] # September 1 and 4
const AFTER := 225
var s: Dictionary


func _init(seed_number: int, _facts: Dictionary) -> void:
	s = {"stage": CLOUD, "seed": posmod(seed_number, 6), "period": 375, "date": 218,
		"zero": 0, "rate": 0, "axis": 0, "marks": [], "cursor": 0,
		"detail": false, "msg": "", "done": false, "promise": 0}


func title() -> String:
	return TITLES[s.stage]


func objective() -> String:
	return OBJECTIVES[s.stage]


func hint() -> String:
	return "這一頁收好了，翻到下一頁。" if s.done else GUIDES[s.stage]


func evidence() -> Dictionary:
	return {"variables_period": s.period / 60.0, "variables_minutes": s.period,
		"variables_promise": "credit" if s.promise == 0 else "return"}


func controls() -> Array:
	if s.done:
		return [[KEY_ENTER, "翻頁"]]
	var confirm := [KEY_ENTER, "核對"]
	match s.stage:
		CLOUD, CALENDAR:
			return [[KEY_LEFT, "上一筆"], [KEY_RIGHT, "下一筆"], [KEY_SPACE, "圈選"],
				[KEY_TAB, "讀數"], [KEY_T, "撤回"], confirm]
		WATCH:
			return [[KEY_LEFT, "退一分"], [KEY_RIGHT, "進一分"], [KEY_TAB, "換螺桿"], confirm]
		WINTER, SEASON:
			return [[KEY_LEFT, "縮短"], [KEY_RIGHT, "延長"], [KEY_SPACE, "看差距"], confirm]
		DATE:
			return [[KEY_LEFT, "前一夜"], [KEY_RIGHT, "後一夜"], [KEY_SPACE, "看差距"], confirm]
	return [[KEY_LEFT, "一同署名"], [KEY_RIGHT, "歸還原簿"], [KEY_ENTER, "作約定"]]


func clouds() -> Array:
	return [2 + s.seed % 3, 11 + s.seed % 4]


func gaps() -> Array:
	return [0, 2, 5] if s.seed % 2 == 0 else [1, 3, 4]


func undated() -> int:
	return 218 + posmod(s.seed + 2, 5)


func error_at(i: int) -> int:
	return (5 + s.seed % 3) - 2 * i + s.zero + s.rate * i


func _epoch() -> int:
	return 75 + 30 * (s.seed % 3)


func _light(minute: float) -> float:
	var d := absf(fposmod(minute - _epoch() + PERIOD * 0.5, PERIOD) - PERIOD * 0.5)
	return 1.0 - 0.59 * exp(-pow(d / 65.0, 2.0)) - 0.16 * exp(-pow((PERIOD * 0.5 - d) / 55.0, 2.0))


func _observed(day: int, sample: int) -> float:
	var opacity := 0.49 if day == 0 and clouds().has(sample) else 1.0
	return opacity * (_light(day * 1440.0 + sample * 30.0) + 0.009 * sin(day * 8.17 + sample * 3.31))


func _visits() -> Array:
	match s.stage:
		WINTER:
			return [1, 3]
		SEASON:
			return NIGHTS
	return [undated()]


func _phase(day: int, sample: int) -> float:
	var page: int = s.date if s.stage == DATE else day
	var correction := 0.0
	if day > 200:
		# Each sample was stamped on the pocket watch. Apply the two settings
		# established with the independent time signals before phase folding.
		correction = error_at(0) + (error_at(1) - error_at(0)) * sample / 4.0
	return fposmod(page * 1440.0 + sample * 30.0 + correction, s.period)


func _rms() -> float:
	var sum := 0.0
	var count := 0
	for day in _visits():
		for k in 15:
			var difference := _observed(day, k) - _light(_phase(day, k))
			sum += difference * difference
			count += 1
	return sqrt(sum / count)


func _minimum(day: int) -> int:
	return posmod(_epoch() - day * 1440, s.period)


func _loan(i: int) -> int:
	var trough := _minimum(AFTER + i)
	if gaps().has(i):
		return clampi(trough - 30 - 6 * i, 0, PERIOD - 90)
	return posmod(trough + 160, 360)


func _clock(minutes: int) -> String:
	var t := posmod(1200 + minutes, 1440)
	return "%02d:%02d" % [floori(t / 60.0), t % 60]


func _duration() -> String:
	return "%d 小時 %02d 分" % [floori(s.period / 60.0), s.period % 60]


func _finish(text: String) -> void:
	s.msg = text
	s.done = true


func press(key: Key) -> bool:
	if s.done:
		if key == KEY_ENTER:
			s.done = false
			s.stage += 1
			s.detail = false
			s.cursor = 0
			s.marks = []
			s.msg = ""
		return false
	var step := int(key == KEY_RIGHT) - int(key == KEY_LEFT)
	s.msg = ""
	match s.stage:
		CLOUD, CALENDAR:
			var expected := clouds() if s.stage == CLOUD else gaps()
			if step:
				s.cursor = posmod(s.cursor + step, 16 if s.stage == CLOUD else 6)
			elif key == KEY_SPACE:
				if s.marks.has(s.cursor):
					s.marks.erase(s.cursor)
				elif s.marks.size() < expected.size():
					s.marks.append(s.cursor)
				else:
					s.msg = "格子滿了，先撤回一筆。"
			elif key == KEY_TAB:
				s.detail = not s.detail
			elif key == KEY_T and not s.marks.is_empty():
				s.cursor = s.marks.pop_back()
			elif key == KEY_ENTER:
				if s.marks.size() != expected.size():
					s.msg = "還有 %d 處未標記。" % (expected.size() - s.marks.size())
				elif s.marks.all(func(n): return expected.has(n)):
					_finish("兩處雲影已註記。其餘仍在變暗。" if s.stage == CLOUD else "借用人那一欄，竟是你的名字。")
				else:
					s.msg = "再比一比藍色的點。" if s.stage == CLOUD else "看看圓點是否落在斜紋內。"
		WINTER, SEASON, DATE:
			if step:
				if s.stage == WINTER:
					s.period = clampi(s.period + 15 * step, 360, 540)
				elif s.stage == SEASON:
					s.period = clampi(s.period + step, 445, 455)
				else:
					s.date = clampi(s.date + step, 218, 222)
			elif key == KEY_SPACE:
				s.detail = not s.detail
			elif key == KEY_ENTER:
				if s.stage == WINTER and s.period == 450:
					_finish("七個半小時。基特在旁邊寫了「約」。")
				elif s.stage == SEASON and _rms() < 0.015:
					_finish("只差一分鐘，隔了半年竟差這麼遠。")
				elif s.stage == DATE and _rms() < 0.015:
					_finish("日期對上了。後面卻夾著借用簿。")
				else:
					s.msg = "低谷還在岔開。再看曲線的兩端。"
		WATCH:
			if key == KEY_TAB:
				s.axis = 1 - s.axis
			elif step:
				if s.axis == 0:
					s.zero = clampi(s.zero + step, -8, 8)
				else:
					s.rate = clampi(s.rate + step, -3, 3)
			elif key == KEY_ENTER:
				if error_at(0) == 0 and error_at(3) == 0:
					_finish("四次報時吻合。現在可以用秋天的簿子了。")
				else:
					s.msg = "四道金線都得落在藍色中線上。"
		PROMISE:
			if step:
				s.promise = 0 if step < 0 else 1
			elif key == KEY_ENTER:
				return true
	return false


func render(ui, _age: float) -> void:
	ui.draw_rect(Rect2(83, 143, 925, 578), Color("071420f0"))
	ui.draw_rect(Rect2(1028, 143, 485, 578), Color("0e1923f5"))
	ui.draw_line(Vector2(1028, 143), Vector2(1028, 721), YELLOW, 1.5)
	for i in 7:
		var x := 1064 + i * 56
		ui.draw_line(Vector2(x, 218), Vector2(x + 43, 218), YELLOW if i <= s.stage else LINE, 3.0)
	ui._text(1062, 191, "KIT    /    %02d     ·     VII" % (s.stage + 1), 20, YELLOW, ui.LATIN)
	match s.stage:
		CLOUD:
			_weather(ui)
		WINTER, SEASON, DATE:
			_folding(ui)
		WATCH:
			_watch(ui)
		CALENDAR:
			_calendar(ui)
		PROMISE:
			_promise(ui)
	ui.draw_line(Vector2(1063, 631), Vector2(1475, 631), LINE, 1.4)
	var words: String = s.msg
	if words.is_empty():
		words = ["「那兩個洞，連隔壁的星也有。」", "「把兩晚捲成一圈，對著燈看。」",
			"「在船上，我每天都得撥錶。」", "「原來一分鐘也足以讓我找錯星。」", "「九月的墨，偏偏被雨抹了。」",
			"「我沒往那三格裡填數字。」", "「這回，讓我自己寫最後一行。」"][s.stage]
	ui._text(1056, 679, words, 21, CYAN if s.done else (SALMON if not s.msg.is_empty() else YELLOW))


func _story(ui, heading: String, lines: Array) -> void:
	ui._text(1061, 280, heading, 33, WHITE)
	for i in lines.size():
		ui._text(1063, 337 + 37 * i, lines[i], 23, WHITE)


func _grid(ui, caption: String, difference: bool) -> void:
	ui._text(121, 198, caption, 25, YELLOW)
	for i in 5:
		var y := 260 + i * 88
		ui.draw_line(Vector2(189, y), Vector2(949, y), CYAN if difference and i == 2 else LINE, 1.0)
		var reading := 0.6 - 0.3 * i if difference else 1.1 - 0.225 * i
		ui._text(104, y + 7, "%+.2f" % reading, 18, DIM, ui.MONO)
	for i in 6:
		var x := 189 + i * 152
		ui.draw_line(Vector2(x, 241), Vector2(x, 630), LINE, 1.0)


func _at(fraction: float, value: float, difference := false) -> Vector2:
	var y := 436.0 - value * 293.33 if difference else 260.0 + (1.1 - value) * 391.1
	return Vector2(189 + fraction * 760.0, clampf(y, 234, 624))


func _weather(ui) -> void:
	_grid(ui, "二月一日　／　相對亮度", false)
	ui._text(588, 198, "灰雀", 22, YELLOW)
	ui._text(768, 198, "比較星", 22, CYAN)
	for j in 2:
		var tint := YELLOW if j == 0 else CYAN
		var line := PackedVector2Array()
		for i in 16:
			var v := _observed(0, i) if j == 0 else (0.53 if clouds().has(i) else 1.06)
			var p := _at(i / 15.0, v)
			line.append(p)
			ui.draw_circle(p, 5.0, tint, true, -1, true)
			if j == 0 and i % 3 == 0:
				ui._center(p.x, 667, _clock(i * 30), 17, DIM, ui.MONO)
		ui.draw_polyline(line, tint, 2.0, true)
	for i in 16:
		var x := _at(i / 15.0, 0).x
		if s.marks.has(i):
			ui.draw_rect(Rect2(x - 15, 237, 30, 389), Color(SALMON, 0.22))
			ui._center(x, 237, "×", 26, SALMON)
		if s.cursor == i:
			ui.draw_line(Vector2(x, 239), Vector2(x, 627), WHITE, 1.75)
			ui.draw_circle(Vector2(x, 627), 6, WHITE)
	_story(ui, "灰雀", ["回到劍橋，基特從箱底", "取出他冬天的練習簿。", "這是他給一顆變星的暱稱。", "藍色比較星的亮度幾乎不變，", "除非雲蓋住兩顆星。"])
	ui._text(1062, 545, "已註記　%d / 2　　 %s" % [s.marks.size(), _clock(s.cursor * 30)], 23, CYAN)
	if s.detail:
		ui._text(1062, 591, "灰雀 %.2f　比較星 %.2f" % [_observed(0, s.cursor), 0.53 if clouds().has(s.cursor) else 1.06], 23, YELLOW)
	else:
		ui._text(1062, 591, "把雲影圈起來，留下原始點。", 22, YELLOW)


func _folding(ui) -> void:
	_grid(ui, "實測與冬季曲線的亮度差" if s.detail else "一個循環裡的相對亮度", s.detail)
	var curve := PackedVector2Array()
	for i in 181:
		var t := i / 180.0
		curve.append(_at(t, 0.0 if s.detail else _light(t * s.period), s.detail))
	ui.draw_polyline(curve, YELLOW, 2.6, true)
	for i in 6:
		ui._center(189 + 152 * i, 670, "%d 分" % roundi(i * s.period / 5.0), 19, DIM)
	var visits := _visits()
	for j in visits.size():
		var day: int = visits[j]
		var tint := CYAN if j == 0 else SALMON
		ui._text(613 + j * 183, 198, "二月 %d 日" % (day + 1) if s.stage == WINTER else (
			"九月 %d 日" % (day - 211) if s.stage == SEASON else "未署日期"), 20, tint)
		for k in 15:
			var offset := _phase(day, k)
			var value := _observed(day, k)
			var p := _at(offset / s.period, value - _light(offset) if s.detail else value, s.detail)
			if j == 0:
				ui.draw_circle(p, 5.5, tint, true, -1.0, true)
			else:
				ui.draw_rect(Rect2(p.x - 6, p.y - 6, 12, 12), tint, false, 2)
	if s.stage == WINTER:
		_story(ui, "把夜晚捲成圈", ["金線描自第一夜的曲線。", "將另外兩夜逐圈折回起點。", "如果圈長合適，星光的低谷", "會在相近的位置相遇。", "先用一刻鐘為單位。"])
	elif s.stage == SEASON:
		_story(ui, "穿過半年", ["兩本簿子之間隔著整趟遠征。", "九月兩夜已校正鐘差，", "現在把點折回二月的曲線。", "每撥一格只改變一分鐘。", "留意兩組點是否同時吻合。"])
	else:
		_story(ui, "被撕去的頁角", ["墨跡只剩「九月」。", "前後兩頁夾得很緊，", "只可能是七日到十一日。", "用你算出的週期，找出", "這十五次觀測是哪一晚。"])
	var setting := "九月 %d 日" % (s.date - 211) if s.stage == DATE else _duration()
	ui._text(1062, 545, setting, 31, CYAN)
	ui._text(1062, 595, "均方根差　%.3f　　越小越近" % _rms(), 22, YELLOW)


func _watch(ui) -> void:
	ui._text(119, 202, "九月一日　／　對照天文台的四次報時", 25, YELLOW)
	ui.draw_line(Vector2(595, 244), Vector2(595, 635), CYAN, 2.2)
	for i in 4:
		var y := 293 + 98 * i
		var error := error_at(i)
		ui._text(119, y + 7, _clock(i * 120), 22, WHITE, ui.MONO)
		for j in range(-20, 21):
			var x := 595 + j * 15
			ui.draw_line(Vector2(x, y - (16 if j % 5 == 0 else 6)), Vector2(x, y + 9), DIM, 1.0)
		ui.draw_line(Vector2(295, y + 9), Vector2(895, y + 9), LINE, 1.4)
		var tip := Vector2(595 + error * 15, y)
		ui.draw_line(tip - Vector2(0, 31), tip + Vector2(0, 23), YELLOW, 3.5)
		ui.draw_circle(tip, 6, CYAN if error == 0 else YELLOW, true, -1.0, true)
		ui._text(906, y + 8, "%+d" % error, 23, CYAN if error == 0 else YELLOW, ui.MONO)
	ui._center(571, 671, "慢　　　　　　　　　每小格一分鐘　　　　　　　　　快", 22, DIM)
	_story(ui, "忘了校的懷錶", ["航程結束，基特又開始觀星。", "他用的還是那只舊懷錶。", "鐘面有初差，走速也不準。", "每隔兩小時，他把錶和", "天文台的標準鐘對過一次。"])
	for i in 2:
		var y := 546 + i * 49
		var tint := YELLOW if s.axis == i else DIM
		if i == s.axis:
			ui.draw_line(Vector2(1058, y - 23), Vector2(1058, y + 5), tint, 3)
		ui._text(1071, y, "起始校正" if i == 0 else "每兩小時校正", 23, tint)
		ui._text(1344, y, "%+d 分" % (s.zero if i == 0 else s.rate), 23, tint)


func _calendar(ui) -> void:
	ui._text(120, 199, "九月　／　圓圈是預測，斜紋是出借", 25, YELLOW)
	for i in 6:
		var y := 277 + i * 67
		var day := AFTER + i
		var when := _minimum(day)
		var loan := _loan(i)
		var tint := CYAN if i == s.cursor else DIM
		if i == s.cursor:
			ui.draw_rect(Rect2(108, y - 28, 870, 56), Color(CYAN, 0.10))
		ui._text(126, y + 8, "九月 %d 日" % (day - 211), 22, tint)
		ui.draw_line(Vector2(285, y), Vector2(925, y), LINE, 2)
		var block := Rect2(285.0 + 640.0 * loan / PERIOD, y - 17, 640.0 * 90 / PERIOD, 34)
		ui.draw_rect(block, Color(SALMON, 0.20))
		ui.draw_rect(block, Color(SALMON, 0.70), false, 1.0)
		for j in 11:
			var p := block.position + Vector2(j * 10.6, 33)
			ui.draw_line(p, p + Vector2(18, -32), Color(SALMON, 0.54), 1.0)
		var at := Vector2(285.0 + 640.0 * when / PERIOD, y)
		ui.draw_circle(at, 11.5, Color("0b1a27"), true, -1, true)
		ui.draw_arc(at, 10, 0, TAU, 42, YELLOW, 2.4, true)
		if s.marks.has(i):
			ui._text(944, y + 8, "×", 28, CYAN)
	for j in 5:
		var m: int = [0, 120, 240, 360, 450][j]
		ui._center(285 + 640.0 * m / PERIOD, 682, _clock(m), 17, DIM, ui.MONO)
	_story(ui, "望遠鏡借用簿", ["有三個夜晚，星光降到谷底，", "基特的簿子上卻沒有墨點。", "他把借用時段畫了斜線。", "圈出那三夜，看看誰借走了", "他最想用的那一段時間。"])
	var row: int = s.cursor
	var start := _loan(row)
	ui._text(1061, 541, "已圈 %d / 3　　　谷底 %s" % [s.marks.size(), _clock(_minimum(AFTER + row))], 22, CYAN)
	ui._text(1061, 588, "出借　%s 至 %s" % [_clock(start), _clock(start + 90)] if s.detail else "讀數鍵可查看借出時刻。", 22, YELLOW)


func _promise(ui) -> void:
	ui.draw_texture_rect(ui.PAPER, Rect2(127, 174, 836, 517), false, Color("f5e4be"))
	ui._text(173, 239, "K I T    /    S E P T E M B E R     1 9 1 9", 19, ui.INK, ui.LATIN)
	ui.draw_line(Vector2(171, 266), Vector2(910, 266), Color("805734"), 1.4)
	ui._text(168, 332, "你們校正遠征器材的那三晚，", 35, ui.INK)
	ui._text(168, 393, "我把自己的時間讓了出來。", 35, ui.INK)
	ui._text(171, 474, "當然可以算出灰雀何時變暗。", 27, ui.INK)
	ui._text(171, 525, "可是算出來的時刻，不能當成我看見過的星光。", 27, ui.INK)
	ui._text(171, 626, "推算週期　　" + _duration(), 26, Color("743d24"))
	ui._text(816, 626, "基特", 29, ui.INK)
	ui._text(1062, 278, "你答應他", 34, WHITE)
	for i in 2:
		var y := 363 + 155 * i
		if s.promise == i:
			ui.draw_line(Vector2(1064, y - 32), Vector2(1064, y + 79), YELLOW, 4)
		ui._text(1085, y, "一起署名" if i == 0 else "把原簿還給他", 28, CYAN if s.promise == i else WHITE)
		ui._text(1085, y + 47, ["由他執筆，把推算與實測", "你保留他許可的抄本，"][i], 22)
		ui._text(1085, y + 78, ["分列在兩個欄位。", "讓他決定何時發表。"][i], 22)
