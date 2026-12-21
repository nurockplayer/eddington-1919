extends SceneTree
## Both outcomes of the shutter, the January pencil and the November reply.

const Book := preload("album.gd")
const Pointer := preload("pointer.gd")
var failures := 0


func check(condition: bool, what: String) -> void:
	if not condition:
		printerr("FAIL: ", what)
		failures += 1


func _initialize() -> void:
	var plates := {}
	var facts := {"forecast": 2, "fuel": 0, "squalls": 2, "cargo": "hood", "agrees": false, "headline": 1}
	for glass in [0, 2]:
		facts.glass = glass
		for chapter in ["invitation", "passage", "shore", "rain", "oxford", "winter", "brazil", "hearth"]:
			var book := Book.new(chapter, facts)
			for page in book.pages:
				var id: String = page[0]
				plates[id] = true
				var picture = load(Book.PRINT_PATH % id)
				check(picture is Texture2D and picture.get_size() == Vector2(1600, 1106), id)
				check(Pointer.hit(chapter, book, Book.FRAME.get_center()).get("key") == KEY_SPACE, id)
				var before := book.s.duplicate(true)
				book.press(KEY_SPACE)
				check(book.enlarged and not book.press(KEY_ENTER), "No choice committed while enlarged")
				book.press(KEY_TAB)
				check(not book.enlarged and book.s == before, "Return to same pencil mark")
				if page[5] != "":
					book.press(KEY_LEFT)
					check(book.s.cursor == page[6].size() - 1, "Cycle choice")
				book.press(KEY_ENTER)
			if chapter == "invitation":
				check(book.evidence().forecast == 2, "Keep the question mark")
			if chapter == "hearth":
				check(book.january == facts.forecast and book.evidence().revision == 2, "Two dates")
	check("還濕著" in Book.new("shore", facts).pages[0][4], "Old squalls used to wet the packing")
	facts.damp = 0
	check("還乾著" in Book.new("shore", facts).pages[0][4], "Drying at sea changes the letter")
	check(plates.has_all(Book.PLATES) and plates.size() == 19, "Every relief print is reachable")
	print("Campaign relief prints: %d images, %d failures" % [plates.size(), failures])
	quit(int(failures != 0))
