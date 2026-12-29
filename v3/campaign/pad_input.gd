extends RefCounted
## A connected controller suggests prompts. Only one the player used can pause play.

var game: Node
var prompts: Control
var device = null
var pause_play: Callable


func _init(scene: Node, ui: Control, on_loss: Callable) -> void:
	game = scene
	prompts = ui
	pause_play = on_loss
	var tree := game.get_tree()
	if tree.has_meta("ridge_input"):
		use(tree.get_meta("ridge_input"))
		tree.remove_meta("ridge_input")
	else:
		game.pad = not Input.get_connected_joypads().is_empty()
	Input.joy_connection_changed.connect(_connection_changed)


func use(id: int) -> void:
	device = id
	if game.pad != (id >= 0):
		prompts.queue_redraw()
	game.pad = id >= 0


func track(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		use(event.device)
	elif ((event is InputEventKey or event is InputEventMouseButton) and event.pressed) \
			or (event is InputEventMouseMotion and not event.relative.is_zero_approx()):
		use(-1)


func _connection_changed(id: int, connected: bool) -> void:
	if device == null:
		game.pad = connected or not Input.get_connected_joypads().is_empty()
		prompts.queue_redraw()
	elif not connected and device == id:
		pause_play.call()
