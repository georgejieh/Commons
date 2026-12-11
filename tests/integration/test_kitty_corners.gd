extends GdUnitTestSuite
## The kitty tab's wear at 42 x 21 px (fix 21): its two top corners are alike, whatever the
## card's seed and the wear.


## The tab's two top corners are the same true round, about 4 px, whatever the card's seed
## and the wear: each holds the same number of points of the outline inside its corner's
## square, every one on the circle's rim, and the top edge between them wanders only
## inward, so nothing paler or square cuts either corner (fix 21).
func test_the_tabs_two_top_corners_are_the_same_true_round() -> void:
	var box: Rect2 = Rect2(
		Vector2.ZERO, Vector2(KittyTab.wide(), KittyTab.STANDS + KittyTab.TUCKED)
	)
	var radius: float = KittyTab.CORNER
	assert_float(radius).is_between(3.5, 5.0)
	for wander: float in [KittyTab.WANDER.x, KittyTab.WANDER.y]:
		for salt: int in 24:
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = KittyTab.SEED + salt
			var edge: PackedVector2Array = KittyTab.worn_edge(box, rng, wander)
			var centres: Array[Vector2] = [
				box.position + Vector2.ONE * radius, Vector2(box.end.x - radius, radius)
			]
			var held: Array[Dictionary] = [{}, {}]
			for point: Vector2 in edge:
				if point.y > radius + 0.001:
					continue
				var side: int = 0 if point.x <= radius + 0.001 else 1
				if side == 1 and point.x < box.end.x - radius - 0.001:
					continue
				held[side][point] = true
				assert_float(point.distance_to(centres[side])).is_between(
					radius - 0.01, radius + 0.01
				)
			assert_int(held[0].size()).is_greater_equal(KittyTab.ARC_STEPS)
			assert_int(held[0].size()).is_equal(held[1].size())
			# Nothing of the outline stands outside the cloth's own box: it wanders inward.
			for point: Vector2 in edge:
				assert_bool(box.grow(0.001).has_point(point)).is_true()
