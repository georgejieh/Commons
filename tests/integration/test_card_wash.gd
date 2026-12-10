extends GdUnitTestSuite
## A picture card's wash of card stock over its art fades out with no line anywhere: down
## a column and along a row through its end no step between neighbouring pixels is more
## than STEP, and it has gone to nothing at the edges of its rect that lie over the art,
## on every court card and both jokers, at the scales the hand and the pile draw a card.

const CARD_VIEW: PackedScene = preload("res://ui/cards/card_view.tscn")
## The most the wash's alpha may change between neighbouring pixels.
const STEP: float = 0.03
## How clear the wash must be at its rect's edges over the art.
const GONE: float = 0.01
## The scales a card rests at: in the hand and on the pile.
const SCALES: Array[float] = [1.0, TrickPile.PLAY_SCALE]


func test_the_wash_fades_out_with_no_line() -> void:
	var problems: PackedStringArray = []
	# A jack, a queen and a king of spades, and the two jokers.
	var cards: Array[CardInstance] = []
	for rank: int in [Ranks.JACK, Ranks.QUEEN, Ranks.KING, Ranks.SMALL_JOKER, Ranks.BIG_JOKER]:
		cards.append(CardInstance.new(rank, rank, 0, CardInstance.Origin.DECK))
	for card: CardInstance in cards:
		var view: CardView = auto_free(CARD_VIEW.instantiate())
		add_child(view)
		view.bind(card)
		await await_idle_frame()
		assert_bool(view.is_picture_card()).is_true()
		var wash: TextureRect = view.get_node("Frame/Index")
		var image: Image = wash.texture.get_image()
		assert_object(image).is_not_null()
		if image.is_compressed():
			image.decompress()
		for scale: float in SCALES:
			var drawn: Vector2i = Vector2i((wash.size * scale).round())
			var shown: Image = image.duplicate()
			shown.resize(drawn.x, drawn.y, Image.INTERPOLATE_BILINEAR)
			var where: String = "%s at %.2f" % [CardName.of(card), scale]
			_check(shown, where, problems)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func _check(shown: Image, where: String, problems: PackedStringArray) -> void:
	var last: Vector2i = shown.get_size() - Vector2i.ONE
	for share: float in [0.0, 0.25, 0.5]:
		var column: int = roundi(last.x * share)
		var row: int = roundi(last.y * share)
		var down: Array[float] = []
		for y: int in last.y + 1:
			down.append(shown.get_pixel(column, y).a)
		var across: Array[float] = []
		for x: int in last.x + 1:
			across.append(shown.get_pixel(x, row).a)
		_steps(down, "%s down column %d" % [where, column], problems)
		_steps(across, "%s along row %d" % [where, row], problems)
		if down[last.y] > GONE:
			problems.append("%s: %.3f at the foot of column %d" % [where, down[last.y], column])
		if across[last.x] > GONE:
			problems.append("%s: %.3f at the end of row %d" % [where, across[last.x], row])


func _steps(alphas: Array[float], where: String, problems: PackedStringArray) -> void:
	for index: int in range(1, alphas.size()):
		var step: float = absf(alphas[index] - alphas[index - 1])
		if step > STEP:
			problems.append("%s: a step of %.3f at %d" % [where, step, index])
			return
