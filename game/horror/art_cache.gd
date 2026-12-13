class_name ArtCache
extends RefCounted
## Loads pictures on demand by file and holds at most `limit` of them, dropping the least
## recently requested first. A dropped picture still shown by a node stays loaded.

## Maximum number of pictures held at once, at least 1.
var limit: int
var _held: Dictionary[String, Texture2D] = {}
# Paths in the order they were last requested, oldest first.
var _order: Array[String] = []


func _init(max_count: int) -> void:
	limit = maxi(max_count, 1)


## Returns the picture at `path`, loading it if it is not held; null for an empty path.
func picture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _held.has(path):
		_order.erase(path)
		_order.append(path)
		return _held[path]
	var texture: Texture2D = load(path)
	_held[path] = texture
	_order.append(path)
	while _order.size() > limit:
		_held.erase(_order.pop_front())
	return texture


## Returns the number of pictures held.
func held_count() -> int:
	return _held.size()


## True when the picture at `path` is held.
func holds(path: String) -> bool:
	return _held.has(path)


## Drops every held picture.
func clear() -> void:
	_held.clear()
	_order.clear()
