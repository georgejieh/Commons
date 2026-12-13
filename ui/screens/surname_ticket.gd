class_name SurnameTicket
extends Button
## Ticket button for one offered surname, drawn like the stake tickets (PaperTicket). Focus
## and hover lift it and ring it in gold; the ticket matching the field is ringed in red.

## Ticket size in pixels.
const SIZE: Vector2 = Vector2(120, 56)
## Distance in pixels the ticket rises while hovered or focused.
const LIFT: float = 4.0
## Font size of the surname at the standard text size.
const NAME_SIZE: int = 24
## Wear seed offset, so surname tickets do not wear like stake tickets.
const SEED_BASE: int = 80

## The surname this ticket offers.
var surname: String = ""
## Position among the offered tickets, from 0; with SEED_BASE it sets the ticket's wear.
var index: int = 0
## True while this is the surname in the field.
var picked: bool = false:
	set(value):
		picked = value
		queue_redraw()
var _words: Label


func _init(offered: String, ticket_index: int) -> void:
	surname = offered
	index = ticket_index
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_ALL
	accessibility_name = offered
	for style: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_words = ScreenKit.label(
		offered, NAME_SIZE, BowlGrime.faded(ScreenKit.TICKET_INK, BowlGrime.wear())
	)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.set_anchors_preset(Control.PRESET_FULL_RECT)
	_words.offset_left = 12.0
	add_child(_words)
	for signal_name: String in ["focus_entered", "focus_exited", "mouse_entered", "mouse_exited"]:
		connect(signal_name, _lift)


func _lift() -> void:
	_words.position.y = -LIFT if has_focus() or is_hovered() else 0.0
	queue_redraw()


func _draw() -> void:
	var wear_amount: float = BowlGrime.wear()
	var lifted: bool = has_focus() or is_hovered()
	var rect: Rect2 = Rect2(Vector2(0, -LIFT if lifted else 0.0), size)
	PaperTicket.draw(self, rect, wear_amount, SEED_BASE + index, ScreenKit.WORN_PRINT)
	if picked:
		draw_rect(rect.grow(-4.0), BowlGrime.faded(ScreenKit.PICKED, wear_amount), false, 3.0)
	if lifted:
		draw_rect(
			rect.grow(2.5),
			Color(BowlGrime.aged(ScreenKit.FOCUS_RING, wear_amount * 0.5), 0.9),
			false,
			3.0
		)
