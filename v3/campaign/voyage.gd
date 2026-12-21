extends RefCounted
## Night watches. Ports, sequence and ships follow docs/design/JOURNEY.md.
## The watches, chart, weather, instruments and cargo handling are invented.

const SEQUENCE := [
	["fix", 0], ["route", 0], ["route", 1], ["trim", 0], ["fix", 1],
	["route", 2], ["route", 3], ["fix", 2], ["route", 4], ["trim", 1], ["land", 0]
]
const PORTS := ["利物浦", "里斯本", "豐沙爾", "聖維森特", "聖地牙哥", "普林西比"]
# Each strip runs from port to starboard. The rudder and the current under
# the keel act together. Crossing a pennant strip requires passing its flag.
const CHARTS := [
	{"start": 3, "cols": [".......", ".#...#.", ".!#^..+", ".^.##v.", "..+#.v.", "..#v#.!", ".!..^#.", "##@####"],
		"lines": ["基特把一張海圖攤在飯桌上。", "「你來掌舵，我替你盯著洋流。」", "先認船下的箭頭，再看虛線。"]},
	{"start": 3, "cols": ["...v...", "##.^.!.", "#v#..#.", "...!#.+", "#####*#", "..#.v.!", "+^..#..", "..!#.^.", "####@##"],
		"lines": ["離開里斯本，風把舵往外推。", "紅旗所在的水道得貼著走。", "加煤能逆流，也能一口氣橫移兩格。"]},
	{"start": 2, "cols": ["..^....", "v..##.!", ".####..", "..#^.#.", ".v..#!.", "##*####", ".##.+v.", "...#.!#", "#!.##^.", "####@##"],
		"lines": ["不到一個月，船名換成了葡萄牙號。", "兩隊已分頭走，約好互寄副本。", "別讓船上唯一的副本沾到海水。"]},
	{"start": 4, "cols": ["....^..", "#!.^..#", "+#...#.", "##*####", ".v.!##.", "#...#^.", ".!#v..+", "..#.#..", "...v##.", "#@#####"],
		"lines": ["群島間有兩股相反的海流。", "浪一大，艙底那只木箱就會敲船板。", "基特想繞一點路，保住封蠟。"]},
	{"start": 1, "cols": [".v.....", "##.v.+.", "#.^.##.", "###*###", "+!##v..", ".#.v..#", ".#..!.^", "#####*#", "^^..#.!", "...#^..", "###@###"],
		"lines": ["海圖最後一頁，拇指已把墨磨淡。", "兩面旗之間有一條背風的窄路。", "遠處那點亮光，終於不再隨船搖。"]},
]
# An open cell between two reefs, given as leg, column and unmirrored row. The
# lamp comes into view at the red flag, which can always reach it without coal.
const LAMP := {"leg": 3, "x": 7, "row": 3, "from": 3}
const STARS := [
	[Vector2(-103, -9), Vector2(-53, -78), Vector2(19, -31), Vector2(86, -65), Vector2(50, 80)],
	[Vector2(-92, -56), Vector2(-65, 58), Vector2(10, 101), Vector2(79, 36), Vector2(98, -22), Vector2(5, -87)],
	[Vector2(-104, 12), Vector2(-58, -78), Vector2(-14, -22), Vector2(43, -68), Vector2(92, 13), Vector2(10, 99), Vector2(-39, 54)]
]
const FIX_NAMES := ["愛爾蘭海的第一夜", "馬德拉外海", "赤道以北"]
const FIX_NOTES := [
	["艾許比用黃銅針在圖上扎了幾個孔。", "「把星光套進這些孔裡。」", "先橫移，再調高低。"],
	["船邊盡是泡沫，水平線消失了。", "星群轉了方向，幾顆星的遠近沒變。", "先讓兩條長邊平行，再調中心。"],
	["基特把玻璃翻了面。", "「圖上靠左的星怎麼跑到右邊了？」", "除了旋轉，也得留意圖幅的大小。"]
]
const KNOB := ["橫移", "高低", "旋角", "圖幅"]
const WEIGHTS := [[1, 2, 3, 4, 5], [2, 2, 1, 3, 4, 5, 6]]
const LABELS := [["墨水", "懷錶", "星圖", "鏡座", "鉛錘"], ["發條", "光罩", "棉紙", "工具", "木架", "鐵座", "鉛錘"]]
# The last leg ends at the landing boat, so only four ports offer an errand.
const CALLS := 4
const GRAZE := 16.0
const PALE := Color("c0dfd7")
const DEEP := Color("0c2532")
const BLUE := Color("174454")
const EDGE := Color("67938f")
const AMBER := Color("eabc72")
const RUST := Color("a84530")
const BOARD := Rect2(62, 137, 944, 585)

var s: Dictionary


func _init(seed_number: int, _facts: Dictionary) -> void:
	s = {"seed": seed_number, "page": 0, "fuel": 2, "fixes": 0, "squalls": 0,
		"cargo": "", "paths": [], "log": [], "notice": "", "mirror": false,
		"echo": "", "choice": "", "pick": 0, "damp": 0, "cloth": 0, "pilot": false, "calls": {}}
	_open()


# A choice pauses the current page, so page numbers in old saves keep their meaning.
func mode() -> String:
	return SEQUENCE[s.page][0] if s.get("choice", "") == "" else "choice"


func number() -> int:
	return SEQUENCE[s.page][1]


# Journals written before the packing was tracked count every squall as damp.
func _damp() -> int:
	return s.get("damp", s.squalls)


func _open() -> void:
	s.notice = ""
	s.echo = ""
	s.choice = ""
	s.pick = 0
	s.log = []
	match mode():
		"fix":
			s.axis = 0
			s.reverse = number() == 2
			s.knobs = [[-5, 4], [4, -3, 5], [-4, 5, -6, 4]][number()].duplicate()
			if posmod(s.seed + number(), 2) == 0:
				s.knobs[0] *= -1
				s.knobs[1] *= -1
		"route":
			s.mirror = posmod(s.seed + number(), 2) == 0
			var start: int = CHARTS[number()].start
			s.row = 6 - start if s.mirror else start
			s.x = 0
			s.helm = 0
			s.power = false
			s.fuel = mini(5, s.fuel + int(number() != 0))
		"trim":
			s.crates = [2, 1, 0, 3, 4] if number() == 0 else [1, 2, 4, 5, 0, 3, 6]
			s.cursor = 2 if number() == 0 else 3
			s.picked = -1


func _advance() -> void:
	s.page += 1
	_open()


func title() -> String:
	match mode():
		"fix":
			return "星測　·　" + FIX_NAMES[number()]
		"route":
			return PORTS[number()] + " 至 " + PORTS[number() + 1]
		"trim":
			return "豐沙爾　·　換船" if number() == 0 else "浪裡的接駁艇"
		"choice":
			return "海上　·　浪過之後" if s.choice == "swell" else "靠港　·　" + PORTS[number() + 1]
	return "四月二十三日　·　靠岸"


func objective() -> String:
	match mode():
		"fix":
			return "讓鏡中每顆亮星落在金圈內，再記下方位。"
		"route":
			if sighted() and s.x < LAMP.x:
				return "三閃燈可以繞去看，也可以略過，直接駛入金色錨地。"
			return "追著海圖往右，避開礁石，%s駛入金色錨地。" % ("穿過紅旗，" if _flagged() else "")
		"trim":
			return "讓星圖居中，左右配平，再封艙。" if number() == 0 else "發條或光罩放進中央乾艙，平衡左右的力矩。"
		"choice":
			return "選一項再決定。想改航路，也可以退一更回到海圖。"
	return "核對航行簿，再和基特約定要拍的星。"


func hint() -> String:
	match mode():
		"fix":
			return [
				"星群整體往同一邊偏就要平移。先移動亮星，再切換軸。",
				"調整旋角，讓星群長邊與金線同向，再做水平和垂直平移。",
				"先翻面，讓兩邊拐角朝同一側。調整旋角和圖幅後再移動。"][number()]
		"route":
			if sighted() and s.x < LAMP.x:
				return "想靠近燈，第 %02d 更要落在兩塊礁石之間。從旁邊的急流進去，就把舵逆著箭頭壓。" % LAMP.x
			return "看船底的流向。加煤會抵消海流，打舵時橫移兩格，把舵回正便直行。"
		"trim":
			return "每箱重量乘上離中央的格數，左右總和要相等。試著互換輕箱和重箱。" if number() == 0 else "從兩側最遠的格子開始配重。棉紙受潮時，左舷要多算一格。"
		"choice":
			return "煤能逆流，也能橫移兩格。棉紙受潮，登陸配重時左舷會多一格力矩。" if s.choice == "swell" else "想想下一段缺什麼。煤用來搶航道，油布能替木箱擋一次浪，抄本能看清落點。"
	return "電報簿和星圖都保留下來了。下一步決定第一張片要瞄準哪裡。"


func controls() -> Array:
	match mode():
		"fix":
			var result := [[KEY_LEFT, "減刻度"], [KEY_RIGHT, "加刻度"], [KEY_SPACE, "換軸"],
				[KEY_TAB, "上一軸"], [KEY_ENTER, "定方位"]]
			if number() == 2:
				result.insert(4, [KEY_T, "翻面"])
			return result
		"route":
			return [[KEY_LEFT, "左舷"], [KEY_RIGHT, "右舷"], [KEY_SPACE, "切換加煤"],
				[KEY_TAB, "退一更"], [KEY_T, "重畫"], [KEY_ENTER, "航行"]]
		"trim":
			return [[KEY_LEFT, "往左"], [KEY_RIGHT, "往右"], [KEY_SPACE, "取放"],
				[KEY_TAB, "撤銷"], [KEY_T, "重排"], [KEY_ENTER, "封艙"]]
		"choice":
			return [[KEY_LEFT, "上一項"], [KEY_RIGHT, "下一項"], [KEY_TAB, "退一更"], [KEY_ENTER, "決定"]]
	return [[KEY_ENTER, "收起航簿"]]


func evidence() -> Dictionary:
	return {"cargo": s.cargo, "fuel": s.fuel, "fixes": s.fixes, "squalls": s.squalls, "damp": _damp(),
		"beacon": answered()}


func press(key: Key) -> bool:
	s.notice = ""
	s.echo = ""
	var direction := int(key == KEY_RIGHT) - int(key == KEY_LEFT)
	match mode():
		"fix":
			_fix_key(key, direction)
		"route":
			_sail(key, direction)
		"trim":
			_stow(key, direction)
		"choice":
			_choose(key, direction)
		"land":
			return key == KEY_ENTER
	return false


func _observed(point: Vector2) -> Vector2:
	var v := Vector2(-point.x, point.y) if s.reverse else point
	if number() >= 1:
		v = v.rotated(deg_to_rad(7.5 * s.knobs[2]))
	if number() == 2:
		v *= 1.0 + s.knobs[3] * 0.055
	return v + Vector2(s.knobs[0], -s.knobs[1]) * 7.5


func _hits(reach := 5.0) -> int:
	var n := 0
	for p: Vector2 in STARS[number()]:
		n += int(_observed(p).distance_to(p) <= reach)
	return n


# 0 while a star is far from its ring, 1 once it counts.
func _nearness(p: Vector2) -> float:
	return clampf(1.0 - (_observed(p).distance_to(p) - 5.0) / 45.0, 0.0, 1.0)


func _fix_key(key: Key, direction: int) -> void:
	if direction:
		s.knobs[s.axis] = clampi(s.knobs[s.axis] + direction, -7, 7)
	elif key == KEY_SPACE or key == KEY_TAB:
		s.axis = posmod(s.axis + (1 if key == KEY_SPACE else -1), s.knobs.size())
	elif key == KEY_T and number() == 2:
		s.reverse = not s.reverse
	elif key == KEY_ENTER:
		if _hits() == STARS[number()].size():
			s.fixes += 1
			_advance()
		else:
			var near := _hits(GRAZE) - _hits()
			s.notice = "還有 %d 顆在圈外" % (STARS[number()].size() - _hits())
			s.notice += "，%d 顆已擦到邊。" % near if near else "，再對一次長邊。"


func _lamp_row() -> int:
	return 6 - LAMP.row if posmod(s.seed + LAMP.leg, 2) == 0 else LAMP.row


func _on_lamp_leg() -> bool:
	return SEQUENCE[s.page][0] == "route" and number() == LAMP.leg


func sighted() -> bool:
	return _on_lamp_leg() and s.x >= LAMP.from


# Read from the track itself, so undoing, redrawing or reloading cannot
# leave a greeting behind that the ship never sailed to.
func answered() -> bool:
	if s.paths.size() > LAMP.leg:
		return s.paths[LAMP.leg][LAMP.x] == _lamp_row()
	if not _on_lamp_leg() or s.x < LAMP.x:
		return false
	return (s.row if s.x == LAMP.x else s.log[LAMP.x][0]) == _lamp_row()


func _flagged() -> bool:
	return CHARTS[number()].cols.any(func(c: String): return c.contains("*"))


func _tile(x: int, row: int) -> String:
	var column: String = CHARTS[number()].cols[x]
	if not s.mirror:
		return column[row]
	var sign_char := column[6 - row]
	if sign_char == "^":
		return "v"
	return "^" if sign_char == "v" else sign_char


# Pure forecast, shared by the ink trail preview and the helmsman's actual move.
func course(x: int, row: int, coal: int, helm: int, power: bool) -> Dictionary:
	var here := _tile(x, row)
	var stream := int(here == "v") - int(here == "^")
	var y := row + (helm * 2 if power else helm + stream)
	var move := {"ok": false, "row": y, "stream": stream, "fuel": coal, "tile": "", "note": ""}
	if power and coal == 0:
		move.note = "煤倉空了，切回常速。"
	elif y < 0 or y > 6:
		move.note = "超出海圖，請回舵。"
	else:
		move.tile = _tile(x + 1, y)
		if move.tile == "#":
			var column: String = CHARTS[number()].cols[x + 1]
			if column.contains("@"):
				move.note = "對準金色的錨地。"
			elif column.contains("*"):
				move.note = "這一更必須從紅旗通過。"
			else:
				move.note = "前面有礁，請改道。"
		else:
			move.ok = true
			move.fuel = clampi(coal - int(power) + int(move.tile == "+") - int(move.tile == "!"), 0, 5)
			match move.tile:
				"!":
					move.note = "穿過風浪，須燒煤烘乾貨艙。"
				"+":
					move.note = "補給艇能補一格煤。"
				"*":
					move.note = "紅旗下水深足夠。"
				"@":
					move.note = "進港，下一站可添一格煤。"
				_:
					move.note = "航路無礙。"
	return move


func _undo() -> void:
	var prev: Array = s.log.pop_back()
	s.row = prev[0]
	s.fuel = prev[1]
	s.squalls = prev[2]
	s.damp = prev[3] if prev.size() > 3 else prev[2]
	s.cloth = prev[4] if prev.size() > 4 else 0
	s.x -= 1


func _sail(key: Key, direction: int) -> void:
	if direction:
		s.helm = clampi(s.helm + direction, -1, 1)
	elif key == KEY_SPACE:
		s.power = not s.power
	elif key == KEY_TAB or key == KEY_T:
		while not s.log.is_empty():
			_undo()
			if key == KEY_TAB:
				break
		s.helm = 0
		s.power = false
	elif key == KEY_ENTER:
		var step := course(s.x, s.row, s.fuel, s.helm, s.power)
		if not step.ok:
			s.notice = "船長擋住舵輪。可退回重畫。"
			return
		var before: int = s.fuel - int(s.power)
		s.damp = _damp()
		s.cloth = s.get("cloth", 0)
		s.log.append([s.row, s.fuel, s.squalls, s.damp, s.cloth])
		s.row = step.row
		s.fuel = step.fuel
		s.squalls += int(step.tile == "!")
		s.x += 1
		s.power = false
		match step.tile:
			"@":
				if number() < CALLS:
					_ask("port")
				else:
					_arrive()
			"!":
				if before > 0:
					_ask("swell")
				elif s.cloth > 0:
					s.cloth -= 1
					s.echo = "煤倉空了，油布替木箱擋下這道浪。"
				else:
					s.damp += 1
					s.echo = "沒有煤可烘艙，箱裡的棉紙濕了。"
			"*":
				if number() == LAMP.leg:
					s.echo = "基特數了兩遍，那盞燈每次都閃三下。"
			"+":
				s.echo = "補給艇靠過來，多了一格煤。" if step.fuel > before else "煤倉已滿，補給艇揮手駛開。"
			_:
				if sighted() and s.x == LAMP.x and answered():
					s.echo = "基特舉高提燈，也回了三下。"
				elif s.helm:
					s.echo = "舵還壓著%s，想直行得先回正。" % ("左舷" if s.helm < 0 else "右舷")


func _ask(kind: String) -> void:
	s.choice = kind
	s.pick = 0


func _arrive() -> void:
	var history := []
	for item: Array in s.log:
		history.append(item[0])
	history.append(s.row)
	s.paths.append(history)
	_advance()


# Every offer leaves at least the coal that course() predicted. More coal
# never closes a channel, so no answer can strand the ship.
func _options() -> Array:
	var damp := _damp()
	var cloth: int = s.get("cloth", 0)
	if s.choice == "swell":
		var save := {"name": "留著煤，先趕路", "effect": "省下一格煤，但棉紙受潮，登陸時左舷偏重。", "coal": 1, "damp": damp + 1,
			"echo": "煤省下來了，箱角滲出一圈水痕。"}
		if cloth > 0:
			save = {"name": "拉上油布擋水", "effect": "用掉一張油布，省下煤，棉紙也不會濕。", "coal": 1, "cloth": cloth - 1,
				"echo": "油布全濕了，木箱還是乾的。"}
		return [{"name": "燒煤烘乾貨艙", "effect": "剛才那格煤用來烘艙，木箱保持乾燥。",
			"echo": "爐火燒旺，箱上的水氣慢慢散了。"}, save]
	var coal := {"name": "多載一袋煤", "short": "加煤", "coal": 1, "echo": "碼頭工人把最後一袋煤倒進煤倉。",
		"effect": "存煤多一格，開船時仍會照常補煤。" if s.fuel < 4 else "開船前本來就會補滿，帶不了更多。"}
	var notes := {"name": "抄一份領航筆記", "short": "領航抄本", "pilot": true,
		"effect": "往後的海圖會圈出三種舵向的落點。", "echo": "抄本夾進海圖，三個落點都圈好了。"}
	var sew := {"name": "縫一張油布", "short": "油布", "cloth": cloth + 1,
		"effect": "下次遇浪可以擋水，不必燒煤烘艙。", "echo": "油布蓋上木箱，針腳有點歪。"}
	var dry := {"name": "攤開棉紙晾乾", "short": "晾棉紙", "damp": 0,
		"effect": "除去潮氣，登陸時左舷不再偏重。", "echo": "棉紙乾了，木箱又輕了一點。"}
	match number():
		0:
			return [notes, coal]
		2:
			if s.get("pilot", false):
				sew.name = "借出里斯本的抄本"
				sew.effect = "對方抄完就還，還會送你一張油布。"
				sew.echo = "抄本還回來了，外面包著一張油布。"
				return [sew, coal]
			return [notes, coal]
	return [dry if damp > 0 else sew, coal]


func _event_lines() -> Array:
	if s.choice == "swell":
		return ["浪頭翻過船舷，灌進貨艙。", "基特抱住木箱，等你拿主意。", "煤和棉紙，總有一樣得先救。" if s.get("cloth", 0) == 0 else "他指了指捲在角落的油布。"]
	var state: String = "箱裡的棉紙還濕著，得早點處理。" if _damp() > 0 else (
		"碰過 %d 次浪，棉紙仍然乾著。" % s.squalls if s.squalls else "一路沒進水，封蠟也沒有裂。")
	match number():
		0:
			return ["船在里斯本靠岸，時間不多。", "「只夠跑一趟，你決定去哪裡。」", state]
		1:
			return ["兩隊要在這裡分開了。", "木箱搬上岸，等下一艘船往南。", state]
		2:
			return ["領航員上船，先看你畫的航線。", "「這份抄本是在里斯本拿到的？」" if s.get("pilot", false) else "「沒有抄本，也走到這裡了？」", state]
	return ["再往南，就沒有大港了。", "基特在箱蓋上敲了三下，自己先笑了。" if answered() else "基特把木箱逐一打開檢查。", state]


func _route_lines() -> Array:
	if not sighted():
		return CHARTS[number()].lines
	if s.x < LAMP.x:
		return ["前方兩塊礁石中間，有燈連閃三下。", "「那邊有人在打招呼！」", "要繞過去回應，還是直接進港？"]
	if answered():
		return ["燈掛在一艘小漁船上，船家揮了揮手。", "他守著礁石間的水道，等弟弟回來。", "「以後我們等人，也敲三下。」"]
	return ["那盞燈落到船尾，又閃了三下。", "基特朝它揮手，不曉得對方看見沒有。", "「下次換我們先打招呼。」"]


func _choose(key: Key, direction: int) -> void:
	var options := _options()
	if direction:
		s.pick = posmod(s.pick + direction, options.size())
	elif key == KEY_TAB:
		s.choice = ""
		_undo()
		s.helm = 0
	elif key == KEY_ENTER:
		var chosen: Dictionary = options[s.pick]
		var port: bool = s.choice == "port"
		s.fuel = mini(5, s.fuel + chosen.get("coal", 0))
		for item in ["damp", "cloth", "pilot"]:
			if chosen.has(item):
				s[item] = chosen[item]
		s.choice = ""
		if port:
			var calls: Dictionary = s.get("calls", {})
			calls[number()] = chosen.short
			s.calls = calls
			_arrive()
		s.echo = chosen.echo


func list_bias() -> int:
	return -1 if number() == 1 and _damp() > 0 else 0


func _moment() -> int:
	var n: int = s.crates.size() / 2
	var value := list_bias()
	for i in s.crates.size():
		value += (i - n) * WEIGHTS[number()][s.crates[i]]
	return value


func _stow(key: Key, direction: int) -> void:
	var n: int = s.crates.size()
	if direction:
		s.cursor = posmod(s.cursor + direction, n)
	elif key == KEY_SPACE:
		if s.picked < 0:
			s.picked = s.cursor
		else:
			if s.cursor != s.picked:
				s.log.append(s.crates.duplicate())
				var old: int = s.crates[s.cursor]
				s.crates[s.cursor] = s.crates[s.picked]
				s.crates[s.picked] = old
			s.picked = -1
	elif key == KEY_TAB:
		if s.picked >= 0:
			s.picked = -1
		elif not s.log.is_empty():
			s.crates = s.log.pop_back()
	elif key == KEY_T:
		_open()
	elif key == KEY_ENTER:
		var centre: int = s.crates[n / 2]
		if s.picked >= 0:
			s.notice = "先放下手中的箱子。"
		elif number() == 0 and centre != 2:
			s.notice = "讓星圖留在中央的乾艙。"
		elif number() == 1 and centre > 1:
			s.notice = "中央須放備用發條或遮光罩。"
		elif _moment() != 0:
			s.notice = "秤針還斜著，不能下水。"
		else:
			if number() == 1:
				s.cargo = "spring" if centre == 0 else "hood"
			_advance()


func render(ui, age: float) -> void:
	ui.draw_rect(BOARD, DEEP)
	ui.draw_rect(BOARD, EDGE, false, 2.0)
	ui.draw_rect(BOARD.grow(-8), Color(EDGE, 0.44), false, 1.0)
	for point in [Vector2(83, 158), Vector2(985, 158), Vector2(83, 701), Vector2(985, 701)]:
		ui.draw_circle(point, 5, AMBER, true, -1, true)
		ui.draw_line(point - Vector2(3, -2), point + Vector2(3, -2), DEEP, 2, true)
	ui.draw_rect(Rect2(1021, 137, 515, 585), Color("080e17d9"))
	ui._text(1056, 181, "QUARTER BOOK    /    %02d  ·  11" % (s.page + 1), 18, ui.GOLD, ui.LATIN)
	ui.draw_line(Vector2(1056, 198), Vector2(1502, 198), Color(AMBER, 0.64), 1.3)
	match mode():
		"fix":
			_draw_fix(ui, age)
		"route":
			_draw_route(ui, age)
		"trim":
			_draw_trim(ui, age)
		"choice":
			_draw_choice(ui, age)
		"land":
			_draw_land(ui)


# Feedback and standing advice share one slot. Only one of them is ever drawn.
func _remark(ui, y: float) -> bool:
	if not s.notice.is_empty():
		ui._text(1056, y, s.notice, 23, ui.RED)
		return true
	var echo: String = s.get("echo", "")
	if not echo.is_empty():
		ui._text(1056, y, echo, 23, ui.COOL)
		return true
	return false


func _notes(ui, lines: Array) -> void:
	for i in lines.size():
		ui._text(1056, 259 + 44 * i, lines[i], 23, ui.CREAM)
	ui.draw_line(Vector2(1056, 379), Vector2(1502, 379), Color(EDGE, 0.68), 1.0)


func _arrow(ui, p: Vector2, v: Vector2, color: Color) -> void:
	var unit := v.normalized()
	var tip := p + v
	ui.draw_line(p, tip - unit * 3, color, 2.5, true)
	ui.draw_colored_polygon(PackedVector2Array([tip, tip - unit * 9 + unit.orthogonal() * 6,
		tip - unit * 9 - unit.orthogonal() * 6]), color)


func _rose(ui, centre: Vector2, radius: float, opacity: float) -> void:
	var ink := Color(PALE, opacity)
	for f in [1.0, 0.9, 0.60]:
		ui.draw_arc(centre, radius * f, 0, TAU, 96, ink, 1.3, true)
	for i in 32:
		var d := Vector2.from_angle(i * TAU / 32)
		ui.draw_line(centre + d * radius * 0.90, centre + d * radius, ink, 1.5, true)
		if i % 4 == 0:
			var v := centre + d * radius * (0.86 if i % 8 == 0 else 0.56)
			var edge := centre + Vector2.from_angle((i + 2) * TAU / 32) * radius * 0.18
			ui.draw_colored_polygon(PackedVector2Array([centre, v, edge]), ink)
			ui.draw_line(v, centre + Vector2.from_angle((i - 2) * TAU / 32) * radius * 0.18, ink, 1.5, true)


func _draw_fix(ui, age: float) -> void:
	_notes(ui, FIX_NOTES[number()])
	var centre := Vector2(508, 430)
	for ring in [[275, "081820"], [269, "ad8050"], [264, "37281e"], [259, "e1bb79"],
			[252, "292320"], [222, "97794e"], [218, "071628"]]:
		ui.draw_circle(centre, ring[0], Color(ring[1]), true, -1, true)
	for i in 144:
		var v := Vector2.from_angle(i * TAU / 144.0)
		ui.draw_line(centre + v * 249, centre + v * (224 if i % 6 == 0 else 240), AMBER, 1.25, true)
	for i in 3:
		ui.draw_arc(centre, 54.0 * (i + 1), 0, TAU, 100, Color(EDGE, 0.3), 1.0, true)
	for i in 16:
		ui.draw_line(centre, centre + Vector2.from_angle(i * PI / 8) * 218, Color(EDGE, 0.22), 1.0, true)
	for i in 115:
		var at := centre + Vector2.from_angle(i * 2.41) * (21 + fposmod(113.7 * i, 188.0))
		ui.draw_circle(at, 0.85 + sin(i * 12.8) * 0.5, Color(PALE, 0.48), true, -1, true)
	var pattern: Array = STARS[number()]
	for i in pattern.size():
		var intended: Vector2 = pattern[i]
		var a := centre + intended
		var b := centre + _observed(intended)
		if i > 0:
			ui.draw_line(centre + pattern[i-1], a, Color(AMBER, 0.7), 1.7, true)
			ui.draw_line(centre + _observed(pattern[i-1]), b, Color(PALE, 0.60), 1.5, true)
		var near := _nearness(intended)
		ui.draw_arc(a, 11, 0, TAU, 40, PALE if near >= 1.0 else AMBER, 2.2, true)
		if near >= 1.0:
			ui.draw_circle(a, 10, Color(PALE, 0.22), true, -1, true)
		elif near > 0.0:
			ui.draw_arc(a, 21, -PI / 2, -PI / 2 + TAU * near, 40, Color(PALE, 0.35 + 0.6 * near), 3.0, true)
		if i == 0:
			ui.draw_arc(a, 16, 0, TAU, 44, AMBER, 1, true)
		ui._spark(b, (7.2 if i == 0 else 5.3) + 0.4 * sin(age * 2.1 + i), PALE)
	ui._text(98, 194, "人工星圖", 22, ui.GOLD)
	ui._text(98, 228, "定位演練", 19, PALE)
	ui._center(893, 200, "入環", 20, PALE)
	ui._center(893, 249, "%d / %d" % [_hits(), pattern.size()], 30, ui.CREAM, ui.MONO)
	ui._center(893, 287, "擦邊 %d 顆" % (_hits(GRAZE) - _hits()), 20, AMBER)
	ui._text(107, 655, "金圈  參考圖", 20, AMBER)
	ui._text(107, 687, "亮星  鏡中圖", 20, PALE)
	for i in s.knobs.size():
		var y: float = 425 + i * 52
		var ink: Color = ui.GOLD if s.axis == i else ui.COOL
		if s.axis == i:
			ui.draw_rect(Rect2(1046, y - 32, 463, 45), Color("54412d"))
		ui._text(1061, y, KNOB[i], 25, ink)
		var mark: int = posmod(s.seed + i * 17 + number() * 11 + s.knobs[i], 100)
		for j in range(-10, 11):
			var x := 1301 + 13 * j
			var h := 21 if posmod(mark + j, 5) == 0 else 10
			# A curved scale marks the axis that turns the plate.
			var base := y + (j * j * 0.08 if i == 2 else 0.0)
			ui.draw_line(Vector2(x, base - h), Vector2(x, base), ink, 1.2)
		ui.draw_line(Vector2(1301, y - 29), Vector2(1301, y + 6), ui.RED, 3)
		ui._text(1453, y, "%02d" % mark, 23, ink, ui.MONO)
	var total := 0.0
	for p: Vector2 in pattern:
		total += _nearness(p)
	ui._text(1061, 634, "貼近", 22, PALE)
	ui.draw_rect(Rect2(1171, 619, 260, 12), EDGE, false, 1.2)
	ui.draw_rect(Rect2(1173, 621, 256 * total / pattern.size(), 8), PALE)
	if not _remark(ui, 685):
		ui._text(1056, 685, "白弧繞滿一圈，亮星就快入環了。", 23, ui.GOLD)


func _point(x: int, row: int) -> Vector2:
	var last: int = CHARTS[number()].cols.size() - 1
	return Vector2(134.0 + 800.0 * x / last, 247.0 + 57.0 * row)


func _symbol(ui, p: Vector2, mark: String) -> void:
	match mark:
		"^", "v":
			var up := Vector2.UP if mark == "^" else Vector2.DOWN
			_arrow(ui, p - up * 14, up * 28, PALE)
		"#":
			for n in 2:
				var c := p + Vector2(-11 + n * 18, -2 + n * 5)
				var stone := PackedVector2Array([c + Vector2(-12, 6), c + Vector2(-7, -6),
					c + Vector2(-1, -14), c + Vector2(11, 6)])
				ui.draw_colored_polygon(stone, Color("8e978a"))
				ui.draw_line(c + Vector2(-1, -12), c + Vector2(8, 5), ui.CREAM, 1.4, true)
			ui.draw_line(p + Vector2(-22, 14), p + Vector2(22, 14), EDGE, 1.2, true)
		"!":
			for j in 3:
				var c := p + Vector2(-14 + 12 * j, 3)
				ui.draw_arc(c, 8, 0.0, PI, 18, ui.RED, 2, true)
			ui._center(p.x, p.y - 1, "!", 23, ui.RED, ui.MONO)
		"+":
			ui.draw_rect(Rect2(p - Vector2(14, 14), Vector2(28, 28)), PALE, false, 1.5)
			ui._center(p.x, p.y + 9, "+", 26, PALE, ui.MONO)
		"*":
			ui.draw_line(p + Vector2(-7, -18), p + Vector2(-7, 17), ui.CREAM, 2.5, true)
			ui.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -18), p + Vector2(19, -10),
				p + Vector2(-7, -2)]), Color("f87552"))
		"@":
			ui.draw_arc(p, 22, 0, TAU, 40, AMBER, 1.6, true)
			ui.draw_arc(p + Vector2(0, -11), 4, 0, TAU, 20, AMBER, 2, true)
			ui.draw_line(p + Vector2(0, -7), p + Vector2(0, 12), AMBER, 2.5, true)
			ui.draw_arc(p, 13, 0.12, PI - 0.12, 20, AMBER, 2.6, true)
			ui.draw_line(p + Vector2(-6, -4), p + Vector2(6, -4), AMBER, 2.2)
		_:
			ui.draw_circle(p, 2.1, Color(PALE, 0.52))


# Three waves on either side stand for the three flashes.
func _lantern(ui, p: Vector2, waves: int, glow: float) -> void:
	for i in 3:
		ui.draw_circle(p, 20 - 5 * i, Color(AMBER, 0.05 + 0.13 * glow), true, -1, true)
	ui.draw_circle(p, 10, DEEP, true, -1, true)
	for i in 3:
		var ink := Color(ui.GOLD, 1.0 if i < waves else 0.34)
		for side in [0.0, PI]:
			ui.draw_arc(p, 13 + 5 * i, side - 0.55, side + 0.55, 14, ink, 2.2, true)
	ui.draw_rect(Rect2(p - Vector2(5, 6), Vector2(10, 12)), Color("8a6032").lerp(Color("fff0bd"), glow))
	ui.draw_line(p - Vector2(0, 6), p + Vector2(0, 6), RUST, 1.3, true)
	ui.draw_colored_polygon(PackedVector2Array([p + Vector2(-8, -6), p + Vector2(0, -12), p + Vector2(8, -6)]), RUST)
	ui.draw_line(p + Vector2(-8, 7), p + Vector2(8, 7), RUST, 3.0, true)
	ui.draw_arc(p + Vector2(0, -12), 3, PI, TAU, 12, AMBER, 1.4, true)


func _draw_lamp(ui, age: float) -> void:
	var p := _point(LAMP.x, _lamp_row())
	if answered():
		# The fishing boat lies clear of the steamer while they are abreast.
		_lantern(ui, p - Vector2(0, 26 if s.x == LAMP.x else 0), 3, 1.0)
	elif s.x >= LAMP.x:
		_lantern(ui, p, 0, 0.3)
	elif age <= 0.0:
		_lantern(ui, p, 3, 1.0)
	else:
		# Three short flashes, one wave each, then a dark pause.
		var beat := fposmod(age, 4.2) / 0.6
		var lit := beat < 3.0 and fposmod(beat, 1.0) < 0.6
		_lantern(ui, p, mini(int(beat) + 1, 3) if beat < 4.2 else 0, 1.0 if lit else 0.25)


func _steamer(ui, p: Vector2, age: float) -> void:
	for i in 4:
		var tail := p + Vector2(-27 - 5 * i, 0)
		var spread := 6 + 3 * i + 0.6 * sin(age * 2.2 + i)
		ui.draw_line(tail - Vector2(0, spread), tail + Vector2(0, spread), Color(PALE, 0.33 - 0.06*i), 2.0)
	var hull := PackedVector2Array([p + Vector2(-24, -9), p + Vector2(11, -10), p + Vector2(28, 0),
		p + Vector2(11, 10), p + Vector2(-24, 9), p + Vector2(-28, 0)])
	ui.draw_colored_polygon(hull, ui.CREAM)
	ui.draw_rect(Rect2(p - Vector2(17, 6), Vector2(31, 12)), RUST)
	for i in 2:
		ui.draw_circle(p + Vector2(-10 + i*12, 0), 4, DEEP, true, -1, true)
	ui.draw_line(p + Vector2(10, -8), p + Vector2(10, 8), AMBER, 2)


func _draw_chart(ui, age: float, step: Dictionary) -> void:
	var n := number()
	var last: int = CHARTS[n].cols.size() - 1
	ui._text(97, 189, "第 %d 段　·　航圖示意" % (n+1), 25, ui.GOLD)
	ui._center(533, 189, "ANSELM" if n < 2 else "PORTUGAL", 21, PALE, ui.LATIN)
	ui._text(788, 189, "第 %02d / %02d 更" % [mini(s.x + 1, last), last], 23, ui.GOLD)
	_rose(ui, Vector2(540, 418), 168, 0.14)
	if not step.is_empty():
		ui.draw_rect(Rect2(_point(s.x + 1, 0).x - 31, 219, 62, 398), Color("31757347"))
	for i in range(last+1):
		ui.draw_line(_point(i, 0), _point(i, 6), Color(EDGE, 0.36), 1)
	for j in 7:
		ui.draw_line(_point(0, j), _point(last, j), Color(EDGE, 0.36), 1)
	for i in range(last+1):
		for j in 7:
			if i != s.x or j != s.row:
				_symbol(ui, _point(i, j), _tile(i, j))
	for i in s.log.size():
		var row: int = s.log[i][0]
		var next_row: int = s.log[i + 1][0] if i+1 < s.log.size() else s.row
		var pos := _point(i, row)
		ui.draw_line(pos, _point(i+1, next_row), AMBER, 2.8, true)
		ui.draw_circle(pos, 4, AMBER)
	if sighted():
		_draw_lamp(ui, age)
	var boat := _point(s.x, s.row)
	if step.is_empty():
		ui.draw_arc(boat, 37, 0, TAU, 48, ui.RED if s.choice == "swell" else AMBER, 2.4, true)
	else:
		if s.get("pilot", false):
			for rudder in [-1, 0, 1]:
				var guess := course(s.x, s.row, s.fuel, rudder, s.power)
				if guess.ok:
					ui.draw_arc(_point(s.x + 1, guess.row), 20, 0, TAU, 40, Color(AMBER, 0.75), 1.4, true)
		var dest := _point(s.x + 1, step.row)
		dest.y = clampf(dest.y, 219, 617)
		var color: Color = ui.COOL if step.ok else ui.RED
		ui.draw_dashed_line(boat, dest, color, 2.2, 6.0)
		ui.draw_arc(dest, 26.0, 0, TAU, 44, color, 2.0, true)
		# The hull hides the arrow it floats on. Repeat it beside the ship.
		if step.stream:
			_arrow(ui, boat + Vector2(-8, 13 * step.stream), Vector2(0, 19 * step.stream), PALE)
		if s.helm:
			_arrow(ui, boat + Vector2(20, 12 * s.helm), Vector2(15, 15 * s.helm), AMBER)
	_steamer(ui, boat, age)
	for i in 2:
		ui._center(93, 255 + i * 342, "左右"[i], 19, PALE)
	var legends := ["礁石", "洋流", "風浪", "補煤", "到港"]
	var marks := "#v!+@"
	if _flagged():
		legends.insert(4, "必經")
		marks = "#v!+*@"
	if sighted():
		legends.append("三閃燈")
	for i in legends.size():
		var item := Vector2(127 + i * (125 if sighted() else 145), 664)
		if i < marks.length():
			_symbol(ui, item, marks[i])
		else:
			_lantern(ui, item, 3, 1.0)
		ui._text(item.x + 32, item.y + 8, legends[i], 21, ui.CREAM)


func _draw_wheel(ui, centre: Vector2) -> void:
	var turn: float = s.helm * 0.6
	for i in 8:
		var spoke := Vector2.from_angle(turn + i * TAU / 8)
		ui.draw_line(centre + spoke * 7, centre + spoke * 40, AMBER, 2.4, true)
	ui.draw_arc(centre, 31, 0, TAU, 56, Color("ad8050"), 5.0, true)
	ui.draw_circle(centre, 7, AMBER, true, -1, true)
	for i in [-1, 0, 1]:
		var mark := Vector2.from_angle(-PI / 2 + i * 0.6)
		ui.draw_line(centre + mark * 45, centre + mark * 51, PALE, 2, true)
	var king := Vector2.from_angle(-PI / 2 + turn)
	ui.draw_line(centre + king * 24, centre + king * 48, ui.RED, 4, true)


# Coal about to burn is red. Coal about to come aboard is pale blue.
func _draw_stores(ui, y: float, after: int) -> void:
	ui._text(1056, y, "存煤", 23, ui.GOLD)
	for i in 5:
		var slot := Rect2(1127 + 38*i, y - 21, 29, 22)
		ui.draw_rect(slot, AMBER, false, 1.5)
		if i < maxi(s.fuel, after):
			ui.draw_rect(slot.grow(-4), ui.RED if i >= after else (ui.COOL if i >= s.fuel else AMBER))
	ui._text(1336, y, "%d 格" % s.fuel if after == s.fuel else "%d 格 → %d 格" % [s.fuel, after], 22, ui.CREAM)
	ui._text(1056, y + 38, "遇浪 %d" % s.squalls, 21, ui.CREAM)
	ui._text(1164, y + 38, "受潮 %d" % _damp(), 21, ui.RED if _damp() else ui.CREAM)
	ui._text(1272, y + 38, "油布 %d" % s.get("cloth", 0), 21, ui.CREAM)
	if s.get("pilot", false):
		ui._text(1380, y + 38, "領航抄本", 21, ui.GOLD)


func _draw_route(ui, age: float) -> void:
	var step := course(s.x, s.row, s.fuel, s.helm, s.power)
	_draw_chart(ui, age, step)
	_notes(ui, _route_lines())
	var current: String = ["往左一格", "平靜", "往右一格"][step.stream + 1]
	ui._text(1056, 424, "船底水流　" + current, 24, ui.COOL)
	ui._text(1056, 470, "舵向　" + ["左舷 ↑", "正前 →", "右舷 ↓"][s.helm + 1], 25)
	ui._text(1244, 470, "加煤逆流" if s.power else "隨流航行", 23, ui.GOLD)
	_draw_wheel(ui, Vector2(1440, 446))
	_draw_stores(ui, 520, step.fuel if step.ok else s.fuel)
	ui._text(1056, 602, step.note, 23, ui.COOL if step.ok else ui.RED)
	ui.draw_line(Vector2(1056, 615), Vector2(1502, 615), Color(EDGE, 0.5), 1.0)
	if not _remark(ui, 666):
		ui._text(1056, 643, "常速　舵向一格，再加水流。", 21, ui.CREAM)
		ui._text(1056, 675, "加煤　消耗一格，無視水流，舵幅兩格。", 21, ui.GOLD)
		ui._text(1056, 707, "風浪　燒煤烘艙，或讓棉紙受潮。", 21, ui.CREAM)


func _draw_choice(ui, age: float) -> void:
	_draw_chart(ui, age, {})
	_notes(ui, _event_lines())
	var options := _options()
	for i in options.size():
		var focus: bool = s.pick == i
		var card := choice_frame(i)
		ui.draw_rect(card, Color("54412d") if focus else Color("152534"))
		ui.draw_rect(card, AMBER if focus else EDGE, false, 2.4 if focus else 1.2)
		ui._text(1066, card.position.y + 38, options[i].name, 25, ui.GOLD if focus else ui.CREAM)
		ui._text(1066, card.position.y + 73, options[i].effect, 20, ui.CREAM)
	_draw_stores(ui, 640, mini(5, s.fuel + options[s.pick].get("coal", 0)))


func choice_frame(i: int) -> Rect2:
	return Rect2(1046, 398 + 104 * i, 466, 92)


func _draw_trim(ui, age: float) -> void:
	var early := number() == 0
	if early:
		_notes(ui, ["豐沙爾，三月十四日。", "前往巴西的隊伍繼續航行。", "我們等到四月九日，才換船往南。"])
	else:
		_notes(ui, ["接駁艇上，只有中間那格不沾水。", "保住發條，追蹤鏡有了備件。", "保住遮光罩，雲縫裡能少些雜光。"])
	var torque := _moment()
	var angle := clampf(torque * 0.026, -0.13, 0.13)
	var hinge := Vector2(534, 482)
	ui._center(534, 190, "船艙配重示意　·　" + ("星圖留在中央" if early else "中央只能放一只乾箱"), 25, AMBER)
	for i in 3:
		var water := PackedVector2Array()
		for j in 100:
			var h := sin(j*0.42 + age*0.88 + i)*3.8 + sin(j*0.78 + age*0.31 + 2*i)*1.8
			water.append(Vector2(94 + j*8.9, 570 + 11*i + h))
		ui.draw_polyline(water, Color(PALE, 0.43-0.1*i), 1.7, true)
	var hull := PackedVector2Array()
	for v in [Vector2(-430, 0), Vector2(-392, 47), Vector2(-312, 75), Vector2(312, 75), Vector2(392, 47), Vector2(430, 0)]:
		hull.append(hinge + v.rotated(angle))
	ui.draw_colored_polygon(hull, Color("6d4032"))
	ui.draw_polyline(hull, Color("bf8258"), 3, true)
	ui.draw_line(hull[0], hull[-1], AMBER, 4.5, true)
	var mid: int = s.crates.size() / 2
	for i in s.crates.size():
		var cargo: int = s.crates[i]
		var weight: int = WEIGHTS[number()][cargo]
		var pos := hinge + Vector2((i-mid)*116.0, 0.0).rotated(angle)
		var picked: bool = s.picked == i
		var focus: bool = s.cursor == i
		var top := pos.y - 118 - (28 if picked else 0)
		var r := Rect2(pos.x-51, top, 102, 113)
		var tint: Color = ui.GOLD if focus else (ui.COOL if picked else Color("987049"))
		ui.draw_rect(r, Color("735038") if not picked else Color("366260"))
		ui.draw_rect(r.grow(-5), Color("be8a57"), false, 1.3)
		ui.draw_rect(r, tint, false, 3 if focus else 1.5)
		for offset in [-36, 36]:
			ui.draw_line(Vector2(pos.x+offset, top), Vector2(pos.x+offset, top+112), Color("3a2b20"), 6)
		ui._center(pos.x, top + 40, LABELS[number()][cargo], 23, ui.CREAM)
		ui._center(pos.x, top + 90, str(weight), 34, AMBER, ui.MONO)
		ui._center(pos.x, pos.y + 37, "乾艙" if i == mid else "× %d" % absi(i - mid), 22, ui.CREAM)
		if focus:
			_arrow(ui, Vector2(pos.x, top-51), Vector2(0, 39), AMBER)
	var status := "左右平衡" if torque == 0 else ("左重 %d" if torque < 0 else "右重 %d") % absi(torque)
	ui._center(534, 661, status, 28, PALE if torque == 0 else ui.GOLD)
	ui._text(1056, 426, "重量 × 離中線的格數 ＝ 力矩", 24, ui.GOLD)
	var sides := [absi(list_bias()), 0]
	for i in s.crates.size():
		sides[int(i > mid)] += absi(i - mid) * WEIGHTS[number()][s.crates[i]]
	ui._text(1056, 478, "左舷  %02d　　　　　右舷  %02d" % sides, 26, ui.COOL)
	var state := "一路沒有進水，棉紙都是乾的。"
	if _damp() > 0:
		state = "棉紙受潮，左舷力矩多一格。" if list_bias() else "棉紙受潮了，登陸前要設法晾乾。"
	elif s.squalls > 0:
		state = "碰過 %d 次浪，棉紙仍然乾著。" % s.squalls
	ui._text(1056, 523, state, 22, ui.CREAM)
	var name: String = LABELS[number()][s.crates[s.cursor]]
	var label: String = "選取　" + name
	if s.picked >= 0:
		label = "拿起　" + LABELS[number()][s.crates[s.picked]] + "　　　換到　" + name
	ui._text(1056, 597, label, 25, ui.GOLD)
	if not _remark(ui, 670):
		ui._text(1056, 670, "取起一箱，再到另一格放下交換。", 22, ui.CREAM)


func _draw_land(ui) -> void:
	ui._text(101, 192, "航行簿　·　三月八日至四月二十三日", 26, ui.GOLD)
	var calls: Dictionary = s.get("calls", {})
	for i in s.paths.size():
		var lane: Array = s.paths[i]
		var y: float = 270.0 + i * 89.0
		ui._text(100, y+6, PORTS[i], 23, ui.CREAM)
		ui._text(831, y+6, PORTS[i+1], 23, ui.CREAM)
		if calls.has(i):
			ui._text(831, y+33, calls[i], 18, PALE)
		ui.draw_line(Vector2(251, y), Vector2(797, y), Color(EDGE, 0.53), 1)
		var wake := PackedVector2Array()
		for j in lane.size():
			var at := Vector2(251 + j * 546.0 / (lane.size()-1), y + (lane[j]-3)*8)
			wake.append(at)
			ui.draw_circle(at, 4, PALE, true, -1, true)
		ui.draw_polyline(wake, AMBER, 2, true)
		if i == LAMP.leg and answered():
			_lantern(ui, wake[LAMP.x] - Vector2(0, 26), 3, 1.0)
			ui._text(wake[LAMP.x].x + 32, wake[LAMP.x].y - 29, "回了三閃", 18, ui.GOLD)
	_notes(ui, ["船停了，吊燈還在晃。", "基特展開那張沒沾水的星圖。", "「倫敦的人會相信哪一顆星？」"])
	ui._text(1056, 440, "已核對 %d 次星位" % s.fixes, 26, ui.COOL)
	ui._text(1056, 490, "經過 %d 處風浪　　餘煤 %d 格" % [s.squalls, s.fuel], 23, ui.CREAM)
	ui._text(1056, 531, "棉紙受潮，已在艇上配平。" if _damp() > 0 else "木箱上岸時，棉紙是乾的。", 22, ui.CREAM)
	ui._text(1056, 576, "乾艙　·　" + ("備用發條" if s.cargo == "spring" else "遮光罩"), 32, ui.GOLD)
	if answered():
		ui._text(1056, 621, "群島間繞了路，向小漁船回過三閃。", 22, ui.COOL)
	ui._text(1056, 665, "星位、貨物與各更航線均為模擬。", 22, PALE)
