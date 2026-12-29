extends RefCounted
## Work in plate coordinates. A common origin, rotation and scale are nuisance
## parameters. An inverse-radius displacement leaves a different residual field.

const NAMES := ["兩道缺口", "裝反的夾具", "升溫的鏡筒", "沿著半徑", "一滴洗不掉的水"]
const LETTERS := ["橫向", "縱向", "旋角", "比例", "徑移"]
const POINTS := [Vector2(-237, -149), Vector2(59, -190), Vector2(224, -77),
	Vector2(90, 54), Vector2(161, 177), Vector2(-66, 159), Vector2(-245, 74), Vector2(-95, -27)]
const DIALS := [2, 3, 4, 5, 5]
const OFFSET := [[-5, 3, 0, 0, 0], [1, -2, 4, 0, 0], [0, 2, -3, -4, 0],
	[2, 0, 0, 3, -3], [-2, 3, -2, 2, -2]]
const CLUES := [
	"先看星點朝哪裡偏。若每顆都朝同一方向移動，整塊玻璃就是線索。",
	"底片繞著中心轉了一點。留意外圈，離中心最遠的星會繞出最長的弧。",
	"玻璃邊框沒變，星群卻縮了。先救長邊，再查有沒有整片偏移。",
	"熱脹使外圈移得多，偏折使內圈移得多。交替調兩種刻度，看誰先對準。",
	"有一個斑點不隨其餘七顆移動。先讓大多數吻合，再用記號圈排除它。"]
const LESSON := [
	"玻璃邊緣碰過片匣。星群整體平移，星與星之間的距離沒變。",
	"再小的轉角，到了片角都會拖出弧。基特用鉛筆在玻璃背面描出裝片方向。",
	"鏡筒受熱改變像的比例。艾許比剪下你畫的放射線，夾在巴西卷宗裡。",
	"兩種效應都指向外側。只有靠近太陽的星移得更多，才是這次要找的形狀。",
	"那一點是乾掉的藥液。基特在原片袋上圈起它，沒有擦掉，也沒有扔掉整張底片。"]
var s: Dictionary


func _init(seed_number: int, _facts: Dictionary) -> void:
	s = {"case": 0, "dials": [0, 0, 0, 0, 0], "cursor": 0, "omit": -1, "drop": posmod(seed_number + 3, 8),
		"blink": false, "solved": false, "note": "", "errors": 0, "direction": 1 if seed_number % 2 else -1}


func title() -> String:
	return "玻璃上的指紋　·　" + NAMES[s.case]


func objective() -> String:
	if s.solved:
		return "把這次檢查的發現夾進你的工作簿。"
	return "用各軸校正銅色星點，使它們落在藍圈內。" + (" 排除一處污點。" if s.case == 4 else "")


func hint() -> String:
	return CLUES[s.case]


func controls() -> Array:
	if s.solved:
		return [[KEY_ENTER, "收進簿裡"]]
	var keys := [[KEY_LEFT, "減少"], [KEY_RIGHT, "增加"], [KEY_TAB, "換軸"], [KEY_SPACE, "閃視"], [KEY_ENTER, "檢驗"]]
	if s.case == 4:
		keys.append([KEY_T, "圈污點"])
	return keys


func _shift(i: int) -> Vector2:
	var p: Vector2 = POINTS[i]
	var a: Array = OFFSET[s.case]
	var b: Array = s.dials
	var signum: int = s.direction
	var dx: float = (a[0] * signum + b[0]) * 6.0
	var dy: float = (a[1] * signum + b[1]) * 6.0
	var rot: float = deg_to_rad((a[2] * signum + b[2]) * 1.8)
	var scale: float = 0.035 * (a[3] * signum + b[3])
	var radial: float = 940.0 * (a[4] * signum + b[4]) / p.length()
	var dirt := Vector2(33, -21) if s.case == 4 and s.drop == i else Vector2.ZERO
	return p.rotated(rot) * (1.0 + scale) - p + Vector2(dx, dy) + p.normalized() * radial + dirt


func aligned() -> int:
	var hits := 0
	for i in 8:
		if i != s.omit and _shift(i).length() < 2.95:
			hits += 1
	return hits


func press(key: Key) -> bool:
	if s.solved:
		if key == KEY_ENTER:
			if s.case == 4:
				return true
			s.case += 1
			s.dials.fill(0)
			s.cursor = DIALS[s.case] - 1
			s.omit = -1
			s.blink = false
			s.solved = false
			s.note = ""
		return false
	s.note = ""
	match key:
		KEY_TAB:
			s.cursor = (s.cursor + 1) % DIALS[s.case]
		KEY_SPACE:
			s.blink = not s.blink
		KEY_T:
			if s.case == 4:
				s.omit = (s.omit + 2) % 9 - 1
		KEY_LEFT, KEY_RIGHT:
			s.blink = false
			s.dials[s.cursor] = clampi(s.dials[s.cursor] + (1 if key == KEY_RIGHT else -1), -8, 8)
		KEY_ENTER:
			s.blink = false
			s.solved = aligned() == (7 if s.case == 4 else 8) and (s.case != 4 or s.omit == s.drop)
			if not s.solved:
				s.errors += 1
				s.note = "檢查有分岔的連線。長線代表這一點離基準較遠。"
				if s.case == 4 and aligned() >= 6:
					s.note = "選中那個孤立的斑點，再檢查其餘七顆。"
	return false


func evidence() -> Dictionary:
	return {"standards": s.case + 1, "rechecks": s.errors}


func render(ui, age: float) -> void:
	var c := Vector2(449, 421)
	ui.draw_rect(Rect2(86, 145, 726, 558), Color("725234"))
	ui.draw_rect(Rect2(90, 149, 718, 550), Color("091822"))
	for i in range(-7, 8):
		var x := i * 48.0
		ui.draw_line(c + Vector2(x, -256), c + Vector2(x, 256), Color(ui.COOL, 0.095))
	for i in range(-5, 6):
		ui.draw_line(c + Vector2(-338, i*48), c + Vector2(338, i*48), Color(ui.COOL, 0.095))
	for r in [57, 104, 194, 250]:
		ui.draw_arc(c, r, 0, TAU, 128, Color(ui.GOLD, 0.24), 1, true)
	ui.draw_circle(c, 43, Color("030910"), true, -1, true)
	ui.draw_arc(c, 45, 0, TAU, 96, ui.GOLD, 1.6, true)
	for i in 8:
		var ref: Vector2 = c + POINTS[i]
		var pos := ref + _shift(i)
		var omitted: bool = i == s.omit
		var hit := _shift(i).length() < 2.95
		var ink: Color = ui.RED if omitted else (ui.COOL if hit else ui.GOLD)
		if not s.blink:
			if not hit:
				ui.draw_line(ref, pos, Color(ink, 0.66), 1.6, true)
			ui.draw_arc(ref, 8, 0, TAU, 36, ui.COOL, 1.6, true)
		var at := ref if s.blink and fmod(age, 1.1) < 0.55 else pos
		ui._spark(at, 5.0, ink)
		if omitted:
			ui.draw_arc(pos, 19, 0, TAU, 40, ui.RED, 2, true)
		ui._center(ref.x, ref.y + 32, str(i + 1), 16, ink, ui.MONO)
	ui._text(111, 183, "OXFORD   /   %02d" % (s.case + 1), 18, ui.GOLD, ui.LATIN)
	ui._center(449, 677, "兩片輪替" if s.blink else "牛津基準　○　　　　校驗片　✧", 21)
	ui._text(885, 190, "校驗片　%d / 5　　　重合 %d 顆" % [s.case + 1, aligned()], 31, ui.COOL)
	for j in DIALS[s.case]:
		var y: float = 260 + 63 * j
		var a: Color = ui.GOLD if j == s.cursor else ui.CREAM
		if j == s.cursor:
			ui.draw_rect(Rect2(873, y - 34, 626, 50), Color(ui.GOLD, 0.13))
		ui._text(893, y, LETTERS[j], 25, a)
		for k in range(-8, 9):
			var pt := Vector2(1180 + k * 20, y - 1)
			ui.draw_line(pt, pt + Vector2(0, -25 if k == 0 else -12), Color(a, 0.45), 1.5)
		ui.draw_circle(Vector2(1180 + s.dials[j] * 20, y-11), 6, a)
		ui._text(1380, y, "%+d" % s.dials[j], 24, a, ui.MONO)
	var body: String = LESSON[s.case] if s.solved else (s.note if s.note != "" else CLUES[s.case])
	ui.lines(887, 593, body, 602, 24, ui.COOL if s.solved else ui.CREAM)
	ui._text(889, 719, "校驗用模擬片　·　非本隊日食原片", 19, ui.GOLD)
