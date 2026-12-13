extends GdUnitTestSuite
## Sag, a sagging line: its height and lean at an x position, its position when the painting
## is drawn at a zoom from a corner, and the box that holds a band on it.

const LINE: Vector3 = Vector3(-0.0004, 0.5, 140.0)


func test_the_line_is_lowest_where_it_does_not_lean() -> void:
	var turn: float = -LINE.y / (2.0 * LINE.x)
	assert_float(Sag.lean(LINE, turn)).is_equal_approx(0.0, 0.0001)
	assert_float(Sag.y(LINE, turn)).is_greater(Sag.y(LINE, turn - 100.0))
	assert_float(Sag.y(LINE, turn)).is_greater(Sag.y(LINE, turn + 100.0))
	assert_float(Sag.lean(LINE, turn - 100.0)).is_greater(0.0)
	assert_float(Sag.lean(LINE, turn + 100.0)).is_less(0.0)


func test_a_lowered_line_is_the_same_line_lower() -> void:
	var lower: Vector3 = Sag.lowered(LINE, 25.0)
	for x: float in [0.0, 400.0, 900.0]:
		assert_float(Sag.y(lower, x)).is_equal_approx(Sag.y(LINE, x) + 25.0, 0.001)
		assert_float(Sag.lean(lower, x)).is_equal_approx(Sag.lean(LINE, x), 0.0001)


func test_a_paintings_line_lies_where_the_painting_is_drawn() -> void:
	var corner: Vector2 = Vector2(-106.0, 12.0)
	var zoom: float = 1.2752
	var shown: Vector3 = Sag.on_screen(LINE, corner, zoom)
	for x: float in [0.0, 300.0, 668.0, 1036.0, 1672.0]:
		var screen_x: float = corner.x + x * zoom
		assert_float(Sag.y(shown, screen_x)).is_equal_approx(corner.y + Sag.y(LINE, x) * zoom, 0.01)
		assert_float(Sag.lean(shown, screen_x)).is_equal_approx(Sag.lean(LINE, x), 0.0001)


func test_the_box_holds_the_band_from_end_to_end() -> void:
	var box: Rect2 = Sag.box(LINE, 300.0, 1000.0, 40.0)
	assert_float(box.position.x).is_equal(300.0)
	assert_float(box.size.x).is_equal(700.0)
	for x: float in range(300, 1001, 25):
		assert_float(Sag.y(LINE, x) - 20.0).is_greater_equal(box.position.y - 0.001)
		assert_float(Sag.y(LINE, x) + 20.0).is_less_equal(box.end.y + 0.001)
	# The box is no taller than needed: the line's lowest point, at x 625, lies between the ends.
	var turn: float = Sag.y(LINE, 625.0)
	assert_float(box.end.y).is_equal_approx(turn + 20.0, 0.001)
	assert_float(box.position.y).is_equal_approx(Sag.y(LINE, 1000.0) - 20.0, 0.001)
	assert_float(Sag.y(LINE, 1000.0)).is_less(Sag.y(LINE, 300.0))
