extends RefCounted
## A loose-leaf album. Choices are retained alongside the measurements.
## Conversations and the assistant's correspondence are original fiction.

const FORECAST := ["半偏折　0.87″", "完整偏折　1.75″", "先留一個問號"]
const PLATES := ["college", "eclipse", "january", "catalogue", "steamer", "port", "shore", "sundy",
	"clockwork", "return", "glass", "shelter", "bench", "interval", "brazil", "paper", "hall", "november", "lamp"]
const PRINT_PATH := "res://v3/campaign/prints/%s.jpg"
const FRAME := Rect2(72, 154, 776, 536.41)
const LARGE := Rect2(225, 17, 1150, 794.94)
const PEN := Color("1a3041")
const SEAL := Color("933422")
const LEAD := Color("3b504e")
const REVISION := ["我改變了想法", "我還是那樣想", "我的底片還不足以回答"]
const NUMBERS := ["0.87″", "1.75″", "?"]
var enlarged := false
var january := 2
var glass := 0
var minutes := 0
var word := -1
var beacon := false
var glimpse := "none"
var pages := []
var s := {"page": 0, "cursor": 0, "choices": {}}
var art := {}


func _init(name: String, facts: Dictionary) -> void:
	january = facts.get("forecast", 2)
	glass = facts.get("glass", 0)
	minutes = facts.get("variables_minutes", 0)
	# What was said in January, what Kit saw and what the glass kept are three
	# separate facts. An older book has no answer, so nobody quotes one back.
	word = facts.get("kit_word", -1)
	beacon = facts.get("beacon", false)
	glimpse = facts.get("glimpse", "none")
	var r: Dictionary = facts.get("reading", {"n": 0})
	match name:
		"invitation":
			_leaf("college", "劍橋天文台　·　一月", "第六張椅子", "你到的時候，桌邊已經坐滿了人。基特把自己的星表挪開，從隔壁拖來一張椅子。", "「他們找一雙好眼睛。我說，你連我漏寫的小數點都找得到。」")
			_leaf("eclipse", "亞瑟・愛丁頓", "白晝裡的星星", "「五月二十九日，月亮會替我們遮住太陽。等天空暗下來，請你把附近的星光留在玻璃上。」", "日食片和普通夜空的底片相較，星像若向外偏了一點，就能估算光經過太陽時彎了多少。")
			_leaf("january", "艾許比　·　寫在信封背後", "先寫下來", "「我的賭注是 0.87 角秒。有人算出兩倍。等照片到了，我怕自己會說，早就知道了。」", "他在數字旁簽上日期，把鉛筆遞給你。這一頁會留到十一月。", "forecast", ["跟艾許比押一樣　　0.87″", "我押兩倍　　　　　1.75″", "先留一個問號"])
			_leaf("catalogue", "基特　·　觀測助理", "借你三個晚上", "「望遠鏡借你三晚，回來也借我三晚。我想知道一顆星多久暗一次。你先試試手，這幾片玻璃被我動過手腳。」", "他走到門口又折回來。「還有日冕。等天全黑了，你敲三下，讓我到目鏡前看六秒，行嗎？」", "kit_word", ["替你留六秒", "我不能先答應"])
		"passage":
			_leaf("steamer", "利物浦　·　三月", "兩份清單", "汽笛響過，岸上的人影已經小得看不清。船艙裡多了一只貼著『索布拉爾』的箱子。", "兩隊將在馬德拉分開。巴西的隊伍會帶兩套望遠鏡，你與愛丁頓和柯廷罕則前往幾內亞灣。" + _aboard())
			_leaf("port", "寄往巴西的明信片", "如果底片不一樣", "「到時候，總得知道他們在怎樣的條件下拍的。」基特拿出背面只剩一行空位的明信片。", "要請另一隊在回信裡特別說明什麼？", "request", ["鏡筒有沒有受熱", "能不能再寄一張原片", "兩架鏡各自看見了什麼"])
		"shore":
			var packing := "棉紙還乾著。" if facts.get("damp", facts.squalls) == 0 else "棉紙還濕著，先攤在岸上曬。"
			var lamp := "旁邊多了三個墨點。繞道那晚，遠處的信號燈就是這樣，閃三下，停一會兒。" if beacon else ""
			_leaf("shore", "聖安東尼奧　·　四月二十三日", "海水退下去以後", "接駁艇離岸還有一段路。幾個人涉水接住沉重的木箱，先把玻璃片一箱一箱抬上乾地。", "「餘煤 %d 格，碰過 %d 次大浪。%s」基特把這一行補在航海日誌末尾。%s" % [facts.fuel, facts.squalls, packing, lamp])
			_leaf("sundy", "桑地種植園　·　普林西比", "照片外面的人", "陰影到了樹梢，帳棚才搭好。基特翻遍乘客名簿，找不到替他們抬箱、清出場地的人的名字。", "「我們不知道名字。至少可以記下他們做了什麼。」他在自己的工作簿上，另起一頁。")
			_leaf("clockwork", "柯廷罕　·　鐘錶匠", "只夠修一件", "「乾艙裡保住了%s。剩下這片黃銅，打個片架，或替鏡軸做一只套筒。」" % ("備用發條" if facts.cargo == "spring" else "遮光罩"), "「先別急著剪。把機座調平，用油燈走一遍光路，再拿昨天的雲練練看。」" + _rehearsal())
		"rain":
			_leaf("return", "五月二十九日　·　復光後", "有人忘了抬頭", "「你看清日冕了嗎？」你問。愛丁頓停下手。「只看了一眼。那幾分鐘，我一直在換片。」", "雨又落下來，基特把最後一個片袋收進外套。" + _after_rain())
			var count: int = facts.get("glass", 0)
			if count:
				_leaf("glass", "你的四只片匣", "封條上的筆跡", "基特在片箱上綁了兩條繩。裡面有你封好的 %d 張玻璃，還有一本被水泡皺的紀錄。" % count, "底片先在暗房顯影。搖動藥盤，讓顯影液流過左右兩邊。之後才能在比較儀上找出星光。" + ("紀錄最後一頁是基特畫的日冕，旁註「憑記憶，不可量」。" if glimpse == "seen" else ""))
			else:
				_leaf("shelter", "四只空片匣", "鏡頭始終蓋著", "全食過去，你沒有帶回照片。基特把時間和雲勢照樣寫進觀測簿。" + ("頁角有他憑記憶畫的日冕。" if glimpse == "seen" else ""), "可以回到拍攝前重新嘗試。若要帶著空片匣回去，仍可完成牛津練習、變星調查與倫敦答辯。", "empty", ["再試一次拍攝", "如實帶回空片匣"])
		"oxford":
			_leaf("bench", "回到英國　·　夏季", "比灰塵還小", "測微器的鼓輪只要轉動一格，頭頂兩片星空的差距就變了。艾許比從抽屜裡取出五張校驗片。", "「我把平移、轉角、熱脹都混進去了。若你能把它們分開，我才敢把日食片交給你。」")
		"winter":
			_leaf("interval", "劍橋　·　九月", "另一本簿子", "門邊有個人，懷裡抱著你在一月見過的那本星表。借用簿上有三行空白。", "「我想知道它多久暗一次。要是週期算得準，連錯過的夜晚也能推回去。那三個晚上，現在輪到我借了嗎？」" + _bookmark())
		"brazil":
			var note: String = ["回信第一行就寫著鏡筒受熱的事。", "郵包裡夾了一張邊緣失焦的接觸印樣。", "他們照你的請求，把兩套儀器的結果分列兩欄。"][facts.get("request", 0)]
			_leaf("brazil", "十月來信　·　索布拉爾", "同一片天空", note + "巴西隊的四吋鏡拍出清楚星點，攝星鏡的影像卻像一枚枚氣泡。", "兩套儀器得出了不同數字。那張被你摺成兩半的明信片，就夾在最上頭。")
			_leaf("paper", "清晨　·　排字房的來電", "留給明早的一行字", "編輯等著把明天的鉛字排好。基特問，聽眾走出會場時，你希望他們先記得什麼？", "寫在電報邊上的這行話，會跟著你的答辯一起送印。", "headline", ["星光在太陽旁轉了彎", "讓兩架鏡子各自說話", "我們還要再看一次"])
		"hearth":
			var agrees: bool = facts.agrees
			var wording: String = ["星光在太陽旁轉了彎", "讓兩架鏡子各自說話", "我們還要再看一次"][facts.headline]
			_leaf("hall", "伯靈頓大樓　·　十一月六日", "散場", "報童從門廊鑽進來。第一張校樣上印著「%s」。" % wording, "他請你在旁邊補上誤差。你翻到原始紀錄，找到了那一行。" if agrees and r.n else ("你把未量到的部分留白，註明這一行要向另一隊求證。" if agrees else "席間的答覆和底稿對不上。校樣退回來，空白處有人寫了一句，請附上原片。"))
			_leaf("november", "一月的信封　·　十一月的鉛筆", "請別把它擦掉", "艾許比讀出你年初寫下的「%s」。他在自己的 0.87 旁又寫了一行日期。" % FORECAST[january], "「我以為改口會很難。奇怪，有你看著，反而容易了。」你的第二行要寫什麼？", "revision", REVISION)
			var credit: bool = facts.get("variables_promise") == "credit"
			_leaf("lamp", "劍橋　·　那張椅子", "下一次極小", "桌上放著印有你和基特名字的變星報告。" if credit else "你按約定把原簿交還基特。封面只寫著他的名字。", "他在新一頁寫下灰雀下次變暗的時刻。" + _next_time() + "這一回，換你從隔壁拖來椅子，先在門框上敲三下。")


func _aboard() -> String:
	match word:
		0: return "基特把舊懷錶塞給你，閉上眼睛數六秒。睜開時，他數快了一秒。"
		1: return "基特沒再提日冕。他拿空片匣練換手，掉了一次，趕緊看你有沒有聽見。"
	return "基特靠著欄杆，拿舊懷錶對浪頭，對了半天也對不上。"


func _rehearsal() -> String:
	match word:
		0: return "基特要你敲三下片箱，自己從帳棚另一頭快步走來。「七步。別提早敲。」"
		1: return "基特說，營地太吵，要叫他就敲三下片箱。說完又補一句：「換片也一樣。」"
	return "基特說，營地太吵，要叫他就敲三下片箱。"


func _after_rain() -> String:
	match glimpse:
		"seen":
			var seen := "「它的邊不是圓的。」他說得很慢，像在讀一個印錯的字。"
			match word:
				0: return seen + "他又看了看錶。「六秒，一秒也沒少。」"
				1: return seen + "停了停，他又說：「你不是說不能先答應嗎？」"
			return seen + "停了停，他又說：「我聽見你敲了。」"
		"cloud":
			return "「我只看見雲。」他說，「可是你敲的時候，我跑得好快。」他的鞋帶到現在還鬆著。"
		"cut":
			return "「我才剛湊上去，你就叫我讓開。」他先替你把片箱扣好，才又說：「我知道，你要用望遠鏡。」"
	match word:
		0: return "「我一直在聽那三下。」他說完，低頭去解一個早就解開的繩結。"
		1: return "「你一月就說過了，所以我沒有等。」他把帳布拉平，過了一會兒才承認：「等了一下。」"
	return "「我只聽見鳥忽然不叫了。」整場日食，他都背對著天，替大家看錶。"


func _bookmark() -> String:
	match glimpse:
		"seen": return "星表裡夾著他畫的日冕，有一處擦了又畫，紙都薄了。"
		"cloud": return "星表裡夾著一張塗滿灰色的紙，角落寫著「六秒，雲」。"
		"cut": return "星表裡夾著一張紙，只畫了一個圓。旁邊的空白，他沒有補。"
	return "這次，他先把日期寫好了。" if word == 0 else ""


func _next_time() -> String:
	match glimpse:
		"seen": return "「日冕我已經記不全了。」他說，「忘掉的地方，我就空著。」"
		"cloud": return "「我會算下一次日全食，」他說，「那天的雲，我可算不出來。」"
		"cut": return "「下次日全食，咱們還去嗎？」他看看你，「那次換你替我看錶。」"
	match word:
		0: return "「下次日全食，咱們還去嗎？」他沒有看你，「這次我自己帶望遠鏡。」"
		1: return "「下次日全食，咱們還去嗎？」他問得很小聲，「現在答應，會太早嗎？」"
	return "「下次日全食，咱們還去嗎？」他說，「我想抬頭看一次。」"


func _leaf(plate: String, heading: String, line: String, a: String, b: String, field := "", options := []) -> void:
	pages.append([plate, heading, line, a, b, field, options])


func title() -> String:
	return pages[s.page][2]


func objective() -> String:
	return pages[s.page][1]


func hint() -> String:
	return "可以往回翻，再改寫這封信。" if s.page else "這一頁會跟著你的觀測簿，直到散場。"


func controls() -> Array:
	if enlarged:
		return [[KEY_SPACE, "收起版畫"], [KEY_TAB, "回到信裡"]]
	var keys := []
	var choice: bool = not pages[s.page][6].is_empty()
	if choice:
		keys = [[KEY_LEFT, "上一項"], [KEY_RIGHT, "下一項"]]
	if s.page:
		keys.append([KEY_TAB, "回上頁"])
	return keys + [[KEY_SPACE, "看版畫"], [KEY_ENTER, "寫下來" if choice else "翻頁"]]


func evidence() -> Dictionary:
	return s.choices.duplicate()


func press(key: Key) -> bool:
	if enlarged or key == KEY_SPACE:
		if key == KEY_SPACE or key == KEY_TAB:
			enlarged = not enlarged
		return false
	var page: Array = pages[s.page]
	var count: int = page[6].size()
	if count and key in [KEY_LEFT, KEY_RIGHT]:
		s.cursor = posmod(s.cursor + (1 if key == KEY_RIGHT else -1), count)
	elif key == KEY_ENTER or (key == KEY_TAB and s.page):
		if count:
			s.choices[page[5]] = s.cursor
		if key == KEY_ENTER and s.page + 1 == pages.size():
			return true
		s.page += 1 if key == KEY_ENTER else -1
		s.cursor = s.choices.get(pages[s.page][5], 0)
	return false


func render(ui, _age: float) -> void:
	var p: Array = pages[s.page]
	if not art.has(p[0]):
		art.clear()
		art[p[0]] = load(PRINT_PATH % p[0])
	if enlarged:
		ui.draw_rect(Rect2(0, 0, 1600, 830), Color("09121c"))
		_print(ui, p[0], LARGE)
		return
	_print(ui, p[0], FRAME)
	ui._text(67, 737, "E X P E D I T I O N    /    1 9 1 9", 16, ui.COOL, ui.LATIN)
	ui._text(710, 737, "%02d   /   %02d" % [s.page + 1, pages.size()], 18, ui.GOLD, ui.MONO)
	# Folded stationery, with the fold outside the text block.
	var paper := Rect2(889, 141, 649, 599)
	ui.draw_rect(Rect2(897, 148, 649, 599), Color("060b11"))
	ui.draw_texture_rect(ui.PAPER, paper, false, Color("faeacb"))
	ui.draw_line(Vector2(904, 141), Vector2(904, 740), Color(SEAL, 0.28), 1.4)
	ui.draw_rect(Rect2(928, 166, 58, 4), SEAL)
	ui._text(928, 213, p[1], 25, SEAL)
	ui.draw_line(Vector2(928, 235), Vector2(1504, 235), Color(PEN, 0.46), 1.4)
	_three(ui, p[0])
	ui.lines(928, 297, p[3], 578, 28, PEN)
	ui.lines(928, 453, p[4], 578, 25, LEAD)
	for i in p[6].size():
		var y: int = 597 + i * 54
		if i == s.cursor:
			ui.draw_rect(Rect2(915, y - 34, 612, 47), Color(SEAL, 0.10))
			ui.draw_rect(Rect2(915, y - 34, 4, 47), SEAL)
			ui.draw_line(Vector2(926, y - 10), Vector2(932, y - 2), SEAL, 3)
			ui.draw_line(Vector2(932, y - 2), Vector2(945, y - 21), SEAL, 3)
		ui._text(958, y, p[6][i], 25, SEAL if i == s.cursor else PEN)


func _three(ui, id: String) -> void:
	# Kit's pencil in the empty corner above the rule. Three knocks, or the
	# three flashes at sea. After totality, a circle for whatever he was given.
	if id == "shore" and beacon:
		for i in 3:
			var dot := Vector2(1450 + i * 21, 206)
			ui.draw_circle(dot, 3.4, SEAL, true, -1, true)
			ui.draw_line(dot + Vector2(-1, -8), dot + Vector2(1, -15), Color(SEAL, 0.62), 1.5, true)
	if id not in ["catalogue", "clockwork", "return", "interval", "lamp"]:
		return
	for i in 3:
		var foot := Vector2(1466 + i * 12, 219 - i)
		ui.draw_line(foot, foot + Vector2(3 + i, -22 + i * 2), Color(PEN, 0.72), 2.0, true)
	if glimpse == "none" or id in ["catalogue", "clockwork"]:
		return
	var at := Vector2(1431, 207)
	ui.draw_arc(at, 9, -0.4, 5.6, 28, Color(PEN, 0.72), 1.7, true)
	if glimpse == "seen":
		for i in 9:
			var ray := Vector2.from_angle(i * TAU / 9.0 + 0.2)
			ui.draw_line(at + ray * 12, at + ray * (16 + (i * 5) % 7), Color(PEN, 0.55), 1.3, true)
	elif glimpse == "cloud":
		for i in 3:
			ui.draw_line(at + Vector2(-16 + i * 3, -5 + i * 6), at + Vector2(13 + i * 2, -7 + i * 6), Color(PEN, 0.55), 1.5, true)


func _print(ui, id: String, frame: Rect2) -> void:
	ui.draw_rect(frame.grow(11), Color("090d15"))
	ui.draw_rect(frame.grow(8), Color("f7eccf"))
	ui.draw_texture_rect(art[id], frame, false)
	var scale := frame.size.x / 800.0
	var corner := frame.position
	# These are the player's own pencil marks. No choice is baked into a print.
	if id == "january" or id == "november":
		var pick: int = s.cursor if id == "january" else january
		var first := corner + Vector2(183, 364) * scale
		ui._text(first.x, first.y, "I.      " + NUMBERS[pick], roundi(31 * scale), PEN)
		if id == "november":
			var last := corner + Vector2(181, 413) * scale
			ui._text(last.x, last.y, "XI.    " + REVISION[s.cursor], roundi(24 * scale), SEAL)
	if glimpse != "none" and id in ["glass", "shelter", "interval"]:
		_bookmark_slip(ui, corner, scale)
	if id == "glass" or id == "interval":
		var pos := corner + Vector2(518, 479) * scale
		var note := "裝入　%d / 4　張" % glass if id == "glass" else "灰雀　%d 分" % minutes
		if id == "interval" and minutes == 0:
			note = "灰雀　？　分"
		ui.draw_rect(Rect2(pos, Vector2(249, 50) * scale), Color("faedca"))
		ui._text(pos.x + 23 * scale, pos.y + 34 * scale, note, roundi(22 * scale), PEN)


func _bookmark_slip(ui, origin: Vector2, scale: float) -> void:
	# The card is a memory. It never enters the sequence of negatives.
	var paper := Rect2(origin + Vector2(32, 347) * scale, Vector2(192, 180) * scale)
	ui.draw_rect(Rect2(paper.position + Vector2(4, 7) * scale, paper.size), Color("0f1a2eb3"))
	ui.draw_texture_rect(ui.PAPER, paper, false, Color("ede1c8"))
	var at := paper.position + Vector2(96, 79) * scale
	for i in 6:
		var y := paper.position.y + (22 + i * 25) * scale
		ui.draw_line(Vector2(paper.position.x, y), Vector2(paper.end.x, y), Color(PEN, 0.14), 1)
	if glimpse != "cloud":
		for i in 5:
			var pen := at + Vector2(sin(i), cos(3 * i)) * scale
			ui.draw_arc(pen, (31 + sin(i * 1.5)) * scale, 0.33 * i, 5.76 + i * 0.4, 46, Color(PEN, 0.42), scale, true)
	if glimpse == "seen":
		for i in 117:
			var a := i * 2.39996
			var direction := Vector2.from_angle(a)
			var ray := (12 + 30 * pow(absf(cos(a + 0.73)), 9) + 6 * sin(i * 6.5)) * scale
			var tip := direction.rotated(0.19 * sin(a * 3.0)) * ray
			var root := at + direction * (33 + cos(i) * 2) * scale
			ui.draw_line(root, root + tip, Color(PEN, 0.32 + 0.18 * sin(i)), scale, true)
	elif glimpse == "cloud":
		for i in 32:
			var edge := at + Vector2(-62 + 12 * sin(i), i * 2.7 - 31) * scale
			ui.draw_line(edge, edge + Vector2(119 + 14 * cos(i * 5), -21 + 9 * sin(i * 9)) * scale, Color(LEAD, 0.28), 2.3 * scale, true)
	var label: String = {"seen": "憑記憶，不可量", "cloud": "六秒，雲", "cut": "五月廿九日"}[glimpse]
	ui._center(at.x, at.y + 83 * scale, label, roundi(19 * scale), SEAL)
