class_name MeterTicket
extends Control
## Paper ticket showing the signed amount a meter changed by, such as "+3". It appears below
## the meter's holder, centred under the end of the bar's fill, then drifts down and fades
## using MotionPresets.score_label_time and score_label_rise. With reduced motion it stays in
## place for the same duration. Rises and falls use the same ink. Ignores clicks.

## Font size of the amount at the standard text size.
const WORDS_SIZE: int = 16
## Paper padding around the amount (x sides, y top and bottom), in pixels.
const PAD: Vector2 = Vector2(13.0, 4.0)
## Overlap between the top of the ticket and the bottom of the holder, in pixels.
const PINNED: float = 4.0

var _words: String = ""
var _which: int = 0
var _tween: Tween = null


## Creates a ticket whose paper wear is drawn from the fixed seed `seed_index`.
func _init(seed_index: int) -> void:
	_which = seed_index
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Shows `change` below `holder_rect`, centred on `fill_end` (a screen x position) and
## clamped to the holder's width.
func say(change: int, fill_end: float, holder_rect: Rect2) -> void:
	var key: String = "meter.rise" if change > 0 else "meter.fall"
	_words = tr(key).format({"amount": absi(change)})
	var px: int = TextSize.px(WORDS_SIZE)
	var font: Font = ScreenKit.DISPLAY_BOLD
	var text_width: float = font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	size = Vector2(ceilf(text_width + PAD.x * 2.0), ceilf(font.get_height(px) + PAD.y * 2.0))
	var x: float = clampf(
		fill_end - size.x / 2.0, holder_rect.position.x, holder_rect.end.x - size.x
	)
	global_position = Vector2(roundf(x), roundf(holder_rect.end.y - PINNED))
	UiMotion.end(_tween)
	modulate.a = 1.0
	visible = true
	queue_redraw()
	# Read through a variable: a member read directly off the constant is fixed at compile
	# time, so a tool that changes the presets at run time would have no effect.
	var presets: MotionPresets = UiMotion.PRESETS
	var hold: float = presets.score_label_time
	_tween = create_tween()
	if UiMotion.reduced():
		_tween.tween_interval(hold)
	else:
		_tween.set_parallel(true)
		_tween.tween_property(self, "position:y", position.y + presets.score_label_rise, hold)
		_tween.tween_property(self, "modulate:a", 0.0, hold * 0.4).set_delay(hold * 0.6)
		_tween.chain()
	_tween.tween_callback(hide)


## The ticket's text, for tests.
func words() -> String:
	return _words


func _draw() -> void:
	var wear_amount: float = BowlGrime.wear()
	PaperTicket.draw(self, Rect2(Vector2.ZERO, size), wear_amount, _which, ScreenKit.INK, -1.0)
	var px: int = TextSize.px(WORDS_SIZE)
	var font: Font = ScreenKit.DISPLAY_BOLD
	var baseline: Vector2 = Vector2(PAD.x, PAD.y + font.get_ascent(px))
	var ink: Color = BowlGrime.faded(ScreenKit.INK, wear_amount)
	draw_string(font, baseline, _words, HORIZONTAL_ALIGNMENT_CENTER, size.x - PAD.x * 2.0, px, ink)
