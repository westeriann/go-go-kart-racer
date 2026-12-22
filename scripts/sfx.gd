class_name Sfx
extends RefCounted
## Safe access to the sound player (autoload "Synth"): a no-op when it is absent (headless tests).


static func _synth() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("Synth")


static func play(sfx: String, arg := -1) -> void:
	var s := _synth()
	if s:
		s.play(sfx, arg)


static func chatter(pitch: float, mood: String, vol := 0.1) -> void:
	var s := _synth()
	if s:
		s.chatter(pitch, mood, vol)


static func get_value(prop: StringName, fallback: Variant = null) -> Variant:
	var s := _synth()
	return s.get(prop) if s else fallback


static func set_value(prop: StringName, value: Variant) -> void:
	var s := _synth()
	if s:
		s.set(prop, value)
