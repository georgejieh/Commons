class_name BotPosition
extends RefCounted
## What a bot knows about the table at one decision, computed once from the seat's view.

## Card count above any real hand; the starting value for fewest-cards minimums.
const NO_CARDS: int = 99

## The seat's view this position is built from.
var view: SeatView
## The rules and rank order this seat plays under.
var table: BotTable
## The bot's tier and traits.
var config: BotConfig
## Scores this decision's candidates; they share one decomposition memo.
var scorer: CandidateScorer
## The deciding seat.
var seat: int
## The other peasant's seat, or Seats.NONE for the landlord.
var teammate: int = Seats.NONE
## Fewest cards any opponent holds.
var opponent_cards: int = NO_CARDS
## Cards the teammate holds, or NO_CARDS when there is no teammate.
var teammate_cards: int = NO_CARDS
## Per-rank counts of cards this seat has not seen (UnseenCards). Empty for tiers that do
## not read the table.
var unseen: PackedByteArray = PackedByteArray()
## Per-rank counts of unseen cards an opponent could hold. Excludes cards known to be a
## teammate's when hands are exposed (Glass Walls). Empty when `unseen` is.
var threats: PackedByteArray = PackedByteArray()
## How many of `threats` are wild cards.
var wild_threats: int = 0
## The plays the seat's hand splits into; `controls.flags` is indexed the same way.
var groups: Array[Pattern]
## Which of `groups` nothing unseen can beat, and how many plays the hand still needs.
var controls: Controls
## Opponents' tables where they use different rules or order than this seat, one per
## distinct style; empty when they all play as this seat.
var rivals: Array[BotTable] = []
## Tables used to judge this seat's bomb, or null when a bomb changes nothing (BombedSide).
var bombed: BombedSide = null
## Opponents' rules, which decide which threats are wild (Controls.threat_rules).
var _threat_rules: RuleSet


## Returns a repeatable roll from 0 to 1 for the decision in `seat_view`; `salt` separates
## independent rolls of the same decision.
static func roll_for(seat_view: SeatView, bot_config: BotConfig, salt: int) -> float:
	var state: int = CountKey.encode(seat_view.own_counts) ^ (seat_view.public.history.size() << 8)
	return RandomStream.new(bot_config.search_seed ^ state ^ salt).next_float()


func _init(
	seat_view: SeatView, seat_table: BotTable, bot_config: BotConfig, scorer_in: CandidateScorer
) -> void:
	view = seat_view
	table = seat_table
	config = bot_config
	scorer = scorer_in
	seat = view.seat
	_read_seats()
	var counts_cards: bool = config.reads_the_table()
	if counts_cards:
		unseen = UnseenCards.from_view(view)
		threats = _threats()
	groups = scorer.decompose_own_hand().groups
	rivals = _rivals()
	_threat_rules = Controls.threat_rules(table, rivals)
	if counts_cards:
		var supply: WildSupply = WildSupply.of(threats, _threat_rules)
		wild_threats = 0 if supply == null else supply.total
	bombed = BombedSide.of(table, seat, _opponents())
	var largest_hand: int = _largest_opposing_hand()
	controls = Controls.new(groups, threats, largest_hand, table, counts_cards, rivals, bombed)


## Returns how many cards the seat still holds.
func hand_size() -> int:
	return view.public.remaining[seat]


## Returns true when this seat is the landlord.
func is_landlord() -> bool:
	return seat == view.public.landlord


## Returns true for a seat that is neither this one nor its teammate.
func is_opponent(other: int) -> bool:
	return other != seat and other != teammate


## Returns the seat whose play is on the table, or Seats.NONE when leading.
func trick_owner() -> int:
	if view.public.current_play == null:
		return Seats.NONE
	for index: int in range(view.public.history.size() - 1, -1, -1):
		var entry: PublicPlay = view.public.history[index]
		if entry.pattern.type != Pattern.Type.PASS:
			return entry.seat
	return Seats.NONE


## Returns how many passes were made since the play on the table.
func passes_on_table() -> int:
	var passes: int = 0
	for index: int in range(view.public.history.size() - 1, -1, -1):
		if view.public.history[index].pattern.type != Pattern.Type.PASS:
			break
		passes += 1
	return passes


## Returns true when this seat plays just before the landlord.
func is_upstream() -> bool:
	return Seats.next(seat) == view.public.landlord


## Returns true when seat roles and endgame blocking apply: a table-reading tier, not landlord.
func plays_a_role() -> bool:
	return config.reads_the_table() and not is_landlord()


## Returns true when at most one group can still be beaten, so leading the rest wins.
func forced_win() -> bool:
	return controls.effective_hands <= 1


## Returns the move in `legal` that empties the hand, or null.
func going_out(legal: Array[Pattern]) -> Pattern:
	for move: Pattern in legal:
		if move.card_count == hand_size():
			return move
	return null


## Returns the Controls for `other` groups, read like this hand's own. The landlord does
## not count cards here, because holding back unbeatable groups costs it win rate.
func read_groups(other: Array[Pattern]) -> Controls:
	var counts_cards: bool = config.reads_the_table() and not is_landlord()
	var largest_hand: int = _largest_opposing_hand()
	return Controls.new(other, threats, largest_hand, table, counts_cards, rivals, bombed)


## Returns a repeatable roll from 0 to 1 for this decision.
func roll() -> float:
	return roll_for(view, config, 0)


## Returns the rank's position in this seat's rank order.
func rank_of(rank: int) -> int:
	return table.rank_map[rank]


## Returns true when an opponent's `other` rank outranks this seat's `rank`, judged under
## each opponent's own table.
func outranked(other: int, rank: int) -> bool:
	var own: int = table.standing[rank]
	if rivals.is_empty():
		return table.standing[other] > own
	for rival: BotTable in rivals:
		if rival.standing[other] > own:
			return true
	return false


## Returns true when an opponent could hold `width` cards that count as `rank`. A wild card
## joins any rank from 3 to 2 that has a real card, so it never forms a single alone.
func could_hold(rank: int, width: int) -> bool:
	if threats[rank] >= width:
		return true
	if wild_threats == 0 or threats[rank] == 0 or rank > Ranks.TWO:
		return false
	var others: int = wild_threats - (threats[rank] if _threat_rules.is_wild(rank) else 0)
	return threats[rank] + others >= width


func _read_seats() -> void:
	teammate = Seats.teammate(seat, view.public.landlord)
	for other: int in Seats.COUNT:
		if other == teammate and other != seat:
			teammate_cards = view.public.remaining[other]
		elif other != seat:
			opponent_cards = mini(opponent_cards, view.public.remaining[other])


# With no exposed hand: every unseen card. Otherwise the exposed opponents' cards, plus
# the hidden cards when the seat holding them is also an opponent.
func _threats() -> PackedByteArray:
	if view.exposed.is_empty():
		return unseen
	var hidden: PackedByteArray = unseen.duplicate()
	var opposing: PackedByteArray = PackedByteArray()
	opposing.resize(Ranks.COUNT)
	for shown_seat: int in view.exposed:
		var shown: PackedByteArray = view.exposed[shown_seat]
		for rank: int in Ranks.COUNT:
			hidden[rank] -= mini(hidden[rank], shown[rank])
			if is_opponent(shown_seat):
				opposing[rank] += shown[rank]
	for other: int in Seats.COUNT:
		if other != seat and not view.exposed.has(other) and is_opponent(other):
			for rank: int in Ranks.COUNT:
				opposing[rank] += hidden[rank]
			break
	return opposing


func _rivals() -> Array[BotTable]:
	var found: Array[BotTable] = []
	if table.is_uniform():
		return found
	var has_differing_rival: bool = false
	for other: int in Seats.COUNT:
		if not is_opponent(other):
			continue
		var rival: BotTable = table.as_seat(other, table.bombed)
		if _plays_like(rival, table):
			rival = table
		else:
			has_differing_rival = true
		if not found.any(func(existing: BotTable) -> bool: return _plays_like(existing, rival)):
			found.append(rival)
	if not has_differing_rival:
		found.clear()
	return found


func _opponents() -> Array[int]:
	var found: Array[int] = []
	for other: int in Seats.COUNT:
		if is_opponent(other):
			found.append(other)
	return found


static func _plays_like(first: BotTable, second: BotTable) -> bool:
	return first.rules == second.rules and first.standing == second.standing


func _largest_opposing_hand() -> int:
	var largest_hand: int = 0
	for other: int in Seats.COUNT:
		if is_opponent(other):
			largest_hand = maxi(largest_hand, view.public.remaining[other])
	return largest_hand
