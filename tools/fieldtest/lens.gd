extends "res://tools/fieldtest/record.gd"
## CPU proofs of the same optical layer, sea chart and letters as the game.
## The flat sky beneath the optics stands in for the 3D cloud compositor.

const Eclipse := preload("res://v3/campaign/totality.gd")
const Log := preload("res://v3/campaign/field_book.gd")
const Folio := preload("res://v3/campaign/album.gd")
var folder := ""


func begin(id: String, background: Color) -> void:
	entries.clear()
	labels.clear()
	texts.clear()
	file_name = id
	draw_rect(Rect2(0, 0, 1600, 900), background)


func save_frame() -> void:
	var target := folder.path_join(file_name)
	DirAccess.make_dir_recursive_absolute(target)
	var frame := FileAccess.open(target.path_join("frame.json"), FileAccess.WRITE)
	frame.store_string(JSON.stringify(entries))
	frame.close()
	print(file_name)


class Observer:
	var facts := {"harbour": "brothers", "kit_word": 0}
	var pad := false
	var speed := 1.0
	var lookout := true
	var overview := false
	var lens := {"fov": 2.71}

	func goal() -> float:
		return 5.0


# Same scale and footer as the live instrument panel, in screen units.
func _scale_bar(x: float, y: float, error: float) -> void:
	draw_line(Vector2(x-215, y), Vector2(x+215, y), GOLD, 1.5)
	for i in range(-10, 11):
		var at := Vector2(x + i * 21, y)
		draw_line(at, at + Vector2(0, -28 if i % 5 == 0 else -12), GOLD, 2)
	var tip := Vector2(x + 210.0 * error, y)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(9, 16), tip + Vector2(-9, 16)]),
		COOL if absf(error) < 0.04 else RED)


func _footer(action: String, hint: String) -> void:
	draw_rect(Rect2(-2200, 774, 6000, 2000), Color("080e17ed"))
	draw_line(Vector2(54, 774), Vector2(1546, 774), Color(GOLD, 0.55), 1.0)
	_center(800, 822, action, 28)
	_center(800, 865, hint, 22, GOLD)


# Exercise the same overlap between a shutter notification and the loan
# prompt as in the live view. The text recorder alone cannot see a banner.
func _squall() -> void:
	var model := Log.new(1919)
	var scene := Observer.new()
	model.fit({"island_kit": "rack"})
	model.trim(-6)
	model.advance(8.0 - model.clock)
	begin("cloud-plan", NIGHT)
	Eclipse.optics(self, model, scene.lens.fov, false)
	Eclipse.instruments(self, model, scene)
	save_frame()
	model.advance(22.25 - model.clock)
	model.shutter()
	model.advance(5.75)
	model.shutter()
	begin("notification", NIGHT)
	Eclipse.optics(self, model, scene.lens.fov, false)
	Eclipse.instruments(self, model, scene)
	var banner := Rect2(220, 695, 1160, 60)
	for item in texts:
		if banner.intersects(item[0]):
			issues += 1
			print("OVERLAP notification ", item[1])
	draw_rect(banner, Color(NIGHT, 0.94))
	var light: float = model.sim.plates[0].clear
	var note := "已進金線" if light >= scene.goal() else "未達建議值"
	_center(800, 735, "第 1 張已封存　·　淨光 %.1f 秒　·　%s，待顯影" % [light, note], 25)
	save_frame()
	var cues := " ".join(labels)
	if cues.contains("現在能拍") or not cues.contains("換片會停"):
		issues += 1
		print("FAIL: shutter or loan cue conflicts with a pending reload")
	model.advance(model.last_wind() - 5.0 - model.clock)
	model.trim(-roundi(model.sim.drive_error * 10.0))
	model.shutter()
	model.advance(7.0)
	begin("gust", NIGHT)
	Eclipse.optics(self, model, scene.lens.fov, false)
	Eclipse.instruments(self, model, scene)
	save_frame()


func paint() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_squall()
	var run := Log.new(1919)
	run.trim(-6)
	for t in [-0.18, 1.15]:
		begin("bead" if t < 0 else "rim", Color("404956"))
		run.advance(t - run.clock)
		Eclipse.optics(self, run, 1.63, false)
		save_frame()
	for g in run.sim.gaps:
		if g.depth < 0.35:
			run.advance(g.t - run.clock)
			break
	run.offer_lens()
	run.advance(2.5)
	begin("six", Color("323948"))
	Eclipse.optics(self, run, 1.57, false)
	Eclipse.exchange(self, run, true, false, false)
	save_frame()
	var boat := preload("res://v3/campaign/voyage.gd").new(1919, {})
	boat.s.page = 6
	boat._open()
	for i in 4:
		boat.press(KEY_ENTER)
	begin("beacon", NIGHT)
	_text(58, 104, boat.title(), 41)
	boat.render(self, 0)
	_center(800, 804, boat.objective(), 24)
	save_frame()
	for key in [KEY_LEFT, KEY_ENTER, KEY_ENTER, KEY_RIGHT, KEY_RIGHT, KEY_ENTER]:
		boat.press(key)
	for moment in ["narrows", "white-water", "lamps", "reunion"]:
		if moment == "white-water":
			boat.press(KEY_ENTER)
		elif moment == "lamps":
			for i in 48:
				if boat.s.narrows.row == boat.HOME:
					break
				boat.press(boat.pilot_key())
		elif moment == "reunion":
			for i in 3:
				boat.press(KEY_SPACE)
			boat.press(KEY_ENTER)
		begin(moment, NIGHT)
		_text(58, 104, boat.title(), 41)
		boat.render(self, 1.1)
		_center(800, 804, boat.objective(), 24)
		save_frame()
	for i in 3:
		boat.press(KEY_ENTER)
	begin("late-call", NIGHT)
	_text(58, 104, boat.title(), 41)
	boat.render(self, 1.1)
	_center(800, 804, boat.objective(), 24)
	save_frame()
	boat.press(KEY_ENTER)
	boat._advance()
	begin("tide", NIGHT)
	_text(58, 104, boat.title(), 41)
	boat.render(self, 1.1)
	_center(800, 804, boat.objective(), 24)
	save_frame()
	var game := {"facts": {"harbour": "brothers"}}
	for t in [294.0, 301.6, 302.12, 303.6, 306.4]:
		run.advance(t - run.clock)
		if t == 303.6:
			run.mark_contact()
		begin("contact-%03d" % int(t), NIGHT)
		Eclipse.contact_scene(self, run, game, false)
		save_frame()
	var plates := Log.new(1919)
	plates.fit({"cargo": "spring", "island_kit": "rack"})
	for shot in [[22.25, 5.75], [92.25, 14.0], [191.71, 12.0], [278.21, 9.4]]:
		plates.advance(shot[0] - plates.clock)
		plates.trim(-roundi(plates.sim.drive_error * 10.0))
		plates.deep = shot[0] > 270
		plates.shutter()
		plates.advance(shot[1])
		plates.shutter()
	# A salvageable streak. Repeat the actual observation before and after
	# the gust, including the correction while the shutter is still open.
	var salvage := Log.new(1919)
	salvage.fit({"cargo": "spring", "island_kit": "rack"})
	for shot in [[28.35, 6.0, false], [101.226, 13.0, true], [200.70511, 11.0, false], [277.95611, 8.0, true]]:
		salvage.advance(shot[0] - salvage.clock)
		salvage.trim(-roundi(salvage.sim.drive_error * 10.0))
		salvage.deep = shot[2]
		salvage.shutter()
		salvage.advance(shot[1])
		if shot[0] > 270.0:
			salvage.trim(5)
			salvage.advance(1.5)
		salvage.shutter()
	var rescued := Folio.new("oxford", {"proofs": salvage.proof_notes(), "impressions": salvage.impressions()})
	rescued.press(KEY_LEFT)
	rescued.press(KEY_SPACE)
	begin("saved-loupe", NIGHT)
	rescued.render(self, 0)
	if not " ".join(labels).contains("仍能估計中點") or not salvage.sim.plates[3].usable:
		issues += 1
		print("FAIL: missing intermediate streak assessment")
	save_frame()
	var prints := Folio.new("oxford", {"proofs": plates.proof_notes(), "impressions": plates.impressions()})
	for big in [false, true]:
		begin("sheet-large" if big else "sheet", NIGHT)
		prints.enlarged = big
		if not big:
			_text(58, 104, prints.title(), 41)
		prints.render(self, 0)
		save_frame()
	prints.press(KEY_LEFT)
	begin("trail-loupe", NIGHT)
	prints.render(self, 0)
	save_frame()
	prints.press(KEY_SPACE)
	begin("trail-sheet", NIGHT)
	prints.render(self, 0)
	save_frame()
	var pair := Folio.new("postcard", {"proofs": plates.proof_notes(), "impressions": plates.impressions(),
		"glimpse": "seen", "clear_looks": 48, "kit_word": 0, "contact": 302.12, "glass": 4})
	pair.press(KEY_ENTER)
	pair.press(KEY_LEFT)
	pair.press(KEY_ENTER)
	begin("print-at-home", NIGHT)
	pair.render(self, 0)
	save_frame()
	for looks in [8, 23, 24, 47, 48]:
		var packet := {"kit_word": 0, "glimpse": "seen", "clear_looks": looks, "contact": 302.3,
			"glass": 4, "headline": 0, "agrees": true, "proofs": ["5 顆星", "雲霧的散射光蓋住了星點", "星像拖得太長", "9 顆星"]}
		for section in ["rain", "winter", "hearth", "postcard"]:
			var letter := Folio.new(section, packet)
			for i in letter.pages.size():
				letter.s.page = i
				begin("%s-%02d-%d" % [section, looks, i], NIGHT)
				letter.render(self, 0)
				if looks in [8, 24, 48] and section in ["rain", "postcard"]:
					save_frame()
	for branch in ["seen", "cloud", "cut", "none"]:
		var facts := {"kit_word": 0, "beacon": true, "glimpse": branch, "glass": 2,
			"squalls": 1, "fuel": 2, "cargo": "hood", "headline": 0, "agrees": true}
		for section in ["invitation", "shore", "rain", "winter", "hearth"]:
			var letter := Folio.new(section, facts)
			for i in letter.pages.size():
				letter.s.page = i
				begin(branch + "-" + str(letter.pages[i][0]), NIGHT)
				_text(58, 104, letter.title(), 41)
				letter.render(self, 0)
				if branch == "seen" or section == "rain":
					save_frame()
	var empty := Folio.new("rain", {"kit_word": 1, "glimpse": "seen", "glass": 0})
	empty.s.page = 1
	begin("empty-shelter", NIGHT)
	_text(58, 104, empty.title(), 41)
	empty.render(self, 0)
	save_frame()
	print("Eyepiece proofs: %d layout warnings" % issues)
	quit(int(issues != 0))
