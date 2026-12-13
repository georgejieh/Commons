class_name BookletCheck
extends RefCounted
## Checks a coupon booklet's label: centred on the cover's green face with the same margin on
## every side, and each line of its words centred in it. Applies to the store's booklet and
## the desk rack's.

## Tolerance of a margin against the booklet's margin setting, in pixels.
const SLACK: float = 1.0
## Tolerance of a line's printed centre against the label's, in pixels; a tracked eyebrow
## carries its spacing after its last letter.
const CENTRE_SLACK: float = 2.0


## Asserts the booklet's label is placed correctly, naming `context` on a failure.
static func check(suite: GdUnitTestSuite, booklet: CouponBooklet, context: String) -> void:
	var cover: Control = booklet.get_child(0)
	var patch: Control = cover.get_child(0)
	var face_insets: Vector4 = RoomKit.ROOM.booklet_face
	var face: Rect2 = cover.get_global_rect().grow_individual(
		-face_insets.x, -face_insets.y, -face_insets.z, -face_insets.w
	)
	var label: Rect2 = patch.get_global_rect()
	var margins: Array[float] = [
		label.position.x - face.position.x,
		label.position.y - face.position.y,
		face.end.x - label.end.x,
		face.end.y - label.end.y,
	]
	for margin: float in margins:
		(
			suite
			. assert_float(margin)
			. override_failure_message("%s: label %s on face %s" % [context, label, face])
			. is_equal_approx(RoomKit.ROOM.booklet_margin, SLACK)
		)
	var lines: Control = patch.get_child(0)
	(
		suite
		. assert_float(lines.get_global_rect().get_center().y)
		. override_failure_message(context + " lines across the label")
		. is_equal_approx(label.get_center().y, SLACK)
	)
	for line: Node in lines.get_children():
		var words: Rect2 = printed(line as Label)
		(
			suite
			. assert_float(words.get_center().x)
			. override_failure_message(
				"%s: '%s' at %s in %s" % [context, (line as Label).text, words, label]
			)
			. is_equal_approx(label.get_center().x, CENTRE_SLACK)
		)


## Returns the screen rect where a one-line label's words are printed.
static func printed(label: Label) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var text_width: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box: Rect2 = label.get_global_rect()
	var shares: Dictionary[HorizontalAlignment, float] = {
		HORIZONTAL_ALIGNMENT_LEFT: 0.0,
		HORIZONTAL_ALIGNMENT_CENTER: 0.5,
		HORIZONTAL_ALIGNMENT_RIGHT: 1.0,
	}
	var left: float = (
		box.position.x + (box.size.x - text_width) * shares[label.horizontal_alignment]
	)
	return Rect2(left, box.position.y, text_width, box.size.y)
