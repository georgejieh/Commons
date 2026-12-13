class_name SlipPad
extends RefCounted
## Side padding for the prompt slip, measured from the text's ink to the paper's painted
## edge beside each line, so torn or curled edges keep the same padding as a flat one. A
## single line gets equal padding left and right; a wrapped prompt has a ragged right edge,
## so only the longest line's box keeps the padding. Also raises and lowers the slip.

## Meta key under which a slip stores its raise/lower tween.
const STAND_META: StringName = &"slip_pad_stand"
## Meta key under which a slip stores whether it is raised.
const UP_META: StringName = &"slip_pad_up"


## Sets the slip's side margins before its words are laid, so its lane is the widest the
## text can use: the painted border plus the side pad (`gap.x`) inside the paint's deepest
## point along each side where text may sit, for a slip `slip_width` wide.
static func rest(paper: RoomBox, slip_width: float, edge: Vector4, gap: Vector2) -> void:
	var box: Rect2 = Rect2(0.0, 0.0, slip_width, slip_width)
	var top: float = edge.y + gap.y
	var foot: float = slip_width - edge.w - gap.y
	paper.content_margin_left = paper.paint_most(box, SIDE_LEFT, top, foot) + edge.x + gap.x
	paper.content_margin_right = paper.paint_most(box, SIDE_RIGHT, top, foot) + edge.z + gap.x


## Sets the slip's side margins around the words in `reading`, measured from their ink and
## the paper's paint beside each line. Never wider than rest()'s, so the slip stays in its
## lane.
static func by_ink(slip: Control, reading: Label, edge: Vector4, gap: float) -> void:
	var paper: RoomBox = slip.get_theme_stylebox("panel") as RoomBox
	var trimmed: String = reading.text.strip_edges()
	if trimmed.is_empty():
		return
	var font: Font = reading.get_theme_font("font")
	var px: int = reading.get_theme_font_size("font_size")
	var box: Rect2 = Rect2(Vector2.ZERO, paper.get_minimum_size() + reading.get_minimum_size())
	var lines: int = maxi(reading.get_line_count(), 1)
	var pitch: float = font.get_height(px) + reading.get_theme_constant("line_spacing")
	var top: float = paper.content_margin_top + WordBox.cap_drop(font, px)
	var foot: float = paper.content_margin_top + (lines - 1) * pitch + font.get_ascent(px)
	var left: float = paper.paint_most(box, SIDE_LEFT, top, foot) + edge.x + gap
	paper.content_margin_left = left - WordBox.bearings(font, px, trimmed.left(1)).x
	var right: float = paper.paint_most(box, SIDE_RIGHT, top, foot) + edge.z + gap
	if lines == 1:
		var text_width: float = font.get_string_size(trimmed, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var ink_end: float = text_width - WordBox.bearings(font, px, trimmed.right(1)).y
		right -= reading.get_combined_minimum_size().x - ink_end
	paper.content_margin_right = right


## Raises or lowers `slip` by fading, at once under reduced motion or outside the tree. Its
## box never changes, so nothing beside it moves; when lowered it is hidden and ignores input.
static func stand(slip: Control, up: bool) -> void:
	if slip.has_meta(UP_META) and stands(slip) == up:
		return
	slip.set_meta(UP_META, up)
	var target_alpha: float = 1.0 if up else 0.0
	UiMotion.hold(slip, STAND_META, null)
	if UiMotion.reduced() or not slip.is_inside_tree():
		slip.modulate.a = target_alpha
		slip.visible = up
		return
	slip.visible = true
	var tween: Tween = UiMotion.hold(slip, STAND_META, slip.create_tween())
	tween.tween_property(slip, "modulate:a", target_alpha, UiMotion.PRESETS.select)
	tween.tween_callback(slip.set_visible.bind(up))


## Returns true while `slip` is raised or being raised; a slip never set is raised.
static func stands(slip: Control) -> bool:
	return bool(slip.get_meta(UP_META, true))
