class_name HandView
extends Control
## The player's hand as a fan of cards along the bottom of the table. Click toggles a card;
## dragging across cards selects or clears them like the first card did. Keyboard and
## gamepad move a cursor along the fan. Selection state is held in the HandModel.

## Emitted after the card marks (chosen, hinted, cursor) are refreshed.
signal marked

## Hand sort orders: by rank, by suit, or grouped by rank.
enum Sort { RANK, SUIT, GROUPS }

## Maximum distance between card centres, in pixels.
const MAX_SPACING: float = 64.0
## Fan arc drop, in pixels per square of a card's distance from the middle.
const ARC_DROP: float = 0.6
## Card tilt per position away from the middle, in radians.
const TILT_PER_CARD: float = 0.025
## Height a selected card rises above the fan, in pixels.
const LIFT: float = 32.0
## Extra rise when the selection can be played, in pixels.
const ARMED_LIFT: float = 12.0
## Distance below the fan where a dealt card starts, in pixels.
const DEAL_RISE: float = 260.0
## Suit sort key for jokers, which have no suit and sort after the four suits.
const SUIT_LAST: int = 4
## String-table key for each sort's name, used by the Sort button.
const SORT_KEYS: Dictionary[Sort, String] = {
	Sort.RANK: "sort.rank", Sort.SUIT: "sort.suit", Sort.GROUPS: "sort.groups"
}

## Animates card lift when set.
var motion: TableMotion = null
## Current sort order; change it through set_sort.
var sort_mode: Sort = Sort.RANK
## The round's wild ranks, as announced by events; their cards show a ribbon.
var wild_ranks: Array[int] = []
## IDs of the cards the player took from the kitty this round; they show a turned-down
## corner.
var kitty_ids: Array[int] = []

var _hinted: Array[int] = []
var _model: HandModel
var _pool: CardPool
var _views: Array[CardView] = []
var _dragging: bool = false
var _drag_selects: bool = true
## Index of the card the keyboard or gamepad points at, or -1 before either is used.
var _cursor: int = -1
## Whether keys or a gamepad are in use, which makes the cursor visible.
var _keys: bool = false
## Rank order values, read at layout time and reused for sorting.
var _rank_map: PackedByteArray = PackedByteArray()


## Shows the model's hand with views from `pool`, and redraws when the model changes.
func setup(model: HandModel, pool: CardPool) -> void:
	_model = model
	_pool = pool
	_model.changed.connect(_mark)


## Lays out the model's cards in the current sort order.
func show_cards() -> void:
	_hinted.clear()
	_rank_map = _model.rank_map()
	for view: CardView in _views:
		_disconnect(view)
		_pool.release(view)
	_views.clear()
	for card: CardInstance in _sorted(_model.cards()):
		var view: CardView = _pool.acquire()
		if view.get_parent() != self:
			view.reparent(self, false)
		view.bind(card)
		_note_fold(view, card)
		view.set_wild(wild_ranks.has(card.base_rank()))
		view.set_kitty(kitty_ids.has(card.id()))
		view.pressed.connect(_on_pressed)
		view.hovered.connect(_on_hovered)
		_views.append(view)
	if _cursor >= _views.size():
		_cursor = _views.size() - 1
	_layout()
	_mark()


## Moves the cursor by `step` cards, clamped to the ends. The first move puts it on the
## leftmost card.
func move_cursor(step: int) -> void:
	if _views.is_empty():
		return
	_cursor = 0 if _cursor < 0 else clampi(_cursor + step, 0, _views.size() - 1)
	_mark()


## Toggles the card under the cursor.
func toggle_cursor() -> void:
	if _cursor < 0 or _cursor >= _views.size():
		move_cursor(0)
		return
	_model.toggle(_views[_cursor].card_id)


## The card under the cursor, or -1.
func cursor_card() -> int:
	if _cursor < 0 or _cursor >= _views.size():
		return -1
	return _views[_cursor].card_id


## Screen position of the middle of card `card_id`, or of the fan if it is not shown.
func card_center(card_id: int) -> Vector2:
	for view: CardView in _views:
		if view.card_id == card_id:
			return view.get_global_transform() * (view.size / 2.0)
	return global_position + size / 2.0


## Screen rect enclosing all selected cards (including their lift), or empty if none.
func selection_rect() -> Rect2:
	var area: Rect2 = Rect2()
	for view: CardView in _views:
		if _model.is_selected(view.card_id):
			var face: Rect2 = view.get_global_rect()
			area = face if not area.has_area() else area.merge(face)
	return area


## Screen rect of card `card_id`, or empty if it is not shown.
func card_rect(card_id: int) -> Rect2:
	for view: CardView in _views:
		if view.card_id == card_id:
			return view.get_global_rect()
	return Rect2()


## Moves the keyboard and gamepad cursor to card `card_id`, if it is in the fan.
func point_cursor(card_id: int) -> void:
	for index: int in _views.size():
		if _views[index].card_id == card_id:
			_cursor = index
			_mark()
			return


## Screen position of `point` (in the card's own pixels) on card `card_id`, or of the fan's
## middle if it is not shown.
func card_at(card_id: int, point: Vector2) -> Vector2:
	for view: CardView in _views:
		if view.card_id == card_id:
			return view.get_global_transform() * point
	return global_position + size / 2.0


## Hides cards `ids` while copies of them are in flight; show_cards() restores them.
func hide_cards(ids: Array[int]) -> void:
	for view: CardView in _views:
		if ids.has(view.card_id):
			view.modulate.a = 0.0


## Shows the wild ribbon on cards of `ranks` only, without re-laying the fan.
func mark_wild(ranks: Array[int]) -> void:
	wild_ranks = ranks.duplicate()
	for view: CardView in _views:
		var card: int = view.card_id
		for held: CardInstance in _model.cards():
			if held.id() == card:
				view.set_wild(wild_ranks.has(held.base_rank()))


## Shows the kitty corner on cards `ids` only, without re-laying the fan.
func mark_kitty(ids: Array[int]) -> void:
	kitty_ids = ids.duplicate()
	for view: CardView in _views:
		view.set_kitty(kitty_ids.has(view.card_id))


## The card views, left to right. This is the internal array, not a copy: do not modify it.
func views() -> Array[CardView]:
	return _views


## Highlights cards `ids` as a hint until the hand next changes.
func show_hint(ids: Array[int]) -> void:
	_hinted = ids.duplicate()
	_mark()


## Sets the sort order to `mode` and lays the hand out again.
func set_sort(mode: Sort) -> void:
	sort_mode = mode
	show_cards()


## Animates a new deal: each card rises into the fan from below, staggered.
func deal_in() -> void:
	if motion == null or motion.still:
		return
	for index: int in _views.size():
		var view: CardView = _views[index]
		var rest: Vector2 = view.position
		view.position = rest + Vector2(0, DEAL_RISE)
		view.modulate.a = 0.0
		var tween: Tween = view.tween().set_parallel(true)
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var delay: float = index * UiMotion.PRESETS.deal_stagger
		var seconds: float = UiMotion.PRESETS.fly_time
		tween.tween_property(view, "position", rest, seconds).set_delay(delay)
		tween.tween_property(view, "modulate:a", 1.0, seconds * 0.6).set_delay(delay)


## Distance between card centres for `count` cards in a hand `width` wide.
static func pitch(count: int, width: float) -> float:
	return minf(MAX_SPACING, width / maxf(1.0, count))


## Position (x, y) and rotation (z) of card `index` in a fan of `count` cards.
static func fan_slot(index: int, count: int, width: float) -> Vector3:
	var spacing: float = HandView.pitch(count, width)
	var offset: float = index - (count - 1) / 2.0
	var x: float = width / 2.0 + offset * spacing
	var y: float = ARC_DROP * offset * offset
	return Vector3(x, y, offset * TILT_PER_CARD)


func _layout() -> void:
	for index: int in _views.size():
		var slot: Vector3 = fan_slot(index, _views.size(), size.x)
		var view: CardView = _views[index]
		view.position = Vector2(slot.x - view.size.x / 2.0, slot.y)
		view.rotation = slot.z
		# Clicks go to the last child under the cursor, so tree order must match the fan.
		move_child(view, index)


func _mark() -> void:
	var hinted: Array[int] = _hinted
	var armed: bool = _model.can_play()
	var lift: float = LIFT + (ARMED_LIFT if armed else 0.0)
	for index: int in _views.size():
		var view: CardView = _views[index]
		var selected: bool = _model.is_selected(view.card_id)
		var is_cursor: bool = _keys and index == _cursor
		view.set_marked(selected, hinted.has(view.card_id), is_cursor, armed)
		var slot: Vector3 = fan_slot(index, _views.size(), size.x)
		var rise: float = (lift if selected else 0.0) + (CardView.CURSOR_LIFT if is_cursor else 0.0)
		var target: Vector2 = Vector2(view.position.x, slot.y - rise)
		if motion == null:
			view.position = target
		else:
			motion.move(view, target, slot.z, UiMotion.PRESETS.select)
	marked.emit()


## True while at least one card is selected.
func has_chosen() -> bool:
	return _model != null and not _model.selected_ids().is_empty()


func _sorted(cards: Array[CardInstance]) -> Array[CardInstance]:
	if sort_mode == Sort.GROUPS:
		return _model.grouped_cards()
	var sorted: Array[CardInstance] = cards.duplicate()
	sorted.sort_custom(_by_suit if sort_mode == Sort.SUIT else _before)
	return sorted


## Sort comparison: by suit with jokers last, then by rank.
func _by_suit(a: CardInstance, b: CardInstance) -> bool:
	var a_suit: int = SUIT_LAST if a.base_rank() >= Ranks.SMALL_JOKER else a.suit()
	var b_suit: int = SUIT_LAST if b.base_rank() >= Ranks.SMALL_JOKER else b.suit()
	if a_suit != b_suit:
		return a_suit < b_suit
	return _before(a, b)


## Sort comparison: lowest first by current rank order, which Cadre and debuff effects
## can change.
func _before(a: CardInstance, b: CardInstance) -> bool:
	var a_value: int = _rank_map[a.base_rank()]
	var b_value: int = _rank_map[b.base_rank()]
	if a_value != b_value:
		return a_value < b_value
	if a.base_rank() != b.base_rank():
		return a.base_rank() < b.base_rank()
	return a.id() < b.id()


func _on_pressed(card_id: int) -> void:
	Audio.fill(AudioEvents.MOTION_PULSE)
	_dragging = true
	_drag_selects = not _model.is_selected(card_id)
	_model.set_selected(card_id, _drag_selects)


func _on_hovered(card_id: int) -> void:
	Audio.fill(AudioEvents.MOTION_HOVER)
	if _dragging and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_model.set_selected(card_id, _drag_selects)


func _input(event: InputEvent) -> void:
	var keys: bool = InputDevice.keys_after(event, _keys)
	if keys != _keys:
		_keys = keys
		_mark()
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = false


## Marks a card that a debuff ranks as another rank, such as "as 3" on a 2.
func _note_fold(view: CardView, card: CardInstance) -> void:
	var folded: int = HandModel.fold(card.base_rank(), _rank_map)
	if folded >= 0:
		view.set_rank_as(folded)


func _disconnect(view: CardView) -> void:
	if view.pressed.is_connected(_on_pressed):
		view.pressed.disconnect(_on_pressed)
	if view.hovered.is_connected(_on_hovered):
		view.hovered.disconnect(_on_hovered)
