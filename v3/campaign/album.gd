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
const GRAPHITE := Color("1c2c39")
const BARE := Color("f6ead0")
const REVISION := ["我改變了想法", "我還是那樣想", "我的底片還不足以回答"]
const NUMBERS := ["0.87″", "1.75″", "?"]
var enlarged := false
var january := 2
var glass := 0
var minutes := 0
var word := -1
var beacon := false
var glimpse := "none"
# How much of the corona Kit was given: "shards", "most" or "whole". An older
# save only knows "seen", and keeps the letters and drawing it always had.
var sight := "none"
var dated := false
var strokes := []
var pages := []
var s := {"page": 0, "cursor": 0, "choices": {}}
var art := {}
var impressions := []
var kept_print := -1


func _init(name: String, facts: Dictionary) -> void:
	january = facts.get("forecast", 2)
	kept_print = facts.get("kept_print", -1)
	if name in ["postcard", "oxford", "hearth"]:
		impressions = facts.get("impressions", [])
	glass = facts.get("glass", 0)
	minutes = facts.get("variables_minutes", 0)
	# What was said in January, what Kit saw and what the glass kept are three
	# separate facts. An older book has no answer, so nobody quotes one back.
	word = facts.get("kit_word", -1)
	beacon = facts.get("beacon", false)
	glimpse = facts.get("glimpse", "none")
	sight = glimpse
	dated = facts.has("clear_looks")
	var looks := int(facts.get("clear_looks", 0))
	if glimpse == "seen" and looks >= 8:
		sight = "whole" if looks >= 48 else ("most" if looks >= 24 else "shards")
	var r: Dictionary = facts.get("reading", {"n": 0})
	match name:
		"lantern":
			_leaf("steamer", "獨立短篇　·　不寫入遠征存檔", "夜航與復光", "船長把海圖塞到你手上。「前面是礁。我去看鍋爐。還有兩張海圖。天亮前，得開進金色的錨地。」", "基特替你擋住風。「到了島上，等太陽全黑了，你能不能敲三下片箱，讓我看六秒？」", "kit_word", ["替你留六秒", "我不能先答應"])
		"landing":
			var gear := "油布縫成了遮光罩，能減少霧光。" if facts.cargo == "hood" else "備用發條能替你擋一次陣風。"
			var knot: String = facts.get("crossing", "") if beacon else "碼頭的收據還夾在海圖裡。"
			if facts.get("wet_case", false):
				gear = "繩子一拉，濕匣只慢一秒。" if facts.get("dry_line", false) else "片匣受潮，換片要多兩秒。"
			_leaf("shore", "五月二十九日　·　普林西比", "白天裡的星星", knot + "等月亮把太陽遮住，拍下旁邊的星光。你有四張底片和一只快換片架。" + gear, "調準追蹤鏡，等雲變薄就開擋板。淨光到了金線就收片，小心霧光與拖影。最後和基特各按一只懷錶，看誰先發現第一點白光。")
		"postcard":
			var when: float = facts.contact
			var line := "你忘了按錶。" if when < 0 else "兩只錶相差 %.1f 秒。" % absf(when - preload("res://scripts/eclipse_sim.gd").TOTALITY_S)
			_leaf("return", "復光後　·　基特", "光回來的那一刻", line + "基特把日誌擱在窗邊，等雨停。", _after_rain())
			_proof_page(facts.proofs)
			_leaf("lamp", "劍橋　·　冬天", "門框上響了三下", "變星的星表攤在桌上。燈下有人還在寫字。" + _next_time(), "你拖來一把椅子，在門框上敲三下。" + _chair() + "　　短篇完。翻頁回到封面。")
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
			match facts.get("harbour", ""):
				"brothers":
					lamp = "基特摸著哥哥割下的短結。「留在把手上吧。」"
					if facts.get("dry_line", false):
						lamp = "基特拉了拉弟弟送的乾繩，笑了。「我自己打的結，自己解不開了。」"
				"quay": lamp = "他把碼頭領的收據翻過來，在背面畫了一盞燈。「不知道他等到人了沒有。」"
			if facts.get("wet_case", false):
				lamp = "基特試著拉了一下片匣。「卡住了。換片得多留兩秒。」"
				if facts.get("dry_line", false):
					lamp = "濕木頭發脹，基特搭上漁家給的乾繩。「一拉就開，只慢一秒。」"
			lamp += facts.get("crossing", "")
			_leaf("shore", "聖安東尼奧　·　四月二十三日", "海水退下去以後", "接駁艇離岸還有一段路。幾個人涉水接住沉重的木箱，先把玻璃片一箱一箱抬上乾地。", "「餘煤 %d 格，碰過 %d 次大浪。%s」基特把這一行補在航海日誌末尾。%s" % [facts.fuel, facts.squalls, packing, lamp])
			_leaf("sundy", "桑地種植園　·　普林西比", "照片外面的人", "陰影到了樹梢，帳棚才搭好。基特翻遍乘客名簿，找不到替他們抬箱、清出場地的人的名字。", "「我們不知道名字。至少可以記下他們做了什麼。」他在自己的工作簿上，另起一頁。")
			_leaf("clockwork", "柯廷罕　·　鐘錶匠", "只夠修一件", "「乾艙裡保住了%s。剩下這片黃銅，打個片架，或替鏡軸做一只套筒。」" % ("備用發條" if facts.cargo == "spring" else "遮光罩"), "「先別急著剪。把機座調平，用油燈走一遍光路，再拿昨天的雲練練看。」" + _rehearsal())
		"rain":
			var mark: float = facts.get("contact", -1.0)
			var tick := "你忘了停錶。基特把自己的讀數填在旁邊。"
			if mark >= 0:
				var delay := mark - preload("res://scripts/eclipse_sim.gd").TOTALITY_S
				tick = "兩只錶停在同一格。" if absf(delay) < 0.05 else "你按錶比基特%s了 %.1f 秒。" % ["早" if delay < 0 else "晚", absf(delay)]
			_leaf("return", "五月二十九日　·　復光後", "有人忘了抬頭", tick + "你問愛丁頓看清日冕了嗎。他停下手。「只看了一眼。那幾分鐘，我一直在換片。」", "雨又落下來，基特把最後一個片袋收進外套。" + _after_rain())
			var count: int = facts.get("glass", 0)
			if count:
				_leaf("glass", "你的四只片匣", "封條上的筆跡", "基特在片箱上綁了兩條繩。裡面有你封好的 %d 張玻璃，還有一本被午後的雨泡皺的紀錄。" % count, "底片先在暗房顯影。搖動藥盤，讓顯影液流過左右兩邊。之後才能在比較儀上找出星光。" + _last_page())
			else:
				_leaf("shelter", "四只空片匣", "鏡頭始終蓋著", "全食過去，你沒有帶回照片。基特把時間和雲勢照樣寫進觀測簿。" + _page_corner(), "可以回到拍攝前重新嘗試。若要帶著空片匣回去，仍可完成牛津練習、變星調查與倫敦答辯。", "empty", ["再試一次拍攝", "如實帶回空片匣"])
		"oxford":
			if not impressions.is_empty():
				_proof_page(facts.proofs)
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
			_leaf("lamp", "劍橋　·　那張椅子", "下一次極小", "桌上放著印有你和基特名字的變星報告。" if credit else "你按約定把原簿交還基特。封面只寫著他的名字。", "他在新一頁寫下灰雀下次變暗的時刻。" + _next_time() + "這一回，換你從隔壁拖來椅子，先在門框上敲三下。" + _chair())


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
	match sight:
		"shards":
			var piece := "「雲縫裡有一點白光，是彎的。」他用手指在空中畫，畫到一半停住。「再過去，就沒看見了。」"
			match word:
				0: return piece + "他把舊懷錶收進口袋。「可是那三下，我聽得好清楚。」"
				1: return piece + "停了停，他又說：「你不是說不能先答應嗎？」"
			return piece + "停了停，他又說：「我聽見你敲了。」"
		"most":
			var reach := "「下面那一道，好像被風吹歪了。」他張開手臂比長短，碰到帳布，水珠落了一身。"
			match word:
				0: return reach + "「我本來在數六秒。看著看著，就忘了數。」"
				1: return reach + "他也不躲。「你不是說不能先答應嗎？」"
			return reach + "他也不躲。「我聽見你敲了。」"
		"whole":
			var all := "「它的邊不是圓的。」他說得很慢，像在讀一個印錯的字。「旁邊還沾著一點紅。」"
			match word:
				0: return all + "他又看了看錶。「六秒，一秒也沒少。」"
				1: return all + "停了停，他又說：「你不是說不能先答應嗎？」"
			return all + "停了停，他又說：「我聽見你敲了。」"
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


func _last_page() -> String:
	match sight:
		"seen": return "紀錄最後一頁是基特畫的日冕，旁註「憑記憶，不可量」。"
		"shards": return "紀錄最後一頁，基特只畫了幾段光。雲遮住的地方，他讓紙白著，旁註「憑記憶，不可量」。"
		"most": return "紀錄最後一頁是基特畫的日冕。鉛筆塗到雲邊就停了，底下留著白紙，旁註「憑記憶，不可量」。"
		"whole": return "紀錄最後一頁是基特畫的日冕。他手邊沒有紅筆，就在月亮旁寫了個「紅」字，底下註「憑記憶，不可量」。"
	return ""


func _page_corner() -> String:
	match sight:
		"seen": return "頁角有他憑記憶畫的日冕。"
		"shards": return "頁角有他憑記憶畫的幾段光，彼此並不相連。"
		"most": return "頁角有他憑記憶畫的日冕，畫到雲邊就停了筆。"
		"whole": return "頁角有他憑記憶畫的日冕，月亮旁寫了個「紅」字。"
	return ""


func _bookmark() -> String:
	match sight:
		"shards": return "星表裡夾著他畫的那幾段光。過了一個夏天，紙邊都捲了，空白還是空白。"
		"most": return "星表裡夾著他畫的日冕。被風吹歪的那一道描了又描，白的地方只寫著一個「雲」字。"
		"whole": return "星表裡夾著他畫的日冕，有一處擦了又畫，紙都薄了。那個「紅」字，倒是一次就寫好了。"
		"seen": return "星表裡夾著他畫的日冕，有一處擦了又畫，紙都薄了。"
		"cloud": return "星表裡夾著一張塗滿灰色的紙，角落寫著「六秒，雲」。"
		"cut": return "星表裡夾著一張紙，只畫了一個圓。旁邊的空白，他沒有補。"
	return "這次，他先把日期寫好了。" if word == 0 else ""


func _next_time() -> String:
	match sight:
		"shards": return "只有幾段光的那張畫，靠在燈座旁。「別的地方都是雲。」他說，「雲，我也記得。」"
		"most": return "他的畫靠在燈座旁。你問雲後面是什麼樣子。「應該還有。」他說，「我沒看見，就沒有畫。」"
		"whole": return "他的畫靠在燈座旁。「那時候，我以為一輩子都忘不了。」他說，「現在得看著畫，才想得起來。」"
		"seen": return "「日冕我已經記不全了。」他說，「忘掉的地方，我就空著。」"
		"cloud": return "「我會算下一次日全食，」他說，「那天的雲，我可算不出來。」"
		"cut": return "「下次日全食，咱們還去嗎？」他看看你，「那次換你替我看錶。」"
	match word:
		0: return "「下次日全食，咱們還去嗎？」他沒有看你，「這次我自己帶望遠鏡。」"
		1: return "「下次日全食，咱們還去嗎？」他問得很小聲，「現在答應，會太早嗎？」"
	return "「下次日全食，咱們還去嗎？」他說，「我想抬頭看一次。」"


func _chair() -> String:
	# January's chair, returned. Older saves end on the three knocks.
	match sight:
		"shards": return "他把星表挪開，給你騰出半張桌子。"
		"most": return "他聽著，等第三下落定，才回過頭來。"
		"whole": return "他閉上眼睛，數到六，才請你進來。"
	return ""


func _proof_page(proofs: Array) -> void:
	if proofs.is_empty():
		_leaf("shelter", "暗房　·　四只空片匣", "鉛筆和玻璃", "四只片匣都空著。" + _page_corner(), "這趟只留下了雲勢和時刻。")
		return
	var strips := PackedStringArray()
	var first := "基特把玻璃排在窗邊。「星光留下多少？先看星點，再比霧光和拖影。」"
	if proofs.size() == 1:
		first = "基特從水裡夾起唯一一片玻璃，靠在窗邊，等它慢慢滴乾。"
	for i in proofs.size():
		strips.append("第%d片　%s" % [i + 1, proofs[i]])
	_leaf("glass", "暗房　·　玻璃接觸印樣", "鉛筆和玻璃", first, "\n".join(strips))


func _leaf(plate: String, heading: String, line: String, a: String, b: String, field := "", options := []) -> void:
	pages.append([plate, heading, line, a, b, field, options])


func title() -> String:
	return pages[s.page][2]


func picking_print() -> bool:
	return not impressions.is_empty() and pages[s.page][0] == "glass"


func objective() -> String:
	if picking_print():
		return "挑一張送給基特。原片全部保留。星點多不一定量得準，先用放大鏡看看。"
	return pages[s.page][1]


func hint() -> String:
	return "可以往回翻，再改寫這封信。" if s.page else "這一頁會跟著你的觀測簿，直到散場。"


func controls() -> Array:
	if picking_print():
		var arrows := [[KEY_LEFT, "上一片"], [KEY_RIGHT, "下一片"]] if impressions.size() > 1 else []
		if enlarged:
			return arrows + [[KEY_SPACE, "收起放大鏡"], [KEY_TAB, "回到桌面"]]
		if s.page:
			arrows.append([KEY_TAB, "回上頁"])
		return arrows + [[KEY_SPACE, "放大鏡"], [KEY_ENTER, "送這張印樣"]]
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
	if picking_print():
		if key in [KEY_LEFT, KEY_RIGHT]:
			s.cursor = posmod(s.cursor + (1 if key == KEY_RIGHT else -1), impressions.size())
			return false
		if key == KEY_ENTER and not enlarged:
			s.choices.kept_print = s.cursor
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
		s.cursor = s.choices.get("kept_print" if picking_print() else pages[s.page][5], 0)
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
	if picking_print():
		_glass_notes(ui, p)
		return
	var text: String = p[3]
	if p[0] == "lamp":
		var chosen: int = s.choices.get("kept_print", kept_print)
		if chosen >= 0 and chosen < impressions.size():
			var photo: Dictionary = impressions[chosen]
			var reply := "「以後我替你守這一顆。」" if photo.usable else "「沒有量它。我想留著那天的天氣。」"
			if photo.wind:
				reply = "「這回，就讓風留在紙上吧。」"
			if s.choices.has("kept_print"):
				text = "你送的第 %d 張印樣，夾在星表裡。" % (chosen + 1) + reply
			else:
				text += "你送的第 %d 張印樣還夾在裡面。" % (chosen + 1)
	ui.lines(928, 297, text, 578, 28, PEN)
	var closing: String = p[4]
	if p[0] == "lamp" and s.choices.has("kept_print"):
		closing = _next_time() + "你從隔壁拖來椅子。" + _chair() + "　短篇完。"
	ui.lines(928, 453, closing, 578, 25, LEAD)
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
	if sight in ["shards", "most", "whole"]:
		_thumbnail(ui, at)
		return
	ui.draw_arc(at, 9, -0.4, 5.6, 28, Color(PEN, 0.72), 1.7, true)
	if glimpse == "seen":
		for i in 9:
			var ray := Vector2.from_angle(i * TAU / 9.0 + 0.2)
			ui.draw_line(at + ray * 12, at + ray * (16 + (i * 5) % 7), Color(PEN, 0.55), 1.3, true)
	elif glimpse == "cloud":
		for i in 3:
			ui.draw_line(at + Vector2(-16 + i * 3, -5 + i * 6), at + Vector2(13 + i * 2, -7 + i * 6), Color(PEN, 0.55), 1.5, true)


func _thumbnail(ui, at: Vector2) -> void:
	# Broken arcs, a ring resting on cloud, or a closed ring. The two long
	# streamers point the same way as they do on the card.
	var spans: Array = {"shards": [[-2.75, -1.75], [-0.75, -0.05], [1.35, 2.15]],
		"most": [[2.05, 6.42]], "whole": [[-0.4, 5.95]]}[sight]
	for span in spans:
		ui.draw_arc(at, 9, span[0], span[1], 28, Color(PEN, 0.78), 1.8, true)
		var count := maxi(2, roundi((span[1] - span[0]) * 1.9))
		for i in count:
			var a: float = lerpf(span[0], span[1], (i + 0.5) / count)
			var ray := Vector2.from_angle(a)
			ui.draw_line(at + ray * 12, at + ray * (14 + _streamer(a) * 0.23), Color(PEN, 0.58), 1.3, true)
	if sight == "most":
		for i in 2:
			ui.draw_line(at + Vector2(-3 + i * 5, 14 + i * 4), at + Vector2(18 + i * 2, 4 + i * 5), Color(PEN, 0.42), 1.4, true)


func _print(ui, id: String, frame: Rect2) -> void:
	ui.draw_rect(frame.grow(11), Color("090d15"))
	ui.draw_rect(frame.grow(8), Color("f7eccf"))
	if not impressions.is_empty() and id == "glass":
		if enlarged:
			_loupe(ui, impressions[s.cursor], frame)
		else:
			_contact_sheet(ui, frame)
		return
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
	if glimpse != "none" and (id in ["glass", "shelter", "interval"] or (id == "return" and not impressions.is_empty())):
		if sight in ["shards", "most", "whole"]:
			_bookmark_slip(ui, corner + Vector2(24, 328) * scale, scale * 1.13, true)
		else:
			_bookmark_slip(ui, corner + Vector2(32, 347) * scale, scale, true)
	elif id == "lamp" and dated and glimpse != "none":
		# The same card, leaning against the lamp beside the chair.
		_bookmark_slip(ui, corner + Vector2(115, 324) * scale, scale * 0.65, false)
	if id == "lamp":
		var card: int = s.choices.get("kept_print", kept_print)
		if card >= 0 and card < impressions.size():
			_memento(ui, corner + Vector2(472, 362) * scale, scale, card)
	if id == "glass" or id == "interval":
		var pos := corner + Vector2(518, 479) * scale
		var note := "裝入　%d / 4　張" % glass if id == "glass" else "灰雀　%d 分" % minutes
		if id == "interval" and minutes == 0:
			note = "灰雀　？　分"
		ui.draw_rect(Rect2(pos, Vector2(249, 50) * scale), Color("faedca"))
		ui._text(pos.x + 23 * scale, pos.y + 34 * scale, note, roundi(22 * scale), PEN)


# A miniature positive of every exposure, with the simulated field, sky
# veil and trailing. Keep the reference markings outside the glass.
func _contact_sheet(ui, frame: Rect2) -> void:
	var k := frame.size.x / 800.0
	var ink := Color("f0dfb7")
	var dark := Color("0a1826")
	ui.draw_rect(frame, Color("1a2b33"))
	for i in 4:
		var origin := frame.position + Vector2(16 + (i % 2) * 390, 16 + (i / 2) * 266) * k
		var paper := Rect2(origin, Vector2(378, 254) * k)
		ui.draw_rect(paper, Color("cdbf9d") if i < impressions.size() else Color("324048"))
		ui.draw_rect(paper.grow(-4 * k), dark)
		if i >= impressions.size():
			ui._center(origin.x + 189 * k, origin.y + 133 * k, "空片匣", roundi(22 * k), ui.COOL)
			continue
		if i == s.cursor:
			ui.draw_rect(paper.grow(2 * k), ui.GOLD, false, 5 * k)
		var p: Dictionary = impressions[i]
		var centre := origin + Vector2(189, 105) * k
		var field := Rect2(origin + Vector2(10, 10) * k, Vector2(358, 190) * k)
		ui.draw_rect(field, Color("dce1d2") if p.sunlit else dark.lerp(Color("b4c2c8"), clampf(p.fog, 0, 1)))
		if not p.sunlit:
			var light: float = clampf(p.clear / 5.0, 0.02, 1.0) * (1.0 - p.fog * 0.74)
			var side := Vector2.ONE * 81.0 * k
			ui.draw_texture_rect(preload("corona.png"), Rect2(centre - side, side * 2), false, Color(1, 1, 1, light))
			for j in p.field.size():
				var pos: Vector2 = centre + p.field[j] * (20.25 * k)
				var v := Vector2(1, 0.22) * k * minf(18, p.trail * 14)
				var strength := Color(ink, light / (1 + j * 0.048))
				ui.draw_circle(pos, k * (4.3 - 0.12 * j), Color(ink, light * 0.24))
				ui.draw_line(pos - v * 0.5, pos + v * 0.5, strength, 2.2 * k, true)
				ui.draw_circle(pos, k * 1.8, strength)
		for j in 4:
			var x := origin.x + (13 + 351 * (j % 2)) * k
			var y := origin.y + (13 + 182 * (j / 2)) * k
			ui.draw_line(Vector2(x, y), Vector2(x + (10 if j % 2 == 0 else -10) * k, y), ink, k)
		var caption := "%02d   霧光 %d%%    拖影 %d%%" % [i + 1, floori(100 * p.fog / 0.60), floori(100 * p.trail / 0.55)]
		ui._center(centre.x, origin.y + 234 * k, caption, roundi(21 * k), ink if p.usable else ui.RED)


# The contact positive that went home with Kit is the same patch of sky
# as in the tray. The small white tab carries the matching plate number.
func _memento(ui, at: Vector2, k: float, number: int) -> void:
	var photo: Dictionary = impressions[number]
	var centre := at + Vector2(106, 72) * k
	var paper := Rect2(at, Vector2(212, 178) * k)
	ui.draw_rect(Rect2(at + Vector2(6, 4) * k, paper.size), Color("160e07aa"))
	ui.draw_rect(paper, BARE)
	var shade := Color("0b1b2b").lerp(Color("b4c2c8"), clampf(photo.fog, 0, 1))
	ui.draw_rect(Rect2(at + Vector2(8, 8) * k, Vector2(196, 128) * k), shade)
	if not photo.sunlit:
		var light := minf(1, photo.clear / 5.0) * (1.0 - clampf(photo.fog, 0, 1) * 0.74)
		var r := Vector2.ONE * 48 * k
		ui.draw_texture_rect(preload("corona.png"), Rect2(centre - r, r * 2), false, Color(1, 1, 1, light))
		for off: Vector2 in photo.field:
			var point := centre + off * (12.0 * k)
			var tail := Vector2(1, 0.22) * minf(7, photo.trail * 7.5) * k
			ui.draw_line(point - tail, point + tail, Color(BARE, light), 2.1 * k, true)
			ui.draw_circle(point, 1.3 * k, Color(BARE, light))
	ui._center(centre.x, at.y + 164 * k, "29. V. 1919   /   %02d" % (number + 1), roundi(17 * k), PEN, ui.MONO)


func _glass_notes(ui, page: Array) -> void:
	var selected: Dictionary = impressions[s.cursor]
	var lead := "「挑一張給我，好嗎？想把那天夾在星表裡。」"
	if selected.wind:
		lead = "「這張拍到那陣風了。我連聲音都還記得。」"
	ui.lines(928, 288, lead, 578, 25, PEN)
	var strips := str(page[4]).split("\n")
	for j in strips.size():
		var y := 386 + j * 53
		if j == s.cursor:
			ui.draw_rect(Rect2(919, y - 33, 589, 48), Color(SEAL, 0.12))
			ui.draw_rect(Rect2(919, y - 33, 5, 48), SEAL)
		ui._text(937, y, strips[j], 23, PEN)
	ui.draw_line(Vector2(928, 577), Vector2(1500, 577), Color(PEN, 0.4))
	ui._text(928, 625, _precision(selected), 25, SEAL)
	ui.lines(928, 670, _condition(selected), 578, 22, LEAD)


func _precision(photo: Dictionary) -> String:
	if not photo.usable:
		return "不能量星距，也可以留作紀念。"
	return "可量　·　底片模擬誤差　%.2f″" % photo.sigma


func _condition(photo: Dictionary) -> String:
	if photo.sunlit:
		return "日光照白了玻璃。基特把那一角舉到燈下。"
	if photo.trail >= 0.35:
		return "星光拉成了線，難定中心。星多也得複核。"
	if photo.trail >= 0.18 and photo.usable:
		return "星點已拉長，仍能估計中點。再量一次核對。"
	if photo.fog >= 0.21:
		return "霧光把星點的邊浸淡了。誤差越小越好。"
	if not photo.usable:
		return "星光太淡。金線是建議，仍得看目標星有沒有留下。"
	return "星心清楚。誤差越小越好，金線是拍攝建議。"


func _loupe(ui, photo: Dictionary, frame: Rect2) -> void:
	ui.draw_rect(frame, Color("11222e"))
	var c := frame.get_center() - Vector2(0, 54)
	var veil := Color("071525").lerp(Color("c9d2c3"), clampf(photo.fog, 0, 1))
	var brass := Color("c7a570")
	ui._center(c.x, 88, "第 %d 片　·　放大看最亮的一顆星" % (s.cursor + 1), 30, ui.CREAM)
	ui.draw_line(c + Vector2(162, 162), c + Vector2(300, 300), brass, 29, true)
	ui.draw_line(c + Vector2(193, 193), c + Vector2(300, 300), PEN, 21, true)
	ui.draw_circle(c, 225, brass, true, -1, true)
	ui.draw_circle(c, 214, veil, true, -1, true)
	ui.draw_arc(c, 210, 3.31, 4.84, 48, ui.CREAM, 3, true)
	if not photo.field.is_empty():
		var extent := minf(144, photo.trail * 188.0)
		var v := Vector2(extent, extent * 0.22)
		var ink := Color("fff2cc")
		var contrast: float = (1.0 - photo.fog * 0.82) * minf(1.0, photo.clear / 5.0)
		for j in range(40, 0, -1):
			ui.draw_line(c - v, c + v, Color(ink, contrast * exp(-j * 0.092) * 0.16), 1.8 * j, true)
			for signum in [-1, 1]:
				ui.draw_circle(c + v * signum, 0.9 * j, Color(ink, contrast * exp(-j * 0.092) * 0.12))
	else:
		ui._center(c.x, c.y + 9, "沒留下星點", 26, PEN if photo.sunlit else ui.CREAM)
	for i in 4:
		var d := Vector2.from_angle(i * PI / 2)
		ui.draw_line(c + d * 160, c + d * 205, Color(brass, 0.85), 2)
	ui._center(c.x, 665, _precision(photo), 26, ui.GOLD)
	ui._center(c.x, 727, _condition(photo), 24, ui.CREAM)


func _bookmark_slip(ui, origin: Vector2, scale: float, captioned: bool) -> void:
	# The card is a memory. It never enters the sequence of negatives.
	var paper := Rect2(origin, Vector2(192, 180) * scale)
	ui.draw_rect(Rect2(paper.position + Vector2(4, 7) * scale, paper.size), Color("0f1a2eb3"))
	ui.draw_texture_rect(ui.PAPER, paper, false, Color("ede1c8"))
	var at := paper.position + Vector2(96, 79) * scale
	for i in 6:
		var y := paper.position.y + (22 + i * 25) * scale
		ui.draw_line(Vector2(paper.position.x, y), Vector2(paper.end.x, y), Color(PEN, 0.14), 1)
	if sight in ["shards", "most", "whole"]:
		_charcoal(ui, at, scale, captioned)
	elif glimpse != "cloud":
		for i in 5:
			var pen := at + Vector2(sin(i), cos(3 * i)) * scale
			ui.draw_arc(pen, (31 + sin(i * 1.5)) * scale, 0.33 * i, 5.76 + i * 0.4, 46, Color(PEN, 0.42), scale, true)
	if sight == "seen":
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
	if not captioned:
		return
	var label: String = {"seen": "憑記憶，不可量", "cloud": "六秒，雲", "cut": "五月廿九日"}[glimpse]
	ui._center(at.x, at.y + 83 * scale, label, roundi(19 * scale), SEAL)


func _charcoal(ui, at: Vector2, scale: float, captioned: bool) -> void:
	# Kit rubs in the dark sky and leaves the light as bare paper. Cloud is
	# bare paper too, so whatever he missed is simply never drawn.
	if strokes.is_empty():
		_rub()
	for mark in strokes:
		ui.draw_line(at + mark[0] * scale, at + mark[1] * scale, mark[2], mark[3] * scale, true)
	if not captioned:
		return
	match sight:
		"shards":
			ui._center(at.x + 46 * scale, at.y - 46 * scale, "這裡是雲", roundi(14 * scale), Color(LEAD, 0.85))
		"most":
			ui._center(at.x + 47 * scale, at.y + 47 * scale, "雲", roundi(18 * scale), Color(LEAD, 0.85))
		"whole":
			ui._center(at.x + 39 * scale, at.y - 41 * scale, "紅", roundi(15 * scale), PEN)
			ui.draw_line(at + Vector2(31, -39) * scale, at + Vector2(22, -30) * scale, BARE, 1.4 * scale, true)
	# A quick, uneven underline beneath the caption.
	var rule := PackedVector2Array()
	for i in 15:
		rule.append(at + Vector2(-66 + i * 9.4, 91 + 1.3 * sin(i * 1.7) - i * 0.12) * scale)
	ui.draw_polyline(rule, Color(SEAL, 0.62), 1.3 * scale, true)


func _rub() -> void:
	# Card units, measured from the centre of the moon. Built once per letter.
	var along := Vector2(0.82, -0.572)
	var across := Vector2(0.572, 0.82)
	for i in 78:
		var base := across * (i * 2.6 - 100.0)
		var start := Vector2.ZERO
		var tone := 0
		for j in 74:
			var p := base + along * (j * 3.0 - 111.0 + 1.6 * sin(i * 7.1))
			var next := 0
			if j < 73 and _in_view(p):
				next = 2 if p.length() < 31.0 else 1
			if next == tone:
				continue
			if tone:
				var ink := Color(GRAPHITE, 0.97 if tone == 2 else 0.80 + 0.12 * sin(i * 2.3))
				strokes.append([start, p, ink, 3.1 if tone == 2 else 2.7])
			start = p
			tone = next
	for i in 168:
		var a := i * 2.39996
		var ray := Vector2.from_angle(a)
		var bend := ray.orthogonal() * 3.0 * sin(a * 3.0)
		var tip := 33.0 + _streamer(a) * (0.72 + 0.28 * sin(i * 6.5))
		var from := ray * 32.0
		var drawn := false
		for j in 9:
			var t := (j + 1) / 8.0
			var p := ray * lerpf(32.0, tip, t) + bend * t * t
			var open := j < 8 and _in_view(p)
			if open and not drawn:
				from = p if j else ray * 32.0
			elif drawn and not open:
				var end := (j) / 8.0
				strokes.append([from, ray * lerpf(32.0, tip, end) + bend * end * end, Color(BARE, 0.70 + 0.22 * sin(i)), 1.25])
			drawn = open
	# The bright inner rim is one broken line, wherever the sky was open.
	for i in 72:
		var a := i * TAU / 72.0
		var p := Vector2.from_angle(a) * 32.0
		var q := Vector2.from_angle(a + TAU / 68.0) * 32.0
		if _in_view(p) and _in_view(q):
			strokes.append([p, q, BARE, 2.5 + 0.6 * sin(i * 1.9)])
	# A few dry strokes for the lower edge of the cloud.
	if sight == "most":
		for wisp in [[-50, 22, 46], [-20, 27, 30], [20, 21, 38], [31, 27, 22]]:
			var p := along * float(wisp[0]) + across * float(wisp[1])
			strokes.append([p, p + along * float(wisp[2]) + across * 1.5, Color(LEAD, 0.24), 1.6])


func _streamer(a: float) -> float:
	# Two long, opposed streamers and a short plume above, as in the eyepiece.
	return 11.0 + 34.0 * pow(maxf(0.0, cos(a + 0.42)), 14) + 34.0 * pow(maxf(0.0, cos(a - 2.6)), 14) \
		+ 13.0 * pow(maxf(0.0, cos(a + 1.6)), 9)


func _in_view(p: Vector2) -> bool:
	if absf(p.x) > 84 + 2 * sin(p.y * 0.4) or p.y < -67 + 2 * sin(p.x * 0.3) or p.y > 58 + 2 * sin(p.x * 0.24):
		return false
	match sight:
		"whole":
			return p.distance_to(Vector2(39, -47)) > 10.5
		"most":
			var u := p.dot(Vector2(0.86, -0.51))
			return p.dot(Vector2(0.51, 0.86)) < 13.0 + 5.0 * sin(u * 0.09) + 2.5 * sin(u * 0.23 + 1.0)
	# Three slits in one drifting bank: x, y, half-length, half-width, tilt.
	for gap in [[-26, -24, 34, 10.5, -0.6], [42, -14, 29, 11, -0.42], [-10, 34, 25, 8.5, -0.3]]:
		var q := (p - Vector2(gap[0], gap[1])).rotated(-gap[4]) / Vector2(gap[2], gap[3])
		if q.length() < 1.0 + 0.10 * sin(5.0 * q.angle()):
			return true
	return false
