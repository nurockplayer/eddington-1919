extends "res://v3/cloudbreak/instruments.gd"

const TRACE := [Vector2(-157, -40), Vector2(2, 136), Vector2(141, -118)]
const DEFENCE := ["沒有第二張讀數，還不能核對。", "誤差或星位仍有疑點。", "兩張以上相符，只容得下一種預測。"]


func _draw() -> void:
	var zoom := minf(size.x / 1600.0, size.y / 900.0)
	draw_set_transform((size - FULL.size * zoom) * 0.5, 0.0, Vector2.ONE * zoom)
	match game.chapter:
		game.Chapter.DOME:
			_dome()
		game.Chapter.TRACE:
			_tracings()
		game.Chapter.VOYAGE:
			_voyage()
		game.Chapter.ISLAND:
			match game.phase:
				game.Phase.CAMP:
					_camp()
				game.Phase.DRIVE:
					_drive(game.book)
				game.Phase.WATCH:
					_watch(game.book)
				game.Phase.TRAY:
					_tray(game.book.sim.plates[game.index])
				game.Phase.DESK:
					_desk(game.book.sim.plates[game.index])
				game.Phase.LOUPE:
					_loupe(game.book.sim)
				game.Phase.WIRE:
					_wire(game.book.sim)
		game.Chapter.HALL:
			_london()
		game.Chapter.CODA:
			_coda()
	if game.message_left > 0:
		draw_rect(Rect2(220, 695, 1160, 60), Color(NIGHT, 0.94))
		_center(800, 735, game.message, 25, CREAM)
	if game.fading > 0 and not GameSettings.reduced_motion:
		draw_rect(Rect2(-3000,-3000,7600,6900), Color(NIGHT, clampf(game.fading * 1.65, 0, 1)))
	if game.paused:
		draw_rect(Rect2(-3000,-3000,7600,6900), Color(NIGHT, 0.93))
		_center(800, 324, "觀測暫停", 61)
		_center(800, 430, "Esc　繼續　　　　T　離開遊戲", 29, GOLD)
		_center(800, 520, "H　目鏡疊影輔助　　" + ("開" if game.assisted else "關"), 26, COOL)
		_center(800, 627, "抵達營地、暗房與比較儀時會自動存檔。", 22)


	if game.mouse:
		_actions()


func buttons() -> Array:
	var options := []
	var pair := [[KEY_LEFT, "←"], [KEY_RIGHT, "→"]]
	if game.paused:
		return [[KEY_ESCAPE, "繼續"], [KEY_H, "疊影輔助"], [KEY_T, "離開"]]
	match game.chapter:
		game.Chapter.DOME:
			options = [[KEY_ENTER, "翻開觀測簿"]]
			if not game.saved.is_empty():
				options.append([KEY_R, "繼續上次觀測"])
		game.Chapter.TRACE:
			options = pair + [[KEY_SPACE, "按住換圖"], [KEY_ENTER, "畫上問號"]]
		game.Chapter.VOYAGE:
			options = pair + [[KEY_ENTER, "定下計畫"]]
		game.Chapter.ISLAND:
			match game.phase:
				game.Phase.CAMP:
					options = pair + [[KEY_SPACE, "更改分工"], [KEY_ENTER, "裝片"]]
				game.Phase.DRIVE:
					options = pair + [[KEY_ENTER, "開始觀測"]]
				game.Phase.WATCH:
					if game.book.sim.plates.size() == 4:
						options = [[KEY_ENTER, "等到復光"], [KEY_TAB, "切換視角"]]
					else:
						var shutter := "收片" if game.book.sim.is_exposing() else "開擋板"
						options = pair + [[KEY_SPACE, shutter], [KEY_T, "換目標"], [KEY_TAB, "切換視角"], [KEY_SHIFT, "快轉厚雲"]]
				game.Phase.TRAY:
					options = pair + [[KEY_SPACE, "請基特幫忙"]] if game.bath < 1 else [[KEY_ENTER, "收起底片"]]
				game.Phase.DESK:
					options = pair + [[KEY_ENTER, "量測"], [KEY_T, "擬電報"]]
				game.Phase.LOUPE:
					options = pair + [[KEY_SPACE, "按住換片"], [KEY_H, "疊影"], [KEY_ENTER, "記錄"], [KEY_TAB, "退回"]]
				game.Phase.WIRE:
					options = pair + [[KEY_ENTER, "拍發電報"]]
					if is_instance_valid(game.room):
						options.append([KEY_TAB, "回比較儀"])
		game.Chapter.HALL:
			options = pair + [[KEY_ENTER, "回答" if game.question else "聽取提問"]]
			if game.question:
				options.append([KEY_TAB, "看原片"])
		game.Chapter.CODA:
			options = [[KEY_R, "同一片天"], [KEY_N, "新天候"], [KEY_ENTER, "回劍橋"]]
	return options + [[KEY_ESCAPE, "暫停"]]


func button_frame(i: int, count: int) -> Rect2:
	var width := minf(295.0, 1470.0 / count)
	return Rect2(804 + (i - count * 0.5) * width, 841, width - 8, 49)


func hit(point: Vector2) -> Key:
	var zoom := minf(size.x / 1600.0, size.y / 900.0)
	point = (point - (size - FULL.size * zoom) * 0.5) / zoom
	var actions := buttons()
	for i in actions.size():
		if button_frame(i, actions.size()).has_point(point):
			return actions[i][0]
	if not game.paused and point.y < 775:
		if game.chapter == game.Chapter.DOME:
			return KEY_R if not game.saved.is_empty() and point.y > 708 else KEY_ENTER
		if game.chapter == game.Chapter.TRACE and point.distance_to(Vector2(424, 397)) < 320:
			return KEY_SPACE
		if game.chapter == game.Chapter.ISLAND and game.phase in [game.Phase.LOUPE, game.Phase.WATCH]:
			return KEY_SPACE
	return KEY_NONE


func _actions() -> void:
	draw_rect(Rect2(0, 835, 1600, 65), NIGHT)
	var actions := buttons()
	for i in actions.size():
		var box := button_frame(i, actions.size())
		var active: bool = actions[i][0] == game.hovered
		draw_rect(box, GOLD if active else Color("25303a"))
		_center(box.get_center().x, 874, actions[i][1], 24, INK if active else CREAM)


func _text(x: float, y: float, s: String, px := 24, tint := CREAM, font: Font = TYPE) -> void:
	if game.pad and font == TYPE:
		s = s.replace("Enter", "A").replace("空白鍵", "X").replace("Tab", "B").replace("Shift", "LB").replace("Esc", "Start")
		s = s.replace("T　", "Y　").replace(" H ", " RB ").replace("H　", "RB　").replace("按 T ", "按 Y ")
		s = s.replace("R　", "↑　").replace("N　", "↓　")
	super._text(x, y, s, px, tint, font)


func _chapter(x: float, y: float, heading: String, title: String) -> void:
	_text(x, y, heading, 19, GOLD, LATIN)
	draw_line(Vector2(x, y + 26), Vector2(x + 428, y + 26), Color(GOLD, 0.67), 1.2)
	_text(x - 3, y + 105, title, 50)


func _footer(action: String, hint: String) -> void:
	draw_rect(Rect2(-2200, 774, 6000, 2000), Color("080e17ed"))
	draw_line(Vector2(54, 774), Vector2(1546, 774), Color(GOLD, 0.55), 1.0)
	_center(800, 822, action, 28)
	_center(800, 865, hint, 22, GOLD)


func _dome() -> void:
	_shade(true)
	_text(88, 104, "C A M B R I D G E      /      I .  1 9 1 9", 19, GOLD, LATIN)
	draw_line(Vector2(90, 140), Vector2(590, 140), Color(GOLD, 0.65), 1.0)
	var c := Vector2(197, 264)
	for i in 3:
		draw_arc(c, 50 + i * 16, 0, TAU, 150, Color(GOLD, 0.24 + i * 0.14), 1.0, true)
	for i in 72:
		var ray := Vector2.from_angle(i * TAU / 72.0)
		draw_line(c + ray * 82, c + ray * (95 if i % 6 == 0 else 86), GOLD, 1.4, true)
	draw_circle(c, 45, GOLD, true, -1, true)
	var tilt: float = 0.0 if GameSettings.reduced_motion else 3.0 * sin(game.age * 0.46)
	draw_circle(c + Vector2(9.0 + tilt, -4), 46, NIGHT, true, -1, true)
	_spark(c + Vector2(-39, 15), 9.0, CREAM)
	_text(334, 249, "E D D I N G T O N", 25, CREAM, LATIN)
	_text(334, 300, "1 9 1 9", 28, GOLD, LATIN)
	_text(78, 476, "愛丁頓觀測隊", 92)
	_text(93, 559, "一顆星，怎麼會在白天挪了位置？", 32)
	draw_line(Vector2(96, 650), Vector2(96, 701), GOLD, 4)
	_text(122, 687, "Enter　翻開基特的觀測簿", 30)
	if not game.saved.is_empty():
		var where := "比較儀" if game.saved.desk else ("暗房" if not game.saved.plates.is_empty() else "營地")
		_text(122, 749, "R　繼續上次的觀測　·　" + where, 25, COOL)
	_text(94, 845, "Esc　暫停與輔助　　　歷史情境遊戲　·　角色、天候與讀數含虛構", 20, GOLD)


func _spark(c: Vector2, r: float, tint: Color) -> void:
	for i in range(5, 0, -1):
		draw_circle(c, r * i * 0.75, Color(tint, tint.a * 0.028), true, -1, true)
	for d in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(c - d * r * 2, c + d * r * 2, Color(tint, tint.a * 0.7), 1.25, true)
	draw_circle(c, r * 0.58, tint, true, -1, true)


func _tracings() -> void:
	_shade(false)
	var center := Vector2(424, 397)
	draw_circle(center + Vector2(6, 15), 328, Color(0, 0, 0, 0.64), true, -1, true)
	for ring in [[325, "251911"], [321, "976437"], [318, "402918"], [311, "bb925c"],
			[307, "271f1c"], [300, "080f1d"]]:
		draw_circle(center, ring[0], Color(ring[1]), true, -1, true)
	for i in range(55, 297, 55):
		draw_arc(center, i, 0, TAU, 160, Color(COOL, 0.14), 1.0, true)
	for i in 24:
		var ray := Vector2.from_angle(i * TAU / 24)
		draw_line(center + ray * 35, center + ray * 298, Color(COOL, 0.10), 1.0)
	for i in 130:
		var v := Vector2.from_angle(i * 43.72) * sqrt(fposmod(i * 0.3397, 1.0)) * 292
		draw_circle(center + v, 0.75 + 0.76 * sin(i * 0.8101), Color(CREAM, 0.54), true, -1, true)
	for i in 3:
		var mark: Vector2 = TRACE[i]
		var pos := center + mark
		var jump := 16.0 if game.blink and i == game.target else 0.0
		_spark(pos + mark.normalized() * jump, 7, CREAM)
		draw_arc(pos, 32, 0, TAU, 64, GOLD if game.traced == i else Color(CREAM, 0.29), 2.1, true)
		_center(pos.x, pos.y + 62, ["A", "B", "C"][i], 21, GOLD if game.traced == i else CREAM, LATIN)
	_center(424, 146, "描圖 II" if game.blink else "描圖 I", 21, GOLD)
	_chapter(846, 149, "I     /     THE OBSERVATORY", "一個問號")
	_text(849, 347, "基特把兩張練習用的星圖疊在燈上。", 27)
	_text(849, 406, "「你看，只有一顆星在跳。」", 30, COOL)
	_text(849, 498, "艾許比探過身來。", 25, GOLD)
	_text(849, 555, "「如果太陽能折彎星光，五月那天，", 27)
	_text(849, 603, "　我們也許能在白晝看見同樣的事。」", 27)
	_footer("按住空白鍵看第二張，放開看第一張", "← / →　選星　　　　Enter　在會跳的星旁畫一個問號")


func _voyage() -> void:
	_shade(false)
	_chapter(949, 94, "II     /     9  MARCH      ·      AT SEA", "一把分規")
	_text(949, 273, "「雲要是只開幾秒，先拍哪一組？」", 26)
	_text(949, 320, "基特把四只片匣推到你面前。", 25, GOLD)
	for i in 2:
		var y := 431 + i * 139
		var active: bool = game.near_star == bool(i)
		if active:
			draw_line(Vector2(947, y - 36), Vector2(947, y + 61), GOLD, 4)
		_text(971, y, ["外圈　·　亮星", "內圈　·　暗星"][i], 34, COOL if active else CREAM)
		_text(971, y + 51, ["五顆星就能量，適合短暫的雲隙。", "需七顆星，位移更明顯，誤差較小。"][i], 24, GOLD)
	_footer("← / →　移動分規　　　　Enter　定下拍攝順序", "全食時仍可改選。要有兩張能相互核對的底片，才有機會分辨預測。")


func _camp() -> void:
	_shade(true)
	_chapter(83, 100, "III     /     PRÍNCIPE      ·      29  MAY", ["雨棚下", "海上來風", "追蹤鏡旁"][game.station])
	var notes := [
		["雨水順著帆布滴進量杯。", "「我只有兩隻手，」基特說。", "「替你看雲，還是幫你壓住機座？」"],
		["迎風處的雲底透出一線淡藍。", "雲隙不一定留到最後。", "追蹤一偏，光再好也會拖出長尾。"],
		["四張玻璃，五分零兩秒。", "至少要拍到兩張，分別核對。", "開擋板，等淨光錶進入金線，再收片。"]]
	for i in 3:
		_text(86, 300 + i * 53, notes[game.station][i], 28)
	for i in 3:
		draw_circle(Vector2(99 + i * 31, 488), 5, GOLD if game.station == i else Color(CREAM, 0.34))
	_text(86, 584, "基特　／　" + ("穩住機座" if game.shield else "瞭望雲層"), 32, COOL)
	_text(86, 638, "擋住第一次陣風。" if game.shield else "提前告訴你接下來幾秒的雲勢。", 25, GOLD)
	_footer("← / →　環顧營地　　　　空白鍵　分工　　　　Enter　裝片", "拍攝計畫　·　" + ("內圈暗星" if game.book.deep else "外圈亮星") + "　　　四次機會")


func _drive(run) -> void:
	_shade(false)
	_chapter(946, 114, "III     /     ROÇA SUNDY", "校準追蹤鏡")
	_text(945, 299, "「水滴會帶偏齒輪，聽見滑動就回頭看。」", 25)
	_text(945, 349, "把指針調到正中，再等最後一道光。", 26)
	_scale_bar(1185, 474, run.sim.drive_error)
	_center(1185, 551, "走速穩定" if run.aligned() else ("偏快" if run.sim.drive_error > 0 else "偏慢"),
		30, COOL if run.aligned() else RED)
	_footer("←　減速　　　　加速　→　　　　Enter　進入觀測", "全食持續 302 秒。雲薄時按空白鍵開啟擋板，再按一次收片。")


func _watch(run) -> void:
	var t: float = run.clock
	var sim = run.sim
	if t < 3.6 or t >= run.END:
		if t < -3:
			_center(800, 795, "全食倒數　%02d" % ceili(-t), 28, GOLD)
		elif t >= run.END:
			_center(800, 798, "光回來了。", 32)
		return
	var c := Vector2(800, 450)
	if not game.overview:
		for i in 72:
			var v := Vector2.from_angle(i * TAU / 72)
			draw_line(c + v * 324, c + v * (310 if i % 6 == 0 else 319), Color(GOLD, 0.45), 1, true)
		draw_arc(c, 325, 0, TAU, 180, Color(GOLD, 0.24), 1, true)
		for i in sim.STAR_COUNT:
			var pos: Vector2 = c + sim.star_offsets[i] * 900.0 * 0.262944 / game.lens.fov
			pos.x += 900.0 * sim.drive_error * 0.002 / deg_to_rad(game.lens.fov)
			var brightness := smoothstep(0.18 + i * 0.049, 0.55 + i * 0.038, 1.0 - run.cover(t))
			_spark(pos, 4.3 - i * 0.17, Color(CREAM, brightness))
			if i == (6 if run.deep else 4):
				draw_arc(pos, 17, 0, TAU, 40, Color(COOL, 0.52), 1.2, true)
	draw_rect(Rect2(0, 0, 1600, 105), Color(NIGHT, 0.8))
	var remain := ceili(run.END - t)
	_text(53, 41, "全食剩餘", 20, GOLD)
	_text(52, 84, "%02d:%02d" % [remain / 60, remain % 60], 36, RED if remain < 15 else CREAM, MONO)
	_center(800, 37, "追蹤穩定" if run.aligned() else "走速偏移　← / →", 22, COOL if run.aligned() else RED)
	_scale_bar(800, 83, sim.drive_error)
	_text(1285, 41, "內圈　·　暗星" if run.deep else "外圈　·　亮星", 21, GOLD)
	for i in 4:
		var box := Rect2(1285 + i * 50, 58, 38, 26)
		draw_rect(box, GOLD if i >= sim.plates.size() else Color("56534e"), false, 1.8)
		if i == sim.plates.size() and sim.is_exposing():
			draw_rect(box.grow(-4), RED)
	if sim.plates.size() == 4:
		_footer("四張都已封存　　　Enter　等到復光", "Tab　切換營地與目鏡")
		return
	var cover: float = run.cover(t)
	var weather := "厚雲" if cover > 0.72 else ("薄雲" if cover > 0.38 else "雲隙")
	if game.lookout:
		var next: float = run.cover(minf(t + 4, run.END - 0.01))
		if absf(next - cover) > 0.08:
			weather += "　·　" + ("就要散開" if next < cover else "正在合攏")
	var action := "空白鍵　開擋板"
	if sim.is_exposing():
		var amount: float = sim._open.clear
		var goal: float = game.goal()
		action = "淨光 %.1f 秒　　空白鍵　收片" % amount
		draw_rect(Rect2(542, 705, 516, 54), Color(NIGHT, 0.86))
		draw_rect(Rect2(560, 729, 480, 6), Color("564638"))
		draw_rect(Rect2(560 + goal * 40, 725, (10.0 - goal) * 40, 14), GOLD)
		var ptr := Vector2(560 + minf(amount, 12) * 40, 733)
		draw_line(ptr - Vector2(0, 15), ptr + Vector2(0, 12), CREAM, 4)
	elif run.loaded_at > t:
		action = "換片中　%.1f 秒" % (run.loaded_at - t)
	elif game.speed > 1:
		action += "　　　等雲 ×%d" % roundi(game.speed)
	_footer(weather + "　　　" + action, "淨光 %.1f 至 10 秒　　← / →  追蹤　　T　換目標　　Shift　快轉厚雲　　Tab　切換視角" % game.goal())


func _tray(p: Dictionary) -> void:
	_text(61, 66, "IV   /   29 MAY", 19, GOLD, LATIN)
	_text(57, 126, "第 %d 張" % p.number, 38)
	for i in 2:
		var x := 393 + i * 462
		var level: float = game.tray.wet[i]
		draw_rect(Rect2(x - 9, 708, 372, 36), Color(NIGHT, 0.83))
		draw_rect(Rect2(x, 724, 354, 4), Color("6e4a36"))
		draw_rect(Rect2(x, 724, 354 * level, 4), COOL if level == 1 else GOLD)
	if game.bath < 1:
		_footer("按住 ← 或 →，讓顯影液流過玻璃兩側", "兩道金線都滿了才能收片。也可以按住空白鍵，請基特幫忙搖盤。")
	else:
		_footer("第 %d 張　　曝光 %.1f 秒　　辨出 %d 顆星　　Enter　%s" % [p.number, p.duration, p.stars,
			"下一張" if game.index + 1 < game.negatives.size() else "帶回劍橋"], game.book.diagnosis(p))


func _desk(p: Dictionary) -> void:
	_shade(false)
	_text(987, 89, "CAMBRIDGE      /      AUGUST", 19, GOLD, LATIN)
	_text(984, 154, "第 %d 張　·　%s　·　%d 星" % [p.number, "內圈" if p.deep else "外圈", p.stars], 35)
	var frame := Rect2(1001, 191, 400, 400)
	draw_rect(frame.grow(12), NIGHT)
	draw_rect(frame.grow(14), GOLD, false, 1)
	draw_texture_rect(game.negatives[game.index], frame, false)
	if p.usable:
		for i in 2:
			var star: int = game.book.star(p, i)
			var at: Vector2 = frame.get_center() + game.book.sim.star_offsets[star] * Plate.SUN_PX * frame.size.x / Plate.SIZE
			draw_arc(at, 15, 0, TAU, 52, Color("7d281a"), 2, true)
			_text(at.x - 34 if i else at.x + 17, at.y + 7, "AB"[i], 16, INK, LATIN)
	var status := "已量　%.2f″　± %.2f″" % [game.book.sim.reading_value(p), game.book.sim.measured_sigma(p)] if p.read else (
		"紅圈裡的兩顆星可以核對。" if p.usable else "留存，無法比對。")
	_text(987, 652, status, 26, COOL if p.usable else RED)
	_footer("← / →　換片　　　Enter　量測　　　T　擬電報　　　　已量 %d 張" % game.book.sim.combined().n,
		game.book.diagnosis(p))


func _field(c: Vector2, origin: Vector2, texture: Texture2D, tint: Color) -> void:
	var rim := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 128:
		var ray := Vector2.from_angle(TAU * i / 128.0)
		rim.append(c + ray * 267.0)
		uv.append((origin - game.crop_at + ray * 9.0) / 44.0)
	draw_colored_polygon(rim, tint, uv, texture)


func _loupe(sim) -> void:
	draw_rect(FULL, Color("080c1174"))
	_shade(false)
	var c := Vector2(451, 410)
	for ring in [[321, "141110"], [316, "78583a"], [313, "cc9957"], [309, "472f23"],
			[297, "261c16"], [285, "aa824f"], [282, "090b0e"]]:
		draw_circle(c, ring[0], Color(ring[1]), true, -1, true)
	var p: Dictionary = sim.plates[game.index]
	var star: int = game.book.star(p, game.pass_index)
	var offset: Vector2 = sim.star_offsets[star]
	# The field is deliberately off-centre on both slides. A stationary reticle
	# alone cannot tell the player where the reference star has to land.
	var origin := Vector2.ONE * (Plate.SIZE / 2.0 + 0.5) + offset * Plate.SUN_PX
	origin += Vector2.from_angle(2.4 * p.index + 1.5 * star) * 1.72
	if game.blink:
		_field(c, origin, game.loupe_pair[1], Color("dcefff"))
	else:
		_field(c, origin + offset.normalized() * game.dial, game.loupe_pair[0], Color.WHITE)
		if game.assisted:
			_field(c, origin, game.loupe_pair[1], Color(0.62, 0.86, 1.0, 0.49))
	for i in range(-6, 7):
		var v := offset.normalized().orthogonal() * 30.0 * i
		var rim := sqrt(265 * 265 - v.length_squared())
		for sign_x in [-1, 1]:
			var pos: Vector2 = c + v + offset.normalized() * rim * sign_x
			draw_line(pos, pos - offset.normalized() * (26 if i == 0 else 13) * sign_x, INK, 2, true)
	for d in [-1, 1]:
		var cut: Vector2 = offset.normalized().orthogonal() * d * 9
		draw_line(c + cut - offset.normalized() * 253, c + cut + offset.normalized() * 253,
			Color(0.20, 0.11, 0.04, 0.3), 1, true)
	_center(452, 59, "牛津　·　參考片" if game.blink else "普林西比　·　第 %d 張" % p.number, 28, COOL)
	_chapter(848, 133, "MICROMETER      /      %s  ·  2" % (game.pass_index + 1), "讓星點停止跳動")
	_text(850, 327, "按住空白鍵看牛津，鬆開看日食底片。", 26)
	_text(850, 375, "調整到星心不再跳動，保留你看到的位置。", 26)
	_text(850, 478, "星 %s　　%+.2f 格" % ["AB"[game.pass_index], game.dial], 36, GOLD)
	for i in range(-25, 26):
		var x := 1140.0 + (i - fposmod(game.dial * 10, 1.0)) * 11.0
		draw_line(Vector2(x, 573), Vector2(x, 538 if (floori(game.dial * 10) + i) % 5 == 0 else 555), CREAM, 2)
	draw_line(Vector2(1140, 525), Vector2(1140, 589), RED, 3)
	_text(850, 650, "H　疊影輔助　" + ("開" if game.assisted else "關"), 23, COOL)
	_footer("← / →　轉動　　　Shift　細調　　　Enter　記錄　　　Tab　退回", "兩片的明暗、星形可能不同。比較星心的位置，無需把它移到目鏡正中。")


func _wire(sim) -> void:
	var result: Dictionary = sim.combined()
	draw_texture_rect(OAK, FULL, false, Color("684a37"))
	draw_rect(Rect2(164, 76, 1300, 663), Color(0,0,0,0.54))
	draw_texture_rect(PAPER, Rect2(151, 59, 1300, 663), false, Color("f4dfb7"))
	_center(800, 125, "E C L I P S E    E X P E D I T I O N     •     1 9 1 9", 19, INK, LATIN)
	draw_line(Vector2(236, 153), Vector2(1364, 153), INK, 1.5)
	_center(800, 222, "致倫敦　·　觀測摘要", 43, INK)
	var reading := "沒有可報告的讀數"
	if result.n:
		reading = "%d 張讀數　　日緣偏折  %.2f″  ±  %.2f″" % [result.n, result.value, result.sigma]
	_center(800, 284, reading, 32, Color("722713"))
	var scale := Rect2(300, 353, 1000, 14)
	draw_rect(scale, Color("60483263"))
	if result.n:
		var low := clampf(result.value - result.sigma * 2.0, 0, 2.8)
		var high := clampf(result.value + result.sigma * 2.0, 0, 2.8)
		draw_rect(Rect2(300 + low * 357, 353, (high - low) * 357, 14), Color("286358"))
	for i in 2:
		var x := 300.0 + (0.87 if i == 0 else 1.75) * 357
		draw_line(Vector2(x, 337), Vector2(x, 378), Color("7c2115"), 3)
		_center(x, 407, ["半偏折　0.87″", "完整偏折　1.75″"][i], 22, INK)
	for i in game.REPORTS.size():
		var y: int = 477 + i * 62
		if i == game.claim:
			draw_rect(Rect2(367, y - 36, 866, 52), Color("483321"))
		_center(800, y, game.REPORTS[i], 27, CREAM if i == game.claim else INK)
	var hint := "至少核對兩張，且綠色的兩倍誤差區間只涵蓋一種預測，才寫「較支持」。"
	if sim.included_usable().any(game.book.inconsistent):
		hint = "同一張上的兩顆星不相符。回比較儀重測，或暫緩判斷。"
	elif result.n >= 2 and game.book.verdict() == "ambiguous" and sim.evidence_class() != "ambiguous":
		hint = "各片差異太大。即使平均值很漂亮，也別抹去這個疑點。"
	_center(800, 675, hint, 23, INK)
	_footer("← / →　措辭　　　Enter　拍發電報" + ("　　　Tab　回比較儀" if is_instance_valid(game.room) else ""),
		"艾許比　「要是有人問，你能把原片拿給他看嗎？」")


func _london() -> void:
	if not game.question:
		_text(63, 76, "V    /    LONDON      ·      6  NOVEMBER", 20, GOLD, LATIN)
		var label := "這一次，幕布上沒有影像。"
		if not game.negatives.is_empty():
			label = "第 %d 張　·　%s　　　← / →　換幻燈片" % [game.index + 1,
				"已量測" if game.book.sim.plates[game.index].read else "未列入讀數"]
		_footer(label, "Enter　聽取席間的提問")
		return
	_shade(false)
	_chapter(885, 126, "BURLINGTON HOUSE", "席間有人站了起來")
	_text(891, 315, "「你為什麼這樣寫？」", 34, COOL)
	_text(891, 384, "電報　·　" + game.REPORTS[game.claim], 24, GOLD)
	for i in 3:
		var y := 484 + i * 76
		if i == game.answer:
			draw_line(Vector2(878, y - 31), Vector2(878, y + 10), GOLD, 4)
		_text(900, y, DEFENCE[i], 27, GOLD if game.answer == i else CREAM)
	_footer("← / →　回答　　　Enter　把觀測簿交給主席　　　Tab　再看一眼", "你可以為資料留下問號。")


func _coda() -> void:
	_shade(false)
	draw_rect(Rect2(755, 0, 845, 774), Color(NIGHT, 0.79))
	var result: Dictionary = game.book.sim.combined()
	var agreed: bool = game.accepted and game.reply == game.reason()
	_chapter(838, 86, "THE LAST PAGE      /      NOVEMBER", "問號旁的日期" if agreed else "一封追問的信")
	var line := "你帶回 %d 張底片，量了 %d 張。" % [game.negatives.size(), result.n]
	_text(843, 268, line, 29, COOL)
	if result.n:
		_text(843, 321, "你的讀數　%.2f″ ± %.2f″　（模擬標準差）" % [result.value, result.sigma], 24, GOLD)
	else:
		_text(843, 321, "雲遮住了答案。空白也是觀測紀錄。", 25, GOLD)
	_text(843, 398, "艾許比　「%s」" % DEFENCE[game.reason()], 25)
	_text(843, 452, "基特在那個問號旁寫下了今天的日期。" if agreed else "「電報和答辯沒有對上。再讓我看一遍原片。」", 25)
	draw_line(Vector2(842, 515), Vector2(1508, 515), Color(GOLD, 0.49), 1)
	_text(843, 571, "史實　·　1919 年的兩支隊伍", 24, GOLD)
	_text(843, 621, "普林西比拍了十六張，兩張用於關鍵分析。", 24)
	_text(843, 663, "普林西比　1.61″ ± 0.30″　　索布拉爾四吋鏡　1.98″ ± 0.12″", 21)
	_text(843, 708, "史料列的是或然誤差，與本局的模擬標準差不同。", 21, GOLD)
	_footer("R　重試同一片天　　　N　換天候　　　Enter　回劍橋", "基特、艾許比與對話為虛構。四張底片為助手的模擬份額。　　Esc　離開選單")
