class_name InfoReveal
extends RefCounted
## Fills the player's InfoView from the information flags their modifiers turn on. Bots
## never get one. Each opponent's hand is read under that opponent's own rules.

## Key of a modifier's info flags in its parameters.
const INFO: String = "info"


## Combined info flags of the definitions.
static func flags(definitions: Array[ModifierDef]) -> int:
	var found: int = 0
	for definition: ModifierDef in definitions:
		found |= definition.parameters.get(INFO, 0)
	return found


## Builds the seat's InfoView for a round under `info_flags`: opponents' hand types and
## the closest hand.
static func build(round_state: RoundState, seat: int, info_flags: int, table: BotTable) -> InfoView:
	var info: InfoView = InfoView.new()
	info.flags = info_flags
	var landlord: int = round_state.public_view().landlord
	if info_flags & InfoView.OPPONENT_TYPES:
		for other: int in Seats.COUNT:
			var is_opponent: bool = other != seat and (other == landlord or seat == landlord)
			if is_opponent:
				var opponent_table: BotTable = table.as_seat(other, table.bombed)
				info.opponent_types[other] = _types(
					round_state.view_for(other).own_counts, opponent_table
				)
	if info_flags & InfoView.CLOSEST_HAND:
		var fewest_cards: int = 99
		for other: int in Seats.COUNT:
			var size: int = round_state.remaining()[other]
			if other != seat and size < fewest_cards:
				fewest_cards = size
				info.closest_seat = other
		info.closest_counts = round_state.view_for(info.closest_seat).own_counts
	return info


## The InfoView shown during bidding: the deal's kitty under the KITTY flag, else null.
static func bid_info(deal: DealResult, info_flags: int) -> InfoView:
	if not info_flags & InfoView.KITTY:
		return null
	var info: InfoView = InfoView.new()
	info.flags = info_flags
	for card: CardInstance in deal.kitty:
		info.kitty.append(card.snapshot())
	return info


static func _types(counts: PackedByteArray, table: BotTable) -> PackedInt32Array:
	var types: PackedInt32Array = PackedInt32Array()
	types.resize(Pattern.Type.size())
	for group: Pattern in Bot.suggest_groups(counts, table, BotConfig.new()):
		types[group.type] += 1
	return types
