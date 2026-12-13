class_name HandTremble
extends RefCounted
## Makes cards in the player's hand tremble as Famine rises: more cards shake, and further
## (up to DreadEffects.tremble_px), as the weight grows. Which cards tremble depends on
## their ids. Only the card's drawing moves, not its click area. Does nothing under reduced
## motion.

## Multiplier that spreads card ids over the trembling share of the fan; prime, so nearby
## ids end up far apart.
const SPREAD: int = 7919
## Number of distinct positions in the trembling order.
const SPREAD_SPAN: int = 101
## Speed of the second axis relative to the first, so the path never repeats exactly.
const CROSS_RATE: float = 1.37

var _hand: HandView
var _tuning: DreadEffects
var _clock: float = 0.0
## Card views moved so far, so a card that leaves the fan can be reset.
var _moved: Array[CardView] = []


func _init(hand: HandView, tuning: DreadEffects) -> void:
	_hand = hand
	_tuning = tuning


## Shakes the trembling cards for one frame at `weight`, advancing the clock by `delta`.
func step(delta: float, weight: float) -> void:
	_clock += delta
	var views: Array[CardView] = _hand.views()
	_rest_gone(views)
	var amplitude: float = 0.0 if UiMotion.reduced() else weight * _tuning.tremble_px
	for view: CardView in views:
		var line_position: float = HandTremble.place_in_line(view.card_id)
		if amplitude <= 0.0 or line_position >= weight:
			_rest(view)
			continue
		var phase: float = line_position * TAU * SPREAD_SPAN
		var angle: float = _clock * TAU * _tuning.tremble_hz
		view.offset_transform_enabled = true
		view.offset_transform_position = (
			Vector2(sin(angle + phase), sin(angle * CROSS_RATE + phase * 2.0)) * amplitude
		)
		if not _moved.has(view):
			_moved.append(view)


## Resets every card it moved, for leaving the table.
func still() -> void:
	for view: CardView in _moved:
		if is_instance_valid(view):
			view.offset_transform_position = Vector2.ZERO
			view.offset_transform_enabled = false
	_moved.clear()


## Position of a card in the order cards start to tremble, 0 to 1; it trembles once the
## weight exceeds this.
static func place_in_line(card_id: int) -> float:
	return posmod(card_id * SPREAD, SPREAD_SPAN) / float(SPREAD_SPAN)


func _rest(view: CardView) -> void:
	var index: int = _moved.find(view)
	if index < 0:
		return
	view.offset_transform_position = Vector2.ZERO
	view.offset_transform_enabled = false
	_moved.remove_at(index)


## Resets cards that left the hand since the last frame.
func _rest_gone(views: Array[CardView]) -> void:
	for index: int in range(_moved.size() - 1, -1, -1):
		var view: CardView = _moved[index]
		if not is_instance_valid(view):
			_moved.remove_at(index)
		elif not views.has(view):
			_rest(view)
