class_name ScriptText
extends RefCounted
## Separates GDScript code from comments, so every text scan treats them the same way.


## Returns `text` with each comment removed, keeping line numbers. A `#` inside a string
## literal is not a comment.
static func code_of(text: String) -> String:
	var lines: PackedStringArray = text.split("\n")
	for index: int in lines.size():
		var line: String = lines[index]
		if line.contains("#"):
			lines[index] = _without_comment(line)
	return "\n".join(lines)


static func _without_comment(line: String) -> String:
	var quote: String = ""
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if not quote.is_empty():
			if character == "\\":
				index += 1
			elif character == quote:
				quote = ""
		elif character == '"' or character == "'":
			quote = character
		elif character == "#":
			return line.substr(0, index)
		index += 1
	return line
