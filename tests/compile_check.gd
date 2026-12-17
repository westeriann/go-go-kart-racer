# godot --headless --path . --script res://tests/compile_check.gd
extends SceneTree


func _initialize() -> void:
	var bad := 0
	for dir_path in ["res://scripts", "res://tests"]:
		var d := DirAccess.open(dir_path)
		for f in d.get_files():
			if f.ends_with(".gd"):
				var s: GDScript = load(dir_path + "/" + f)
				if s == null or not s.can_instantiate() and not f.begins_with("game_") and not f in ["retro.gd", "items.gd"]:
					print("BROKEN ", f)
					bad += 1
	print("compile check: %d broken" % bad)
	quit(1 if bad > 0 else 0)
