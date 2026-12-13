class_name EnvelopeContents
extends RefCounted
## Draws the items an envelope offers and applies keeping one. Each slot picks a kind by
## weight, then an item of that kind not already drawn, so no item repeats. Keeping a
## Directive issues it, a Campaign joins the held ones, a plot card goes into the plot,
## and a deck card replaces a named deck card.

## The ranks a card in an envelope may have: 3 to 2, never a joker.
const CARD_RANKS: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]


## Draws up to `count` items on `stream` from the Directives below top level and the
## Campaign pool.
static func draw(
	envelope: EnvelopeDef,
	count: int,
	state: RunState,
	run: RunParams,
	directives: Array[DirectiveDef],
	campaigns: Array[CampaignDef],
	stream: RandomStream
) -> Array[EnvelopeItem]:
	var open: Array[DirectiveDef] = directives.filter(
		func(directive: DirectiveDef) -> bool: return not is_maxed(state, directive)
	)
	var drawn: Array[EnvelopeItem] = []
	var room: Array[int] = DeckExchange.open_ranks(state, run, CARD_RANKS)
	while drawn.size() < count:
		var kinds: Array[int] = []
		var total: int = 0
		for index: int in mini(envelope.contents.size(), envelope.weights.size()):
			if _candidates(envelope.contents[index], drawn, open, campaigns, room).is_empty():
				continue
			kinds.append(index)
			total += maxi(envelope.weights[index], 0)
		if total <= 0:
			break
		var roll: int = stream.next_int(0, total - 1)
		var kind: EnvelopeDef.Content = envelope.contents[kinds[-1]]
		for index: int in kinds:
			roll -= maxi(envelope.weights[index], 0)
			if roll < 0:
				kind = envelope.contents[index]
				break
		var candidates: Array[EnvelopeItem] = _candidates(kind, drawn, open, campaigns, room)
		drawn.append(candidates[stream.next_int(0, candidates.size() - 1)])
	return drawn


## True when the envelope can offer at least one item.
static func has_any(
	envelope: EnvelopeDef,
	state: RunState,
	run: RunParams,
	directives: Array[DirectiveDef],
	campaigns: Array[CampaignDef]
) -> bool:
	var open: Array[DirectiveDef] = directives.filter(
		func(directive: DirectiveDef) -> bool: return not is_maxed(state, directive)
	)
	var none: Array[EnvelopeItem] = []
	var room: Array[int] = DeckExchange.open_ranks(state, run, CARD_RANKS)
	for kind: EnvelopeDef.Content in envelope.contents:
		if not _candidates(kind, none, open, campaigns, room).is_empty():
			return true
	return false


## Returns why the item cannot be kept, or OK. A Campaign needs a free slot, a plot card
## needs plot room, a deck card needs room for its rank and, once `out` is named, a deck
## card that may leave.
static func check(
	item: EnvelopeItem, state: RunState, run: RunParams, out: int = Deck.NO_SLOT
) -> RunShop.Reason:
	if item.is_deck_card():
		var room: RunShop.Reason = DeckExchange.check_in(state, run, item.rank)
		if room != RunShop.Reason.OK or out == Deck.NO_SLOT:
			return room
		return DeckExchange.check_out(state, out)
	match item.content:
		EnvelopeDef.Content.CAMPAIGN:
			if state.inventory.consumables.size() >= RunReforms.campaign_slots(state):
				return RunShop.Reason.CAMPAIGNS_FULL
		EnvelopeDef.Content.STAMPED_CARD, EnvelopeDef.Content.MODEL_CARD:
			if state.inventory.plot.size() >= PlotSwap.capacity(state, run):
				return RunShop.Reason.PLOT_FULL
	return RunShop.Reason.OK


## Keeps the item for `seat`: issues it, holds it, puts it in the plot with its mark, or
## puts it in the deck in place of the card `out` (required for a deck card).
static func take(
	item: EnvelopeItem,
	state: RunState,
	run: RunParams,
	seat: int,
	directives: Array[DirectiveDef],
	out: int = Deck.NO_SLOT
) -> RunShop.Reason:
	var reason: RunShop.Reason = check(item, state, run, out)
	if reason == RunShop.Reason.OK and item.is_deck_card() and out == Deck.NO_SLOT:
		reason = RunShop.Reason.NO_SUCH_CARD
	if reason != RunShop.Reason.OK:
		return reason
	if item.is_deck_card():
		DeckExchange.apply(state, out, item.rank, item.suit, item.enhancement)
		return RunShop.Reason.OK
	match item.content:
		EnvelopeDef.Content.DIRECTIVE:
			for directive: DirectiveDef in directives:
				if directive.id == item.item_id:
					RunShop.issue(state, directive)
		EnvelopeDef.Content.CAMPAIGN:
			state.inventory.consumables.append(item.item_id)
		_:
			var card: CardInstance = CardInstance.new(
				state.take_plot_id(), item.rank, item.suit, CardInstance.Origin.PLOT
			)
			if item.content == EnvelopeDef.Content.STAMPED_CARD:
				CardMarks.stamp(state, card, seat)
			else:
				CardMarks.enhance(state, card, CardInstance.MODEL)
			PlotSwap.store(state, card, run)
	return RunShop.Reason.OK


## True when every hand type the Directive raises is at the top level.
static func is_maxed(state: RunState, directive: DirectiveDef) -> bool:
	for type: int in directive.hand_types:
		if not state.hand_levels.is_max(type as Pattern.Type):
			return false
	return true


## Every item of `kind` not already drawn, in fixed order; deck cards only of ranks in
## `room`.
static func _candidates(
	kind: EnvelopeDef.Content,
	drawn: Array[EnvelopeItem],
	directives: Array[DirectiveDef],
	campaigns: Array[CampaignDef],
	room: Array[int]
) -> Array[EnvelopeItem]:
	var all: Array[EnvelopeItem] = []
	match kind:
		EnvelopeDef.Content.DIRECTIVE:
			for directive: DirectiveDef in directives:
				all.append(EnvelopeItem.new(kind, directive.id))
		EnvelopeDef.Content.CAMPAIGN:
			for campaign: CampaignDef in campaigns:
				all.append(EnvelopeItem.new(kind, campaign.id))
		EnvelopeDef.Content.DECK_CARD:
			_add_cards(all, kind, room, [CardInstance.NO_ID])
		EnvelopeDef.Content.MARKED_DECK_CARD:
			_add_cards(all, kind, room, CardInstance.ENHANCEMENTS)
		_:
			_add_cards(all, kind, CARD_RANKS, [CardInstance.NO_ID])
	return all.filter(
		func(item: EnvelopeItem) -> bool:
			return not drawn.any(func(taken: EnvelopeItem) -> bool: return taken.same_as(item))
	)


## Appends a card for every rank, suit and mark, in that order.
static func _add_cards(
	all: Array[EnvelopeItem], kind: EnvelopeDef.Content, ranks: Array[int], marks: Array[String]
) -> void:
	for rank: int in ranks:
		for suit: int in Deck.SUITS:
			for mark: String in marks:
				all.append(EnvelopeItem.new(kind, "", rank, suit, mark))
