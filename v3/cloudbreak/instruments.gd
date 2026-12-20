extends Control
## The optical field and brass scales use a 1600 × 900 drafting surface.

const TYPE := preload("res://assets/fonts/LXGWWenKaiTC-Bold.ttf")
const LATIN := preload("res://assets/fonts/LibreBaskerville-Regular.ttf")
const MONO := preload("res://assets/fonts/DejaVuSansMono.ttf")
const TRAY := preload("res://assets/art/stages/darkroom_tray.jpg")
const OAK := preload("res://slice3d/assets/wood/wood_table_large_diff_2k.jpg")
const PAPER := preload("res://slice3d/assets/ledger/paper001_color.jpg")
const Plate := preload("res://scripts/plate_render.gd")
const CREAM := Color("f4e6c8")
const GOLD := Color("e0b877")
const COOL := Color("aad9d6")
const RED := Color("ffab87")
const INK := Color("322419")
const NIGHT := Color("080e17")
const FULL := Rect2(0, 0, 1600, 900)
@onready var game = get_node("../..")


func _draw() -> void:
	var zoom := minf(size.x / 1600.0, size.y / 900.0)
	draw_set_transform((size - FULL.size * zoom) * 0.5, 0.0, Vector2.ONE * zoom)
	var run = game.night
	match game.phase:
		game.Phase.CAMP:
			_camp()
		game.Phase.DRIVE:
			_drive(run)
		game.Phase.WATCH:
			_watch(run)
		game.Phase.TRAY:
			_tray(run.sim.plates[game.index])
		game.Phase.DESK:
			_desk(run.sim.plates[game.index])
		game.Phase.LOUPE:
			_loupe(run.sim)
		game.Phase.WIRE, game.Phase.END:
			_wire(run.sim)
	if game.message_left > 0.0:
		draw_rect(Rect2(300, 695, 1000, 60), Color(NIGHT, 0.94))
		_center(800, 735, game.message, 25, CREAM)
	if game.paused:
		draw_rect(Rect2(-3000, -3000, 7600, 6900), Color(NIGHT, 0.92))
		_center(800, 428, "觀測暫停", 58)
		_center(800, 510, "Esc　繼續　　　　Q　離開遊戲", 27, GOLD)


func _text(x: float, y: float, s: String, px := 24, tint := CREAM, font: Font = TYPE) -> void:
	var pos := Vector2(x, y)
	if tint.get_luminance() > 0.38:
		draw_string(font, pos + Vector2(1, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.72))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _center(x: float, y: float, s: String, px := 24, tint := CREAM, font: Font = TYPE) -> void:
	_text(x - font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, y, s, px, tint, font)


func _shade(left: bool) -> void:
	var points := PackedVector2Array([Vector2(0, 0), Vector2(1600, 0), Vector2(1600, 900), Vector2(0, 900)])
	var a := Color("060b13fa")
	var b := Color("060b1300")
	draw_polygon(points, PackedColorArray([a, b, b, a] if left else [b, a, a, b]))


func _footer(action: String, hint: String) -> void:
	draw_rect(Rect2(0, 774, 1600, 126), Color("080e17f4"))
	draw_line(Vector2(60, 774), Vector2(1540, 774), Color(GOLD, 0.6), 1.0)
	_center(800, 823, action, 29)
	_center(800, 868, hint, 22, GOLD)


func _camp() -> void:
	_shade(true)
	_text(99, 126, "PRÍNCIPE     /     29  MAY  1919", 20, GOLD, LATIN)
	draw_line(Vector2(99, 154), Vector2(542, 154), GOLD, 1.0)
	_text(90, 336, "雲 隙", 132)
	_text(101, 405, "愛 丁 頓 觀 測 隊", 35, GOLD)
	_text(101, 512, "你分到四張玻璃底片。", 29)
	_text(101, 562, "等月亮遮住太陽，拍下它身旁的星星。", 29)
	_text(101, 612, "今晚，把它們和牛津的星圖疊在一起。", 29)
	draw_line(Vector2(101, 694), Vector2(101, 746), GOLD, 4.0)
	_text(124, 731, "Enter　裝入第一張底片", 30)
	_text(101, 836, "Esc　暫停或離開　　　歷史情境重建・模擬量測", 20, GOLD)
	if not GameSettings.reduced_motion:
		for i in 130:
			var v := 0.8 + 0.7 * sin(float(i) * 41.3)
			var pos := Vector2(fposmod(i * 183.4 - game.age * 110.0 * v, 1600.0),
				fposmod(i * 273.7 + game.age * 830.0 * v, 930.0))
			draw_line(pos, pos + Vector2(-3, 24) * v, Color(0.84, 0.91, 1.0, 0.12), 1.0, true)


func _scale_bar(x: float, y: float, error: float) -> void:
	draw_line(Vector2(x-215, y), Vector2(x+215, y), GOLD, 1.5)
	for i in range(-10, 11):
		var at := Vector2(x + i * 21, y)
		draw_line(at, at + Vector2(0, -28 if i % 5 == 0 else -12), GOLD, 2)
	var tip := Vector2(x + 210.0 * error, y)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(9, 16), tip + Vector2(-9, 16)]),
		COOL if absf(error) < 0.04 else RED)


func _drive(run) -> void:
	_shade(false)
	_text(946, 128, "I    /    ROÇA SUNDY", 20, GOLD, LATIN)
	_text(940, 214, "校準追蹤鏡", 56)
	_text(945, 294, "鏡面轉得太快，星點會拖成細線。", 26)
	_text(945, 341, "把指針調到正中，再等最後一道光。", 26)
	_scale_bar(1185, 476, run.sim.drive_error)
	_center(1185, 556, "走速穩定" if run.aligned() else ("偏快" if run.sim.drive_error > 0 else "偏慢"),
		31, COOL if run.aligned() else RED)
	_footer("←　減速　　　　加速　→　　　　Enter　進入觀測", "全食持續 302 秒。雲薄時按空白鍵開啟擋板，再按一次收片。")


func _watch(run) -> void:
	var t: float = run.clock
	var sim = run.sim
	var c := Vector2(800, 420)
	if not game.overview:
		c.y = 450
		draw_arc(c, 328, 0, TAU, 192, Color(GOLD, 0.41), 1.2, true)
		for i in 72:
			var v := Vector2.from_angle(i * TAU / 72)
			draw_line(c + v * 328, c + v * (309 if i % 6 == 0 else 321), Color(GOLD, 0.72), 1.5, true)
		for v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + v * 295, c + v * 191, Color(CREAM, 0.54), 1.0, true)
		# Points visible in the sight share the photographic field's angular scale.
		if t > 2.5 and t < run.END:
			var light: float = 1.0 - run.cover(t)
			for i in sim.STAR_COUNT:
				var pos: Vector2 = c + sim.star_offsets[i] * 900.0 * 0.262944 / game.lens.fov
				pos.x += 900.0 * sim.drive_error * 0.002 / deg_to_rad(game.lens.fov)
				var strength := smoothstep(0.18 + i * 0.049, 0.55 + i * 0.038, light)
				draw_circle(pos, 4.0, Color(COOL, strength * 0.12))
				draw_circle(pos, 1.6, Color(CREAM, strength), true, -1.0, true)
	draw_rect(Rect2(0, 0, 1600, 110), Color(NIGHT, 0.87))
	var remain := ceili(-t if t < 0 else maxf(0, run.END - t))
	_text(54, 43, "全食倒數" if t < 0 else "全食剩餘", 21, GOLD)
	_text(52, 89, "%02d:%02d" % [remain / 60, remain % 60], 38, CREAM, MONO)
	_center(800, 41, "追蹤穩定" if run.aligned() else "追蹤偏移   ← / →  校正", 22, COOL if run.aligned() else RED)
	_scale_bar(800, 85, sim.drive_error)
	_text(1278, 44, "剩餘底片", 21, GOLD)
	for i in run.LIMIT:
		var box := Rect2(1280 + i * 58, 59, 43, 30)
		draw_rect(box, GOLD if i >= sim.plates.size() else Color("414145"), false, 2)
		if i == sim.plates.size() and sim.is_exposing():
			draw_rect(box.grow(-5), RED)
	if t < 0.0:
		_footer("等待第二接觸", "最後一點日光熄滅後，留意星點與雲量。")
	elif t >= run.END:
		_footer("第三接觸　・　日光回來了", "收好片匣，前往暗房。")
	elif sim.plates.size() == run.LIMIT:
		_footer("四張底片已用完", "Enter　等到復光　　　Tab　切換視角")
	else:
		var cover: float = run.cover(t)
		var next: float = run.cover(minf(t + 4, run.END - 0.01))
		var sky := "厚雲" if cover > 0.72 else ("薄雲" if cover > 0.38 else "雲隙")
		var trend := "漸開" if next < cover - 0.08 else ("漸合" if next > cover + 0.08 else "平穩")
		var action := "空白鍵　開啟擋板"
		if sim.is_exposing():
			action = "曝光 %.1f 秒　・　淨光 %.1f 秒　　　　空白鍵　收片" % [sim._open.duration, sim._open.clear]
		elif run.loaded_at > t:
			action = "更換片匣　%.1f 秒" % (run.loaded_at - t)
		elif game.speed > 1.0:
			action = "等待中 ×6　　放開 Shift 回到原速"
		_footer("%s　%s　　　%s" % [sky, trend, action], "淨光目標 5 至 9 秒　　← / →  追蹤　　按住 Shift 快轉　　Tab 營地 / 目鏡　　Esc 暫停")


func _tray(p: Dictionary) -> void:
	draw_texture_rect(TRAY, FULL, false)
	draw_rect(FULL, Color(0.08, 0.01, 0.02, 0.27))
	var bath: float = game.bath
	var corners := PackedVector2Array([Vector2(370, 267), Vector2(797, 225), Vector2(1160, 505), Vector2(708, 562)])
	var uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	draw_colored_polygon(corners, Color("6c3023"))
	draw_colored_polygon(corners, Color(1.0, 0.54, 0.42, smoothstep(0.05, 0.95, bath)), uv, game.negatives[game.index])
	draw_polyline(corners + PackedVector2Array([corners[0]]), Color("e09569"), 3.0, true)
	for i in 6:
		var v := fposmod(0.16 * i + bath * 0.5, 1.0)
		draw_line(corners[0].lerp(corners[3], v), corners[1].lerp(corners[2], v),
			Color(1, 0.78, 0.61, 0.085 * sin(PI * bath)), 5.0)
	_text(72, 79, "II    /    PRÍNCIPE", 22, GOLD, LATIN)
	_text(68, 149, "暗房　・　第 %d 張" % p.number, 45)
	draw_rect(Rect2(350, 724, 900, 4), Color(NIGHT, 0.6))
	draw_rect(Rect2(350, 724, 900 * bath, 4), GOLD)
	if bath < 1.0:
		_footer("按住空白鍵，輕搖顯影盤", "月面留白，星光在乳劑上留下黑點。")
	else:
		_footer("曝光 %.1f 秒　　辨出 %d 顆星　　　Enter　%s" % [p.duration, p.stars,
			"下一張" if game.index + 1 < game.negatives.size() else "帶往比較儀"], game.night.diagnosis(p))


func _desk(p: Dictionary) -> void:
	_shade(false)
	_text(1015, 90, "III    /    CAMBRIDGE", 20, GOLD, LATIN)
	_text(1012, 158, "第 %d 張　・　%d 顆星" % [p.number, p.stars], 38)
	var frame := Rect2(1024, 199, 400, 400)
	draw_rect(frame.grow(9), NIGHT)
	draw_rect(frame.grow(12), GOLD, false, 2)
	draw_texture_rect(game.negatives[game.index], frame, false)
	if p.usable:
		var target: Vector2 = frame.get_center() + game.night.sim.star_offsets[0] * Plate.SUN_PX * frame.size.x / Plate.SIZE
		draw_arc(target, 16, 0, TAU, 48, Color("79270a"), 2.5, true)
	_text(1015, 657, "已記錄   %.2f″" % game.night.sim.reading_value(p) if p.read else
		("可量測　・　紅圈為基準星" if p.usable else "星點不足，僅留存"), 25, COOL if p.usable else RED)
	_footer("← / →　換片　　　　Enter　量測　　　　T　擬電報", game.night.diagnosis(p))


func _loupe(sim) -> void:
	draw_rect(FULL, Color("070b10d9"))
	var c := Vector2(468, 419)
	for ring in [[321, "110e0b"], [316, "765137"], [313, "bb8c52"], [309, "472f23"],
			[297, "261c16"], [285, "aa824f"], [282, "090b0e"]]:
		draw_circle(c, ring[0], Color(ring[1]), true, -1, true)
	var glass: Texture2D = game.oxford if game.blink else game.negatives[game.index]
	var offset: Vector2 = sim.star_offsets[0]
	var origin := Vector2.ONE * (Plate.SIZE / 2.0 + 0.5) + offset * Plate.SUN_PX
	if not game.blink:
		origin += offset.normalized() * game.dial
	var rim := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 128:
		var r := Vector2.from_angle(TAU * i / 128.0)
		rim.append(c + r * 267.0)
		uv.append((origin + r * 11.0) / Plate.SIZE)
	draw_colored_polygon(rim, Color.WHITE, uv, glass)
	for dir in [-1, 1]:
		var d: Vector2 = offset.normalized().orthogonal() * dir * 5
		draw_line(c + d - offset.normalized() * 255, c + d + offset.normalized() * 255,
			Color(0.13, 0.08, 0.05, 0.48), 1.5, true)
	draw_arc(c, 9.0, 0, TAU, 40, Color("7b3628"), 1.7, true)
	_text(866, 184, "IV    /    MICROMETER", 21, GOLD, LATIN)
	_text(860, 272, "讓星點停止跳動", 49)
	_text(865, 348, "按住空白鍵看牛津的星，鬆開看日食底片。", 25)
	_text(865, 394, "轉動刻度，直到兩次看見的星點重合。", 25)
	_text(865, 501, "徑向位移　　%.2f 格" % game.dial, 34, GOLD)
	for i in range(-25, 26):
		var x := 1160.0 + (i - fposmod(game.dial * 10, 1.0)) * 11.0
		draw_line(Vector2(x, 588), Vector2(x, 550 if (floori(game.dial * 10) + i) % 5 == 0 else 571), CREAM, 2)
	draw_line(Vector2(1160, 544), Vector2(1160, 605), RED, 3)
	_center(468, 69, "牛津　・　參考片" if game.blink else "普林西比　・　第 %d 張" % (game.index + 1), 29, COOL)
	_footer("← / →　轉動　　　Shift　細調　　　Enter　記錄　　　Tab　退回", "空白鍵　交替看片　　　目鏡內的位移已放大，刻度將換算成日緣偏折角。")


func _wire(sim) -> void:
	var sent: bool = game.phase == game.Phase.END
	var result: Dictionary = sim.combined()
	draw_texture_rect(OAK, FULL, false, Color("604632"))
	draw_rect(Rect2(223, 72, 1184, 672), Color(0, 0, 0, 0.53))
	draw_texture_rect(PAPER, Rect2(208, 60, 1184, 672), false, Color("f4dfb7"))
	_center(800, 130, "E C L I P S E     E X P E D I T I O N     •     1 9 1 9", 20, INK, LATIN)
	draw_line(Vector2(292, 161), Vector2(1308, 161), INK, 1.5)
	_center(800, 232, "倫敦回電" if sent else "致倫敦　・　觀測摘要", 44, INK)
	var reading := "沒有可報告的讀數"
	if result.n:
		reading = "%d 張底片　　日緣偏折  %.2f″  ±  %.2f″" % [result.n, result.value, result.sigma]
	_center(800, 313, reading, 35, Color("732f21"))
	_center(800, 368, "完整偏折預測 1.75″　　　一半偏折預測 0.87″　　　誤差為模擬標準差", 23, INK)
	if sent:
		var reply := "收到。先把量測和索布拉爾的結果放在一起。" if game.accepted else "結論與讀數不符。請把原片與誤差一併寄回。"
		if result.n == 0:
			reply = "收到。我們會記下這片雲，空白也是觀測紀錄。" if game.accepted else "沒有讀數，這封電報的判斷還站不住腳。"
		_center(800, 467, reply, 31, INK)
		_center(800, 551, "你拍了 %d 張，量了 %d 張。%s" % [sim.plates.size(), result.n,
			"來信已存檔。" if game.accepted else "下次，讓證據決定措辭。"], 26, INK)
		_center(800, 636, "史實中，普林西比隊拍了十六張，兩張用於關鍵分析。", 25, INK)
		_center(800, 681, "本章重建助手的四張份額。星圖、天候、讀數及通信均為模擬。", 22, INK)
		_footer("R　重試同一片天　　　　N　換一片天　　　　Esc　離開選單", "雲 隙　　　愛 丁 頓 觀 測 隊")
	else:
		for i in game.REPORTS.size():
			var y: int = 454 + i * 74
			if i == game.claim:
				draw_rect(Rect2(379, y - 42, 842, 62), Color("483321"))
			_center(800, y, game.REPORTS[i], 28, CREAM if i == game.claim else INK)
		_center(800, 684, "兩倍誤差範圍內只落入一種預測，才寫「較支持」。", 23, INK)
		_footer("← / →　措辭　　　　Enter　拍發電報" + ("　　　　Tab　回比較儀" if game.room else ""),
			"沒能讀出星點，也可以如實回報。")
