class_name ClothButton
extends Button
## A control that is a cloth painted in the page's own picture (ADR 0044): its words are
## lettered on it, leaning as it hangs. Hovered or focused, the cloth swells toward the hand
## as a breath of wind fills it and catches the light, except where a fist holds it;
## pressed, it falls slack and darkens. The focus also inks a gold edge along the cloth's
## own edge wherever no hand holds it, so the edge never crosses a hand. It is the
## painting's own pixels drawn again inside the cloth's outline, so at rest nothing shows,
## and it takes a press only on the cloth. Under reduced motion the state changes at once.

## Where the button keeps the tween that swells it.
const SWELL_META: StringName = &"cloth_button_swell"
## How much lighter the swollen cloth is, as it catches the light.
const LIT: float = 0.07

var _hovered: bool = false
## How far the cloth is swollen, from 0 to 1.
var _swell: float = 0.0
## The cloth is drawn here, behind the words and upright while the words lean.
var _behind: Control = Control.new()
var _art: Texture2D = null
## The cloth's outline, in pixels from this button's corner while it is upright.
var _outline: PackedVector2Array = []
## Where each point of the outline lies on the painting, as shares of it.
var _shares: PackedVector2Array = []
## How far each point of the outline goes at the full swell.
var _reach: PackedVector2Array = []
## The points of the outline a hand holds, by their place in it.
var _held: PackedInt32Array = []
## The words keep to the cloth's calm: one box for every state.
var _margins: StyleBoxEmpty = StyleBoxEmpty.new()


## A cloth lettered with words at a Standard size, which the text size sets (ADR 0034).
func _init(words: String, base_size: int) -> void:
	text = words
	theme_type_variation = CommonsTheme.PRIMARY
	add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	add_theme_font_size_override("font_size", TextSize.px(base_size))
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(state, _margins)
	RoomKit.dark_words(self)
	# Its scale is its own answer's, so a page's entrance only fades it.
	set_meta(UiMotion.LIFTS, true)
	_behind.show_behind_parent = true
	_behind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_behind.draw.connect(_draw_cloth)
	add_child(_behind)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	button_down.connect(_show_state)
	button_up.connect(_show_state)


## Hangs the button on a cloth of a painting: its outline in the parent's pixels and as
## shares of the painting, how far each point of it goes at the full swell, which points a
## hand holds, the middle of the calm its words stand in, and how far the cloth leans, in
## degrees.
func hang(
	painting: Texture2D,
	outline: PackedVector2Array,
	shares: PackedVector2Array,
	reach: PackedVector2Array,
	held: PackedInt32Array,
	middle: Vector2,
	lean: float
) -> void:
	var box: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		box = box.expand(point)
	_art = painting
	_shares = shares
	_reach = reach
	_held = held
	_outline = outline.duplicate()
	for index: int in _outline.size():
		_outline[index] -= box.position
	position = box.position
	size = box.size
	# The words lean about their own middle, and the cloth behind them stays upright.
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


## True while the cloth shows its swollen state, or is on its way to it.
func shows_swollen() -> bool:
	return (_hovered or has_focus()) and not is_pressed()


## How far the cloth is swollen, from 0 to 1, for tests.
func swollen() -> float:
	return _swell


## The cloth's outline as it is drawn now, on the screen, for tests.
func outline_on_screen() -> PackedVector2Array:
	return _behind.get_global_transform() * _drawn()


## The stretches of the cloth's edge that no hand holds, as they are drawn now, on the
## screen: the focus's gold edge runs along each. For tests.
func free_edges_on_screen() -> Array[PackedVector2Array]:
	var shown: Array[PackedVector2Array] = []
	for run: PackedVector2Array in _free_edges(_drawn()):
		shown.append(_behind.get_global_transform() * run)
	return shown


# A press counts on the cloth, not in the corners of its box.
func _has_point(point: Vector2) -> bool:
	var upright: Vector2 = _behind.get_transform().affine_inverse() * point
	return Geometry2D.is_point_in_polygon(upright, _outline)


func _on_hover(on: bool) -> void:
	_hovered = on
	if on:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


func _show_state() -> void:
	var to: float = 1.0 if shows_swollen() else 0.0
	_behind.queue_redraw()
	if UiMotion.reduced():
		_set_swell(to)
		return
	var tween: Tween = UiMotion.hold(self, SWELL_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_swell, _swell, to, RoomKit.ROOM.open_time)


func _set_swell(share: float) -> void:
	_swell = share
	_behind.queue_redraw()


## The outline as far swollen as the cloth is.
func _drawn() -> PackedVector2Array:
	var drawn: PackedVector2Array = _outline.duplicate()
	for index: int in drawn.size():
		drawn[index] += _reach[index] * _swell
	return drawn


## The stretches of an outline between the points a hand holds: one closed line when no
## point is held.
func _free_edges(drawn: PackedVector2Array) -> Array[PackedVector2Array]:
	if _held.is_empty():
		var whole: PackedVector2Array = drawn.duplicate()
		whole.append(drawn[0])
		return [whole]
	var count: int = drawn.size()
	var runs: Array[PackedVector2Array] = []
	var run: PackedVector2Array = []
	# Round the outline once from a held point, so no stretch is cut in two at its start.
	for step: int in range(1, count + 1):
		var index: int = (_held[0] + step) % count
		if not _held.has(index):
			run.append(drawn[index])
			continue
		if run.size() > 1:
			runs.append(run)
		run = []
	return runs


func _draw_cloth() -> void:
	if _outline.is_empty():
		return
	var drawn: PackedVector2Array = _drawn()
	var light: float = 1.0 + LIT * _swell
	var ink: Color = Color(light, light, light)
	if is_pressed():
		ink = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
	_behind.draw_colored_polygon(drawn, ink, _shares, _art)
	if has_focus():
		for run: PackedVector2Array in _free_edges(drawn):
			RoomEdge.ink(_behind.get_canvas_item(), run, true)
