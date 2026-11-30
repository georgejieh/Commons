extends GdUnitTestSuite
## The gold edge of the focus (ADR 0044) is at least 3 px wide and stands at least 3 px off
## the thing it rings, so it never reads as the thing's own rim.

const LEAST: float = 3.0
const BOX: Rect2 = Rect2(100.0, 50.0, 200.0, 60.0)


func test_the_edge_stands_off_a_box_and_a_shape() -> void:
	assert_float(RoomEdge.WIDTH).is_greater_equal(LEAST)
	var shapes: Array[PackedVector2Array] = [[], RoomKit.part(RoomParts.TAG).outline]
	for outline: PackedVector2Array in shapes:
		var thing: PackedVector2Array = []
		for point: Vector2 in outline:
			thing.append(BOX.position + point * BOX.size)
		if thing.is_empty():
			thing = [
				BOX.position,
				Vector2(BOX.end.x, BOX.position.y),
				BOX.end,
				Vector2(BOX.position.x, BOX.end.y)
			]
		for point: Vector2 in RoomEdge.line(BOX, outline):
			var off: float = INF
			for index: int in thing.size():
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(
					point, thing[index], thing[(index + 1) % thing.size()]
				)
				off = minf(off, point.distance_to(near))
			assert_float(off - RoomEdge.WIDTH / 2.0).is_greater_equal(LEAST - 0.01)
