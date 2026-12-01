class_name ClothButton
extends Button
## A control that is a cloth painted in the page's own picture (ADR 0045). At rest it is
## the painting itself. While the pointer or the focus is on it, it is lit: the cloth's
## lit picture, painted for it at every stage the painting has, is laid over the cloth, as
## the store's curtain shows its open one. Held down, that picture darkens, as a pressed
## board does. Nothing is tinted, stretched or glowed over the painting.
## Its words are part of the cloth and not laid over it: either lettering brushed on the
## cloth by the painting's own hand, kept as ink alone and laid over the cloth in every
## state (lettered), or the game's own type hung on the cloth's line in brushed ink
## (typed, ClothType). Lit, the cloth behind lettering is busier and in places darker, so
## its ink is drawn darker and laid a second time, and the words hold. The button's own
## text is not drawn; it names the control for the focus and for a screen reader. It takes
## a press only on the cloth. The lit picture comes in over a moment; under reduced motion
## at once.

## Where the button keeps the tween that brings its lit picture in.
const LIT_META: StringName = &"cloth_button_lit"

var _hovered: bool = false
## How much of the lit picture shows, from 0 to 1.
var _shown: float = 0.0
## The lit picture is drawn here, under the words.
var _behind: Control = Control.new()
var _lit_art: Texture2D = null
## What draws the cloth's words, over the lit picture.
var _written: Control = null
## The cloth's lettering, when its words are lettered: ink alone.
var _lettering: Texture2D = null
## While the cloth is lit: what share of its own lightness the lettering's ink is drawn
## at, and how much of a second coat of it is laid.
var _lit_ink: Vector2 = Vector2(1.0, 0.0)
## The cloth's outline, in pixels from this button's corner.
var _outline: PackedVector2Array = []
## True once its light is put out for good.
var _out: bool = false


## A cloth that says words, with the picture of it lit and what draws its words on it.
func _init(words: String, lit_art: Texture2D, inked: Control) -> void:
	_lit_art = lit_art
	_written = inked
	text = words
	theme_type_variation = CommonsTheme.PRIMARY
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# The words are the cloth's own, so the button's are never drawn.
	for state: String in ["", "_hover", "_pressed", "_hover_pressed", "_focus", "_disabled"]:
		add_theme_color_override("font%s_color" % state, Color.TRANSPARENT)
	# A page's entrance only fades it: nothing of it grows.
	set_meta(UiMotion.LIFTS, true)
	_behind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_behind.draw.connect(_draw_lit)
	add_child(_behind)
	_written.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_written)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	button_down.connect(_behind.queue_redraw)
	button_up.connect(_behind.queue_redraw)


## A cloth whose words are lettering painted with it: ink alone, cut to the box that holds
## the cloth's outline, as its lit picture is. lit_ink is how the ink is drawn while the
## cloth is lit: the share of its own lightness, and how much of a second coat.
static func lettered(
	words: String, lit_art: Texture2D, brushed: Texture2D, lit_ink: Vector2
) -> ClothButton:
	var made: ClothButton = ClothButton.new(words, lit_art, Control.new())
	made._lettering = brushed
	made._lit_ink = lit_ink
	made._written.draw.connect(made._draw_lettering)
	return made


## A cloth whose words are the game's own type at a size in pixels, in an ink brushed as
## dry as dry says (ClothType).
static func typed(
	words: String, lit_art: Texture2D, size_px: int, ink: Color, dry: float
) -> ClothButton:
	return ClothButton.new(words, lit_art, ClothType.new(words, size_px, ink, dry))


## Hangs the button on a cloth of a painting: its outline in the parent's pixels, and for
## type the line it hangs on (Sag) and where along it the words' middle is, in the same.
func hang(outline: PackedVector2Array, line: Vector3, middle: float) -> void:
	var box: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		box = box.expand(point)
	_outline = outline.duplicate()
	for index: int in _outline.size():
		_outline[index] -= box.position
	position = box.position
	size = box.size
	_behind.position = Vector2.ZERO
	_behind.size = box.size
	var type: ClothType = _written as ClothType
	if type == null:
		_written.position = Vector2.ZERO
		_written.size = box.size
	else:
		# The same line from this button's own corner.
		type.hang(Sag.on_screen(line, -box.position, 1.0), middle - box.position.x)
	_behind.queue_redraw()


## True while the cloth is lit: the pointer or the focus is on it, and its light is not out.
func lit() -> bool:
	return not _out and (_hovered or has_focus())


## How much of the lit picture shows, from 0 to 1, for tests.
func lit_share() -> float:
	return _shown


## The picture of the cloth lit, for tests.
func lit_picture() -> Texture2D:
	return _lit_art


## What draws the cloth's words: its lettering, or type on the cloth's line. For tests.
func written() -> Control:
	return _written


## The cloth's lettering, or null when its words are typed. For tests.
func lettering() -> Texture2D:
	return _lettering


## How the lettering's ink is drawn now: the share of its own lightness, and how much of
## a second coat is laid. For tests.
func ink_now() -> Vector2:
	return Vector2(lerpf(1.0, _lit_ink.x, _shown), _lit_ink.y * _shown)


## Where the lit picture is drawn, on the screen, for tests.
func picture_on_screen() -> Rect2:
	return _behind.get_global_transform() * Rect2(Vector2.ZERO, _behind.size)


## What the lit picture is drawn in: itself, or darkened while the cloth is held down.
func picture_ink() -> Color:
	return Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN) if is_pressed() else Color.WHITE


## Puts the cloth's light out for good, as when its page is left.
func put_out() -> void:
	_out = true
	_show_state()


## The cloth's outline on the screen, for tests.
func outline_on_screen() -> PackedVector2Array:
	return get_global_transform() * _outline


# A press counts on the cloth, not in the corners of its box.
func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _outline)


func _on_hover(on: bool) -> void:
	_hovered = on
	if on and not _out:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


func _show_state() -> void:
	var to: float = 1.0 if lit() else 0.0
	if UiMotion.reduced():
		_set_shown(to)
		return
	var tween: Tween = UiMotion.hold(self, LIT_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_shown, _shown, to, RoomKit.ROOM.open_time)


func _set_shown(share: float) -> void:
	_shown = share
	_behind.queue_redraw()
	_written.queue_redraw()


func _draw_lit() -> void:
	if _shown <= 0.0 or _lit_art == null:
		return
	var box: Rect2 = Rect2(Vector2.ZERO, _behind.size)
	_behind.draw_texture_rect(_lit_art, box, false, Color(picture_ink(), _shown))


func _draw_lettering() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, _written.size)
	var ink: Vector2 = ink_now()
	_written.draw_texture_rect(_lettering, box, false, Color(ink.x, ink.x, ink.x))
	if ink.y > 0.0:
		_written.draw_texture_rect(_lettering, box, false, Color(ink.x, ink.x, ink.x, ink.y))
