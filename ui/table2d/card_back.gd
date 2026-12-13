class_name CardBack
extends Control
## Face-down card in flight between two villagers, so the player never sees a card they have
## no right to see (Redistribution). Old paper, a border and a printed lattice in the chosen
## design's inks, worn from corruption stage 0 (BowlGrime.wear()); Settings also draws swatches
## with it. Its eye (BackEyes) is printed over the lattice only while the dread shows one.

## Default size of the back, in pixels.
const SIZE: Vector2 = Vector2(68, 96)
## Width of the printed border, in pixels.
const BORDER: float = 6.0
## Gap between the lattice lines, in pixels.
const LATTICE: float = 12.0
## Opacity of the lattice lines, 0 to 1.
const LATTICE_ALPHA: float = 0.35

## The design whose inks it is drawn in; the first design when null.
var design: CardBackDef = null:
	set(value):
		design = value
		queue_redraw()


func _init(back_size: Vector2 = SIZE) -> void:
	size = back_size
	custom_minimum_size = back_size
	pivot_offset = back_size / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(BackEyes.new())


func _draw() -> void:
	var inks: CardBackDef = design if design != null else CardBacks.POOL.backs[0]
	var wear_level: float = BowlGrime.wear()
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var stock: StyleBoxFlat = _stock()
	stock.bg_color = BowlGrime.aged(inks.paper, wear_level)
	stock.border_color = BowlGrime.faded(inks.border, wear_level)
	draw_style_box(stock, rect)
	var line: Color = Color(BowlGrime.faded(inks.lattice, wear_level), LATTICE_ALPHA)
	var inner: Rect2 = rect.grow(-BORDER * 2.0)
	var x: float = inner.position.x
	while x < inner.end.x:
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), line, 1.0)
		x += LATTICE
	var y: float = inner.position.y
	while y < inner.end.y:
		draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), line, 1.0)
		y += LATTICE
	stock.bg_color = Color(BowlGrime.TEA, 0.08 + 0.14 * wear_level)
	stock.set_border_width_all(0)
	draw_style_box(stock, rect)


## Builds the back's stock, with corners rounded as a card face's are (CardStock) at its size.
func _stock() -> StyleBoxFlat:
	var stock: StyleBoxFlat = StyleBoxFlat.new()
	stock.set_border_width_all(int(BORDER))
	stock.anti_aliasing = true
	var card_scale: float = size.x / CardStock.CARD.x
	stock.corner_radius_top_left = roundi(CardStock.CORNERS[0] * card_scale)
	stock.corner_radius_top_right = roundi(CardStock.CORNERS[1] * card_scale)
	stock.corner_radius_bottom_right = roundi(CardStock.CORNERS[2] * card_scale)
	stock.corner_radius_bottom_left = roundi(CardStock.CORNERS[3] * card_scale)
	return stock
