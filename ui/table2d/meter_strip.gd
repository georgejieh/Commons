class_name MeterStrip
extends ProgressBar
## A meter's bar on its gauge (ADR 0046): the paper's ground in its inked rule, the fill
## inked from the left inside the rule in the meter's own ink, dark enough to stand 3:1
## against the ground in colour and in grayscale at any length (fix 22), and three fine
## ticks across it at the meter's bands (MeterBands.low, mid and high), so a short fill
## reads against something. The fill is drawn here, not by a fill style, so fill_rect() is
## the box it is drawn in. The ticks are quieter than the fill and wear with the stage:
## they fade and stop short of the rule, each by its own amount.

## The width of the rule inked round the bar, in pixels.
const RULE: int = 1
## How far each tick stops short of the rule's top at the most wear, in pixels, low first.
const TICK_SHORT: Array[float] = [1.0, 0.0, 2.0]
## How much of its ink each tick loses at the most wear, low first.
const TICK_FADE: Array[float] = [0.25, 0.4, 0.3]

var _ink: Color
var _bands: MeterBands


func _init(inked: Color, bands: MeterBands) -> void:
	_ink = inked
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


## The box the fill is drawn in, in the bar's own pixels: inside the rule from its left, as
## long as the value's share of it to the pixel, and a pixel at the least above none.
func fill_rect() -> Rect2:
	return fill_rect_at(value)


## The box the fill would be drawn in at amount, so what follows a move can stand where
## the fill will end.
func fill_rect_at(amount: float) -> Rect2:
	var inside: Rect2 = _inside()
	var part: float = clampf(inverse_lerp(min_value, max_value, amount), 0.0, 1.0)
	var long: float = roundf(inside.size.x * part)
	if part > 0.0:
		long = maxf(long, 1.0)
	return Rect2(inside.position, Vector2(long, inside.size.y))


## Where the ticks stand across the bar, in its own pixels, at the low, mid and high bands.
func ticks() -> PackedFloat32Array:
	var inside: Rect2 = _inside()
	var found: PackedFloat32Array = []
	for mark: int in _bands.marks():
		found.append(floorf(inside.position.x + inside.size.x * mark / max_value) + 0.5)
	return found


## The fill's ink.
func fill_ink() -> Color:
	return _ink


func _draw() -> void:
	var fill: Rect2 = fill_rect()
	if fill.size.x > 0.0:
		draw_rect(fill, _ink)
	var worn: float = BowlGrime.wear()
	var tick: Color = BowlGrime.faded(TableDesk.DESK.bar_tick, worn)
	var inside: Rect2 = _inside()
	var at: PackedFloat32Array = ticks()
	for index: int in at.size():
		var top: float = inside.position.y + TICK_SHORT[index % TICK_SHORT.size()] * worn
		var shade: float = 1.0 - TICK_FADE[index % TICK_FADE.size()] * worn
		draw_line(
			Vector2(at[index], top),
			Vector2(at[index], inside.end.y),
			Color(tick, tick.a * shade),
			1.0
		)


func _inside() -> Rect2:
	return Rect2(Vector2.ZERO, size).grow(-RULE)
