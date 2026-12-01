class_name ClothButton
extends Button
## A control that is a cloth painted in the page's own picture (ADR 0045): its words are
## lettered on it, leaning as it hangs. At rest it is the painting itself and nothing is
## drawn. While the pointer or the focus is on it, it is lit: the cloth's lit picture,
## painted for it at every stage the painting has, is laid over the cloth, as the store's
## curtain shows its open one. Held down, that picture darkens, as a pressed board does.
## Nothing is tinted, stretched or glowed over the painting. It takes a press only on the
## cloth. The lit picture comes in over a moment; under reduced motion at once.

## Where the button keeps the tween that brings its lit picture in.
const LIT_META: StringName = &"cloth_button_lit"

var _hovered: bool = false
## How much of the lit picture shows, from 0 to 1.
var _shown: float = 0.0
## The lit picture is drawn here, behind the words and upright while the words lean.
var _behind: Control = Control.new()
var _lit_art: Texture2D = null
## The cloth's outline, in pixels from this button's corner while it is upright.
var _outline: PackedVector2Array = []
## True once its light is put out for good.
var _out: bool = false
## The words keep to the cloth's calm: one box for every state.
var _margins: StyleBoxEmpty = StyleBoxEmpty.new()


## A cloth lettered with words at a Standard size, which the text size sets (ADR 0034),
## with the picture of it lit, cut to the box that holds its outline.
func _init(words: String, base_size: int, lit_art: Texture2D) -> void:
	_lit_art = lit_art
	text = words
	theme_type_variation = CommonsTheme.PRIMARY
	add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	add_theme_font_size_override("font_size", TextSize.px(base_size))
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(state, _margins)
	RoomKit.dark_words(self)
	# A page's entrance only fades it: nothing of it grows.
	set_meta(UiMotion.LIFTS, true)
	_behind.show_behind_parent = true
	_behind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_behind.draw.connect(_draw_lit)
	add_child(_behind)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	button_down.connect(_behind.queue_redraw)
	button_up.connect(_behind.queue_redraw)


## Hangs the button on a cloth of a painting: its outline in the parent's pixels, the
## middle of the calm its words stand in, and how far the cloth leans, in degrees.
func hang(outline: PackedVector2Array, middle: Vector2, lean: float) -> void:
	var box: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		box = box.expand(point)
	_outline = outline.duplicate()
	for index: int in _outline.size():
		_outline[index] -= box.position
	position = box.position
	size = box.size
	# The words lean about their own middle, and the picture behind them stays upright.
	var calm: Vector2 = middle - box.position
	pivot_offset = calm
	rotation_degrees = lean
	_behind.position = Vector2.ZERO
	_behind.size = box.size
	_behind.pivot_offset = calm
	_behind.rotation_degrees = -lean
	begin_bulk_theme_override()
	_margins.content_margin_left = maxf(2.0 * calm.x - box.size.x, 0.0)
	_margins.content_margin_right = maxf(box.size.x - 2.0 * calm.x, 0.0)
	_margins.content_margin_top = maxf(2.0 * calm.y - box.size.y, 0.0)
	_margins.content_margin_bottom = maxf(box.size.y - 2.0 * calm.y, 0.0)
	end_bulk_theme_override()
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
	return _behind.get_global_transform() * _outline


# A press counts on the cloth, not in the corners of its box.
func _has_point(point: Vector2) -> bool:
	var upright: Vector2 = _behind.get_transform().affine_inverse() * point
	return Geometry2D.is_point_in_polygon(upright, _outline)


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


func _draw_lit() -> void:
	if _shown <= 0.0 or _lit_art == null:
		return
	var box: Rect2 = Rect2(Vector2.ZERO, _behind.size)
	_behind.draw_texture_rect(_lit_art, box, false, Color(picture_ink(), _shown))
