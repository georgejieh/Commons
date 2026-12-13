class_name KeywordTips
extends CanvasLayer
## Layer that shows keyword explanation slips over every screen. A slip opens beside a hovered
## keyword (positioned by SlipPlacer) and stays open while the pointer is on the word, the slip
## or a slip opened from it, plus a short grace period, so keywords inside a slip are reachable.

## Seconds the pointer must rest on a word before its slip opens.
const DELAY: float = 0.18
## Seconds a slip stays open after the pointer leaves its word and the slip.
const GRACE: float = 0.35
## Seconds a slip takes to fade in.
const FADE: float = 0.1
## Offset from the pointer to the slip's corner, in pixels.
const GAP: Vector2 = Vector2(16, 22)
## Minimum gap between a slip and the screen edge, in pixels.
const EDGE: float = 12.0
## Distance beyond a slip's edge that still counts as under the pointer, in pixels.
const REACH: float = 10.0
## Radius around the pointer that a slip never covers, in pixels.
const POINTER: float = 8.0
## Canvas layer the slips are drawn on.
const LAYER: int = 90

static var _made: KeywordTips = null

var _slips: Array[KeywordSlip] = []
## Last pointer position, taken from mouse events.
var _mouse: Vector2 = Vector2.ZERO
## Id of the keyword the pointer is resting on, before its slip opens.
var _asked_id: String = ""
var _asked_from: KeywordText = null
var _asked_for: float = 0.0


## The game's single KeywordTips layer, created on first use.
static func of(node: Node) -> KeywordTips:
	if _made == null or not is_instance_valid(_made):
		_made = KeywordTips.new()
		_made.name = "KeywordTips"
		node.get_tree().root.add_child(_made)
	return _made


## Closes every open slip and forgets any pending word, for example when the menu opens.
## Does nothing if no word was ever hovered.
static func put_away() -> void:
	if _made == null or not is_instance_valid(_made):
		return
	_made._asked_id = ""
	_made._asked_from = null
	_made._close_from(0)


# Parent of the nearest paper panel around `text`, or the text's own parent if none.
static func _row_of(text: Control) -> Node:
	var node: Node = text
	while node != null:
		var panel: Control = node as Control
		if (panel is PanelContainer or panel is Panel) and _is_paper(panel):
			return panel.get_parent()
		node = node.get_parent()
	return text.get_parent()


static func _is_paper(panel: Control) -> bool:
	var style: StyleBox = panel.get_theme_stylebox("panel")
	return style != null and not style is StyleBoxEmpty


func _init() -> void:
	layer = LAYER
	set_process(false)


## Called when the pointer rests on keyword `keyword_id` in `text`.
func ask(text: KeywordText, keyword_id: String) -> void:
	for slip: KeywordSlip in _slips:
		if slip.source == text and slip.id == keyword_id:
			slip.word_held = true
			return
	if _slips.is_empty() and _asked_id.is_empty():
		_mouse = get_viewport().get_mouse_position()
	_asked_id = keyword_id
	_asked_from = text
	_asked_for = 0.0
	set_process(true)


## Called when the pointer leaves keyword `keyword_id` in `text`.
func left(text: KeywordText, keyword_id: String) -> void:
	if _asked_from == text and _asked_id == keyword_id:
		_asked_id = ""
		_asked_from = null
	for slip: KeywordSlip in _slips:
		if slip.source == text and slip.id == keyword_id:
			slip.word_held = false


## The open slips, outermost first.
func slips() -> Array[KeywordSlip]:
	return _slips


func _input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		_mouse = motion.position


func _process(delta: float) -> void:
	tick(delta, _mouse)


## Advances time by `delta` with the pointer at `mouse`: opens a slip once its word has been
## hovered long enough and closes slips the pointer has left.
func tick(delta: float, mouse: Vector2) -> void:
	if not _asked_id.is_empty():
		_asked_for += delta
		if not is_instance_valid(_asked_from) or not _asked_from.is_visible_in_tree():
			_asked_id = ""
		elif _asked_for >= DELAY:
			_open(_asked_from, _asked_id, mouse)
			_asked_id = ""
	# A slip stays open while the pointer is on its word or on itself, or a slip above is held.
	var held: bool = false
	for index: int in range(_slips.size() - 1, -1, -1):
		var slip: KeywordSlip = _slips[index]
		if not is_instance_valid(slip.source) or not slip.source.is_visible_in_tree():
			_close_from(index)
			held = false
			continue
		if not slip.placed and slip.size.y > 0.0:
			_place(slip)
			Audio.fill(AudioEvents.MOTION_HOVER)
		var under: bool = slip.get_global_rect().grow(REACH).has_point(mouse)
		held = held or slip.word_held or (slip.placed and under)
		slip.idle = 0.0 if held else slip.idle + delta
	while not _slips.is_empty() and _slips.back().idle >= GRACE:
		_close_from(_slips.size() - 1)
	if _slips.is_empty() and _asked_id.is_empty():
		set_process(false)


func _open(text: KeywordText, keyword_id: String, mouse: Vector2) -> void:
	# A word inside an open slip opens the next one; any other word starts a new chain.
	var depth: int = 0
	for index: int in _slips.size():
		if _slips[index].is_ancestor_of(text):
			depth = index + 1
	_close_from(depth)
	var slip: KeywordSlip = KeywordSlip.new()
	slip.source = text
	slip.asked_at = mouse
	var chain: PackedStringArray = text.chain.duplicate()
	chain.append(keyword_id)
	slip.explain(keyword_id, chain)
	add_child(slip)
	_slips.append(slip)


# Positions `slip` beside the hovered word, below it first, once its text has its height.
# It may cover the row of the paper holding the word but avoids other text where it can.
func _place(slip: KeywordSlip) -> void:
	var screen: Rect2 = get_viewport().get_visible_rect().grow(-EDGE)
	var pointer_rect: Rect2 = Rect2(slip.asked_at, Vector2.ZERO).grow(POINTER)
	var below: SlipPlacer.Beside = SlipPlacer.Beside.BELOW
	var root: Node = get_tree().root
	var others: Array[Rect2] = SlipPlacer.texts_beyond(_row_of(slip.source), root, slip)
	slip.position = SlipPlacer.place(
		slip.size, pointer_rect, GAP.x, screen, root, slip, below, others
	)
	slip.placed = true
	if UiMotion.reduced():
		slip.modulate.a = 1.0
	else:
		slip.create_tween().tween_property(slip, "modulate:a", 1.0, FADE)


func _close_from(index: int) -> void:
	while _slips.size() > index:
		var slip: KeywordSlip = _slips.pop_back()
		slip.queue_free()
