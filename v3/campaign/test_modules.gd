extends SceneTree

var failures := 0
var clickable := {}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var names := OS.get_cmdline_user_args()
	if names.is_empty():
		names = PackedStringArray(["cambridge", "voyage", "island", "laboratory", "variables", "signals", "hearing"])
	for seed_number in [1919, 1920, 1903, 2136]:
		var facts := {}
		for id in names:
			var model = load("res://v3/campaign/%s.gd" % id)
			var driver = load("res://v3/campaign/solve_%s.gd" % id)
			if not model or not model.can_instantiate() or not driver or not driver.can_instantiate():
				failures += 1
				continue
			var task = model.new(seed_number, facts)
			var done := false
			var steps := 0
			var previous := ""
			while not done and steps < 1100:
				if seed_number == 1919 and previous != task.title():
					_pointer(id, task)
					previous = task.title()
				var controls: Array = task.controls()
				var key: Key = driver.next_key(task)
				if not controls.any(func(k): return k[0] == key) or preload("annotations.gd").explain(id, task).is_empty() or task.hint().is_empty() or task.objective().is_empty():
					printerr("Missing controls or hint ", id, " ", key, " ", task.title(), " ", controls)
					failures += 1
					break
				done = task.press(key)
				steps += 1
				var restored = model.new(seed_number, facts)
				restored.s = bytes_to_var(var_to_bytes(task.s))
				task = restored
			if not done:
				printerr("Blocked ", id, " ", task.s)
				failures += 1
			else:
				facts.merge(task.evidence(), true)
				print(seed_number, " ", id, " ", steps, " inputs ", task.evidence())
	for id in names:
		if not clickable.has(id):
			printerr("No direct manipulation reached in ", id)
			failures += 1
	print("Campaign activities: %d failures" % failures)
	quit(int(failures > 0))


func _pointer(id: String, task) -> void:
	var targets := 0
	var state: Dictionary = task.s.duplicate(true)
	# Sample the full drafting surface once on every page. Looking at an
	# instrument must not move it. Every target must be reachable from its centre.
	for y in range(145, 730, 31):
		for x in range(80, 1532, 33):
			var hit := preload("pointer.gd").hit(id, task, Vector2(x, y))
			if hit.is_empty():
				continue
			targets += 1
			var centre: Vector2 = hit.frame.get_center()
			var near := preload("pointer.gd").hit(id, task, centre)
			if near.is_empty() or hit.key != near.key or not task.s.has_all(hit.changes.keys()):
				printerr("Invalid hit ", id, " ", task.title(), " ", hit)
				failures += 1
				return
			if hit.key != KEY_NONE and not task.controls().any(func(pair): return pair[0] == hit.key):
				printerr("Missing control ", id, " ", hit)
				failures += 1
				return
	if state != task.s:
		printerr("Hover changed ", id)
		failures += 1
	if targets > 0:
		clickable[id] = true
