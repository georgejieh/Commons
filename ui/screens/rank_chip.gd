class_name RankChip
extends Button
## Button for one rank in the rank picker, drawn as a worn ration ticket with the rank on it.
## Hover and focus raise it and draw a red ring around it.

## Size of the ticket before it is lifted, in pixels.
const SIZE: Vector2 = Vector2(62, 86)
## Ink colour for the 2; every other rank uses the ticket ink.
const RED_INK: Color = Color("8c1a10")
## Distance a focused or hovered ticket rises, in pixels.
const LIFT: float = 9.0
## Width of the red ring around a lifted ticket, in pixels.
const RING_WIDTH: float = 3.5
## Font size of the rank on the ticket. Fixed because it is part of the ticket art.
const FONT_SIZE: int = 34

## The rank this ticket picks (a Ranks value); also seeds the ticket's wear marks.
var rank: int = Ranks.INVALID
var _label: String = ""


func _init(chip_rank: int, chip_label: String) -> void:
	rank = chip_rank
	_label = chip_label
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_ALL
	for style: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var lifted: bool = has_focus() or is_hovered()
	var rect: Rect2 = Rect2(Vector2(0, -LIFT if lifted else 0.0), size)
	PaperTicket.draw(self, rect, BowlGrime.wear(), rank, ScreenKit.PICKED)
	var font: Font = get_theme_default_font()
	var ink: Color = RED_INK if rank == Ranks.TWO else ScreenKit.TICKET_INK
	var faded: Color = BowlGrime.faded(ink, BowlGrime.wear())
	var width: float = rect.size.x
	var baseline: Vector2 = rect.position + Vector2(0, rect.size.y * 0.58)
	draw_string(font, baseline, _label, HORIZONTAL_ALIGNMENT_CENTER, width, FONT_SIZE, faded)
	if lifted:
		var ring: Rect2 = rect.grow(2.5)
		draw_rect(ring, BowlGrime.faded(ScreenKit.RED, BowlGrime.wear()), false, RING_WIDTH)
