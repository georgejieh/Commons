class_name CampaignTray
extends Control
## The player's held Campaigns as leaflets in a tray, at the table and in both shops. Clicking
## a usable leaflet arms it; one that asks for cards takes the hand's selection when Use is
## pressed, and one that asks for none waits for Use to confirm. The keyboard and gamepad move
## a cursor through the leaflets. The tray has a place for every Campaign the player can hold
## and grows when a Reform raises that. All uses go through the run controller.

## Armed leaflet, cursor or prompt changed, so the screen can update its prompt line.
signal changed
## A Campaign was used: the run accepted it and its events are on their way.
signal used(slot: int, campaign_id: String)
## The leaflets were laid out again from what is held.
signal refreshed

## Pixels between leaflets, and between the leaflets and the side buttons.
const GAP: float = 14.0
## Space for the head over a compact row of leaflets.
const HEAD: float = 26.0
## Space for the head over full-size leaflets, enough for an armed one to lift by
## CampaignLeaflet.LIFT without touching it.
const HEAD_FULL: float = 36.0
## Space between a compact tray's head and its leaflets, whatever the head's type size.
const HEAD_CLEAR: float = 8.0
## Size of the Use and Cancel buttons, in pixels.
const BUTTON: Vector2 = Vector2(118, 44)
## Size of the Use and Cancel text at standard text.
const BUTTON_SIZE: int = 20

## Off while the table plays out events, so nothing is armed mid-animation.
var enabled: bool = true
## Returns the hand's selection, for a Campaign that asks for cards. Unset in the shops.
var selection: Callable = Callable()
## Puts Use and Cancel beside the leaflets rather than under them, for a shop's shelf, which
## has more width than height. Set before setup().
var side_buttons: bool = false
## Uses smaller leaflets, for a shop's shelf. Set before setup().
var compact: bool = false
## Stacks leaflets in a column with Use and Cancel beside the top one, for the table's left
## edge, which has more height than width. Set before setup().
var vertical: bool = false
## Draws faint places for the Campaigns that could still be held, so a shop shows the space
## left. The table shows only what is held. Set before setup().
var show_empty: bool = true

## True on a page built as a room, whose paper the leaflets are printed on. Set before setup().
var in_room: bool = false
## Pixels along a row of leaflets, between them and before buttons beside them. A shop's
## counter short of space narrows it, then refreshes the tray.
var gap: float = GAP

## The Use button, shown while a Campaign is armed.
var use: Button = ScreenKit.button("", CommonsTheme.PRIMARY)
## The Cancel button, shown while a Campaign is armed; it puts the leaflet down.
var cancel: Button = ScreenKit.button("", CommonsTheme.SECONDARY)

## The tray's heading, dropped when the table's left column is short.
var head_label: Label = ScreenKit.eyebrow("")
var _controller: RunController
var _leaflets: Array[CampaignLeaflet] = []
var _armed: int = -1
var _cursor: int = -1
var _refusal: String = ""
## False when the table's left column is short: the leaflets start where the head was.
var _heading: bool = true
## False while the tray, short of space and with nothing armed, gives up the space it keeps
## over its leaflets for a lift.
var _lift_room: bool = true


func _init() -> void:
	for button: Button in [use, cancel]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = BUTTON
		button.add_theme_font_size_override("font_size", TextSize.px(BUTTON_SIZE))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_label.text = tr("campaign.tray").to_upper()
	ScreenKit.paper_outline(head_label)
	add_child(head_label)
	for button: Button in [use, cancel]:
		add_child(button)
	use.text = tr("campaign.use")
	cancel.text = tr("campaign.cancel")
	use.pressed.connect(use_armed)
	cancel.pressed.connect(disarm)


## Sets the run controller the tray reads and uses held Campaigns through, and fills the tray.
func setup(controller: RunController) -> void:
	_controller = controller
	refresh()


## Adds leaflets until there is a place for every Campaign the player can hold. Places are
## only added; Reforms raise the number.
func _grow() -> void:
	while _leaflets.size() < _controller.figures.campaign_slots():
		var new_leaflet: CampaignLeaflet = CampaignLeaflet.new()
		new_leaflet.set_compact(compact)
		new_leaflet.in_room = in_room
		new_leaflet.chosen.connect(_on_chosen)
		add_child(new_leaflet)
		_leaflets.append(new_leaflet)


## Returns the tray's size: the head, a row of leaflets (a column when vertical) and the
## buttons.
func _tray_size() -> Vector2:
	var leaf: Vector2 = _leaf()
	var head: float = HEAD if compact else HEAD_FULL
	var slots: float = _leaflets.size()
	if vertical:
		return Vector2(leaf.x, head + slots * leaf.y + (slots - 1.0) * GAP)
	var row_width: float = slots * leaf.x + (slots - 1.0) * gap
	if side_buttons:
		return Vector2(row_width + gap + BUTTON.x, head + leaf.y)
	return Vector2(maxf(row_width, BUTTON.x * 2.0 + GAP), head + leaf.y + GAP + BUTTON.y)


## Shows what is held. A leaflet that cannot be used is marked with its reason; places not held
## are hidden.
func refresh() -> void:
	_grow()
	var held: Array[String] = _controller.items.held_campaigns()
	for slot: int in _leaflets.size():
		var held_leaflet: CampaignLeaflet = _leaflets[slot]
		held_leaflet.position = _place(slot)
		held_leaflet.size = _leaf()
		held_leaflet.visible = slot < held.size()
		if not held_leaflet.visible:
			continue
		var held_id: String = held[slot]
		held_leaflet.show_campaign(
			slot,
			held_id,
			_controller.texts.campaign_name(held_id),
			_controller.texts.campaign_text(held_id),
			_controller.items.is_private_campaign(held_id)
		)
		var refusal: int = _controller.items.campaign_reason(slot)
		var why: String = ""
		if refusal != RunController.CAMPAIGN_OK:
			why = tr(RunTexts.campaign_reason_key(refusal))
		held_leaflet.set_reason(refusal, why)
	if _armed >= held.size() or (_armed >= 0 and _leaflets[_armed].reason != 0):
		_armed = -1
	_cursor = mini(_cursor, held.size() - 1)
	_show_marks()
	_stand_tall()
	queue_redraw()
	refreshed.emit()


## Makes the tray taller when a leaflet needs more height than its place, as at a larger text
## size, so the leaflet never extends out of the tray.
func _stand_tall() -> void:
	var base: Vector2 = _tray_size()
	base.y += maxf(_tallest_leaf() - _leaf().y, 0.0) + (_head_extra() if _heading else 0.0)
	if not custom_minimum_size.is_equal_approx(base):
		custom_minimum_size = base
		size = base


## Returns the number of leaflet places the tray has.
func campaign_count() -> int:
	return _leaflets.size()


## Returns the place of the armed leaflet, or -1 when none is armed.
func armed_slot() -> int:
	return _armed


## Returns the place the keyboard or gamepad cursor is on, or -1 for none, for tests.
func cursor_slot() -> int:
	return _cursor


## Returns the leaflet in `slot`, which the stall flies a bought one into and the sell desk
## tags.
func leaflet(slot: int) -> CampaignLeaflet:
	return _leaflets[slot]


## Returns the on-screen centre of the leaflet in `slot`.
func slot_center(slot: int) -> Vector2:
	return global_position + _place(slot) + _leaf() / 2.0


## Returns the prompt line text: the armed Campaign's ask, or why Use was refused, or an empty
## string while none is armed.
func prompt() -> String:
	if _armed < 0:
		return ""
	if not _refusal.is_empty():
		return _refusal
	return _controller.texts.campaign_prompt(_held_id(_armed))


## Arms the usable leaflet in `slot`. Arming the armed one again disarms it.
func arm(slot: int) -> void:
	if not enabled or slot < 0 or slot >= _leaflets.size() or not _leaflets[slot].visible:
		return
	if _leaflets[slot].reason != 0:
		return
	_armed = -1 if _armed == slot else slot
	_refusal = ""
	_show_marks()


## Puts the armed leaflet down and clears any refusal. Does nothing when none is armed.
func disarm() -> void:
	if _armed < 0 and _refusal.is_empty():
		return
	_armed = -1
	_refusal = ""
	_show_marks()


## Spends the armed Campaign, on the hand's selection if it asks for cards.
func use_armed() -> void:
	if not enabled or _armed < 0:
		return
	var slot: int = _armed
	var held_id: String = _held_id(slot)
	var ids: Array[int] = []
	if _controller.items.campaign_cards(held_id).y > 0 and selection.is_valid():
		ids.assign(selection.call())
	var refusal: int = _controller.items.campaign_reason(slot, ids, true)
	if refusal != RunController.CAMPAIGN_OK:
		_refusal = tr(RunTexts.campaign_reason_key(refusal))
		changed.emit()
		return
	_armed = -1
	_refusal = ""
	if _controller.campaign(slot, ids) == RunController.OK:
		used.emit(slot, held_id)
	refresh()
	changed.emit()


## Handles keyboard and gamepad input; returns true when the tray used the event.
func handle(event: InputEvent) -> bool:
	if event.is_action_pressed(KeyBindings.CAMPAIGN):
		_step_cursor()
		return true
	if _armed >= 0 and event.is_action_pressed(KeyBindings.PLAY):
		use_armed()
		return true
	if _cursor >= 0 and _armed < 0 and event.is_action_pressed(KeyBindings.PLAY):
		arm(_cursor)
		return true
	var back: bool = (
		event.is_action_pressed(KeyBindings.PASS) or event.is_action_pressed("ui_cancel")
	)
	if back and (_armed >= 0 or _cursor >= 0):
		if _armed >= 0:
			disarm()
		else:
			_cursor = -1
			_show_marks()
		return true
	return false


## Moves the cursor to the next held leaflet, then off the tray after the last.
func _step_cursor() -> void:
	var held_count: int = _controller.items.held_campaigns().size()
	_cursor = _cursor + 1 if _cursor + 1 < held_count else -1
	_show_marks()


func _on_chosen(slot: int) -> void:
	_cursor = -1
	arm(slot)


func _held_id(slot: int) -> String:
	return _controller.items.held_campaigns()[slot]


func _place(slot: int) -> Vector2:
	if vertical:
		return Vector2(0, _head_height() + slot * (_leaf().y + GAP))
	return Vector2(slot * (_leaf().x + gap), _head_height())


func _head_height() -> float:
	# Without its head the tray keeps space for an armed leaflet's lift.
	if not _heading:
		return _lift()
	return (HEAD if compact else HEAD_FULL) + _head_extra()


## Returns how much more space a compact head needs than HEAD, so its text never touches the
## leaflets below.
func _head_extra() -> float:
	if not compact:
		return 0.0
	return maxf(head_label.get_combined_minimum_size().y + HEAD_CLEAR - HEAD, 0.0)


## Shows or hides the head; the leaflets and buttons move up into its place when hidden.
func show_heading(is_shown: bool) -> void:
	if is_shown == _heading:
		return
	_heading = is_shown
	head_label.visible = is_shown
	refresh()


## Keeps the space above the leaflets for an armed one's lift. With nothing armed, `keep`
## false gives it up where the table is short of space; arming takes it back.
func keep_lift_room(keep: bool) -> void:
	if keep == _lift_room:
		return
	_lift_room = keep
	refresh()


## Returns how far down the tray reaches without its head and with nothing armed.
func resting_height() -> float:
	return (CampaignLeaflet.LIFT if _lift_room else 0.0) + _tallest_leaf()


func _lift() -> float:
	return CampaignLeaflet.LIFT if _lift_room or _armed >= 0 else 0.0


## True while the tray shows its heading, for tests.
func has_heading() -> bool:
	return _heading


## Returns how far down the tray reaches with or without its head: the head, the leaflets and,
## while a Campaign is armed, Use and Cancel below them.
func standing_height(heading: bool) -> float:
	var top: float = (HEAD if compact else HEAD_FULL) + _head_extra()
	if not heading:
		top = _lift()
	var foot: float = top + _tallest_leaf()
	if heading:
		foot = maxf(foot, head_label.get_combined_minimum_size().y)
	if _armed >= 0 and not side_buttons and not vertical:
		var button: float = maxf(use.get_combined_minimum_size().y, BUTTON.y)
		foot = maxf(foot, top + _leaf().y + GAP + button)
	return foot


func _tallest_leaf() -> float:
	var tallest: float = _leaf().y
	for held_leaflet: CampaignLeaflet in _leaflets:
		tallest = maxf(tallest, held_leaflet.get_combined_minimum_size().y)
	return tallest


func _leaf() -> Vector2:
	return CampaignLeaflet.leaf_size(compact)


func _show_marks() -> void:
	for slot: int in _leaflets.size():
		var lift: float = CampaignLeaflet.LIFT if slot == _armed else 0.0
		_leaflets[slot].set_armed(slot == _armed)
		# A leaflet in a column lifts out sideways, toward its buttons.
		_leaflets[slot].position = (
			_place(slot) + (Vector2(lift, 0) if vertical else Vector2(0, -lift))
		)
		_leaflets[slot].set_cursor(slot == _cursor)
	var buttons_y: float = _head_height() + _leaf().y + GAP
	use.position = Vector2(0, buttons_y)
	cancel.position = Vector2(BUTTON.x + GAP, buttons_y)
	if side_buttons:
		var buttons_x: float = _place(_leaflets.size()).x
		use.position = Vector2(buttons_x, _head_height())
		cancel.position = Vector2(buttons_x, _head_height() + BUTTON.y + GAP)
	if vertical:
		var beside_x: float = _leaf().x + GAP + CampaignLeaflet.LIFT
		use.position = Vector2(beside_x, _head_height())
		cancel.position = Vector2(beside_x, _head_height() + BUTTON.y + GAP)
	for button: Button in [use, cancel]:
		button.visible = _armed >= 0
		# Sized once in the tree, where the button's own minimum is known.
		if button.is_inside_tree():
			button.reset_size()
	changed.emit()


func _draw() -> void:
	if not show_empty:
		return
	var grime: float = BowlGrime.wear()
	var held: int = 0 if _controller == null else _controller.items.held_campaigns().size()
	for slot: int in range(held, _leaflets.size()):
		CampaignPaper.empty_place(self, Rect2(_place(slot), _leaf()), grime, slot)
