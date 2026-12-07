class_name BookletCheck
extends RefCounted
## Checks a coupon booklet's label: in the middle of the cover's green face with the same
## margin on every side, and each line of its words centred in it. The store's booklet and
## the desk rack's are held to the same rule.

## How far a margin may be off the booklet's own, in pixels.
const SLACK: float = 1.0
## How far a line's printed middle may be off the label's, in pixels: a tracked eyebrow
## carries its spacing after its last letter.
const CENTRE_SLACK: float = 2.0


## Asserts the booklet's label stands as it should, naming where on a failure.
static func check(suite: GdUnitTestSuite, booklet: CouponBooklet, where: String) -> void:
	var cover: Control = booklet.get_child(0)
	var patch: Control = cover.get_child(0)
	var face_at: Vector4 = RoomKit.ROOM.booklet_face
	var face: Rect2 = cover.get_global_rect().grow_individual(
		-face_at.x, -face_at.y, -face_at.z, -face_at.w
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
			. override_failure_message("%s: label %s on face %s" % [where, label, face])
			. is_equal_approx(RoomKit.ROOM.booklet_margin, SLACK)
		)
	var lines: Control = patch.get_child(0)
	(
		suite
		. assert_float(lines.get_global_rect().get_center().y)
		. override_failure_message(where + " lines across the label")
		. is_equal_approx(label.get_center().y, SLACK)
	)
	for line: Node in lines.get_children():
		var words: Rect2 = printed(line as Label)
		(
			suite
			. assert_float(words.get_center().x)
			. override_failure_message(
				"%s: '%s' at %s in %s" % [where, (line as Label).text, words, label]
			)
			. is_equal_approx(label.get_center().x, CENTRE_SLACK)
		)


## Where a one-line label's words are printed on the screen.
static func printed(label: Label) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var wide: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box: Rect2 = label.get_global_rect()
	var shares: Dictionary[HorizontalAlignment, float] = {
		HORIZONTAL_ALIGNMENT_LEFT: 0.0,
		HORIZONTAL_ALIGNMENT_CENTER: 0.5,
		HORIZONTAL_ALIGNMENT_RIGHT: 1.0,
	}
	var left: float = box.position.x + (box.size.x - wide) * shares[label.horizontal_alignment]
	return Rect2(left, box.position.y, wide, box.size.y)
