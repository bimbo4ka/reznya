extends SceneTree

var count := 0
var errors := 0

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	for d in ["res://scripts","res://scenes","res://assets"]:
		inspect(d)
	if errors==0 and count>24:
		print("PASS loaded ",count," application resources")
		quit(0)
	else:
		print("FAIL resources ",errors," count ",count)
		quit(1)

func inspect(folder: String) -> void:
	for file in ResourceLoader.list_directory(folder):
		var path := folder.path_join(file)
		if file.ends_with("/"):
			inspect(path)
		elif file.get_extension() in ["gd","tscn","tres","gdshader","png","ttf","ogg","svg"]:
			var res := load(path)
			if res==null or (res is GDScript and not res.can_instantiate()):
				errors += 1
				print("FAIL ",path)
			count += 1
