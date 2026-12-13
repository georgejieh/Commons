class_name GlassPane
extends Control
## Glass pane drawn over the player's hand while both villagers can see it (Glass Walls),
## with a weathered frame, diagonal sheen, corner smears, cracks and a slip naming the
## effect. It gets grimier with BowlGrime.wear(). Clicks pass through it.

## Colour of the glass.
const GLASS: Color = Color("a9bfc2")
## Colour of the diagonal sheen and the frame's highlight.
const SHEEN: Color = Color("fbf8ee")
## Colour of the frame.
const FRAME: Color = Color("4a3a2a")
## Glass opacity at no wear, 0 to 1; it rises slightly with wear.
const FILL_ALPHA: float = 0.12
## Sheen opacity at no wear, 0 to 1; it fades with wear.
const SHEEN_ALPHA: float = 0.2
## Smear opacity, 0 to 1.
const SMEAR_ALPHA: float = 0.3
## Crack opacity, 0 to 1.
const CRACK_ALPHA: float = 0.4
## Horizontal distance between sheen streaks, in pixels.
const SHEEN_GAP: float = 210.0
## Width of a sheen streak's wide band, in pixels.
const SHEEN_WIDE: float = 34.0
## Width of a sheen streak's thin band, in pixels.
const SHEEN_THIN: float = 9.0
## Frame width, in pixels.
const FRAME_WIDTH: float = 8.0
## Width of the highlight along the frame's inner edge, in pixels.
const HIGHLIGHT_WIDTH: float = 2.0
## Maximum distance smears reach in from a corner, in pixels, keeping card indexes clear.
const SMEAR_REACH: float = 52.0
## Seed for smears and cracks, so the glass looks the same every time.
const SEED: int = 2309
## Smears per corner at no wear (x) and maximum wear (y).
const SMEARS: Vector2i = Vector2i(3, 8)
## Cracks in the glass at no wear (x) and maximum wear (y).
const CRACKS: Vector2i = Vector2i(2, 9)
## Seconds the glass takes to fade in.
const FADE_TIME: float = 0.35
## Font size of the slip at the standard text size.
const SLIP_SIZE: int = 18
## Padding between the slip's border and its text, in pixels.
const SLIP_PADDING: int = 22
## Gap between the slip and the top of the pane, in pixels.
const SLIP_GAP: float = 6.0

## The slip is shown only if its left edge is right of this x, in the parent's space (the
## end of the line over the hand), and `covered` is false.
var clear_of: float = 0.0
## True while a sheet covers the slip's position, which hides the slip.
var covered: bool = false

var _slip: PanelContainer = PanelContainer.new()
var _words: Label = Label.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_slip.add_theme_stylebox_override("panel", ScreenKit.paper_style(SLIP_PADDING))
	_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_theme_font_size_override("font_size", TextSize.px(SLIP_SIZE))
	_words.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_words.add_theme_color_override("font_color", ScreenKit.INK)
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_slip.add_child(_words)
	add_child(_slip)


## Shows or hides the glass; `animate` fades it in.
func set_shown(is_on: bool, animate: bool) -> void:
	place_slip()
	if is_on == visible:
		return
	visible = is_on
	Audio.fill(AudioEvents.MOTION_SETTLE)
	queue_redraw()
	if is_on and animate and not UiMotion.reduced():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, FADE_TIME)
	else:
		modulate.a = 1.0


## Positions the slip above the pane's right end, hiding it if it would overlap the line
## over the hand or a sheet.
func place_slip() -> void:
	_words.text = tr("table.glass_walls")
	_slip.reset_size()
	_slip.position = Vector2(size.x - _slip.size.x, -_slip.size.y - SLIP_GAP)
	_slip.visible = not covered and position.x + _slip.position.x >= clear_of


## The slip's text while the glass is shown, for tests.
func shown_text() -> String:
	return _words.text if visible else ""


## The slip panel, for tests.
func slip() -> PanelContainer:
	return _slip


## The slip's label, for tests.
func words() -> Label:
	return _words


func _draw() -> void:
	var wear_amount: float = BowlGrime.wear()
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(BowlGrime.aged(GLASS, wear_amount), FILL_ALPHA + 0.06 * wear_amount))
	_draw_sheen(wear_amount)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
		_smear(rng, corner, wear_amount)
	for _crack: int in _count(CRACKS, wear_amount):
		_crack_line(rng, wear_amount)
	var frame: Color = BowlGrime.aged(FRAME, wear_amount).darkened(0.2 * wear_amount)
	draw_rect(rect, Color(frame, 0.9), false, FRAME_WIDTH)
	var inner: Rect2 = rect.grow(-FRAME_WIDTH * 0.5 - HIGHLIGHT_WIDTH)
	draw_rect(inner, Color(SHEEN, 0.45 - 0.2 * wear_amount), false, HIGHLIGHT_WIDTH)


## Draws repeating diagonal sheen streaks (a wide band and a thin one), dimmer with wear.
func _draw_sheen(wear_amount: float) -> void:
	var alpha: float = SHEEN_ALPHA * (1.0 - 0.45 * wear_amount)
	var x: float = -size.y
	while x < size.x:
		for band: Vector2 in [Vector2(0.0, SHEEN_WIDE), Vector2(SHEEN_WIDE + 12.0, SHEEN_THIN)]:
			var streak_left: float = x + band.x
			var streak: PackedVector2Array = [
				Vector2(streak_left, size.y),
				Vector2(streak_left + size.y, 0.0),
				Vector2(streak_left + size.y + band.y, 0.0),
				Vector2(streak_left + band.y, size.y),
			]
			draw_colored_polygon(streak, Color(SHEEN, alpha))
		x += SHEEN_GAP


## Draws overlapping tea and soot blots in one corner of the frame.
func _smear(rng: RandomNumberGenerator, corner: Vector2, wear_amount: float) -> void:
	var inward: Vector2 = Vector2(
		1.0 if corner.x < size.x / 2.0 else -1.0, 1.0 if corner.y < size.y / 2.0 else -1.0
	)
	for _blot: int in _count(SMEARS, wear_amount):
		var reach: Vector2 = Vector2(rng.randf(), rng.randf()) * SMEAR_REACH * 0.6
		var radius: float = rng.randf_range(10.0, SMEAR_REACH * 0.45)
		var ink: Color = BowlGrime.TEA if rng.randf() < 0.6 else BowlGrime.CRACK
		draw_circle(corner + reach * inward, radius, Color(ink, SMEAR_ALPHA * (0.5 + wear_amount)))


## Draws a crack rising from the bottom edge, below the cards' corners.
func _crack_line(rng: RandomNumberGenerator, wear_amount: float) -> void:
	var start: Vector2 = Vector2(rng.randf() * size.x, size.y)
	var points: PackedVector2Array = [start]
	for _step: int in 4:
		var last: Vector2 = points[-1]
		points.append(last + Vector2(rng.randf_range(-40.0, 40.0), -rng.randf_range(8.0, 22.0)))
	draw_polyline(points, Color(BowlGrime.CRACK, CRACK_ALPHA * (0.5 + wear_amount)), 1.5)


static func _count(span: Vector2i, wear_amount: float) -> int:
	return roundi(
		lerpf(span.x, span.y, clampf((wear_amount - BowlGrime.BASE_WEAR) / 0.7, 0.0, 1.0))
	)
