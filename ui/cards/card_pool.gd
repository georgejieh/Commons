class_name CardPool
extends RefCounted
## Pool of card views created once when the table loads, so no card is instanced during a
## round.

## Number of pooled views; enough for a full hand plus a large play in every seat's lane.
const SIZE: int = 80
## Scene each pooled view is instanced from.
const CARD_SCENE: PackedScene = preload("res://ui/cards/card_view.tscn")

var _free: Array[CardView] = []
var _all: Array[CardView] = []


## Creates the pool's views as hidden children of `parent`.
func fill(parent: Node) -> void:
	for _index: int in SIZE:
		var view: CardView = CARD_SCENE.instantiate()
		parent.add_child(view)
		view.bind(null)
		_all.append(view)
		_free.append(view)


## Returns a free view, or null when every view is in use.
func acquire() -> CardView:
	if _free.is_empty():
		return null
	return _free.pop_back()


## Unbinds `view` and returns it to the pool. Releasing twice is harmless.
func release(view: CardView) -> void:
	view.bind(null)
	if not _free.has(view):
		_free.append(view)


## Number of views currently free.
func free_count() -> int:
	return _free.size()


## Total number of views the pool created.
func size() -> int:
	return _all.size()
