class_name MeterStrip
extends ProgressBar
## A meter's bar: a ruled background, a fill drawn from the left in the meter's ink (at
## least 3:1 contrast with the background, in colour and grayscale), and three tick marks at
## the meter's low, mid and high bands. The fill is drawn here rather than by a fill style,
## so fill_rect() is its exact box. Ticks fade and shorten with corruption wear.

## Width of the rule around the bar, in pixels.
const RULE: int = 1
## How far each tick stops short of the top rule at maximum wear, in pixels, low band first.
const TICK_SHORT: Array[float] = [1.0, 0.0, 2.0]
## Fraction of its ink each tick loses at maximum wear, low band first.
const TICK_FADE: Array[float] = [0.25, 0.4, 0.3]

var _ink: Color
var _bands: MeterBands


func _init(ink_colour: Color, bands: MeterBands) -> void:
	_ink = ink_colour
	_bands = bands
	show_percentage = false
	max_value = bands.death
	var desk: DeskTop = TableDesk.DESK
	var ground: StyleBoxFlat = StyleBoxFlat.new()
	ground.bg_color = desk.bar_ground
	ground.border_color = desk.bar_rule
	ground.set_border_width_all(RULE)
	add_theme_stylebox_override("background", ground)
	add_theme_stylebox_override("fill", StyleBoxEmpty.new())


## Rect the fill is drawn in, in bar pixels: inside the rule from the left, as wide as the
## value's share of the bar (rounded), at least one pixel when the value is above the minimum.
func fill_rect() -> Rect2:
	return fill_rect_at(value)


## Rect the fill would have at `amount`, for positioning things at the fill's future end.
func fill_rect_at(amount: float) -> Rect2:
	var inside: Rect2 = _inside()
	var fill_share: float = clampf(inverse_lerp(min_value, max_value, amount), 0.0, 1.0)
	var fill_width: float = roundf(inside.size.x * fill_share)
	if fill_share > 0.0:
		fill_width = maxf(fill_width, 1.0)
	return Rect2(inside.position, Vector2(fill_width, inside.size.y))


## X positions of the ticks in bar pixels, at the low, mid and high bands.
func ticks() -> PackedFloat32Array:
	var inside: Rect2 = _inside()
	var positions: PackedFloat32Array = []
	for mark: int in _bands.marks():
		positions.append(floorf(inside.position.x + inside.size.x * mark / max_value) + 0.5)
	return positions


## Colour of the fill.
func fill_ink() -> Color:
	return _ink


func _draw() -> void:
	var fill: Rect2 = fill_rect()
	if fill.size.x > 0.0:
		draw_rect(fill, _ink)
	var wear_amount: float = BowlGrime.wear()
	var tick: Color = BowlGrime.faded(TableDesk.DESK.bar_tick, wear_amount)
	var inside: Rect2 = _inside()
	var tick_xs: PackedFloat32Array = ticks()
	for index: int in tick_xs.size():
		var top: float = inside.position.y + TICK_SHORT[index % TICK_SHORT.size()] * wear_amount
		var shade: float = 1.0 - TICK_FADE[index % TICK_FADE.size()] * wear_amount
		draw_line(
			Vector2(tick_xs[index], top),
			Vector2(tick_xs[index], inside.end.y),
			Color(tick, tick.a * shade),
			1.0
		)


func _inside() -> Rect2:
	return Rect2(Vector2.ZERO, size).grow(-RULE)
