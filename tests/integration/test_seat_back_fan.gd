extends GdUnitTestSuite
## A villager's fan of card backs is cut round at every corner (fix 16): however small a
## back is drawn, each corner's radius is at least LEAST, so it reads as a card's and not a
## square, as the seat card's backs did at 0 to 1 px.

## The least radius a back's corner is cut round at, in pixels.
const LEAST: float = 3.0


func test_a_backs_corners_are_never_under_the_least() -> void:
	for wide: float in [12.0, 30.0, 46.0, CardStock.CARD.x]:
		var radii: Array[float] = BackFan.corners(wide)
		assert_int(radii.size()).is_equal(4)
		for at: int in radii.size():
			var least: float = CardStock.CORNERS[at] * wide / CardStock.CARD.x
			assert_float(radii[at]).is_greater_equal(LEAST)
			assert_float(radii[at]).is_greater_equal(least)


func test_the_cut_leaves_each_corner_bare() -> void:
	var face: Rect2 = Rect2(Vector2.ZERO, SeatPanel.BACK_SIZE)
	var radii: Array[float] = BackFan.corners(SeatPanel.BACK_SIZE.x)
	var outline: PackedVector2Array = PaperCut.rounded(face, radii)
	var corners: Array[Vector2] = [
		face.position, Vector2(face.end.x, 0.0), face.end, Vector2(0.0, face.end.y)
	]
	# The arc's nearest pass to its corner is its radius times (sqrt 2 - 1) away.
	var least: float = LEAST * (sqrt(2.0) - 1.0) - 0.05
	for corner: Vector2 in corners:
		var nearest: float = INF
		for point: Vector2 in outline:
			nearest = minf(nearest, point.distance_to(corner))
		assert_float(nearest).override_failure_message("%s: %.2f" % [corner, nearest]).is_greater(
			least
		)
