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

這是一場橫跨大西洋的雙線觀測。皇家天文學家法蘭克・戴森（Frank Dyson）注意到，1919 年 5 月 29 日的全食將發生在亮星雲集的金牛座畢宿星團前，是檢驗愛因斯坦廣義相對論「星光偏折」預言的罕見良機。

英國皇家天文學會與皇家學會派出兩支觀測隊：
• [b]西非普林西比島（Roça Sundy 種植園）[/b]：亞瑟・愛丁頓（Arthur Eddington）與埃德溫・科廷漢姆（Edwin Cottingham），使用借自牛津大學的 13 吋天體照相儀物鏡，架於水平鏡筒並搭配 16 吋定天鏡。全食長約 [b]302 秒[/b]，當天早上暴雨傾盆，全食期間雲層始終游移，僅在尾聲稍稍變薄。愛丁頓共拍攝 16 張底片，最終僅有 2 張能辨識出足夠星點（X 片與 W 片）。
• [b]巴西索布拉爾（Sobral）[/b]：安德魯・克羅姆林（Andrew Crommelin）與查爾斯・戴維森（Charles Davidson），攜帶兩具望遠鏡，當天天空遠較清朗。

[b]戰火與良心拒服兵役[/b]
愛丁頓是虔誠的貴格會信徒。1918 年他曾因反戰信念面臨徵召，劍橋大學最初為他爭取職務免役遭撤銷，直到 1918 年 7 月自治市審裁庭在戴森致函力陳日食遠征的重要性後，正式認定其良心拒服兵役資格，准予免役十二個月、條件是繼續完成天文與日食觀測工作。""",
	},
	{
		"title": "兩地數據與爭議",
		"plate": "res://assets/art/plates/sobral_square.jpg",
		"body": """[b]三種理論預測（太陽邊緣的星光偏折）[/b]
• [b]0″（無偏折）[/b]：光完全不受太陽引力影響。
• [b]0.87″（牛頓式半值）[/b]：按經典微粒受引力拉扯推算（愛因斯坦 1911 年早期預言約 0.83″）。
• [b]1.75″（廣義相對論全值）[/b]：愛因斯坦 1915 年完成廣義相對論後給出的最終預測，加上空間彎曲，偏折量正好加倍。

[b]1919 年 11 月 6 日倫敦聯席會議公布的史實數據[/b]
• [b]索布拉爾 4 吋望遠鏡（7 張清晰底片）[/b]：1.98″ ± 0.12″（機率誤差）。
• [b]普林西比（2 張底片）[/b]：1.61″ ± 0.30″（機率誤差）。
• [b]索布拉爾天體照相儀（18 張模糊底片）[/b]：因日間高溫使定天鏡面略微變形失焦，依不同比例尺歸算給出約 0.93″（或 1.52″），報告中賦予極低權重，但也完整留存於紀錄。

歷史上，正是兩地獨立觀測互為印證，才使皇家學會與皇家天文學會判定廣義相對論勝出。直到數十年後電波天文與太空測量，才將誤差縮小至萬分之幾。""",
	},
	{
		"title": "真實與虛構人物",
		"plate": "res://assets/art/plates/cambridge_exterior.jpg",
		"body": """[b]史實人物[/b]
• [b]Arthur Eddington（亞瑟・愛丁頓）[/b]：劍橋天文台台長、普林西比觀測隊領隊。歷史上確曾寄出「Through cloud, hopeful（隔著雲，有希望）」之電文，並於書信回憶全食當下幾乎全程低頭換底片，幾乎沒看天。
• [b]Edwin Cottingham（埃德溫・科廷漢姆）[/b]：精密製錶師與儀器專家，負責維護定天鏡驅動與曝光協作。
• [b]Frank Dyson（法蘭克・戴森）[/b]：皇家天文學家，1919 年遠征計畫的幕後推手與索布拉爾數據歸算主導者。

[b]本作戲劇虛構角色[/b]
• [b]你（觀測助手）[/b]：歷史上普林西比現場僅愛丁頓與科廷漢姆兩位英國天文學者（另由當地 Roça Sundy 種植園工人與翻譯 Wright、Lewis 協助架設營地與運輸）。主角為讓玩家親身體驗觀雲、快門與量測而設。
• [b]Kit（基特）[/b]：劍橋觀測室與你並肩工作的虛構同僚，象徵戰時留守天文台、默默記錄數據的無名工作者。
• [b]Ashby 先生[/b]：虛構的劍橋資深天文學者，代表當時學界基於兩百年牛頓成就而保持嚴謹懷疑的理性聲音——而非反派。""",
	},
	{
		"title": "遊戲模擬與視覺註記",
		"plate": "res://assets/art/plates/burlington_house.jpg",
		"body": """[b]關於遊戲內的觀測與量測模型[/b]
• 普林西比 1919 年的原始玻璃底片早已佚失，現存僅餘少量印刷複製影像。遊戲中你所顯影、比對、量測的每張底片皆由物理示意模型即時計算生成，並非史實底片掃描。
• 為便於在螢幕上以肉眼看見星光位移，閃爍比對鏡與測微器中的星點偏移量有刻意放大；遊戲中的全食時間預設壓縮至約兩分鐘（可在設定開啟「慢速全食」放寬一倍時間）。
• 暗房將愛丁頓在島上連續六晚顯影與量測的過程濃縮為單一晚上的沉浸體驗。

[b]關於肖像與場景銅版畫[/b]
• 所有人物肖像、建築與儀器皆採 1919 年科學期刊銅版畫風格重新創作與推測重建，非歷史原版照片。Roça Sundy 觀測棚並無傳世現場照片，場景配置係依據文獻記載之水平鏡筒與定天鏡規格重建。""",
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
	title_box.add_child(P.make_label("真實歷史文獻、科學爭議與本作戲劇虛構之界線說明", 15, P.INK_MUTED, false))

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
