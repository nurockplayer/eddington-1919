extends SceneTree

const WORKBENCH := preload("workbench.gd")
const SHOTS := ["00-overview", "01-berlin-letter", "02-micrometer",
    "03-metronome", "04-morse-key", "05-gravitometer"]
const CAPTURE_SIZE := Vector2i(1920, 1080)


func _initialize() -> void:
    start.call_deferred()


func start() -> void:
    var args := OS.get_cmdline_user_args()
    if not args.is_empty() and (args.size() != 2 or args[0] != "--capture-dir" or args[1].is_empty()):
        printerr("Usage: play.sh [--capture-dir <path>]")
        quit(2)
        return
    var directory := ""
    if not args.is_empty():
        directory = ProjectSettings.globalize_path(args[1])
        if directory.is_relative_path():
            directory = ProjectSettings.globalize_path("res://").path_join(directory)
        for shot in SHOTS:
            if refuse_overwrite(directory.path_join(shot + ".png")):
                return
        if DisplayServer.get_name() == "headless":
            printerr("--capture-dir requires a Forward+ display")
            quit(2)
            return

    root.title = "Eddington 1919 · Optical Craft Workbench"
    var bench := WORKBENCH.new()
    root.add_child(bench)
    if not args.is_empty():
        await capture(bench, directory)


func refuse_overwrite(path: String) -> bool:
    if not FileAccess.file_exists(path):
        return false
    printerr("Capture already exists: ", path)
    quit(1)
    return true


func capture(bench: WORKBENCH, directory: String) -> void:
    var error := DirAccess.make_dir_recursive_absolute(directory)
    if error != OK:
        printerr("Cannot create capture directory: ", error_string(error))
        quit(1)
        return

    root.size = CAPTURE_SIZE
    print("CAPTURE staging")
    for i in SHOTS.size():
        bench.inspect(i, true)
        match i:
            1:
                bench.break_seal()
                await create_timer(1.44).timeout
            2:
                bench.focus_goal = 1.0
                await create_timer(0.88).timeout
            3:
                bench.adjust_tempo(1)
                await create_timer(0.48).timeout
            4:
                bench.tap_morse()
            5:
                bench.adjust_dial(1)
                await create_timer(0.89).timeout
        if i == 0:
            print("CAPTURE draw expected")
        await process_frame
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        if image.get_size() != CAPTURE_SIZE:
            image.resize(CAPTURE_SIZE.x, CAPTURE_SIZE.y, Image.INTERPOLATE_LANCZOS)
        var path: String = directory.path_join(SHOTS[i] + ".png")
        if refuse_overwrite(path):
            return
        error = image.save_png(path)
        if error != OK:
            printerr("Cannot save ", path, ": ", error_string(error))
            quit(1)
            return
        if i == 0:
            print("CAPTURE first frame saved")
    print("CAPTURE done")
    quit()
