extends GdUnitTestSuite
## The wear on a banner's photograph is drawn large enough to measure (fix 20: its paper
## edge was an even 3.5 px keyline with a 5 px thumbed corner): on a cut-in's photograph the
## paper's width wanders along every side between about 3 and 5 px (a little narrower at
## its narrowest as the stages wear it), and the top right corner is dog-eared at least
## 8 px along each edge.

## A cut-in's photograph's side, in pixels.
const SIDE: float = 180.0
## Points this near a corner are left out of a side's widths.
const CORNER_ROOM: float = 20.0


func _photo() -> BannerPhoto:
	var photo: BannerPhoto = auto_free(BannerPhoto.new())
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	photo.show_face(ImageTexture.create_from_image(image), SIDE)
	return photo


func test_the_paper_edge_wanders_between_three_and_five_pixels_on_every_side() -> void:
	var photo: BannerPhoto = _photo()
	var edge: float = BannerPhoto.edge_for(SIDE)
	assert_float(edge).is_equal_approx(5.0, 0.01)
	# Each side's widths: the paper from its painted edge to the picture.
	var widths: Array[PackedFloat32Array] = [[], [], [], []]
	for point: Vector2 in photo.outline():
		var along_top: bool = point.x > CORNER_ROOM and point.x < SIDE - CORNER_ROOM
		var along_side: bool = point.y > CORNER_ROOM and point.y < SIDE - CORNER_ROOM
		if along_top and point.y < edge:
			widths[0].append(edge - point.y)
		elif along_top and point.y > SIDE - edge:
			widths[2].append(point.y - (SIDE - edge))
		elif along_side and point.x < edge:
			widths[3].append(edge - point.x)
		elif along_side and point.x > SIDE - edge:
			widths[1].append(point.x - (SIDE - edge))
	for side: int in 4:
		var found: PackedFloat32Array = widths[side]
		var where: String = "side %d: %s" % [side, found]
		assert_bool(found.is_empty()).override_failure_message(where).is_false()
		var least: float = INF
		var most: float = -INF
		for width: float in found:
			least = minf(least, width)
			most = maxf(most, width)
		# About 3 px at its narrowest at stage 0, a little less as the stages wear it.
		var narrowest: float = (
			edge - lerpf(BannerPhoto.WANDER.x, BannerPhoto.WANDER.y, BowlGrime.wear())
		)
		assert_float(least).override_failure_message(where).is_between(narrowest - 0.01, 3.6)
		assert_float(most).override_failure_message(where).is_between(4.4, 5.01)


func test_the_top_right_corner_is_dog_eared() -> void:
	var photo: BannerPhoto = _photo()
	var folded_to: float = INF
	for point: Vector2 in photo.outline():
		folded_to = minf(folded_to, (SIDE - point.x) + point.y)
	assert_float(folded_to).is_greater_equal(8.0)
