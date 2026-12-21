extends RefCounted
## A loose-leaf album. Choices are retained alongside the measurements.
## Conversations and the assistant's correspondence are original fiction.

const FORECAST := ["半偏折　0.87″", "完整偏折　1.75″", "先留一個問號"]
const PLATES := {
	"college": "plates/cambridge_exterior", "lamp": "stages/cambridge_study_night",
	"steamer": "plates/cargo_steamer", "port": "plates/funchal-v1",
	"shore": "plates/principe_santo_antonio-v1", "sundy": "plates/sundy_arrival",
	"shelter": "stages/principe_camp_arrival", "return": "stages/principe_camp_debrief",
	"bench": "stages/darkroom_bench", "paper": "stages/london_press_desk",
	"brazil": "plates/sobral_square", "hall": "plates/burlington_house",
	"glass": "vignettes/plate_box_loupe",
	"kit": "portraits/kit_engraving", "ashby": "portraits/ashby_engraving",
	"eddington": "portraits/eddington_engraving", "cottingham": "portraits/cottingham_engraving"}
var pages := []
var s := {"page": 0, "cursor": 0, "choices": {}}
var art := {}


func _init(name: String, facts: Dictionary) -> void:
	var guess: int = facts.get("forecast", 2)
	var r: Dictionary = facts.get("reading", {"n": 0})
	match name:
		"invitation":
			_leaf("college", "劍橋天文台　·　一月", "第六張椅子", "你到的時候，桌邊已經坐滿了人。基特把自己的星表挪開，從隔壁拖來一張椅子。", "「他們找一雙好眼睛。我說，你連我漏寫的小數點都找得到。」")
			_leaf("eddington", "亞瑟・愛丁頓", "白晝裡的星星", "「五月二十九日，月亮會替我們遮住太陽。等天空暗下來，請你把附近的星光留在玻璃上。」", "日食片和普通夜空的底片相較，星像若向外偏了一點，就能估算光經過太陽時彎了多少。")
			_leaf("ashby", "艾許比　·　寫在信封背後", "先寫下來", "「我的賭注是 0.87 角秒。有人算出兩倍。等照片到了，我怕自己會說，早就知道了。」", "他在數字旁簽上日期，把鉛筆遞給你。這一頁會留到十一月。", "forecast", FORECAST)
			_leaf("kit", "基特　·　觀測助理", "借你三個晚上", "「望遠鏡借你三個晚上。等回來的時候，你也借我三晚，好嗎？」他把一本星表推過來。", "「我想知道一顆星多久暗一次。你先試試手，這幾片玻璃被我動過手腳。」")
		"passage":
			_leaf("steamer", "利物浦　·　三月", "兩份清單", "汽笛響過，岸上的人影已經小得看不清。船艙裡多了一只貼著『索布拉爾』的箱子。", "兩隊將在馬德拉分開。巴西的隊伍會帶兩套望遠鏡，你與愛丁頓和柯廷罕則前往幾內亞灣。")
			_leaf("port", "寄往巴西的明信片", "如果底片不一樣", "「到時候，總得知道他們在怎樣的條件下拍的。」基特拿出背面只剩一行空位的明信片。", "要請另一隊在回信裡特別說明什麼？", "request", ["鏡筒有沒有受熱", "能不能再寄一張原片", "兩架鏡各自看見了什麼"])
		"shore":
			_leaf("shore", "聖安東尼奧　·　四月二十三日", "海水退下去以後", "接駁艇離岸還有一段路。幾個人涉水接住沉重的木箱，先把玻璃片一箱一箱抬上乾地。", "「船上的煤剩 %d 份。碰過 %d 次大浪，封蠟還好好的。」基特在箱蓋上給最後一項打了勾。" % [facts.fuel, facts.squalls])
			_leaf("sundy", "桑地種植園　·　普林西比", "照片外面的人", "陰影到了樹梢，帳棚才搭好。基特翻遍乘客名簿，找不到替他們抬箱、清出場地的人的名字。", "「我們不知道名字。至少可以記下他們做了什麼。」他在自己的工作簿上，另起一頁。")
			_leaf("cottingham", "柯廷罕　·　鐘錶匠", "只夠修一件", "「乾艙裡保住了%s。剩下這片黃銅，打個片架，或替鏡軸做一只套筒。」" % ("備用發條" if facts.cargo == "spring" else "遮光罩"), "「先別急著剪。把機座調平，用油燈走一遍光路，再拿昨天的雲練練看。」")
		"rain":
			_leaf("return", "五月二十九日　·　復光後", "有人忘了抬頭", "「你看清日冕了嗎？」你問。愛丁頓在片匣邊停下手，想了一會兒。", "「只看了一眼。那幾分鐘，我一直在換片。」雨又落下來，基特把最後一個片袋收進外套。")
			var count: int = facts.get("glass", 0)
			if count:
				_leaf("glass", "你的四只片匣", "封條上的筆跡", "基特在片箱上綁了兩條繩。裡面有你封好的 %d 張玻璃，還有一本被水泡皺的紀錄。" % count, "底片先在暗房顯影。搖動藥盤，讓顯影液流過左右兩邊。之後才能在比較儀上找出星光。")
			else:
				_leaf("shelter", "四只空片匣", "鏡頭始終蓋著", "全食過去，你沒有帶回照片。基特把時間和雲勢照樣寫進觀測簿。", "可以回到拍攝前重新嘗試。若要帶著空片匣回去，仍可完成牛津練習、變星調查與倫敦答辯。", "empty", ["再試一次拍攝", "如實帶回空片匣"])
		"oxford":
			_leaf("bench", "回到英國　·　夏季", "比灰塵還小", "測微器的鼓輪只要轉動一格，頭頂兩片星空的差距就變了。艾許比從抽屜裡取出五張校驗片。", "「我把平移、轉角、熱脹都混進去了。若你能把它們分開，我才敢把日食片交給你。」")
		"winter":
			_leaf("kit", "劍橋　·　九月", "另一本簿子", "門邊有個人，懷裡抱著你在一月見過的那本星表。借用簿上有三行空白。", "「我想知道它多久暗一次。要是週期算得準，連錯過的夜晚也能推回去。你還記得答應過什麼嗎？」")
		"brazil":
			var note: String = ["回信第一行就寫著鏡筒受熱的事。", "郵包裡夾了一張邊緣失焦的接觸印樣。", "他們照你的請求，把兩套儀器的結果分列兩欄。"][facts.get("request", 0)]
			_leaf("brazil", "十月來信　·　索布拉爾", "同一片天空", note + "巴西隊的四吋鏡拍出清楚星點，攝星鏡的影像卻像一枚枚氣泡。", "兩套儀器得出了不同數字。那張被你摺成兩半的明信片，就夾在最上頭。")
			_leaf("paper", "清晨　·　排字房的來電", "留給明早的一行字", "編輯等著把明天的鉛字排好。基特問，聽眾走出會場時，你希望他們先記得什麼？", "寫在電報邊上的這行話，會跟著你的答辯一起送印。", "headline", ["星光在太陽旁轉了彎", "讓兩架鏡子各自說話", "我們還要再看一次"])
		"hearth":
			var agrees: bool = facts.agrees
			var wording: String = ["星光在太陽旁轉了彎", "讓兩架鏡子各自說話", "我們還要再看一次"][facts.headline]
			_leaf("hall", "伯靈頓大樓　·　十一月六日", "散場", "報童從門廊鑽進來。第一張校樣上印著「%s」。" % wording, "他請你在旁邊補上誤差。你翻到原始紀錄，找到了那一行。" if agrees and r.n else ("你把未量到的部分留白，註明這一行要向另一隊求證。" if agrees else "席間的答覆和底稿對不上。校樣退回來，空白處有人寫了一句，請附上原片。"))
			_leaf("ashby", "一月的信封　·　十一月的鉛筆", "請別把它擦掉", "艾許比讀出你年初寫下的「%s」。他在自己的 0.87 旁又寫了一行日期。" % FORECAST[guess], "「我以為改口會很難。奇怪，有你看著，反而容易了。」你的第二行要寫什麼？", "revision", ["我改變了想法", "我還是那樣想", "我的底片還不足以回答"])
			var credit: bool = facts.get("variables_promise") == "credit"
			_leaf("lamp", "劍橋　·　那張椅子", "下一次極小", "桌上放著印有你和基特名字的變星報告。" if credit else "你按約定把原簿交還基特。封面只寫著他的名字。", "他把新一頁攤開，寫下下一次預計變暗的時刻。窗外有雲。這一回，換你從隔壁拖來椅子。")


func _leaf(plate: String, heading: String, line: String, a: String, b: String, field := "", options := []) -> void:
	pages.append([plate, heading, line, a, b, field, options])


func title() -> String:
	return pages[s.page][2]


func objective() -> String:
	return pages[s.page][1]


func hint() -> String:
	return "可以往回翻，再改寫這封信。" if s.page else "這一頁會跟著你的觀測簿，直到散場。"


func controls() -> Array:
	var keys := []
	var choice: bool = not pages[s.page][6].is_empty()
	if choice:
		keys = [[KEY_LEFT, "上一項"], [KEY_RIGHT, "下一項"]]
	if s.page:
		keys.append([KEY_TAB, "回上頁"])
	return keys + [[KEY_ENTER, "寫下來" if choice else "翻頁"]]


func evidence() -> Dictionary:
	return s.choices.duplicate()


func press(key: Key) -> bool:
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
		art[p[0]] = load("res://assets/art/%s.jpg" % PLATES[p[0]])
	var picture: Texture2D = art[p[0]]
	var frame := Rect2(67, 147, 800, 553)
	if picture.get_width() < 1.18 * picture.get_height():
		frame = Rect2(194, 147, 553, 553)
	var fit := maxf(frame.size.x / picture.get_width(), frame.size.y / picture.get_height())
	var crop := frame.size / fit
	ui.draw_rect(frame.grow(10), Color("1d1713"))
	ui.draw_rect(frame.grow(6), Color(ui.GOLD, 0.74), false, 1.5)
	ui.draw_texture_rect_region(picture, frame, Rect2((Vector2(picture.get_size()) - crop) * 0.5, crop))
	ui._center(466, 746, "•     %02d     /     %02d     •" % [s.page + 1, pages.size()], 19, ui.GOLD, ui.LATIN)
	ui._text(928, 205, p[1], 25, ui.GOLD)
	ui.draw_line(Vector2(928, 235), Vector2(1515, 235), Color(ui.GOLD, 0.55), 1.2)
	ui.lines(924, 300, p[3], 595, 29, ui.CREAM)
	ui.lines(924, 468, p[4], 595, 26, ui.COOL)
	for i in p[6].size():
		var y: int = 597 + i * 54
		if i == s.cursor:
			ui.draw_rect(Rect2(915, y - 34, 612, 47), Color(ui.GOLD, 0.13))
			ui.draw_rect(Rect2(915, y - 34, 4, 47), ui.GOLD)
		ui._text(943, y, p[6][i], 25, ui.GOLD if i == s.cursor else ui.CREAM)
