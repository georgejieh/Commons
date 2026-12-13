class_name StakeTicket
extends Button
## Ticket button for one stake at run setup, showing the stake's name. The picked stake is
## ringed in red; focus and hover lift the ticket. A locked stake shows how to unlock it.
## Drawn like the rank picker's tickets (PaperTicket).

## Ticket size in pixels.
const SIZE: Vector2 = Vector2(212, 92)
## Distance in pixels the ticket and its words rise while hovered or focused.
const LIFT: float = 6.0
## Font size of an open stake's name at the standard text size.
const NAME_SIZE: int = 22
## Font size of a locked stake's words at the standard text size.
const LINE_SIZE: int = 18
## Left margin in pixels kept clear of words.
const WORDS_LEFT: float = 14.0
## Right margin in pixels kept clear of words.
const WORDS_RIGHT: float = 8.0

## The stake this ticket represents.
var stake: int = 0
## False for a locked stake: it shows no name and cannot be picked.
var open: bool = false
## True while this is the picked stake.
var picked: bool = false:
	set(value):
		picked = value
		queue_redraw()
## Label with the stake's name or unlock text.
var words_label: Label


func _init(stake_number: int, unlocked: bool, label_text: String) -> void:
	stake = stake_number
	open = unlocked
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_ALL
	accessibility_name = label_text
	for style: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var ink: Color = BowlGrime.faded(ScreenKit.TICKET_INK, BowlGrime.wear())
	words_label = ScreenKit.label("", NAME_SIZE if unlocked else LINE_SIZE, ink)
	var words_width: float = SIZE.x - WORDS_LEFT - WORDS_RIGHT
	var base_size: int = TextSize.px(NAME_SIZE if unlocked else LINE_SIZE)
	NameFit.apply(words_label, label_text, words_width, base_size, TextSize.least(NameFit.LEAST))
	words_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	words_label.offset_left = WORDS_LEFT
	words_label.offset_right = -WORDS_RIGHT
	words_label.offset_top = 4.0
	words_label.offset_bottom = -16.0
	add_child(words_label)
	for signal_name: String in ["focus_entered", "focus_exited", "mouse_entered", "mouse_exited"]:
		connect(signal_name, _lift)


## Text printed on the ticket, for tests.
func words() -> String:
	return words_label.text


func _lift() -> void:
	var lifted: bool = has_focus() or is_hovered()
	words_label.position.y = (4.0 - LIFT) if lifted else 4.0
	queue_redraw()


func _draw() -> void:
	var wear_amount: float = BowlGrime.wear()
	var lifted: bool = has_focus() or is_hovered()
	var rect: Rect2 = Rect2(Vector2(0, -LIFT if lifted else 0.0), size)
	PaperTicket.draw(
		self, rect, wear_amount, 40 + stake, ScreenKit.PICKED if open else ScreenKit.WORN_PRINT
	)
	if picked:
		draw_rect(rect.grow(-4.0), BowlGrime.faded(ScreenKit.PICKED, wear_amount), false, 3.5)
	if lifted:
		draw_rect(
			rect.grow(2.5),
			Color(BowlGrime.aged(ScreenKit.FOCUS_RING, wear_amount * 0.5), 0.9),
			false,
			3.0
		)
