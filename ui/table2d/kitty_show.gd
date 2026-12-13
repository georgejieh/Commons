class_name KittyShow
extends Label
## Shows the kitty once the landlord is known: its cards face up in the middle under a
## stamped name, then swept to the landlord.

## Seconds the kitty stays face up before the sweep.
const SHOW: float = 0.9
## Extra seconds the queue is held after the sweep, so the landlord's first play does not
## overlap it.
const MARGIN: float = 0.12
## Y position the kitty's cards are dealt from, on the board's centre line.
const FROM_Y: float = 200.0
## Y position of the middle of the kitty's name at the standard text size, on the board's
## centre line. Larger sizes grow upward from the same bottom edge.
const LABEL_Y: float = 420.0
## Font size of the kitty's name at the standard text size.
const NAME_SIZE: int = 34
## Width of the name's outline, in pixels.
const OUTLINE: int = 10

var _sweep: Tween = null


func _ready() -> void:
	text = tr("keyword.kitty.name").to_upper()
	theme_type_variation = CommonsTheme.TITLE
	add_theme_font_size_override("font_size", TextSize.px(NAME_SIZE))
	add_theme_color_override("font_color", ScreenKit.STYLE.paper_bright)
	add_theme_color_override("font_outline_color", ScreenKit.INK)
	add_theme_constant_override("outline_size", OUTLINE)
	visible = false


## Lays `cards` face up on `pile` (wild ones shown wild only if `wild_shown`), stamps the
## name, and after SHOW sweeps them to `sweep_target`. Returns the seconds the queue must
## hold so the next play lands after the sweep.
func show_cards(
	pile: TrickPile, cards: Array[CardInstance], wild_shown: bool, sweep_target: Vector2
) -> float:
	pile.clear()
	pile.show_play(cards, KittyShow.deal_from(), [], null, wild_shown)
	reset_size()
	position = name_at(self)
	visible = true
	UiMotion.stamp(self)
	UiMotion.end(_sweep)
	_sweep = create_tween()
	_sweep.tween_interval(SHOW)
	_sweep.tween_callback(pile.sweep.bind(sweep_target))
	_sweep.tween_callback(hide)
	return SHOW + UiMotion.PRESETS.sweep + MARGIN


## Position the kitty's cards are dealt from, on the board's centre line over the trick.
static func deal_from() -> Vector2:
	return Vector2(TableDesk.centre_x(), FROM_Y)


## Position of the middle of the kitty's name at the standard text size.
static func label_at() -> Vector2:
	return Vector2(TableDesk.centre_x(), LABEL_Y)


## Top-left position for `label`: centred on label_at() horizontally, with its bottom edge
## where the standard-size name's bottom edge is.
static func name_at(label: Label) -> Vector2:
	var foot: float = LABEL_Y + label.get_theme_font("font").get_height(NAME_SIZE) / 2.0
	return Vector2(TableDesk.centre_x() - label.size.x / 2.0, foot - label.size.y)
