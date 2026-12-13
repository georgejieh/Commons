extends SceneTree
## Exits 1 if core/ or data/ breaks the layer rules. Usage:
##   godot --headless --path . --script res://tools/check_layers.gd


func _initialize() -> void:
	var problems: PackedStringArray = LayerCheck.scan("res://core")
	problems.append_array(LayerCheck.scan("res://data"))
	for problem: String in problems:
		printerr(problem)
	print("Layer check: %d problem(s)" % problems.size())
	quit(1 if problems.size() > 0 else 0)
