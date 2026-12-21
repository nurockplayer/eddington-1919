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


func paint() -> void:
	folder = OS.get_cmdline_user_args()[0]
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
