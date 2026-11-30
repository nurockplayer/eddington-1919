@tool
extends EditorPlugin

var notices := MacOSNotices.new()

func _enter_tree() -> void:
	add_export_plugin(notices)

func _exit_tree() -> void:
	remove_export_plugin(notices)

class MacOSNotices extends EditorExportPlugin:
	func _get_name() -> String:
		return "ReleaseNotices"

	func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		if "macos" in features:
			# The macOS exporter copies these into the bundle before signing it.
			add_shared_object("res://tools/godot-notices/LICENSE.txt", [], "Contents/Resources")
			add_shared_object("res://tools/godot-notices/COPYRIGHT.txt", [], "Contents/Resources")
			add_shared_object("res://THIRD_PARTY_NOTICES.md", [], "Contents/Resources")
