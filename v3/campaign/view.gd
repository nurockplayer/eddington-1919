extends "res://v3/expedition/view.gd"

const Eclipse := preload("totality.gd")
const FOLIO := preload("album.gd")
const KEYS := {KEY_LEFT: "←", KEY_RIGHT: "→", KEY_ENTER: "Enter", KEY_SPACE: "空白", KEY_TAB: "Tab",
	KEY_T: "T", KEY_H: "H", KEY_R: "R", KEY_ESCAPE: "Esc"}
const CONTROLLER := {KEY_LEFT: "←", KEY_RIGHT: "→", KEY_ENTER: "A", KEY_SPACE: "X", KEY_TAB: "B",
	KEY_T: "Y", KEY_H: "RB", KEY_R: "↑", KEY_ESCAPE: "Start"}
const LOCATIONS := ["I     /     CAMBRIDGE", "II     /     ATLANTIC", "III     /     PRÍNCIPE", "IV     /     ENGLAND", "V     /     LONDON"]


func lines(x: float, y: float, body: String, width: float, px: int, ink: Color) -> void:
	var row := ""
	for letter in body:
		var margin := 0.0 if "。、？！，」』".contains(letter) else px * 0.9
		if "「『".contains(letter):
			margin += px
		if letter == "\n" or TYPE.get_string_size(row + letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - margin:
			_text(x, y, row, px, ink)
			row = ""
			y += px * 1.51
		if letter != "\n":
			row += letter
	_text(x, y, row, px, ink)


func _draw() -> void:
	if not (game.paused or game.journal or game.activity or game.dialog):
		super._draw()
		return
	var zoom := minf(size.x / 1600.0, size.y / 900.0)
	draw_set_transform((size - FULL.size * zoom) * 0.5, 0.0, Vector2.ONE * zoom)
	draw_rect(Rect2(-2500,-2000,6600,4900), Color("080f18"))
	draw_texture_rect(OAK, FULL, false, Color("544033"))
	draw_rect(FULL, Color("061525c9"))
	if game.paused:
		_pause_page()
	elif game.dialog:
		_confirm()
	elif game.journal:
		_journal()
	else:
		var active = game.activity
		var album := active is FOLIO
		_text(61, 47, LOCATIONS[game.act()], 18, GOLD, LATIN)
		_text(58, 104, active.title(), 41)
		for i in 5:
			var mark := Vector2(1399 + i * 34, 47)
			draw_circle(mark, 5, GOLD if i <= game.act() else Color(GOLD, 0.22), true, -1, true)
			if i == game.act():
				draw_arc(mark, 10, 0.0, TAU, 40, GOLD, 1.0, true)
		var title: String = "遠征隊書簡　·　歷史情境創作" if album else "工作簿　·　" + game.ACTS[game.act()]
		_text(1246, 100, title, 20, COOL)
		draw_line(Vector2(61, 121), Vector2(1539, 121), Color(GOLD, 0.56))
		active.render(self, 0.0 if GameSettings.reduced_motion else game.age)
		if game.mouse:
			var target: Dictionary = game.pointer_target()
			if not target.is_empty():
				draw_rect(target.frame.grow(3), Color(GOLD, 0.89), false, 2, true)
		if album and active.enlarged:
			_actions()
			return
		var instruction: String = game.example if game.help == 2 else (active.hint() if game.help else active.objective())
		if album and not game.help and not active.picking_print():
			instruction = "先選一行，確認後再落筆。" if not active.pages[active.s.page][6].is_empty() else "展開版畫，看看信裡沒寫的細節。"
		draw_line(Vector2(61, 760), Vector2(1539, 760), Color(GOLD, 0.55))
		var px := 24 if instruction.length() < 58 else 20
		_center(800, 804, instruction, px, COOL if game.help else CREAM)
	if game.io_error:
		_center(838, 59, "無法寫入觀測簿，請先別離開。", 22, RED)
	_actions()


func _pause_page() -> void:
	_center(800, 199, "E D D I N G T O N     /     1 9 1 9", 19, GOLD, LATIN)
	_center(800, 297, "觀測暫停", 56)
	draw_line(Vector2(475, 351), Vector2(1125, 351), Color(GOLD, 0.65))
	_center(800, 429, game.label(), 34, COOL)
	_center(800, 514, "音量　%d%%　　　　目鏡疊影　%s" % [roundi(100 * GameSettings.volumes.Master), "開" if game.assisted else "關"], 26)
	_center(800, 573, "動態效果　%s　　　　全食速度　%s" % ["減少" if GameSettings.reduced_motion else "正常", "慢一半" if GameSettings.slower_totality else "正常"], 26)
	var save_note := "離開時會保存進度。回到劍橋後，選「繼續上次觀測」即可接續。"
	if game.excursion:
		save_note = "短篇不存檔。五幕遠征的進度會留在原處。"
	_center(800, 674, save_note, 24, GOLD)


func _confirm() -> void:
	var fresh: bool = game.dialog == "new"
	_center(800, 321, "重新開始遠征？" if fresh else "先留下未量的底片？", 49)
	var copy := "這會取代觀測簿裡上次的進度。" if fresh else "還有可以讀取的底片。即使先離開，發報前仍能回到比較儀。"
	_center(800, 441, copy, 28, GOLD)
	_center(800, 534, "你也可以保留進度，回到封面。" if fresh else "只有完成兩顆星的量測，這張底片才會列入讀數。", 24, COOL)


func _journal() -> void:
	var d: Dictionary = game.facts
	_text(113, 122, "F I E L D    B O O K     /     1 9 1 9", 21, GOLD, LATIN)
	_text(106, 215, "遠征觀測簿", 61)
	_text(1076, 201, "進行中　·　" + game.ACTS[game.act()], 29, COOL)
	draw_line(Vector2(110, 252), Vector2(1490, 252), GOLD, 1)
	for i in 5:
		var y := 331 + 81 * i
		var now: bool = game.act() == i
		_text(118, y, "%02d" % (i + 1), 24, GOLD, LATIN)
		_text(190, y, game.ACTS[i], 29, COOL if now else CREAM)
		var sec := int(game.times[i])
		_text(426, y, "%02d:%02d" % [sec / 60, sec % 60], 24, GOLD, MONO)
		if now:
			draw_line(Vector2(101, y - 27), Vector2(101, y + 9), COOL, 4)
	var notes := []
	if d.has("forecast"):
		notes.append("一月寫下的猜想　·　" + FOLIO.FORECAST[d.forecast])
	if d.has("cambridge_tool"):
		notes.append("劍橋　·　" + ("尋星圈，標出比對星" if d.cambridge_tool == "finder" else "磨砂對位片，開啟疊影"))
	if d.has("cargo"):
		notes.append("乾艙　·　" + ("備用發條，抵擋一次陣風" if d.cargo == "spring" else "遮光罩，減少散射霧光"))
	if d.has("island_kit"):
		var gear := "快換片架" if d.island_kit == "rack" else "穩速軸套"
		var delay := 2.5 if d.island_kit == "rack" else 4.0
		if d.get("wet_case", false):
			delay += 1.0 if d.get("dry_line", false) else 2.0
		notes.append("%s　·　%s換片需 %.1f 秒" % [gear, "受潮，" if d.get("wet_case", false) else "", delay])
	if d.has("glass"):
		notes.append("日食玻璃　·　帶回 %d 張，已量 %d 張" % [d.glass, game.book.sim.combined().n])
	if d.has("kit_word"):
		var memory := "答應留六秒給基特" if d.kit_word == 0 else "你沒有先答應基特"
		if game.book:
			memory = Eclipse.TURN_LABEL.get(game.book.glimpse, memory)
			if game.book.sharing():
				memory = "目鏡在基特手中"
		notes.append(("三閃燈　·　" if d.get("beacon", false) else "片箱　·　") + memory)
	if d.has("variables_minutes"):
		notes.append("基特的變星　·　週期 %d 分鐘" % d.variables_minutes)
	if d.has("dispatch"):
		notes.append("譯電台　·　已核對" + ("片號" if d.erratum == "plate" else "時刻") + ("，附兩站底稿" if d.dispatch == "both" else "，只發更正單"))
	if notes.is_empty():
		notes = ["基特在第一頁寫下你的名字。", "你要找的，是日食時星光偏折的證據。"]
	for j in notes.size():
		_text(679, 329 + 52 * j, notes[j], 25, CREAM)
	_text(110, 766, "目前　·　" + game.label(), 26, COOL)
	_text(964, 766, "記時不含暫停與閱簿，閒置兩分鐘後停計。", 21, GOLD)


func buttons() -> Array:
	if game.paused:
		return [[KEY_ESCAPE, "繼續"], [KEY_LEFT, "音量減"], [KEY_RIGHT, "音量加"], [KEY_ENTER, "全螢幕"],
			[KEY_TAB, "動態"], [KEY_SPACE, "全食速度"], [KEY_H, "疊影"], [KEY_T, "離開"]]
	if game.dialog != "":
		return [[KEY_TAB, "返回"], [KEY_ENTER, "重新開始" if game.dialog == "new" else "繼續"]]
	if game.journal:
		return [[KEY_R, "收起觀測簿"], [KEY_ESCAPE, "暫停"]]
	if game.activity:
		var keys: Array = game.activity.controls().duplicate()
		if not game.activity is FOLIO:
			keys.append([KEY_H, ["提示", "看例子", "看目標"][game.help]])
		return keys + [[KEY_R, "觀測簿"], [KEY_ESCAPE, "暫停"]]
	if game.chapter == game.Chapter.ISLAND and game.phase == game.Phase.WATCH and game.book.sharing():
		return [[KEY_H, "收回目鏡"], [KEY_R, "觀測簿"], [KEY_ESCAPE, "暫停"]]
	var keys := super.buttons()
	if game.chapter == game.Chapter.DOME:
		keys.insert(-1, [KEY_T, "夜航與復光"])
	if game.chapter == game.Chapter.ISLAND and game.phase == game.Phase.WATCH:
		var run = game.book
		if run.clock >= run.END:
			keys = [[KEY_ESCAPE, "暫停"]]
		elif run.stowed():
			keys = [[KEY_TAB, "切換視角"], [KEY_ESCAPE, "暫停"]]
			if run.clock < run.END - run.CONTACT_LEAD:
				keys.push_front([KEY_ENTER, "到最後八秒"])
		if run.at_contact() and not run.sim.is_exposing():
			keys = keys.filter(func(entry): return entry[0] != KEY_TAB)
		if run.can_offer():
			keys.insert(-1, [KEY_H, "讓鏡六秒"])
		if run.at_contact() and run.contact < 0 and not run.sim.is_exposing():
			keys.push_front([KEY_ENTER, "按下懷錶"])
	if game.chapter not in [game.Chapter.DOME, game.Chapter.CODA]:
		keys.insert(-1, [KEY_R, "觀測簿"])
	return keys


func hit(point: Vector2) -> Key:
	if game.chapter == game.Chapter.DOME and not (game.paused or game.dialog):
		var zoom := minf(size.x / 1600.0, size.y / 900.0)
		var at := (point - (size - FULL.size * zoom) * 0.5) / zoom
		if Rect2(817, 770, 630, 57).has_point(at):
			return KEY_G
		if Rect2(90, 770, 650, 57).has_point(at):
			return KEY_T
	if game.chapter == game.Chapter.ISLAND and game.phase == game.Phase.WATCH and not (game.paused or game.dialog or game.journal or game.activity):
		var zoom := minf(size.x / 1600.0, size.y / 900.0)
		var at := (point - (size - FULL.size * zoom) * 0.5) / zoom
		var run = game.book
		if run.sharing():
			# A stray click must not take the eyepiece back; the bottom button and keys do that.
			if at.y < 835:
				return KEY_NONE
		elif not run.sim.is_exposing() and at.y < 835:
			# Never translate a click on the watch into an accidental exposure.
			if run.clock >= run.END - run.CONTACT_LEAD:
				if run.can_offer() and Rect2(47, 80, 345, 46).has_point(at):
					return KEY_H
				if run.clock < run.END and not run.stowed() and Rect2(47, 32, 345, 48).has_point(at):
					return KEY_SPACE
				return KEY_ENTER if run.at_contact() and run.contact < 0 else KEY_NONE
			if run.can_offer() and Rect2(48, 628, 359, 87).has_point(at):
				return KEY_H
	if game.activity or game.journal or game.dialog or game.paused:
		var zoom := minf(size.x / 1600.0, size.y / 900.0)
		point = (point - (size - FULL.size * zoom) * 0.5) / zoom
		var keys := buttons()
		for i in keys.size():
			if button_frame(i, keys.size()).has_point(point):
				return keys[i][0]
		return KEY_NONE
	return super.hit(point)


func _actions() -> void:
	if not (game.paused or game.activity or game.journal or game.dialog):
		super._actions()
		return
	var keys := buttons()
	for i in keys.size():
		var frame := button_frame(i, keys.size())
		var at := frame.get_center()
		var key: Key = keys[i][0]
		var focus: bool = (game.mouse and game.hovered == key) or game.held.has(key)
		draw_rect(frame, GOLD if focus else Color("152534"))
		draw_line(frame.position, frame.position + Vector2(frame.size.x, 0), Color(GOLD, 0.48))
		var cap: String = (CONTROLLER if game.pad else KEYS).get(key, "")
		if not game.pad and not game.journal and not game.paused and game.vertical_choices() and key in [KEY_LEFT, KEY_RIGHT]:
			cap = "↑" if key == KEY_LEFT else "↓"
		var copy: String = cap + "  " + keys[i][1]
		var px := 22
		while px > 15 and TYPE.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > frame.size.x - 12:
			px -= 1
		_center(at.x, at.y + 8, copy, px, INK if focus else CREAM)


func _dome() -> void:
	super._dome()
	if not game.saved.is_empty():
		draw_rect(Rect2(84, 711, 900, 64), Color("080f18"))
		_text(122, 750, "R　繼續上次觀測　·　" + game.ACTS[game.saved.act] + "　／　" + game.saved.label, 24, COOL)
	_text(846, 803, ("↓" if game.pad else "G") + "　山雨之後　·　第三人稱登島", 23, GOLD)
	_text(122, 803, "T　短篇　·　夜航與復光　　　不改動遠征存檔", 23, COOL)
	_text(90, 610, "五幕遠征　·　進度自動寫入觀測簿", 22, GOLD)


func _chapter(x: float, y: float, heading: String, title: String) -> void:
	if game.chapter == game.Chapter.VOYAGE:
		heading = "II     /     23  APRIL      ·      AT SEA"
	super._chapter(x, y, heading, title)


func _camp() -> void:
	super._camp()
	var cargo := "備用發條　·　擋風一次" if game.facts.get("cargo") == "spring" else "遮光罩　·　減少霧光"
	_text(86, 692, cargo, 23, COOL)
	_text(86, 740, "全食時，按 H 讓基特看六秒。這六秒不能拍攝。", 22, CREAM)


func _watch(run) -> void:
	var still := GameSettings.reduced_motion
	if run.sharing():
		Eclipse.optics(self, run, game.lens.fov, still)
		Eclipse.exchange(self, run, game.facts.get("beacon", false), game.pad, still)
		return
	if run.clock >= run.END - run.CONTACT_LEAD and not run.sim.is_exposing():
		Eclipse.contact_scene(self, run, game, still)
		return
	if not game.overview:
		Eclipse.optics(self, run, game.lens.fov, still)
	Eclipse.instruments(self, run, game)


func _london() -> void:
	super._london()
	if game.question and game.facts.has("hearing"):
		draw_rect(Rect2(65, 648, 735, 78), Color(NIGHT, 0.88))
		var last: String = "乙鏡的焦面偏離底片，校準星距也跟著改變。" if game.facts.hearing == "optics" else "史料標的是或然誤差。你的手簿另用模擬標準差。"
		_text(87, 697, "留下的圖　·　" + last, 23, GOLD)


func _coda() -> void:
	super._coda()
	var d: Dictionary = game.facts
	draw_rect(Rect2(60, 143, 618, 503), Color("00000094"))
	draw_texture_rect(PAPER, Rect2(51, 134, 618, 503), false, Color("f6e4c4"))
	draw_rect(Rect2(66, 149, 588, 473), Color(INK, 0.58), false, 1)
	_text(100, 210, "C A M B R I D G E   /   1 9 1 9", 18, INK, LATIN)
	_text(98, 280, "兩種筆跡", 39, INK)
	var new_line: String = FOLIO.REVISION[d.revision] + "。"
	_text(101, 353, "一月　　　" + FOLIO.FORECAST[d.forecast], 25, INK)
	_text(101, 411, "十一月　　" + new_line, 25, Color("803722"))
	draw_line(Vector2(101, 452), Vector2(612, 452), Color(INK, 0.48))
	_text(101, 515, "「灰雀」　週期 %d 分鐘" % d.variables_minutes, 24, INK)
	_text(101, 567, "基特與你共同署名。" if d.variables_promise == "credit" else "原簿已還給基特。", 24, INK)
	if d.get("glimpse", "none") in Eclipse.TURN_LABEL:
		_text(101, 606, Eclipse.TURN_LABEL[d.glimpse] + "。", 21, Color("803722"))
	var total := int(game.times.reduce(func(a, b): return a + b, 0.0))
	_text(88, 714, "遠征用時　%d 分 %02d 秒" % [total / 60, total % 60], 25, GOLD)
