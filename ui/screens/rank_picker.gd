class_name RankPicker
extends PanelContainer
## Strip that asks for a rank before a Cadre that needs one is bought: a prompt, thirteen rank
## tickets from 3 up to 2, and Cancel, placed beside the card it asks about over a scrim.
## Choosing a ticket passes the rank to the waiting purchase; cancelling buys nothing.

## Lowest rank offered (3).
const FIRST: int = Ranks.THREE
## Highest rank offered (2); jokers cannot be picked.
const LAST: int = Ranks.TWO
## Padding inside the paper's printed border, which ends 17 px in.
const PADDING: int = 32
## Gap between the prompt, the tickets and Cancel, in pixels.
const SPACING: int = 16
## Gap between the card and the strip, in pixels.
const GAP: float = 14.0
## Minimum gap between the strip and the screen edge, in pixels.
const MARGIN: float = 16.0
## Font size of the prompt at the standard text size.
const PROMPT_SIZE: int = 24

## Button that closes the strip without choosing.
var cancel_button: Button = ScreenKit.button("", CommonsTheme.GHOST)
## The prompt label.
var prompt_label: Label = ScreenKit.label("", PROMPT_SIZE)
var _chips: Array[RankChip] = []
var _then: Callable = Callable()
## Created the first time the strip opens and kept afterwards.
var _scrim: Scrim = null
## Control that had focus before the strip opened; focus returns to it on close.
var _was_focused: Control = null
## The card asked about, drawn above the scrim while the strip is open, and its normal z index.
var _card: Control = null
var _card_z: int = 0


func _ready() -> void:
	visible = false
	z_index = ScreenKit.LAYER_OVER
	add_theme_stylebox_override("panel", ScreenKit.paper_style(PADDING))
	# One line: a wrapping prompt measures with no width, which would make the strip tall.
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", SPACING)
	column.add_child(prompt_label)
	var strip: HBoxContainer = HBoxContainer.new()
	strip.add_theme_constant_override("separation", 6)
	for rank: int in range(FIRST, LAST + 1):
		var chip: RankChip = RankChip.new(rank, tr(Ranks.label_key(rank)))
		chip.pressed.connect(_choose.bind(rank))
		strip.add_child(chip)
		_chips.append(chip)
	# A focused ticket rises by its lift, so keep that much space above the strip.
	var lift_margin: MarginContainer = MarginContainer.new()
	lift_margin.add_theme_constant_override("margin_top", ceili(RankChip.LIFT))
	lift_margin.add_child(strip)
	column.add_child(lift_margin)
	cancel_button.text = tr("store.pick_cancel")
	cancel_button.pressed.connect(close)
	cancel_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.add_child(cancel_button)
	add_child(column)
	_trap_focus()


## Opens beside `about` and shows `prompt`; the chosen rank is passed to `then`.
func ask(prompt: String, about: Control, then: Callable) -> void:
	prompt_label.text = prompt
	_then = then
	_was_focused = get_viewport().gui_get_focus_owner()
	visible = true
	_cover()
	_lift(about)
	reset_size()
	global_position = spot(size, about.get_global_rect(), get_viewport_rect().grow(-MARGIN))
	_chips[0].grab_focus()
	var pieces: Array[Control] = [self]
	UiMotion.enter(pieces)


## True while the strip is showing.
func is_open() -> bool:
	return visible


## The dim behind the strip, for tests.
func scrim() -> Scrim:
	return _scrim


## The rank tickets in order, for tests.
func chips() -> Array[RankChip]:
	return _chips.duplicate()


## Closes without choosing.
func close() -> void:
	visible = false
	_lift(null)
	if _scrim != null:
		_scrim.visible = false
	_then = Callable()
	if (
		_was_focused != null
		and is_instance_valid(_was_focused)
		and _was_focused.is_visible_in_tree()
	):
		_was_focused.grab_focus()


func _choose(rank: int) -> void:
	var on_chosen: Callable = _then
	close()
	if on_chosen.is_valid():
		on_chosen.call(rank)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# Shows the scrim just below the strip, over everything else. It is a sibling, not a child,
# because a child covering the screen would take the strip's own clicks.
func _cover() -> void:
	if _scrim == null:
		_scrim = Scrim.new()
		get_parent().add_child(_scrim)
	get_parent().move_child(_scrim, get_index())
	_scrim.z_index = z_index
	_scrim.visible = true


## Position for a `strip` of that size next to `card` within `screen`: below, above, right,
## then left of the card, centred on it along the other axis. If none fits without covering
## the card, the strip is centred on the screen.
static func spot(strip: Vector2, card: Rect2, screen: Rect2) -> Vector2:
	var centred: Vector2 = card.get_center() - strip / 2.0
	var tries: Array[Vector2] = [
		Vector2(centred.x, card.end.y + GAP),
		Vector2(centred.x, card.position.y - GAP - strip.y),
		Vector2(card.end.x + GAP, centred.y),
		Vector2(card.position.x - GAP - strip.x, centred.y),
	]
	var bounds: Rect2 = Rect2(screen.position, (screen.size - strip).max(Vector2.ZERO))
	for at: Vector2 in tries:
		var placed: Vector2 = at.clamp(bounds.position, bounds.end)
		if not Rect2(placed, strip).intersects(card) and screen.encloses(Rect2(placed, strip)):
			return placed
	return (screen.get_center() - strip / 2.0).clamp(bounds.position, bounds.end)


# Raises `card` above the scrim and restores the previously raised card.
func _lift(card: Control) -> void:
	if _card != null and is_instance_valid(_card):
		_card.z_index = _card_z
	_card = card
	if card != null:
		_card_z = card.z_index
		card.z_index = z_index + 1


# Keeps up and down focus on the strip: tickets lead down to Cancel and Cancel back up.
func _trap_focus() -> void:
	for chip: RankChip in _chips:
		chip.focus_neighbor_top = chip.get_path_to(chip)
		chip.focus_neighbor_bottom = chip.get_path_to(cancel_button)
	# Left and right are set explicitly because the controls behind the strip could be closer.
	for index: int in _chips.size():
		var chip: RankChip = _chips[index]
		var before: RankChip = _chips[maxi(index - 1, 0)]
		var after: RankChip = _chips[mini(index + 1, _chips.size() - 1)]
		chip.focus_neighbor_left = chip.get_path_to(before)
		chip.focus_neighbor_right = chip.get_path_to(after)
	cancel_button.focus_neighbor_top = cancel_button.get_path_to(_chips[0])
	cancel_button.focus_neighbor_bottom = cancel_button.get_path_to(cancel_button)
	cancel_button.focus_neighbor_left = cancel_button.get_path_to(_chips[-1])
	cancel_button.focus_neighbor_right = cancel_button.get_path_to(cancel_button)
