class_name SwapFit
extends RefCounted
## Layout for the plot swap board: which cards are in each of its three places (hand,
## set-aside, plot) and each place's left edge and card step, fitted to the board's width.
## The set-aside cards and the plot close up first so the hand keeps at least its least step.

## Card size on the swap board, as drawn on the table.
const CARD: Vector2 = Vector2(120, 168)
## Gap in pixels between places.
const GAP: float = 40.0
## Maximum step in pixels between the hand's cards (the table's fan width).
const HAND_STEP_MAX: float = 64.0
## Minimum step in pixels between the hand's cards; the side places narrow first.
const HAND_STEP_LEAST: float = 46.0
## Card steps tried for the set-aside cards and the plot, widest first.
const SIDE_STEPS: Array[float] = [132.0, 104.0, 84.0, 64.0]
## Font size of a pair's number tag.
const TAG_SIZE: int = 20
## Alpha of an empty place's paper sheet.
const PLACE_ALPHA: float = 0.35


## The cards in each place: the hand as it will be played (sorted by `rank_map`), the cards
## set aside in trade order, and the cards still in the plot.
static func places(
	hand: Array[CardInstance],
	plot: Array[CardInstance],
	trade: PlotTrade,
	rank_map: PackedByteArray
) -> Array[Array]:
	var played: Array[CardInstance] = []
	var set_aside: Array[CardInstance] = []
	var in_plot: Array[CardInstance] = []
	for card: CardInstance in hand:
		if not trade.is_traded(card.id()):
			played.append(card)
	for card: CardInstance in plot:
		if trade.is_traded(card.id()):
			played.append(card)
		else:
			in_plot.append(card)
	for card_id: int in trade.hand_ids:
		for card: CardInstance in hand:
			if card.id() == card_id:
				set_aside.append(card)
	return [sorted(played, rank_map), set_aside, in_plot]


## `cards` sorted lowest first by rank in `rank_map`, as the table's hand sorts.
static func sorted(cards: Array[CardInstance], rank_map: PackedByteArray) -> Array[CardInstance]:
	var ordered: Array[CardInstance] = cards.duplicate()
	ordered.sort_custom(
		func(a: CardInstance, b: CardInstance) -> bool:
			var a_value: int = rank_map[a.base_rank()]
			var b_value: int = rank_map[b.base_rank()]
			if a_value != b_value:
				return a_value < b_value
			if a.base_rank() != b.base_rank():
				return a.base_rank() < b.base_rank()
			return a.id() < b.id()
	)
	return ordered


## Left edge (x) and card step (y) of each place: the hand at the left, the plot at the
## right and the set-aside cards beside it. `counts` and `least_widths` are per place in
## that order; a place is never narrower than its name.
static func fit(width: float, counts: Array[int], least_widths: Array[float]) -> Array[Vector2]:
	var side: float = SIDE_STEPS[-1]
	var hand_step: float = HAND_STEP_MAX
	for step: float in SIDE_STEPS:
		side = step
		var room: float = width - span(counts[1], step, least_widths[1])
		room -= span(counts[2], step, least_widths[2]) + GAP * 2.0
		hand_step = (room - CARD.x) / maxf(1.0, counts[0] - 1)
		if hand_step >= HAND_STEP_LEAST:
			break
	hand_step = minf(hand_step, HAND_STEP_MAX)
	var plot_x: float = width - span(counts[2], side, least_widths[2])
	var out_x: float = plot_x - GAP - span(counts[1], side, least_widths[1])
	return [Vector2(0.0, hand_step), Vector2(out_x, side), Vector2(plot_x, side)]


## Width of a place with `count` cards spaced `step` apart, at least `least` (its name's width).
static func span(count: int, step: float, least: float) -> float:
	return maxf(least, CARD.x + (count - 1) * step)


## Width the three places need at their least steps.
static func needed_width(counts: Array[int]) -> float:
	var least: float = CARD.x + (counts[0] - 1) * HAND_STEP_LEAST
	for place: int in [1, 2]:
		least += CARD.x + (counts[place] - 1) * SIDE_STEPS[-1]
	return least + GAP * 2.0


## Number tag for a pair, on a scrap of paper.
static func tag(number: int) -> Label:
	var tag_label: Label = ScreenKit.label(str(number), TAG_SIZE)
	tag_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_label.add_theme_stylebox_override("normal", ScreenKit.paper_style(4))
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_label.z_index = ScreenKit.LAYER_OVER
	return tag_label


## Placeholder shown where a card is not.
static func empty_place() -> Control:
	var place: PanelContainer = PanelContainer.new()
	place.add_theme_stylebox_override("panel", ScreenKit.paper_style(0))
	place.modulate.a = PLACE_ALPHA
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.size = CARD
	return place
