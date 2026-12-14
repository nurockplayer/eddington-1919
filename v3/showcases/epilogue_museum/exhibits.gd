extends RefCounted

const FOLDER := "res://v3/showcases/epilogue_museum/assets/"


static func instantiate(model: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_EMBED_AS_UNCOMPRESSED
	var path := FOLDER + model + ".glb"
	var error := document.append_from_file(path, state)
	assert(error == OK, "Could not read %s (%s)" % [path, error_string(error)])
	return document.generate_scene(state)
