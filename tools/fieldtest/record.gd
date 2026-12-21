extends SceneTree
## Recorder for testing the instrument drawings on a headless build.
## Capture visible labels, including one-character compass points and knob IDs.
var issues := 0
var labels := PackedStringArray()
var entries := []
const Stage := preload("res://v3/campaign/view.gd")
const TYPE := Stage.TYPE
const COOL := Stage.COOL
const CREAM := Stage.CREAM
const GOLD := Stage.GOLD
const INK := Stage.INK
const LATIN := Stage.LATIN
const MONO := Stage.MONO
const NIGHT := Stage.NIGHT
const OAK := Stage.OAK
const PAPER := Stage.PAPER
const RED := Stage.RED
var texts := []
var file_name := ""


func _initialize():
	paint.call_deferred()

func _text(x,y,body,px=24,ink=CREAM,font=TYPE):
	var width: float = font.get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var r := Rect2(x,y-px,width,px)
	labels.append(body)
	if x < 0 or x+width>1600 or y>900:
		issues += 1
		print("OFF ",file_name," ",body," ",r)
	if body.length() >= 3:
		for pair in texts:
			var overlap = pair[0].intersection(r)
			if overlap.size.x > 7 and overlap.size.y > minf(pair[0].size.y,px)*0.40:
				issues += 1
				print("OVERLAP ",file_name," ",body," @",r," // ",pair[1]," ",pair[0])
		texts.append([r,body])
	if ink.get_luminance() > 0.38:
		entries.append(["text","000000bb",x+1,y+2,body,px,font.resource_path])
	entries.append(["text",ink.to_html(),x,y,body,px,font.resource_path])

func _center(x,y,body,px=24,ink=CREAM,font=TYPE):
	_text(x-font.get_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5,y,body,px,ink,font)

func draw_rect(r,col,filled=true,width=1,_aa=false):
	entries.append(["rect",col.to_html(),r.position.x,r.position.y,r.size.x,r.size.y,-1 if filled else abs(width)])

func draw_circle(p,r,col,filled=true,width=-1,_aa=false):
	entries.append(["circle",col.to_html(),p.x-r,p.y-r,r*2,r*2,-1 if filled else abs(width)])

func draw_arc(p,r,begin,end,n,col,width=1,_aa=false):
	entries.append(["arc",col.to_html(),p.x,p.y,r,begin,end,abs(width)])

func draw_line(a,b,col,w=1,_aa=false):
	entries.append(["line",col.to_html(),a.x,a.y,b.x,b.y,abs(w)])

func draw_dashed_line(a,b,col,w=1,gap=5):
	entries.append(["dash",col.to_html(),a.x,a.y,b.x,b.y,abs(w),gap])

func draw_polyline(pts,col,w=1,_aa=false):
	var seq := ["path",col.to_html(),abs(w)]
	for p in pts: seq.append_array([p.x,p.y])
	entries.append(seq)

func draw_colored_polygon(pts,col):
	draw_polyline(pts,col)
	entries[-1][2] = -1

func draw_texture_rect(tex,r,_tile,col=Color.WHITE):
	draw_texture_rect_region(tex,r,Rect2(Vector2.ZERO,tex.get_size()),col)

func draw_texture_rect_region(tex,r,crop,col=Color.WHITE):
	entries.append(["image",col.to_html(),r.position.x,r.position.y,r.size.x,r.size.y,tex.resource_path,crop.position.x,crop.position.y,crop.size.x,crop.size.y])

func lines(x: float, y: float, body: String, width: float, px: int, ink: Color) -> void:
	var row := ""
	for letter in body:
		var margin := 0.0 if "。、？！，」』".contains(letter) else px * 0.9
		if "「『".contains(letter):
			margin += px
		if letter == "\n" or TYPE.get_string_size(row + letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - margin:
			_text(x, y, row, px, ink)
			row = ""
			y += px * 1.51
		if letter != "\n":
			row += letter
	_text(x, y, row, px, ink)


func _spark(c: Vector2, r: float, tint: Color) -> void:
	for i in range(5, 0, -1):
		draw_circle(c, r * i * 0.75, Color(tint, tint.a * 0.028), true, -1, true)
	for d in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(c - d * r * 2, c + d * r * 2, Color(tint, tint.a * 0.7), 1.25, true)
	draw_circle(c, r * 0.58, tint, true, -1, true)


const KEYS := {"left":KEY_LEFT, "right":KEY_RIGHT, "t":KEY_T, "tab":KEY_TAB, "space":KEY_SPACE, "enter":KEY_ENTER, "h":KEY_H}
const IDS := ["cambridge", "voyage", "island", "laboratory", "variables", "signals", "hearing"]


func paint():
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args[1] in IDS:
		printerr("Choose from ", IDS)
		quit(2)
		return
	var folder := args[0]
	var id := args[1]
	var log_path := folder.path_join(id+".txt")
	var history := FileAccess.get_file_as_string(log_path).strip_edges() if FileAccess.file_exists(log_path) else ""
	for word in args.slice(2):
		if word == "reset":
			history = ""
		else:
			history += " " + word
	var module = load("res://v3/campaign/%s.gd" % id).new(1919, {"reading":{"n":2,"value":1.76,"sigma":0.19}})
	var help := 0
	var done := false
	var count := 0
	for word in history.split(" ",false):
		var bits := word.split("*")
		var repeats := int(bits[1]) if bits.size() == 2 and bits[1].is_valid_int() else int(bits.size() == 1)
		if bits.size()>2 or not KEYS.has(bits[0]) or repeats < 1 or repeats > 100:
			printerr("Invalid input ",word,". Try ",KEYS.keys())
			quit(2)
			return
		var key: Key = KEYS[bits[0]]
		for _i in repeats:
			if done: break
			count += 1
			if key == KEY_H:
				if id == "cambridge" and module.s.stage == module.ORIENT:
					module.s.bet = true
				help = (help+1) % 3
			elif module.controls().any(func(c): return c[0]==key):
				var previous = [module.title(),module.objective(),module.s.get("step",-1)]
				done = module.press(key)
				if done or previous != [module.title(),module.objective(),module.s.get("step",-1)]:
					help = 0

	print(id," · ",count, " inputs")
	file_name = id
	draw_rect(Rect2(0,0,1600,900),Color("09131d"))
	draw_texture_rect(OAK,Rect2(0,0,1600,900),false,Color("544033"))
	draw_rect(Rect2(0,0,1600,900),Color("061525c9"))
	if done:
		_center(800,470,"完成　·　"+id,42)
	else:
		_text(58,104,module.title(),41)
		module.render(self,0.9)
		var instruction = [module.objective(),module.hint(),preload("res://v3/campaign/annotations.gd").explain(id,module)][help]
		_center(800,804,instruction,24 if instruction.length()<58 else 20,COOL if help else CREAM)
		var keys: Array = module.controls()
		keys.append([KEY_H,["提示","看例子","看目標"][help]])
		var width := minf(295.0,1470.0/keys.size())
		for i in keys.size():
			var frame:=Rect2(804+(i-keys.size()*0.5)*width,841,width-8,49)
			draw_rect(frame,Color("152534"))
			_center(frame.get_center().x,873,Stage.KEYS[keys[i][0]]+"  "+keys[i][1],22,CREAM)
	print("\n".join(labels))
	FileAccess.open(folder.path_join("frame.json"),FileAccess.WRITE).store_string(JSON.stringify(entries))
	FileAccess.open(log_path,FileAccess.WRITE).store_string(history.strip_edges()+"\n")
	quit(0)
