extends SceneTree

const ROOT := "res://v3/achievements/"
const IDS := [
	"mercury_43", "falling_light", "conscience_of_1918", "two_ships_one_shadow",
	"ten_seconds_in_clouds", "stillness_at_c2", "against_the_storm", "crosshair_at_midpoint",
	"honest_weight", "kit_returns", "under_newtons_gaze", "after_the_clouds",
]
const LOCALES := ["en", "ja", "zh_TW", "ko"]
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var paths := ["milestone_tracker.gd", "steam_bridge.gd", "scenes/medal_drawer.tscn"]
	for path in paths:
		_expect(ResourceLoader.exists(ROOT + path), "%s is available" % path)
	if _failures:
		_finish()
		return

	var tracker_script := load(ROOT + paths[0]) as GDScript
	var save_path := "user://epic_v3_milestones_test_%d.json" % OS.get_process_id()
	var tracker = tracker_script.new(save_path)
	_expect(tracker.milestones.keys() == IDS, "all twelve historical milestones are in drawer order")
	for id in IDS:
		var copy: Dictionary = tracker.milestones[id]["locales"]
		_expect(copy.size() == 4, "%s has four locales" % id)
		for locale in LOCALES:
			var entry: Dictionary = copy.get(locale, {})
			_expect(entry.size() == 3 and not entry.get("title", "").is_empty() and
				not entry.get("description", "").is_empty() and not entry.get("date", "").is_empty(),
				"%s has title, description and date in %s" % [id, locale])

	var fake_steam := SteamProbe.new()
	var bridge = (load(ROOT + paths[1]) as GDScript).new(fake_steam)
	_expect(not bridge.publish(IDS[0]) and fake_steam.calls == 0, "headless Steam makes no backend calls")
	_expect(not (load(ROOT + paths[1]) as GDScript).new().publish(IDS[0]), "absent Steam is safe")

	var drawer := (load(ROOT + paths[2]) as PackedScene).instantiate()
	drawer.bind(tracker)
	root.add_child(drawer)
	_expect(drawer.get_node("Seats").get_child_count() == 12, "headless drawer built twelve recesses")
	_expect(drawer.get_node("Medals").get_child_count() == 0, "all medals start locked")
	var toast = (load(ROOT + "milestone_toast.gd") as GDScript).new()
	root.add_child(toast)
	toast.bind(tracker)
	var notifications: Array[String] = []
	tracker.unlocked.connect(func(id: String) -> void: notifications.append(id))

	TranslationServer.set_locale("en")
	_expect(tracker.unlock(IDS[0]), "first unlock succeeds")
	_expect(drawer.get_node("Medals").get_child_count() == 1, "drawer adds one medal on unlock")
	_expect(toast.get_child(0).text.contains(tracker.localized(IDS[0], "en")["title"]),
		"unlock produces a localised line of text")
	_expect(not tracker.unlock(IDS[0]), "duplicate unlock is idempotent")
	_expect(not tracker.unlock("unknown"), "unknown ID does not earn a medal")
	_expect(notifications == [IDS[0]], "duplicate and unknown unlocks send no notification")
	_expect(tracker_script.new(save_path).is_unlocked(IDS[0]), "first unlock survives reload")
	_expect(not FileAccess.file_exists(save_path + ".tmp"), "atomic replace leaves no temporary save")

	tracker.record_plate(15, true, true)
	tracker.record_plate(16, false, true)
	tracker.record_plate(16, true, false)
	tracker.record_totality(301.9, false)
	tracker.record_totality(302.0, true)
	tracker.record_expedition(false, 0)
	tracker.record_expedition(true, 1)
	tracker.record_micrometer(false, 0)
	tracker.record_micrometer(true, 1)
	tracker.inspect_sobral_crate(4)
	tracker.commit_astro_weight()
	tracker.project_slide("principe")
	tracker.finish_act(5)
	for id in IDS.slice(4, 12):
		_expect(not tracker.is_unlocked(id), "%s requires the specified evidence" % id)
	tracker.begin_run()
	tracker.inspect_sobral_crate(13)
	tracker.commit_astro_weight()
	tracker.project_slide("sobral_4in")
	_expect(not tracker.is_unlocked("honest_weight"), "crate inspections cannot span runs")
	_expect(not tracker.is_unlocked("under_newtons_gaze"), "projected slides cannot span runs")

	for index in [1, 2, 3, 9]:
		tracker.unlock(IDS[index])
	tracker.record_plate(16, true, true)
	tracker.record_totality(302.0, false)
	tracker.record_expedition(true, 0)
	tracker.record_micrometer(true, 0)
	tracker.inspect_sobral_crate(4)
	_expect(not tracker.is_unlocked("honest_weight"), "inspections alone do not commit weight")
	tracker.commit_astro_weight()
	tracker.project_slide("principe")
	for act in range(1, 6):
		tracker.finish_act(act)
	var reloaded = tracker_script.new(save_path)
	for id in IDS:
		_expect(reloaded.is_unlocked(id), "%s survives atomic replacement" % id)
	_expect(drawer.get_node("Medals").get_child_count() == 12, "drawer displays all earned medals")
	_expect(not FileAccess.file_exists(save_path + ".tmp"), "subsequent saves replace the file")
	_expect(DirAccess.remove_absolute(save_path) == OK, "test save removed")
	_test_shared_save(tracker_script, save_path.get_basename() + "_shared.json")
	_test_incomplete_save(save_path.get_basename() + "_incomplete.json")
	_finish()


func _test_shared_save(tracker_script: GDScript, path: String) -> void:
	var first = tracker_script.new(path)
	var second = tracker_script.new(path)
	_expect(first.unlock(IDS[0]), "first expedition earns Mercury")
	_expect(second.unlock(IDS[1]), "second expedition earns Falling Light from a stale view")
	var reloaded = tracker_script.new(path)
	_expect(reloaded.is_unlocked(IDS[0]) and reloaded.is_unlocked(IDS[1]),
		"shared save retains medals from both expeditions")

	var lock := path + ".lock"
	_expect(DirAccess.make_dir_absolute(lock) == OK, "another writer holds the save lock")
	_expect(not second.unlock(IDS[2]), "a busy writer cannot replace the profile")
	_expect(not tracker_script.new(path).is_unlocked(IDS[2]), "busy write leaves the save unchanged")
	_expect(DirAccess.remove_absolute(lock) == OK, "other writer releases the lock")
	_expect(second.unlock(IDS[2]), "unlock can be retried after the lock clears")
	_expect(DirAccess.remove_absolute(path) == OK, "shared test save removed")


func _test_incomplete_save(path: String) -> void:
	var tracker := IncompleteWriteTracker.new(path)
	_expect(tracker.unlock(IDS[0]), "incomplete-write fixture has a valid profile")
	var original := FileAccess.get_file_as_bytes(path)
	tracker.drop_buffer = true
	_expect(not tracker.unlock(IDS[1]), "incomplete staging cannot award a medal")
	_expect(FileAccess.get_file_as_bytes(path) == original, "incomplete staging leaves the profile intact")
	_expect(not tracker.is_unlocked(IDS[1]), "failed staging leaves the in-memory medal locked")
	_expect(DirAccess.remove_absolute(path) == OK, "incomplete-write test save removed")


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)


func _finish() -> void:
	print("Milestones: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(int(_failures > 0))


class SteamProbe extends RefCounted:
	var calls := 0

	func loggedOn() -> bool:
		calls += 1
		return true


class IncompleteWriteTracker extends "res://v3/achievements/milestone_tracker.gd":
	var drop_buffer := false

	func _write_staged(temp: String, payload: PackedByteArray) -> Error:
		# Simulate a close that drops buffered bytes after store_buffer reported success.
		return super._write_staged(temp, PackedByteArray() if drop_buffer else payload)
