extends Control
## A separate scene lets the renderer retire the rainforest, portraits and
## shadow maps before the campaign loads its sky, catalogue and field kit.
const FONT := preload("res://assets/fonts/LXGWWenKaiTC-Bold.ttf")
const CAMPAIGN := "res://v3/campaign/campaign.tscn"
const INK := Color("091521")
const PAPER := Color("eee6d3")
const GOLD := Color("e8bc79")
# Load big imports on a worker. Compile GDScript on the main thread, one
# set per frame. Keep strong references until the next set owns the resources.
const IMPORTS := [
	"res://v3/assets/models/northumberland.glb",
	"res://v3/assets/models/principe_rig_a.glb",
	"res://v3/assets/player_hand/player_hand.glb",
	"res://v3/acts/act3_principe/rough-linen-normal.png",
	"res://v3/acts/act3_principe/brown-mud-normal.jpg",
	"res://v3/acts/act3_principe/brown-mud-diffuse.jpg",
	"res://v3/acts/act1_cambridge/assets/wooden_planks_nor_gl_2k.jpg",
	"res://v3/acts/act1_cambridge/assets/wooden_planks_diff_2k.jpg",
	"res://slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg",
	"res://slice3d/assets/wood/wood_table_large_diff_2k.jpg",
]
const SETS := [
	"res://v3/acts/act3_principe/act3.tscn",
	"res://v3/acts/act1_cambridge/act1_dome.tscn",
	CAMPAIGN,
]
var resources: Array[Resource] = []
var pending := ""
var progress := 0.0
var failed := false
var started := false
var next_check := 0
var elapsed := 0.0
var arrival := false
var promise := false

static func reply(promised: bool) -> String:
	return "「聽到三下就過來。」" if promised else "「先拍星。」"

func _ready() -> void:
	arrival = get_tree().has_meta("ridge_arrival")
	if arrival: promise = get_tree().get_meta("ridge_arrival").kit_word == 0
	print("Passage begin ",Time.get_ticks_msec()," arrival=",arrival," promise=",promise)
	queue_redraw()

func _begin() -> void:
	started = true
	failed = false
	progress = 0.0
	resources.clear()
	pending = ""

func _fail(err: int) -> void:
	failed = true
	print("Passage failed ",error_string(err))
	queue_redraw()

func _process(dt: float) -> void:
	elapsed += dt
	if failed: return
	queue_redraw()
	if not started:
		# Present the first caption before scheduling the scene graph.
		if elapsed >= 0.08: _begin()
		return
	var i := resources.size()
	var total := IMPORTS.size()+SETS.size()
	if i == total:
		print("Passage enter ",Time.get_ticks_msec())
		var err := get_tree().change_scene_to_packed(resources.back() as PackedScene)
		if err != OK: _fail(err)
		return
	var resource: Resource
	if i < IMPORTS.size():
		if pending.is_empty():
			pending = IMPORTS[i]
			var err := ResourceLoader.load_threaded_request(pending)
			if err != OK:
				_fail(err)
				return
		var now := Time.get_ticks_msec()
		if now < next_check: return
		next_check = now + 32
		var status := ResourceLoader.load_threaded_get_status(pending)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		resource = ResourceLoader.load_threaded_get(pending)
		pending = ""
	else:
		resource = load(SETS[i-IMPORTS.size()]) as PackedScene
	if not resource:
		_fail(ERR_FILE_CANT_READ)
		return
	resources.append(resource)
	progress = float(resources.size()) / total

func _input(event: InputEvent) -> void:
	if not failed: return
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E,KEY_ENTER,KEY_SPACE]) or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_begin()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var factor := minf(size.x/1600.0,size.y/900.0)
	draw_set_transform(size*0.5,0,factor*Vector2.ONE)
	draw_arc(Vector2(0,-74),36,0,TAU,72,Color("3f5260"),2.4,true)
	var arc := elapsed*1.4 if not GameSettings.reduced_motion else -PI*0.5
	draw_arc(Vector2(0,-74),36,arc,arc+1.21,34,GOLD,3.0,true)
	var caption := "收好觀測簿，返回劍橋"
	if arrival: caption = reply(promise)
	var info := "正在架設觀測鏡" if arrival else "正在翻回扉頁"
	if failed:
		caption = "這一幕沒能載入"
		info = "按 Enter 或手把 A 再試一次"
	elif progress>=1.0:
		info = "展開星圖" if arrival else "翻開觀測簿"
	else:
		info += "　%d%%" % floori(progress*100)
	draw_string(FONT,Vector2(-640,32),caption,HORIZONTAL_ALIGNMENT_CENTER,1280,40,PAPER)
	draw_string(FONT,Vector2(-640,98),info,HORIZONTAL_ALIGNMENT_CENTER,1280,24,GOLD)
