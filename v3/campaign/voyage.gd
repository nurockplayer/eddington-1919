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
	{"start": 4, "cols": ["....^..", "#!.^..#", "+#...#.", "##*####", ".v.!##.", "#...#^.", ".!#v..+", "+.#.#..", "...v##.", "#@#####"],
		"lines": ["群島間有兩股相反的海流。", "浪一大，艙底那只木箱就會敲船板。", "基特想繞一點路，保住封蠟。"]},
	{"start": 1, "cols": [".v.....", "##.v.+.", "#.^.##.", "###*###", "+!##v..", ".#.v..#", ".#..!.^", "#####*#", "^^..#.!", "...#^..", "###@###"],
		"lines": ["海圖最後一頁，拇指已把墨磨淡。", "兩面旗之間有一條背風的窄路。", "遠處那點亮光，終於不再隨船搖。"]},
]
# An open cell between two reefs, given as leg, column and unmirrored row. The
# lamp comes into view at the red flag, which can always reach it without coal.
const LAMP := {"leg": 3, "x": 7, "row": 3, "from": 3}
# The narrows by the lamp. The lost brother starts at row 0 and the lamp is at
# row 5. A digit is breaking water: flat, then swollen, then white, for ever.
const NARROWS := ["..>..", ">.##1", "#2.2#", ".1<<#", "##2#.", "##.##"]
const HOME := 5
const FULL := 3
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
	if s.has("narrows"):
		return "pilotage"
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
			# The quay was already dark. Only an actual port call adds fuel.
			s.fuel = mini(5, s.fuel + int(number() != 0 and not _late_tide()))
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
		"pilotage":
			return "礁縫裡的燈" if not s.narrows.home else "三下　·　到家了"
		"choice":
			return "海上　·　浪過之後" if s.choice == "swell" else "靠港　·　" + PORTS[number() + 1]
	return "四月二十三日　·　靠岸"


func objective() -> String:
	match mode():
		"fix":
			return "讓鏡中每顆亮星落在金圈內，再記下方位。"
		"route":
			if sighted() and s.x < LAMP.x:
				return "直航趕上碼頭補給，或繞進礁縫看那盞燈。兩條路只能選一條。"
			return "追著海圖往右，避開礁石，%s駛入金色錨地。" % ("穿過紅旗，" if _flagged() else "")
		"trim":
			return "讓星圖居中，左右配平，再封艙。" if number() == 0 else "發條或光罩放進中央乾艙，平衡左右的力矩。"
		"pilotage":
			if s.narrows.home:
				return "兄弟倆的船靠在一起了。"
			if s.narrows.row == HOME:
				return "礁縫全黑了。讓弟弟認出回家的燈號。"
			return "用燈光把弟弟的小船，一手一手引到礁縫盡頭的漁燈。"
		"choice":
			if s.choice == "late":
				return "船艙進水。護住片匣，或留煤給下一段航程。" if _options().size() > 1 else "碼頭收工了。帶著漁家的%s啟航，或退一更重看海圖。" % ("乾繩" if dry_line() else "繩結")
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
				return "想救人，第 %02d 更要落在兩塊礁石之間。從旁邊的急流進去，就把舵逆著箭頭壓。" % LAMP.x
			return "看船底的流向。加煤會抵消海流，打舵時橫移兩格，把舵回正便直行。"
		"trim":
			return "每箱重量乘上離中央的格數，左右總和要相等。試著互換輕箱和重箱。" if number() == 0 else "從兩側最遠的格子開始配重。棉紙受潮時，左舷要多算一格。"
		"pilotage":
			if s.narrows.home:
				return "他們敲船板的次數，和你剛才閃的一樣。"
			if s.narrows.row == HOME:
				return "想想哥哥那盞燈，一路上每次閃了幾下。"
			return "弟弟朝光划一道，腳下的水流再推他一道。前方的浪鼓起來時，先遮燈等它碎。"
		"choice":
			if s.choice == "late" and dry_line():
				return "濕片匣綁了乾繩，每次換片只慢一秒。碼頭已關。沒煤也能迎浪走。"
			if s.choice == "late":
				return "濕片匣每次換片多花兩秒。碼頭已關，沒有補煤。沒煤也能迎浪走。"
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
		"pilotage":
			if s.narrows.home:
				return [[KEY_TAB, "再看一次"], [KEY_ENTER, "回到航路"]]
			if s.narrows.row == HOME:
				return [[KEY_SPACE, "閃一下"], [KEY_TAB, "重數" if s.narrows.flash else "退一手"],
					[KEY_T, "從頭引水"], [KEY_ENTER, "停燈等他"]]
			return [[KEY_LEFT, "燈往左"], [KEY_RIGHT, "燈往右"], [KEY_SPACE, "遮燈" if s.narrows.open else "開燈"],
				[KEY_TAB, "退一手" if s.narrows.log else "退回海圖"], [KEY_T, "從頭引水"],
				[KEY_ENTER, "叫他划" if s.narrows.open else "等一浪"]]
		"choice":
			if s.choice == "late" and _options().size() == 1:
				return [[KEY_TAB, "退一更"], [KEY_ENTER, "啟航"]]
			return [[KEY_LEFT, "上一項"], [KEY_RIGHT, "下一項"], [KEY_TAB, "退一更"], [KEY_ENTER, "決定"]]
	return [[KEY_ENTER, "收起航簿"]]


func evidence() -> Dictionary:
	return {"cargo": s.cargo, "fuel": s.fuel, "fixes": s.fixes, "squalls": s.squalls, "damp": _damp(),
		"beacon": answered(), "harbour": s.get("harbour", ""), "wet_case": s.get("wet_case", false),
		"crossing": s.get("crossing", ""), "dry_line": dry_line(), "waves_taken": waves_taken()}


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
		"pilotage":
			_signal(key, direction)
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
	if s.has("narrows"):
		return false
	if s.paths.size() > LAMP.leg:
		return s.paths[LAMP.leg][LAMP.x] == _lamp_row()
	if not _on_lamp_leg() or s.x < LAMP.x:
		return false
	return (s.row if s.x == LAMP.x else s.log[LAMP.x][0]) == _lamp_row()


# Saves from before the narrows was playable passed the lamp without a rescue.
func ferried() -> bool:
	return s.get("ferried", false) and answered()


# How often the skiff was hit. Read through ferried(), so a rescue that was
# undone and sailed past leaves neither a count nor a rope behind.
func waves_taken() -> int:
	return int(s.get("waves_taken", 0)) if ferried() else 0


func dry_line() -> bool:
	return _rope() == "dry"


# Saves from before the count was kept have the old knotted rope and no reward.
func _rope() -> String:
	if not ferried():
		return ""
	if not s.has("waves_taken"):
		return "old"
	return "dry" if int(s.waves_taken) == 0 else "knot"


func _flagged() -> bool:
	return CHARTS[number()].cols.any(func(c: String): return c.contains("*"))


func _late_tide() -> bool:
	return s.page == 8 and s.has("late_watch")


func _tile(x: int, row: int) -> String:
	var column: String = CHARTS[number()].cols[x]
	# Delayed by the signal, the steamer arrives at the pennant on a new
	# tide. Crossing a breaker is always possible, even with an empty bunker.
	if _late_tide() and x == 4:
		column = "###!!v#"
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
					move.note = "穿過白浪，護住木箱或讓它受潮。"
				"+":
					move.note = "補給艇能補一格煤。"
				"*":
					move.note = "紅旗下水深足夠。"
				"@":
					move.note = "進港，下一站可添一格煤。"
					if number() == LAMP.leg and ferried():
						move.note = "碼頭已關，這回補不到煤。"
					elif number() == CALLS:
						move.note = "到了。船首對著普林西比。"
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
					_ask("late" if number() == LAMP.leg and ferried() else "port")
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
					if s.get("ferried", false):
						s.echo = "兄弟倆還在燈下，朝你敲了三下。"
					else:
						_begin()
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
	if _late_tide():
		# Derive the line from the committed track, including any redrawing.
		s.crossing = "那一晚，我們燒煤繞過了浪頭。" if _tile(4, history[4]) != "!" else "兩面旗之間，我們從白浪裡穿過。"
	if number() == LAMP.leg:
		s.harbour = "brothers" if ferried() else ("" if answered() else "quay")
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
	if s.choice == "late":
		var wet := {"name": "把煤留給最後一段海路", "short": "片匣受潮",
			"effect": "濕木頭會發脹，日食時每次換片慢兩秒。",
			"wet_case": true, "damp": damp + 1, "echo": "片匣蓋得使勁才拉得開。"}
		if dry_line():
			wet.effect = "乾繩能幫忙拉開濕匣，換片只慢一秒。"
			wet.echo = "片匣蓋有點緊，用繩一拉就開了。"
		if cloth > 0:
			return [{"name": "拆油布，披在片箱上", "short": "油布護匣", "cloth": cloth - 1,
				"effect": "用掉一張油布，保住換片速度和存煤。",
				"echo": "油布沿著繩結滴水，片箱乾乾的。"}, wet]
		if s.fuel >= 2:
			return [{"name": "燒兩格煤，連夜烘乾片箱", "short": "烘片箱", "coal": -2,
				"effect": "保住換片速度。下一段少兩格煤可用。",
				"echo": "兩鏟煤下去，片匣蓋又滑得動了。"}, wet]
		wet.name = "爐火不夠，帶濕片匣上路"
		return [wet]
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
	if s.choice == "late" and _rope() == "dry":
		return ["小船乾的，吃浪 0 次。", "大船等候時進水，碼頭也收工了。", "基特又拉緊乾繩。「他到家了。」"]
	if s.choice == "late" and _rope() == "knot":
		return ["小船吃浪 %d 次，靠繩子拖回燈下。" % waves_taken(), "大船等候時也進水，碼頭收工了。", "基特摸摸箱把上的短結。「他到家了。」"]
	if s.choice == "late":
		return ["為了照著小船，我們在浪裡停太久。", "碼頭已收工。浪花打濕了片箱。", "基特摸摸箱把上的繩結。「他到家了。」"]
	var state: String = "箱裡的棉紙還濕著，得早點處理。" if _damp() > 0 else (
		"碰過 %d 次浪，棉紙仍然乾著。" % s.squalls if s.squalls else "一路沒進水，封蠟也沒有裂。")
	match number():
		0:
			return ["船在里斯本靠岸，時間不多。", "「只夠跑一趟，你決定去哪裡。」", state]
		1:
			return ["兩隊要在這裡分開了。", "木箱搬上岸，等下一艘船往南。", state]
		2:
			return ["領航員上船，先看你畫的航線。", "「這份抄本是在里斯本拿到的？」" if s.get("pilot", false) else "「沒有抄本，也走到這裡了？」", state]
	if answered():
		return ["再往南，就沒有大港了。", "基特在箱蓋上敲了三下，自己先笑了。", state]
	return ["趕在收工前靠岸，搬運工還舉著燈。", "「那盞燈還在閃。但願有人去了。」", state]


func _route_lines() -> Array:
	if _late_tide():
		if s.x == 0:
			return ["等漁船時多挨一浪，碼頭沒補煤。",
				"%s　煤 %d → %d 格" % [s.late_watch.job, s.late_watch.before, s.fuel],
				"潮向反了。先找第一面紅旗。"]
		if s.x <= 3:
			return ["兩面紅旗之間起了白浪。", "「再靠近一點，海水就進艙了。」",
				"白沫只有兩道寬，再過去水面是平的。" if s.fuel else "「沒煤了。把箱子繫緊，穿過去！」"]
		if s.x < 7:
			return ["船尾向上一挺，螺旋槳打在空氣裡。", "基特趴在箱上。水從他腳下漫過。" if _tile(4, s.row if s.x == 4 else s.log[4][0]) == "!" else "「水從舷窗外面擦過去了。」",
				"再找一面旗。過了就是背風處。"]
		return ["基特指著前面。「那盞燈沒在晃。」", "「是島。你聞，連風都有土味了。」", "他在舷邊坐下，鬆開了攥繩的手。"]
	if not sighted():
		return CHARTS[number()].lines
	if s.x < LAMP.x:
		return ["兩塊礁石中間，有燈連閃三下，停住。", "「不像打招呼。他在找人！」", "繞過去，就趕不上碼頭收工了。"]
	if _rope() == "dry":
		return ["小船是乾的。弟弟拋來一條乾布繩。", "基特拿它把片箱綁緊，打了個死結。", "他忽然蹲下來。「大船怎麼有水？」"]
	if _rope() == "knot":
		return ["長繩拿去拖小船了。", "漁夫割下一截繩結，塞給基特作紀念。", "他忽然蹲下來。「這裡怎麼也有水？」"]
	if ferried():
		return ["漁夫拋來一截打了結的繩子。", "基特把它繫上片箱的把手。", "他忽然蹲下來。「這裡怎麼有水？」"]
	if answered():
		return ["燈掛在一艘小漁船上，船家揮了揮手。", "他守著礁石間的水道，等弟弟回來。", "「以後我們等人，也敲三下。」"]
	return ["那盞燈落到船尾，又閃了三下。", "基特一直望著，直到浪把它遮住。", "「碼頭還亮著。我們趕得上。」"]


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
		var port: bool = s.choice != "swell"
		if s.choice == "late":
			s.late_watch = {"before": s.fuel, "job": chosen.short}
			s.squalls += 1
		s.fuel = mini(5, s.fuel + chosen.get("coal", 0))
		for item in ["damp", "cloth", "pilot", "wet_case"]:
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
		"pilotage":
			_draw_narrows(ui, age)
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
		ui._center(697, 189, "碼頭收工" if ferried() else "可趕補給", 18, EDGE if ferried() else ui.GOLD)
	if _late_tide():
		# A moving wall of foam at the first pennant. Stay outside the cells.
		for lane in [3, 4]:
			var surf := _point(4, 6 - lane if s.mirror else lane)
			for j in 7:
				var crest := surf + Vector2(-18 + 6 * j, 22 + 2 * sin(3 * age + j))
				ui.draw_arc(crest, 3.2, PI, TAU, 8, Color(PALE, 0.86), 1.6, true)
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
	ui._text(1056, y + 38, "大船遇浪 %d" % s.squalls, 20, ui.CREAM)
	ui._text(1184, y + 38, "受潮 %d" % _damp(), 20, ui.RED if _damp() else ui.CREAM)
	ui._text(1282, y + 38, "油布 %d" % s.get("cloth", 0), 20, ui.CREAM)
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
	if sighted() and s.x < LAMP.x:
		if not _remark(ui, 643):
			ui._text(1056, 643, "第七更，補給艇和漁燈只夠靠一邊。", 21, ui.CREAM)
		ui._text(1056, 675, "直航　靠補給艇添一格煤，再進港。", 21, ui.GOLD)
		ui._text(1056, 707, "漁燈　救人會誤補給，片箱恐進水。", 21, ui.COOL)
	elif not _remark(ui, 666):
		ui._text(1056, 643, "常速　舵向留到下一更，再加水流。", 21, ui.CREAM)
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
			ui._text(wake[LAMP.x].x + 32, wake[LAMP.x].y - 29, "兄弟團聚" if ferried() else "回了三閃", 18, ui.GOLD)
	_notes(ui, ["船停了，吊燈還在晃。", "基特展開那張沒沾水的星圖。", "「倫敦的人會相信哪一顆星？」"])
	ui._text(1056, 440, "已核對 %d 次星位" % s.fixes, 26, ui.COOL)
	ui._text(1056, 490, "經過 %d 處風浪　　餘煤 %d 格" % [s.squalls, s.fuel], 23, ui.CREAM)
	ui._text(1056, 531, "棉紙受潮，已在艇上配平。" if _damp() > 0 else "木箱上岸時，棉紙是乾的。", 22, ui.CREAM)
	ui._text(1056, 576, "乾艙　·　" + ("備用發條" if s.cargo == "spring" else "遮光罩"), 32, ui.GOLD)
	if _rope() == "dry":
		ui._text(1056, 621, "弟弟到家，吃浪 0 次。片箱綁著乾繩。", 22, ui.COOL)
	elif _rope() == "knot":
		ui._text(1056, 621, "弟弟到家，吃浪 %d 次。留下一截短結。" % waves_taken(), 22, ui.COOL)
	elif ferried():
		ui._text(1056, 621, "錯過碼頭，把一個弟弟送回了燈下。", 22, ui.COOL)
	elif answered():
		ui._text(1056, 621, "群島間繞了路，向小漁船回過三閃。", 22, ui.COOL)
	elif s.get("harbour", "") == "quay":
		ui._text(1056, 621, "趕上了碼頭，那盞燈留在船尾。", 22, ui.COOL)
	ui._text(1056, 665, "星位、貨物與各更航線均為模擬。", 22, PALE)


# --- The narrows -----------------------------------------------------------
# One hand on the lamp is one beat of the sea. Everything about the scene lives
# in s.narrows, so a save taken on any beat resumes there.

func _begin() -> void:
	s.narrows = {"row": 0, "lane": 2, "beat": 0, "water": 0, "bumps": 0,
		"aim": 0, "open": true, "flash": 0, "home": false, "log": []}


func _water(row: int, lane: int) -> String:
	if not s.mirror:
		return NARROWS[row][lane]
	var c: String = NARROWS[row][4 - lane]
	return {"<": ">", ">": "<"}.get(c, c)


# 0 lies flat, 1 is swollen and about to break, 2 is white. -1 never breaks.
func _surf(row: int, lane: int, beat: int) -> int:
	var c := _water(row, lane)
	return posmod(int(c) + beat, 3) if c in "012" else -1


# Pure outcome of one hand. The search below and the player share it.
func pull(now: Dictionary, aim: int, open: bool) -> Dictionary:
	var next := {"row": now.row, "lane": now.lane, "beat": now.beat + 1,
		"water": now.water, "bumps": now.bumps, "what": ""}
	var c := _water(now.row, now.lane)
	var lane: int = now.lane + int(c == ">") - int(c == "<")
	if not open:
		if lane >= 0 and lane <= 4 and _water(now.row, lane) != "#":
			next.lane = lane
		if _surf(now.row, next.lane, next.beat) == 2:
			next.water = mini(FULL, now.water + 1)
			next.bumps += 1
			next.what = "washed"
		else:
			next.water = maxi(0, now.water - 1)
			next.what = "bailed" if now.water else ("drifted" if next.lane != now.lane else "held")
		return next
	if now.water >= FULL:
		next.beat = now.beat
		next.what = "full"
		return next
	lane += aim
	if lane < 0 or lane > 4 or _water(now.row + 1, lane) == "#":
		next.water = mini(FULL, now.water + 1)
		next.bumps += 1
		next.what = "reef"
	elif _surf(now.row + 1, lane, next.beat) == 2:
		next.water = mini(FULL, now.water + 2)
		next.bumps += 1
		next.what = "surf"
	else:
		next.row = now.row + 1
		next.lane = lane
		next.what = "home" if next.row == HOME else ("carried" if c in "<>" else "rowed")
	return next


func _signal(key: Key, direction: int) -> void:
	var n: Dictionary = s.narrows
	if n.home:
		if key == KEY_TAB:
			n.home = false
			n.flash = 0
		elif key == KEY_ENTER:
			s.ferried = true
			s.waves_taken = int(n.bumps)
			s.erase("narrows")
			s.echo = "漁船讓開水道，三下敲聲一路跟到船尾。"
		return
	if key == KEY_T:
		_begin()
	elif key == KEY_TAB:
		if n.flash:
			n.flash = 0
		elif n.log.is_empty():
			s.erase("narrows")
			_undo()
			s.helm = 0
		else:
			var old: Array = n.log.pop_back()
			for i in 5:
				n[["row", "lane", "beat", "water", "bumps"][i]] = old[i]
			n.aim = 0
			n.open = true
	elif n.row == HOME:
		if key == KEY_SPACE:
			n.flash = mini(n.flash + 1, 6)
		elif key == KEY_ENTER:
			if n.flash == 3:
				n.home = true
			else:
				s.notice = ["船上沒有光，他只聽見浪聲。", "他站起來張望，又坐了回去。",
					"他舉起槳，等著還沒來的那一下。"][n.flash] if n.flash < 3 else "閃得太多，他以為前面有礁。"
				n.flash = 0
	elif direction:
		n.aim = clampi(n.aim + direction, -1, 1)
		n.open = true
	elif key == KEY_SPACE:
		n.open = not n.open
	elif key == KEY_ENTER:
		var after := pull(n, n.aim, n.open)
		if after.what == "full":
			s.notice = "水淹到膝蓋，他划不動。先遮燈。"
			return
		n.log.append([n.row, n.lane, n.beat, n.water, n.bumps])
		# A long wait must not grow the save for ever.
		if n.log.size() > 60:
			n.log.pop_front()
		for item in ["row", "lane", "beat", "water", "bumps"]:
			n[item] = after[item]
		n.aim = 0
		n.open = true
		match after.what:
			"reef":
				s.notice = "船頭撞上暗礁，他用槳撐了回來。"
			"surf":
				s.notice = "碎浪把他打回原處，灌進半船水。"
			"washed":
				s.notice = "浪在船邊碎開，又潑進一桶水。"
			"bailed":
				s.echo = "他低頭舀水，船身浮起來一點。"
			"drifted":
				s.echo = "他收著槳，船讓水流帶開一道。"
			"held":
				s.echo = "他停槳等浪，一直望著你的燈。"
			"carried":
				s.echo = "他追著光划，水流又推了一道。"
			"rowed":
				s.echo = "「看見了！」他朝光划過一道浪。"


# The next key of a shortest dry passage, or of any passage when none is left.
func pilot_key() -> Key:
	var n: Dictionary = s.narrows
	if n.home:
		return KEY_ENTER
	if n.row == HOME:
		return KEY_SPACE if n.flash < 3 else (KEY_ENTER if n.flash == 3 else KEY_TAB)
	var hand := pilot_hand()
	if hand.is_empty():
		return KEY_T
	if n.open != hand[1]:
		return KEY_SPACE
	if hand[1] and n.aim != hand[0]:
		return KEY_RIGHT if n.aim < hand[0] else KEY_LEFT
	return KEY_ENTER


# [aim, lamp open], empty when the skiff is already home.
func pilot_hand() -> Array:
	for dry in [true, false]:
		var line := [[s.narrows, []]]
		var seen := {}
		while not line.is_empty():
			var item: Array = line.pop_front()
			for hand in [[-1, true], [0, true], [1, true], [0, false]]:
				var after := pull(item[0], hand[0], hand[1])
				if after.what == "full" or (dry and after.bumps > item[0].bumps):
					continue
				var first: Array = item[1] if item[1] else hand
				if after.row == HOME:
					return first
				var id := [after.row, after.lane, after.beat % 3, after.water]
				if not seen.has(id):
					seen[id] = true
					line.append([after, first])
	return []


# Where the lamp may point, for the mouse. pilot_aimed() is the matching state.
func pilot_frame(aim: int) -> Rect2:
	var p := _lit(aim)
	return Rect2(p - Vector2(58, 26), Vector2(116, 52))


func pilot_aimed(aim: int) -> Dictionary:
	var n: Dictionary = s.narrows.duplicate(true)
	n.aim = aim
	n.open = true
	return n


func _far(row: int) -> float:
	return lerpf(1.0, 0.54, row / 5.0)


func _sea(row: int, lane: int) -> Vector2:
	return Vector2(534 + (lane - 2) * 168 * _far(row), 346 + 270 * pow(1 - row / 5.0, 1.12))


func _lit(aim: int) -> Vector2:
	var p := _sea(s.narrows.row + 1, s.narrows.lane + aim)
	return Vector2(clampf(p.x, 130, 938), p.y)


func _shape(ui, p: Vector2, k: float, points: Array, ink: Color) -> void:
	var body := PackedVector2Array()
	for v: Vector2 in points:
		body.append(p + v * k)
	ui.draw_colored_polygon(body, ink)


func _glow(ui, p: Vector2, k: float, lit: bool) -> void:
	if lit:
		for i in 5:
			ui.draw_circle(p, (62 - 11 * i) * k, Color(AMBER, 0.05 + 0.025 * i), true, -1, true)
	ui.draw_rect(Rect2(p - Vector2(5, 7) * k, Vector2(10, 14) * k), Color("fff0bd") if lit else Color("3b3a35"))
	_shape(ui, p, k, [Vector2(-8, -7), Vector2(0, -14), Vector2(8, -7)], RUST)
	ui.draw_line(p + Vector2(-8, 8) * k, p + Vector2(8, 8) * k, RUST, 3 * k, true)


func _rock(ui, p: Vector2, k: float, kind: int, age: float) -> void:
	var peak := 44.0 + 8 * posmod(kind, 3)
	var lean := -14.0 + 9 * posmod(kind, 4)
	_shape(ui, p, k, [Vector2(-66, 12), Vector2(-52, -20), Vector2(lean - 16, -peak + 14), Vector2(lean, -peak),
		Vector2(lean + 26, -peak * 0.62), Vector2(50, -22), Vector2(66, 12)], Color("050a0f"))
	_shape(ui, p, k, [Vector2(lean, -peak), Vector2(lean + 26, -peak * 0.62), Vector2(20, 4), Vector2(lean + 3, -18)], Color("1b2c33"))
	ui.draw_polyline(PackedVector2Array([p + Vector2(-52, -20) * k, p + Vector2(lean - 16, -peak + 14) * k,
		p + Vector2(lean, -peak) * k, p + Vector2(lean + 26, -peak * 0.62) * k]), Color(PALE, 0.5), 1.6, true)
	for i in 6:
		var x := -60.0 + 24 * i
		var r := (11 + 3 * sin(age * 2.4 + i * 1.9 + kind)) * k
		ui.draw_arc(p + Vector2(x, 13) * k, r, PI, TAU, 14, Color(ui.CREAM, 0.75), 2.6 * k, true)


func _breaker(ui, p: Vector2, k: float, state: int, age: float) -> void:
	match state:
		0:
			for i in 2:
				ui.draw_line(p + Vector2(-34 + 12 * i, -3 + 9 * i) * k, p + Vector2(22 + 12 * i, -3 + 9 * i) * k, Color(PALE, 0.5), 1.6, true)
		1:
			_shape(ui, p, k, [Vector2(-60, 12), Vector2(-40, -10), Vector2(-14, -30), Vector2(12, -32),
				Vector2(38, -14), Vector2(60, 12)], Color("2e7380"))
			ui.draw_polyline(PackedVector2Array([p + Vector2(-60, 12) * k, p + Vector2(-40, -10) * k,
				p + Vector2(-14, -30) * k, p + Vector2(12, -32) * k, p + Vector2(38, -14) * k, p + Vector2(60, 12) * k]), PALE, 2.6 * k, true)
			for i in 3:
				ui.draw_line(p + Vector2(-20 + 17 * i, -20) * k, p + Vector2(-27 + 19 * i, 6) * k, Color(PALE, 0.45), 1.5, true)
		2:
			for i in 9:
				var foam := p + Vector2(-54 + 13.5 * i, 4 - 15 * sin(i * PI / 8) - 5 * posmod(i, 2)) * k
				ui.draw_circle(foam, (10 + 4 * posmod(i * 5, 3)) * k, Color(ui.CREAM, 0.88), true, -1, true)
			for i in 11:
				var way := Vector2.from_angle(-PI * (0.12 + 0.076 * i))
				ui.draw_circle(p + way * (36 + 12 * posmod(i * 7, 3) + 3 * sin(age * 6 + i)) * k, 2.2 * k, ui.CREAM, true, -1, true)


func _drift(ui, p: Vector2, k: float, way: int, age: float) -> void:
	for i in 3:
		var at := p + Vector2(way * (-34 + 26 * i + 7 * sin(age * 2.0)), -8 + 9 * i) * k
		ui.draw_line(at - Vector2(way * 26, 0) * k, at, Color(PALE, 0.85), 2.4 * k, true)
		for side in [-1, 1]:
			ui.draw_line(at, at + Vector2(-way * 9, side * 6) * k, PALE, 2.4 * k, true)


func _skiff(ui, p: Vector2, k: float, pose: String, lit: bool, water: int, coat: Color, age: float) -> void:
	var at := p + Vector2(0, 2.5 * sin(age * 2.1 + p.x)) * k
	var swing := 9 * sin(age * 3.0)
	if pose == "row":
		for side in [-1, 1]:
			ui.draw_line(at + Vector2(side * 5, -20) * k, at + Vector2(side * 62, 9 + swing) * k, Color("c79a62"), 3 * k, true)
			ui.draw_line(at + Vector2(side * 52, 5 + swing) * k, at + Vector2(side * 66, 11 + swing) * k, ui.CREAM, 5 * k, true)
	# At the oars he throws his weight against the swell.
	var brace := 5 * sin(age * 3.0) if pose == "row" else 0.0
	_shape(ui, at, k, [Vector2(-10, -4), Vector2(-8 + brace, -30), Vector2(7 + brace, -30), Vector2(10, -4)], coat)
	ui.draw_circle(at + Vector2(brace, -37) * k, 7 * k, Color("b98260"), true, -1, true)
	_shape(ui, at, k, [Vector2(-14 + brace, -40), Vector2(brace, -51), Vector2(14 + brace, -40)], Color("d9bd83"))
	match pose:
		"wave":
			ui.draw_line(at + Vector2(-7, -26) * k, at + Vector2(-25, -50 + swing * 0.5) * k, coat, 5 * k, true)
		"bail":
			ui.draw_line(at + Vector2(6, -25) * k, at + Vector2(27, -14 + swing * 0.5) * k, coat, 5 * k, true)
			ui.draw_rect(Rect2(at + Vector2(23, -18 + swing * 0.5) * k, Vector2(12, 10) * k), Color("8a6032"))
	_shape(ui, at, k, [Vector2(-49, -9), Vector2(49, -9), Vector2(33, 13), Vector2(-31, 13)], Color("71422e"))
	ui.draw_line(at + Vector2(-51, -9) * k, at + Vector2(51, -9) * k, Color("d59a63"), 3.4 * k, true)
	if water:
		ui.draw_line(at + Vector2(-40, -5) * k, at + Vector2(-40 + 27 * water, -5) * k, Color("8ed8dd"), 6 * k, true)
	ui.draw_line(at + Vector2(39, -9) * k, at + Vector2(39, -34) * k, Color("8a6032"), 2.4 * k, true)
	_glow(ui, at + Vector2(39, -40) * k, 0.62 * k, lit)
	for i in 3:
		ui.draw_line(p + Vector2(-46 + 9 * i, 16 + 5 * i) * k, p + Vector2(46 - 9 * i, 16 + 5 * i) * k, Color(PALE, 0.55 - 0.13 * i), 2, true)


func _storm(ui, age: float) -> void:
	for i in 8:
		ui.draw_rect(Rect2(72, 147 + i * 23, 924, 24), Color("060d18").lerp(Color("17364a"), i / 7.0))
	ui.draw_circle(Vector2(742, 211), 25, Color("c8d4c5aa"), true, -1, true)
	for i in 9:
		var c := Vector2(128 + 101 * i, 205 + 15 * sin(i * 2.3))
		_shape(ui, c, 1.0, [Vector2(-56, 10), Vector2(-34, -12), Vector2(3, -21), Vector2(36, -9), Vector2(56, 11), Vector2(3, 21)], Color("0a1522e6"))
		ui.draw_line(c + Vector2(-34, -12), c + Vector2(3, -21), Color(PALE, 0.17), 1.5, true)
	for i in 13:
		ui.draw_rect(Rect2(72, 330 + i * 29, 924, 30 if i < 12 else 36), Color("123a4a").lerp(Color("051720"), i / 12.0))
	for i in 15:
		var y := 335 + 1.55 * i * i + 3.5 * i
		var crest := PackedVector2Array()
		for j in 34:
			crest.append(Vector2(72 + 28 * j, y + (1 + i * 0.3) * sin(j * 0.72 + i * 1.7 + age * (0.8 + 0.05 * i))))
		ui.draw_polyline(crest, Color(PALE, 0.12 + 0.012 * i), 1.3, true)


func _rain(ui, age: float) -> void:
	for i in 66:
		var x := 92 + fposmod(i * 137.5 - age * 90, 890)
		var y := 153 + fposmod(i * 83.3 + age * 420, 500)
		ui.draw_line(Vector2(x, y), Vector2(x - 7, y + 24), Color(PALE, 0.2), 1.1, true)


func _draw_narrows(ui, age: float) -> void:
	var n: Dictionary = s.narrows
	_storm(ui, age)
	if n.home:
		_draw_reunion(ui, age)
		return
	var last: bool = n.row == HOME
	var hand := Vector2(207, 590)
	if last:
		if n.flash:
			_shape(ui, Vector2.ZERO, 1.0, [hand, Vector2(478, 322), Vector2(560, 366)], Color(AMBER, 0.20))
	elif n.open:
		var goal := _lit(n.aim)
		var wide := 62 * _far(n.row + 1)
		_shape(ui, Vector2.ZERO, 1.0, [hand, goal + Vector2(-wide * 0.7, -14), goal + Vector2(wide, 12)], Color(AMBER, 0.24))
		_shape(ui, goal, wide / 62, [Vector2(-66, 0), Vector2(-42, -15), Vector2(0, -21), Vector2(42, -15), Vector2(66, 0),
			Vector2(42, 15), Vector2(0, 21), Vector2(-42, 15)], Color(AMBER, 0.34))
	for row in range(HOME, -1, -1):
		var k := _far(row)
		for lane in range(-1, 6):
			var p := _sea(row, lane)
			if lane < 0 or lane > 4:
				if row >= 3:
					_rock(ui, p, k, row + lane, age)
				continue
			var c := _water(row, lane)
			if c == "#":
				_rock(ui, p, k, row * 3 + lane, age)
			elif c in "<>":
				_drift(ui, p, k, 1 if c == ">" else -1, age)
			elif c in "012":
				_breaker(ui, p, k, _surf(row, lane, n.beat), age)
		if row == HOME:
			var beat := fposmod(age, 3.6) / 0.6
			var lit := not last and (age <= 0.0 or (beat < 3.0 and fposmod(beat, 1.0) < 0.65))
			_skiff(ui, _sea(HOME, 2) + Vector2(0, -14), 0.72, "wave", lit, 0, Color("a84530"), age)
		if row == n.row and not last:
			var at := _sea(row, n.lane)
			var under := _water(row, n.lane)
			_skiff(ui, at, k, "bail" if n.water >= FULL or not n.open else "row", true, n.water, Color("4b8a91"), age)
			# The hull hides the stream it floats on. Repeat it in front of the bow.
			if under in "<>":
				_drift(ui, at + Vector2(0, 31) * k, k, 1 if under == ">" else -1, age)
	if last:
		_skiff(ui, Vector2(534, 432), 0.86, "wait", true, n.water, Color("4b8a91"), age)
	if not last:
		_bearing(ui, n)
	_rain(ui, age)
	# Kit leans over the rail with the lamp, nearest of all.
	ui.draw_rect(Rect2(72, 681, 924, 11), Color("8a6032"))
	ui.draw_line(Vector2(72, 681), Vector2(996, 681), AMBER, 2, true)
	for i in 10:
		ui.draw_rect(Rect2(95 + 97 * i, 692, 9, 20), Color("55402f"))
	_shape(ui, Vector2(142, 681), 1.0, [Vector2(-34, 0), Vector2(-27, -62), Vector2(-10, -76), Vector2(17, -73), Vector2(29, 0)], Color("28384a"))
	ui.draw_line(Vector2(153, 616), Vector2(203, 607), Color("35485c"), 13, true)
	ui.draw_circle(Vector2(148, 590), 15, Color("cf9a76"), true, -1, true)
	_shape(ui, Vector2(148, 584), 1.0, [Vector2(-18, 0), Vector2(-12, -14), Vector2(10, -14), Vector2(24, 0)], Color("151e2b"))
	_glow(ui, hand, 1.25, n.flash > 0 if last else n.open)
	_deckhand(ui, Vector2(944, 681), n.row, age)
	# While she waits the steamer ships water of her own, a little more each hand.
	var wash: float = 5.0 * mini(n.beat, 10)
	for i in int(ceilf(wash / 7.0)):
		var x := 300.0 + 78 * i
		ui.draw_arc(Vector2(x + 5 * sin(age * 1.6 + i), 686), 9 + 2 * sin(age * 2.3 + i * 1.4), PI, TAU, 12, Color(ui.CREAM, 0.72), 2.4, true)
		ui.draw_line(Vector2(x, 689), Vector2(x, 697 + 6 * (0.5 + 0.5 * sin(age * 3 + i * 2))), Color("8ed8dd"), 2.2, true)
	ui._text(98, 189, "礁縫夜航　·　第 %02d 手　·　吃浪 %d 次" % [n.beat + 1, n.bumps], 24, ui.GOLD)
	ui._text(804, 189, "引水情節為虛構", 20, PALE)
	_draw_pilot_notes(ui, age)


# A sailor leans against the roll and coils a rope. The coil goes up as the
# skiff nears the lamp, ready to be thrown.
func _deckhand(ui, p: Vector2, row: int, age: float) -> void:
	var lean := 5 * sin(age * 1.3)
	var head := p + Vector2(lean * 1.5, -82)
	_shape(ui, p, 1.0, [Vector2(-23, 0), Vector2(-19 + lean, -55), Vector2(-9 + lean, -66), Vector2(13 + lean, -65), Vector2(24, 0)], Color("3d4a45"))
	ui.draw_circle(head, 12, Color("b98260"), true, -1, true)
	_shape(ui, head, 1.0, [Vector2(-14, -4), Vector2(-9, -15), Vector2(10, -15), Vector2(14, -4)], Color("a84530"))
	var raised: bool = row >= 3
	var grip := p + (Vector2(-32 + lean, -96 + 3 * sin(age * 3)) if raised else Vector2(-29 + lean, -34 + 3 * sin(age * 2.6)))
	ui.draw_line(p + Vector2(-12 + lean, -54), grip, Color("4c5b55"), 9, true)
	for i in 3:
		ui.draw_arc(grip + Vector2(0, 5), 7 + 3.5 * i, 0, TAU, 26, Color("d8c08d"), 2.2, true)
	ui.draw_circle(grip, 5, Color("b98260"), true, -1, true)


# The plate box on the steamer's deck: bound with dry cloth, or wearing a short knot.
func _draw_gift(ui, dry: bool, age: float) -> void:
	var box := Rect2(806, 610, 148, 70)
	var cloth := Color("f2e3bd")
	ui.draw_rect(Rect2(784, 680, 192, 9), Color("8a6032"))
	ui.draw_rect(box, Color("6d4032"))
	ui.draw_rect(box.grow(-6), Color("be8a57"), false, 1.5)
	ui.draw_line(Vector2(806, 628), Vector2(954, 628), Color("3a2b20"), 3, true)
	for i in 3:
		var half := 21.0 - 5 * i + 2 * sin(age * 2 + i)
		ui.draw_line(Vector2(880 - half * 4, 694 + 5 * i), Vector2(880 + half * 4, 694 + 5 * i), Color("8ed8dd"), 2, true)
	if dry:
		for x in [840, 920]:
			ui.draw_line(Vector2(x, 610), Vector2(x, 680), cloth, 9, true)
		ui.draw_line(Vector2(806, 650), Vector2(954, 650), cloth, 9, true)
		_shape(ui, Vector2(880, 650), 1.0, [Vector2(0, 0), Vector2(-22, -13), Vector2(-20, 10)], cloth)
		_shape(ui, Vector2(880, 650), 1.0, [Vector2(0, 0), Vector2(22, -13), Vector2(20, 10)], cloth)
		ui.draw_circle(Vector2(880, 650), 6, AMBER, true, -1, true)
	else:
		ui.draw_arc(Vector2(880, 610), 15, PI, TAU, 20, Color("3a2b20"), 5, true)
		var sway := 3 * sin(age * 2)
		ui.draw_line(Vector2(880, 597), Vector2(880 + sway, 640), Color("b99a6b"), 5, true)
		for y in [613, 625]:
			ui.draw_circle(Vector2(880 + sway * 0.5, y), 6, Color("d8c08d"), true, -1, true)
	ui._center(880, 594 if dry else 584, "片箱　乾繩綁緊" if dry else "片箱　短繩結", 18, ui.CREAM)


func _draw_pilot_notes(ui, age: float) -> void:
	var n: Dictionary = s.narrows
	if n.row == HOME:
		_notes(ui, ["一道浪撲熄了哥哥的燈，四下全黑。", "弟弟收起槳，不敢認哪條船是家。", "基特把燈遞來。「你替他哥哥叫。」"])
		ui._text(1056, 430, "你打出的燈號", 24, ui.GOLD)
		for i in 6:
			_glow(ui, Vector2(1084 + 73 * i, 500), 1.2, i < n.flash)
		if not _remark(ui, 594):
			ui._text(1056, 594, "他在等一個只有家人懂的次數。", 23, ui.CREAM)
		ui._text(1056, 650, "空白鍵閃一下，數夠了就停燈。", 21, ui.GOLD)
		return
	_notes(ui, [["守礁的漁夫喊著：「我弟弟在外面！」", "起浪以後，他找不到進來的水道。", "「他只看得見我們的燈。你來引。」"],
		["小船跟著光進了礁區。", "弟弟背對著礁石，全靠你替他看。", "基特把燈舉得更高了。"],
		["哥哥聽見槳聲，喊起他的名字。", "哥哥的燈暗了一下。火苗在抖。", "「快到了，別急著叫他划。」"]][clampi(floori(n.row / 2.0), 0, 2)])
	ui._text(1056, 418, "浪的順序", 23, ui.GOLD)
	for i in 3:
		var p := Vector2(1092 + 154 * i, 474)
		_breaker(ui, p, 0.62, i, age)
		ui._center(p.x, 517, ["平下來", "鼓起來", "碎成白浪"][i], 20, ui.CREAM)
		if i < 2:
			_arrow(ui, p + Vector2(61, 0), Vector2(29, 0), AMBER)
	ui._text(1056, 566, "船裡的水", 23, ui.RED if n.water >= FULL else ui.GOLD)
	for i in FULL:
		var pail := Vector2(1190 + 44 * i, 558)
		_shape(ui, pail, 1.0, [Vector2(-14, -13), Vector2(14, -13), Vector2(10, 12), Vector2(-10, 12)], Color("8ed8dd") if i < n.water else Color("263844"))
		ui.draw_line(pail + Vector2(-15, -13), pail + Vector2(15, -13), AMBER, 2, true)
	ui._text(1336, 566, ["燈朝左前", "燈朝正前", "燈朝右前"][n.aim + 1] if n.open else "燈已遮住", 23, ui.COOL)
	if not _remark(ui, 614):
		ui._text(1056, 614, "只有船底那格的箭頭會推著他走。", 23, ui.CREAM)
	ui._text(1056, 654, "開燈　朝光划，另加水流。划完燈回正。", 21, ui.GOLD)
	ui._text(1056, 688, "遮燈　仍會漂流，等一浪並舀一桶水。", 21, ui.CREAM)


func _draw_reunion(ui, age: float) -> void:
	var n: Dictionary = s.narrows
	for side in [-1, 1]:
		_rock(ui, Vector2(534 + side * 350, 470), 1.45, side + 2, age)
		_rock(ui, Vector2(534 + side * 235, 392), 0.95, side + 5, age)
	for i in 6:
		ui.draw_circle(Vector2(534, 455), 250 - 34 * i, Color(AMBER, 0.035), true, -1, true)
	for i in 9:
		var half := 220 - 19 * i + 9 * sin(age * 1.7 + i)
		ui.draw_line(Vector2(534 - half, 562 + 15 * i), Vector2(534 + half, 562 + 15 * i), Color(AMBER, 0.42 - 0.035 * i), 3, true)
	_skiff(ui, Vector2(424, 520), 2.0, "wave", true, 0, Color("a84530"), age)
	_skiff(ui, Vector2(638, 532), 2.0, "wave", true, mini(n.water, 1), Color("4b8a91"), age)
	if n.bumps == 0:
		ui.draw_polyline(PackedVector2Array([Vector2(505, 506), Vector2(527, 526), Vector2(548, 518)]), ui.CREAM, 4, true)
	else:
		# The swamped skiff hangs on a doubled tow line, and the line drips.
		for i in 2:
			ui.draw_line(Vector2(505, 504 + 7 * i), Vector2(556, 513 + 7 * i), Color("b99a6b"), 4, true)
		for i in 3:
			var fall := fposmod(age * 26 + i * 9, 27)
			ui.draw_circle(Vector2(515 + 15 * i, 521 + fall), 2.2, Color("8ed8dd"), true, -1, true)
	_rain(ui, age)
	ui._text(98, 189, "燈下　·　兩條船綁在一起", 24, ui.GOLD)
	_notes(ui, ["第三下剛落，弟弟就划了過來。", "哥哥拉住他的船，拳頭敲了三下船板。", "「小時候起霧，他就這樣叫我回家。」"])
	ui._text(1056, 438, "小船乾的。大船等候時進水了。" if n.bumps == 0 else ("弟弟擰著濕袖子，笑得比浪還大聲。" if n.bumps < 4 else "弟弟渾身濕透，抱著哥哥不肯放手。"), 23, ui.CREAM)
	ui._text(1056, 488, "引水 %02d 手　　吃浪 %d 次" % [n.beat, n.bumps], 23, ui.COOL)
	for i in 3:
		_glow(ui, Vector2(1090 + 82 * i, 570), 1.5, true)
	var dry: bool = n.bumps == 0
	_draw_gift(ui, dry, age)
	ui._text(1056, 654, "弟弟遞來乾布繩。「拿去綁緊箱子。」" if dry else "長繩要拖小船，哥哥割下一截短結。", 23, ui.GOLD)
	ui._text(1056, 694, "零吃浪　片箱若受潮，換片少慢一秒。" if dry else "短結留作紀念。碼頭的燈已經熄了。", 21, PALE)


# Lay the lamp's bearing over the water, after the near rocks have been drawn.
# The flat / swollen / breaking cycle is still the player's to read.
func _bearing(ui, n: Dictionary) -> void:
	var stream := _water(n.row, n.lane)
	var shift := int(stream == ">") - int(stream == "<")
	var toward: int = n.lane + shift + (int(n.aim) if n.open else 0)
	var row: int = n.row + int(n.open)
	if not n.open and (toward not in range(5) or _water(row, toward) == "#"):
		toward = n.lane
	# Mark the three bearings in perspective. They include the current at
	# the boat's present cell. Don't tell the pilot which wave to cross.
	if n.open:
		for aim in [-1, 0, 1]:
			var lane: int = n.lane + shift + aim
			if lane < 0 or lane > 4 or lane == toward:
				continue
			var dot := _sea(row, lane)
			ui.draw_circle(dot, 7.0, Color(DEEP, 0.84))
			ui.draw_circle(dot, 4.0, Color(PALE, 0.78))
	var target := _sea(row, clampi(toward, 0, 4))
	var hit := toward not in range(5) or _water(row, toward) == "#"
	var tag := "將撞礁" if hit else ("落點" if n.open else "等浪")
	var tint: Color = ui.RED if hit else ui.GOLD
	var where := target + Vector2(0, -29)
	for i in 4:
		var a := i * PI / 2.0
		ui.draw_arc(target, 23, a - 0.52, a + 0.52, 12, tint, 2.4, true)
	ui.draw_rect(Rect2(where - Vector2(28, 21), Vector2(56, 27)), Color("071729db"))
	ui._center(where.x, where.y, tag, 18, tint)
	var drift: String = {"<": "流往左", ">": "流往右"}.get(stream, "無橫流")
	ui._text(103, 244, "第 %d 道　·　船底這格%s" % [n.row + 1, drift], 21, ui.CREAM)
	var wave := _surf(row, toward, n.beat) if not hit else -1
	var sea: String = ["平下來", "鼓起來", "碎成白浪"][wave] if wave >= 0 else "靜水"
	ui._text(103, 278, "照這樣划會撞礁。改道，或遮燈漂流。" if hit else "現在　" + sea + ("　→　抵達時　" + ["鼓起來", "碎成白浪", "平下來"][wave] if wave >= 0 else "　·　抵達時仍是靜水"), 20, tint)
