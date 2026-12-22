extends Control

const Passage := preload("crossfade.gd")
const FACE := preload("res://assets/fonts/LXGWWenKaiTC-Bold.ttf")
const ROMAN := preload("res://assets/fonts/LibreBaskerville-Regular.ttf")
const GOLD := Color("ffdb8b")
const WHITE := Color("fffaf0")
const BLACK := Color(0.022,0.035,0.04,0.82)
var run

func label(x: float,y: float,s: String,px: int,c := WHITE,center := false,font: Font = FACE) -> void:
	var at := Vector2(x,y)
	if center: at.x -= font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5
	draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color(0.015,0.022,0.025,0.8))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _draw() -> void:
	if not run: return
	var scale_factor := minf(size.x/1600.0,size.y/900.0)
	draw_set_transform((size-Vector2(1600,900)*scale_factor)*0.5,0,Vector2.ONE*scale_factor)
	var d: float = run.distance
	var use := "X" if run.pad else "E"
	var jump := "A" if run.pad else "空白"
	var grip := "LB" if run.pad else "Shift"
	var retry := "Y" if run.pad else "R"
	var esc := "Start" if run.pad else "Esc"
	var menu := "B" if run.pad else "Tab"
	if run.pause:
		draw_rect(Rect2(-2200,-2200,6000,6000),BLACK)
		label(800,278,"山雨之後",58,WHITE,true)
		label(800,335,"PRÍNCIPE    /    29 MAY 1919",19,GOLD,true,ROMAN)
		label(800,432,"左搖桿移動　右搖桿轉身　RB 回正" if run.pad else "WASD 移動　按住右鍵拖曳或 IJKL 看四周　Q 回正",28,WHITE,true)
		label(800,496,jump+" 跳躍　　　"+use+" 攀爬或使用　　　"+grip+" 穩住腳步",27,WHITE,true)
		label(800,611,esc+" 繼續　　　"+retry+" 回到落腳點　　　"+menu+" 返回五幕封面",26,GOLD,true)
		label(800,700,"本次山路進度只保留到離開為止，五幕存檔不受影響。",22,WHITE,true)
		return
	if run.fade>0 or run.leaving:
		var fade: float = run.fade if not run.leaving else smoothstep(2.18,2.77,run.rig_time)
		draw_rect(Rect2(-2200,-2200,6000,6000),Color(0.015,0.027,0.043,fade))
	if run.leaving and run.rig_time>2.25:
		# Show the reply before the renderer starts freeing the rainforest.
		var alpha := smoothstep(2.32,2.66,run.rig_time)
		draw_string(FACE,Vector2(160,482),Passage.reply(run.promised),HORIZONTAL_ALIGNMENT_CENTER,1280,40,Color(Passage.PAPER,alpha))
		return
	if run.aligning:
		label(55,72,"觀測棚　／　校準反射光路",27)
		if run.speak>0: label(800,746,run.line,27,WHITE,true)
		if run.aligned:
			label(800,818,use+"　替你留六秒　　　　"+jump+"　我不能先答應",28,GOLD,true)
		else:
			var controls := "左搖桿" if run.pad else "WASD"
			label(800,816,controls+" 移動光斑　　 "+grip+" 微調　　 "+use+" 鎖緊",27,GOLD,true)
		return
	if run.leaving:
		label(800,782,run.line,28,WHITE,true)
		return
	if run.elapsed<6:
		label(62,81,"PRÍNCIPE    /    29 MAY 1919",20,GOLD,false,ROMAN)
		label(60,151,"山雨之後",49)
	else:
		var goal := "把底片帶到山頂的觀測棚"
		if d>=28 and d<50: goal = "穿過急流，或沿斷階取回發條"
		elif d>=60 and run.bridge<3: goal = "和基特一起放下吊橋"
		elif d>=83 and d<97: goal = "跑過鬆動的棧板"
		label(55,69,goal,26)
		var cargo: String = "備用發條" if run.spring else "遮光油布"
		if run.wet: cargo += "　·　已綁乾繩" if run.fastened else "　·　濕片匣"
		label(56,105,cargo,20,GOLD)
	var hint := ""
	if d<4: hint = "左搖桿 移動　　右搖桿 環顧" if run.pad else "WASD 移動　　按住滑鼠右鍵環顧　　Q 回正"
	elif d<8.3: hint = jump+"　跑到斷口時起跳"
	elif run.near_lip(): hint = use+"　抓住橫木翻上去"
	elif (d>17.5 and d<21) or (d>78 and d<82): hint = "走近黃漆橫木　·　"+use+" 攀爬"
	elif d>34 and d<48:
		if run.body.position.x<0:
			hint = grip+"　按住慢行，穩住腳步" if run.flood<0.3 else "水勢變急　·　按住 "+grip
		elif not run.spring and run.body.position.distance_to(run.CRATES)<1.94:
			hint = use+"　取回發條，留下遮光油布"
		else: hint = jump+"　跑跳過斷階"
	elif run.near_wheel() and run.bridge<3:
		hint = use+"　指針入框時卡住棘爪　　%d / 3"%run.bridge
		draw_rect(Rect2(640,686,320,12),BLACK)
		draw_rect(Rect2(744,682,112,20),Color("c89139"))
		draw_rect(Rect2(797+run.drum*151,677,6,30),WHITE)
	elif d>61 and d<68 and run.bridge<3: hint = "走近左側黃銅絞盤"
	elif d>105 and not run.leaving:
		hint = "走到帆布棚下的鏡架前"
		if run.body.position.distance_to(run.CAMP)<2.9:
			hint = use+("　用乾繩綁住濕片匣" if run.wet and not run.fastened else "　架起追蹤鏡")
	if run.speak>0:
		label(800,762,run.line,28,WHITE,true)
	if hint!="":
		var width := FACE.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+56
		draw_rect(Rect2(800-width/2,801,width,55),BLACK)
		draw_rect(Rect2(800-width/2,801,3,55),GOLD)
		label(800,837,hint,24,GOLD,true)
	if not run.leaving: label(1543,848,esc,18,WHITE,true,ROMAN)
