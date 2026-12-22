extends SceneTree
## Packs the WAV files from bake_audio.mjs into compressed Godot sounds under res://audio.
##
##   godot --headless --path . --script res://tools/pack_audio.gd -- <folder bake_audio.mjs wrote to>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: pack_audio.gd -- <baked folder>")
		quit(1)
		return
	var src: String = args[0]
	var total := 0
	var bad := 0
	for kind: String in ["music", "sfx"]:
		var out := "res://audio/%s" % kind
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
		for f in DirAccess.get_files_at(src.path_join(kind)):
			if f.get_extension() != "wav":
				continue
			var name := f.get_basename()
			var loop := kind == "music" or name.begins_with("loop_")
			# QOA is a fifth of the size of plain WAV and cheap to decode. The three engine-type
			# loops stay uncompressed because they are pitched all the time.
			var s := AudioStreamWAV.load_from_file(src.path_join(kind).path_join(f), {"compress/mode": 0 if name.begins_with("loop_") else 2})
			if s == null:
				push_error("could not read " + f)
				bad += 1
				continue
			if loop:
				s.loop_mode = AudioStreamWAV.LOOP_FORWARD
				s.loop_begin = 0
				s.loop_end = int(round(s.get_length() * s.mix_rate))
			if ResourceSaver.save(s, out.path_join(name + ".res"), ResourceSaver.FLAG_COMPRESS) != OK:
				bad += 1
			total += 1
			if loop:
				print("%s/%s  %.2f s  loop_end %d" % [kind, name, s.get_length(), s.loop_end])
	print("packed %d sounds, %d failed" % [total, bad])
	quit(1 if bad > 0 else 0)
