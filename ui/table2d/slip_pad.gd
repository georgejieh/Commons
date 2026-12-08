class_name SlipPad
extends RefCounted
## The side pads of the prompt's slip, read by ink and by paint (ADR 0046): its words'
## ink stands gap inside the paper's painted edge beside their own lines, so a torn edge or
## a curled corner keeps the pad a flat edge does. A line said alone stands as far from
## the paper at its left as at its right; a wrapped prompt's right is ragged, and only its
## longest line's box keeps the pad there.


## The slip's side margins before its words are laid, so its lane is the room it can give
## any words: its painted border and the side pad (gap.x) in from its paint's deepest point
## down each side where words may stand, from the first capitals to the last baseline (gap.y
## inside its border), a curled corner's too, of a slip wide across.
static func rest(paper: RoomBox, wide: float, edge: Vector4, gap: Vector2) -> void:
	var box: Rect2 = Rect2(0.0, 0.0, wide, wide)
	var top: float = edge.y + gap.y
	var foot: float = wide - edge.w - gap.y
	paper.content_margin_left = paper.paint_most(box, SIDE_LEFT, top, foot) + edge.x + gap.x
	paper.content_margin_right = paper.paint_most(box, SIDE_RIGHT, top, foot) + edge.z + gap.x


## The slip's side margins round the words laid in reading, by their ink and the paper's
## paint beside their lines: edge and gap in from the paint's deepest point there. They are
## never wider than rest's, so the slip keeps to its lane.
static func by_ink(slip: Control, reading: Label, edge: Vector4, gap: float) -> void:
	var paper: RoomBox = slip.get_theme_stylebox("panel") as RoomBox
	var said: String = reading.text.strip_edges()
	if said.is_empty():
		return
	var font: Font = reading.get_theme_font("font")
	var px: int = reading.get_theme_font_size("font_size")
	var box: Rect2 = Rect2(Vector2.ZERO, paper.get_minimum_size() + reading.get_minimum_size())
	var lines: int = maxi(reading.get_line_count(), 1)
	var pitch: float = font.get_height(px) + reading.get_theme_constant("line_spacing")
	var top: float = paper.content_margin_top + WordBox.cap_drop(font, px)
	var foot: float = paper.content_margin_top + (lines - 1) * pitch + font.get_ascent(px)
	var left: float = paper.paint_most(box, SIDE_LEFT, top, foot) + edge.x + gap
	paper.content_margin_left = left - WordBox.bearings(font, px, said.left(1)).x
	var right: float = paper.paint_most(box, SIDE_RIGHT, top, foot) + edge.z + gap
	if lines == 1:
		var across: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var ink_end: float = across - WordBox.bearings(font, px, said.right(1)).y
		right -= reading.get_combined_minimum_size().x - ink_end
	paper.content_margin_right = right
