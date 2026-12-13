class_name SceneSwitcher
extends Node
## Shows one screen at a time under a host node, with a back stack. Screens are scenes
## named by ID. The run lives in RunController beside the switcher, never in a screen,
## so changing or going back between screens keeps the run.

var _host: Node
var _screens: Dictionary[String, PackedScene] = {}
var _stack: Array[String] = []
var _current: Node = null


## Sets `host`, which holds the shown screen as its only child, and the `screens` scenes by ID.
func setup(host: Node, screens: Dictionary[String, PackedScene]) -> void:
	_host = host
	_screens = screens


## ID of the screen on top of the stack, or "" if the stack is empty.
func current_id() -> String:
	return "" if _stack.is_empty() else _stack[-1]


## The screen node being shown, or null if none.
func current() -> Node:
	return _current


## Pushes a screen onto the stack and shows it.
func push(screen_id: String) -> Node:
	_stack.append(screen_id)
	return _show(screen_id)


## Clears the stack and shows one screen, for transitions with no way back.
func replace(screen_id: String) -> Node:
	_stack.clear()
	return push(screen_id)


## Goes back one screen. Returns false at the bottom of the stack.
func back() -> bool:
	if _stack.size() < 2:
		return false
	_stack.pop_back()
	_show(_stack[-1])
	return true


## Rebuilds the screen on top of the stack, keeping the stack. Returns the new screen.
func reload() -> Node:
	assert(not _stack.is_empty(), "No screen to reload")
	return _show(_stack[-1])


func _show(screen_id: String) -> Node:
	assert(_screens.has(screen_id), "Unknown screen")
	if _current != null:
		_host.remove_child(_current)
		_current.queue_free()
	_current = _screens[screen_id].instantiate()
	_host.add_child(_current)
	return _current
