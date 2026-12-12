class_name MeterTicket
extends Control
## The small paper ticket that says by how much a meter moved at the table (fix 22): the
## signed amount, "+3", in ink on the village's ticket stub (PaperTicket), worn with the
## stage. It hangs from the foot of its gauge's holder, under where the bar's fill will end,
## drifts down and fades, for as long and as far as the score's tags
## (MotionPresets.score_label_time and score_label_rise); under reduced motion it stands for
## the same time and goes. Under the holder and never over it: the meter's name and its fill
## stay read while the amount is said, and the paper stands against the shelf's dark wood,
## not the holder's own paper. Ink for a rise and a fall alike, since vermilion and gold are
## signals spent elsewhere (art/STYLE.md). It takes no clicks.

## The amount's type at Standard.
const WORDS_SIZE: int = 16
## The paper beside and over the amount, in pixels: the stub's notched ends take its sides.
const PAD: Vector2 = Vector2(13.0, 4.0)
## How far the ticket's top stands over the holder's foot, in pixels: pinned to it, not adrift.
const PINNED: float = 4.0

var _words: String = ""
var _which: int = 0
var _tween: Tween = null


## A ticket drawn from its own fixed seed, which.
func _init(which: int) -> void:
	_which = which
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Says change, hung from the foot of within, its holder on screen, under fill_end, where
## the bar's fill will end across the screen, and kept between within's sides.
func say(change: int, fill_end: float, within: Rect2) -> void:
	var key: String = "meter.rise" if change > 0 else "meter.fall"
	_words = tr(key).format({"amount": absi(change)})
	var px: int = TextSize.px(WORDS_SIZE)
	var font: Font = ScreenKit.DISPLAY_BOLD
	var wide: float = font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	size = Vector2(ceilf(wide + PAD.x * 2.0), ceilf(font.get_height(px) + PAD.y * 2.0))
	var x: float = clampf(fill_end - size.x / 2.0, within.position.x, within.end.x - size.x)
	global_position = Vector2(roundf(x), roundf(within.end.y - PINNED))
	UiMotion.end(_tween)
	modulate.a = 1.0
	visible = true
	queue_redraw()
	# Read through a variable: a member read straight off the constant is fixed when the
	# script compiles, and the walk that slows these for its frames would not be heard.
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


## The words the ticket says now, for tests.
func words() -> String:
	return _words


func _draw() -> void:
	var worn: float = BowlGrime.wear()
	PaperTicket.draw(self, Rect2(Vector2.ZERO, size), worn, _which, ScreenKit.INK, -1.0)
	var px: int = TextSize.px(WORDS_SIZE)
	var font: Font = ScreenKit.DISPLAY_BOLD
	var baseline: Vector2 = Vector2(PAD.x, PAD.y + font.get_ascent(px))
	var ink: Color = BowlGrime.faded(ScreenKit.INK, worn)
	draw_string(font, baseline, _words, HORIZONTAL_ALIGNMENT_CENTER, size.x - PAD.x * 2.0, px, ink)
