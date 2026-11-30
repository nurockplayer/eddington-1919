extends Control
## Standalone 《史料與考據手記》 (Historical Notes Codex).
## Preserves complete historical honesty & provenance WITHOUT breaking immersion
## inside title screens, character portraits, or dialogue lines.

const P := preload("res://scripts/v2/theme_palette.gd")

signal closed

const TABS := [
	{
		"title": "1919 日食遠征",
		"plate": "res://assets/art/plates/sundy_arrival.jpg",
		"body": """[b]1919 年 5 月 29 日・普林西比與索布拉爾[/b]

皇家天文學家法蘭克・戴森（Frank Dyson）注意到，日全食當天，太陽會走到一群亮星前面，也就是金牛座的畢宿星團。等月亮遮住太陽，平常看不見的星星就會露出來。這是難得的機會，可以拍下星星，看看光經過太陽身邊時有沒有轉彎。

英國皇家天文學會與皇家學會派出兩支觀測隊。
• [b]西非普林西比島（Roça Sundy 種植園）[/b]　亞瑟・愛丁頓（Arthur Eddington）與埃德溫・科廷漢姆（Edwin Cottingham）帶上牛津借出的 13 吋望遠鏡鏡片。鏡筒橫放，一面 16 吋的可動鏡子把星光送進去。這面鏡子叫定天鏡。全食約有 [b]302 秒[/b]。當天早上下暴雨，全食時仍有雲。拍下的 16 張底片裡，最後只有 2 張能看清足夠的星星（X 片與 W 片）。
• [b]巴西索布拉爾（Sobral）[/b]　安德魯・克羅姆林（Andrew Crommelin）與查爾斯・戴維森（Charles Davidson）帶著兩具望遠鏡。那裡全食時大致晴朗。

[b]戰時的選擇[/b]
愛丁頓是貴格會信徒，因信仰不願上戰場。劍橋大學原先替他爭取的免役遭到撤銷。1918 年 7 月，戴森寫信向審裁庭說明日食觀測為什麼需要他。審裁庭准他免役一年，以便繼續天文工作並參加這趟遠征。""",
	},
	{
		"title": "兩地數據與爭議",
		"plate": "res://assets/art/plates/sobral_square.jpg",
		"body": """[b]光擦過太陽邊緣時，三種猜測各差多少？[/b]

「角秒」是量小角度的單位，符號是 ″。一度有 3,600 角秒。照片上星點看起來挪了一點，我們就用這個單位說它挪了多少。
• [b]0″[/b]　太陽的引力對光沒有影響，光一路直走。
• [b]0.87″[/b]　把光當作小粒子，用牛頓的引力定律來算，光會彎一點。愛因斯坦 1911 年的初步估計也接近這個數字，約 0.83″。
• [b]1.75″[/b]　愛因斯坦在 1915 年完成廣義相對論，算出太陽改變周圍的空間和時間時，光會彎得將近兩倍。
故事裡的帳本把這三個數字寫成「不彎」「彎一半」「彎足」。

[b]1919 年 11 月 6 日在倫敦公布的結果[/b]
• [b]索布拉爾的 4 吋望遠鏡[/b]　從 7 張清楚的底片量出 1.98″ ± 0.12″。
• [b]普林西比[/b]　從 2 張底片量出 1.61″ ± 0.30″。
• [b]索布拉爾的另一具望遠鏡[/b]　拍了 18 張，但星點模糊。報告認為鏡面可能受熱變形，也列了兩種算法分別算出的約 0.93″ 和 1.52″。照片難以量準，研究團隊因此主要依靠前兩組較清楚的照片。

「±」後面的數字代表量測有多不確定。當年的報告用的是「機率誤差」。索布拉爾小望遠鏡的照片給出了最清楚的答案，普林西比的結果也較接近愛因斯坦的預測。幾十年後，天文學家用電波和太空觀測把這個小角度量得更準。""",
	},
	{
		"title": "真實與虛構人物",
		"plate": "res://assets/art/plates/cambridge_exterior.jpg",
		"body": """[b]有留下名字的人[/b]
• [b]Arthur Eddington（亞瑟・愛丁頓）[/b]　劍橋天文台台長，帶隊去普林西比。他寄出的電報寫著「Through cloud, hopeful（隔著雲，有希望）」。他在信裡回憶，日食時忙著低頭換底片，幾乎沒有抬頭。
• [b]Edwin Cottingham（埃德溫・科廷漢姆）[/b]　擅長修理精密鐘錶和儀器。他照料帶動定天鏡的齒輪，也和愛丁頓一起拍攝。
• [b]Frank Dyson（法蘭克・戴森）[/b]　皇家天文學家。他在英國安排遠征，並主持巴西觀測結果的分析。

[b]為故事創作的人物[/b]
• [b]你（觀測助手）[/b]　當年從英國前往普林西比觀測的只有愛丁頓和科廷漢姆。當地種植園的工人和 Wright、Lewis 也幫忙搭觀測棚、運送器材。故事讓你在他們身邊看雲、開快門、量星點。
• [b]Kit（基特）[/b]　與你在劍橋值夜班的同事，讓人想起戰時留守天文台、每天整理紀錄的人。
• [b]Ashby 先生[/b]　劍橋的資深天文學者。兩百多年來，牛頓的算法一直很好用。Ashby 想先看過照片，再決定要不要改變想法。
• [b]Ned[/b]　故事裡坐在鐘旁那張桌子的學生，1915 年去了法國，沒有回來。他和那張 14 號星圖都是創作的，讓人想起戰時從天文台走上前線的年輕人。""",
	},
	{
		"title": "遊戲模擬與視覺註記",
		"plate": "res://assets/art/plates/burlington_house.jpg",
		"body": """[b]你在桌上看到的底片[/b]
• 普林西比的原始玻璃底片已佚失，還能看到少量印刷複本。遊戲裡的底片是根據觀測條件即時計算出的影像。
• 為了讓肉眼看清星點挪了多少，對照和量測時會把星點移動的距離放大。畫面上的全食預設約兩分鐘，設定裡的「慢速全食」可以放慢到兩倍長。
• 故事把夜空照片寫成一月在牛津拍攝，把島上分幾夜完成的顯影和初步量測放到同一晚。

[b]畫面裡的肖像和場景[/b]
• 肖像、建築和儀器採用當年科學期刊的銅版畫風格繪製。Roça Sundy 的觀測棚畫面依據文獻裡的橫放鏡筒和定天鏡規格重建。""",
	},
]

var _tab_buttons: Array[Button] = []
var _plate_rect: TextureRect
var _body_rich: RichTextLabel
var _active_tab := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.035, 0.03, 0.80)
	add_child(backdrop)

	var frame := PanelContainer.new()
	frame.anchor_left = 0.09
	frame.anchor_right = 0.91
	frame.anchor_top = 0.07
	frame.anchor_bottom = 0.93
	frame.add_theme_stylebox_override("panel", P.panel_box(P.PAPER, P.INK, 2, 28, 22, 4, 24))
	add_child(frame)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 14)
	frame.add_child(root_v)

	# Header
	var top := HBoxContainer.new()
	root_v.add_child(top)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_box)
	title_box.add_child(P.make_label("史料與考據手記", 28, P.INK, true))
	title_box.add_child(P.make_label("翻一翻當年的遠征、照片和結果", 15, P.INK_MUTED, false))

	var close_btn := P.make_button("返回 [Esc]", "primary", 18, Vector2(120, 42))
	close_btn.pressed.connect(close)
	top.add_child(close_btn)

	# Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	root_v.add_child(tab_row)
	for i in TABS.size():
		var btn := P.make_button(TABS[i].title, "paper", 17, Vector2(0, 40))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_select_tab.bind(i))
		tab_row.add_child(btn)
		_tab_buttons.append(btn)

	root_v.add_child(P.make_divider())

	# Content split: left plate illustration, right scrollable notes.
	var body_h := HBoxContainer.new()
	body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_theme_constant_override("separation", 22)
	root_v.add_child(body_h)

	var plate_panel := PanelContainer.new()
	plate_panel.custom_minimum_size = Vector2(380, 0)
	plate_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate_panel.add_theme_stylebox_override("panel", P.panel_box(P.PAPER_DARK, P.BRASS_DARK, 2, 8, 8, 3, 6))
	body_h.add_child(plate_panel)

	_plate_rect = TextureRect.new()
	_plate_rect.custom_minimum_size = Vector2(364, 240)
	_plate_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate_panel.add_child(_plate_rect)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_child(scroll)

	_body_rich = P.make_rich("", 19, P.INK, true)
	_body_rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body_rich)

	_select_tab(0)


func open(tab_index: int = 0) -> void:
	_select_tab(clampi(tab_index, 0, TABS.size() - 1))
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _select_tab(idx: int) -> void:
	_active_tab = idx
	for i in _tab_buttons.size():
		P.style_button(_tab_buttons[i], "primary" if i == idx else "paper", 17)
	var item: Dictionary = TABS[idx]
	_plate_rect.texture = P.load_tex(item.plate)
	_body_rich.text = item.body


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
