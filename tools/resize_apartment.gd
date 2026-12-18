extends SceneTree

# godot --headless --script tools/resize_apartment.gd -- path/to/original.png
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1:
		push_error("Expected a source PNG path")
		quit(1)
		return
	var source := Image.load_from_file(args[0])
	if source==null or source.get_width()<640 or source.get_height()<360:
		quit(1)
		return
	print(source.get_size(), " -> 640x360")
	# Filter once at build time, then sample exactly one texel per viewport pixel.
	source.resize(640,360,Image.INTERPOLATE_LANCZOS)
	quit(source.save_png("res://assets/story/apartment_bg.png"))
