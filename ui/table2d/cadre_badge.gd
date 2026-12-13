class_name CadreBadge
extends Control
## Overlay on a Cadre card on the notice board: a count on a worn paper ticket pinned to the
## card's foot, such as the coupons Ration Coupon has earned this Quota out of the most it pays,
## with the ticket's band filled to match; and, on a Cadre with no art, its name inked on the
## card. Drawn rather than labelled, so the card stays one picture.

## Size of the paper ticket, in pixels.
const TICKET: Vector2 = Vector2(72, 32)
## Font size of the count at the standard text size; grows with the text size while the
## ticket holds it.
const COUNT_SIZE: int = 21
## Font size of a name; shrinks only as far as the longest word needs to fit the card's width,
## never below LEAST_NAME. Names are never abbreviated or clipped.
const NAME_SIZE: int = 16
## Smallest font size of a name, whatever the card's width.
const LEAST_NAME: int = 14
## Padding between the count and the ticket's edges, in pixels.
const COUNT_PAD: Vector2 = Vector2(12, 2)
## Margin on each side of a name, in pixels.
const NAME_MARGIN: float = 5.0
## Band fill for a count that is not a meter: no band.
const NO_METER: float = -1.0

var _count: String = ""
var _name: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows `text` as the count on the ticket; empty hides it.
func show_count(text: String) -> void:
	_count = text
	queue_redraw()


## Shows `cadre_name` on a card with no art; empty hides it.
func show_name(cadre_name: String) -> void:
	_name = cadre_name
	queue_redraw()


## The count last shown on the ticket, empty when none, for tests.
func count() -> String:
	return _count


## Fill share, 0 to 1, of the ticket's band for the count `text`. A count of the form "2/3",
## as Ration Coupon's, fills that share; any other count (a number, a factor, a rank) has no
## band. Returns a negative value for no band.
static func meter(text: String) -> float:
	var parts: PackedStringArray = text.split("/")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return NO_METER
	var whole: int = parts[1].to_int()
	if whole <= 0:
		return NO_METER
	return clampf(float(parts[0].to_int()) / whole, 0.0, 1.0)


## Current band fill, for tests.
func fill_share() -> float:
	return meter(_count)


## Font size at which `text` fits `max_width` pixels with each word on one line.
static func name_size(font: Font, text: String, max_width: float) -> int:
	return NameFit.size_for(
		font, text, max_width, TextSize.px(NAME_SIZE), TextSize.least(LEAST_NAME)
	)


## Font size of the count: grows with the text size while the ticket still holds it.
static func count_size(font: Font, text: String) -> int:
	var fits: Callable = func(font_size: int) -> bool:
		var text_width: float = (
			font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		)
		return (
			text_width <= TICKET.x - COUNT_PAD.x
			and font.get_height(font_size) <= TICKET.y + COUNT_PAD.y
		)
	return TextSize.fit(COUNT_SIZE, COUNT_SIZE, fits)


func _draw() -> void:
	var wear_level: float = BowlGrime.wear()
	var ink: Color = BowlGrime.faded(ScreenKit.INK, wear_level)
	var font: Font = get_theme_default_font()
	if not _name.is_empty():
		var name_width: float = size.x - NAME_MARGIN * 2.0
		var font_size: int = name_size(font, _name, name_width)
		var name_origin: Vector2 = Vector2(NAME_MARGIN, size.y * 0.3)
		draw_multiline_string(
			font, name_origin, _name, HORIZONTAL_ALIGNMENT_CENTER, name_width, font_size, 4, ink
		)
	if _count.is_empty():
		return
	var ticket_pos: Vector2 = Vector2((size.x - TICKET.x) / 2.0, size.y - TICKET.y - 4.0)
	var fill: float = meter(_count)
	PaperTicket.draw(
		self, Rect2(ticket_pos, TICKET), wear_level, _count.hash() & 0xFF, ScreenKit.COUPON, fill
	)
	var baseline: Vector2 = ticket_pos + Vector2(6, TICKET.y * 0.72)
	var count_px: int = count_size(font, _count)
	draw_string(font, baseline, _count, HORIZONTAL_ALIGNMENT_CENTER, TICKET.x - 6, count_px, ink)
