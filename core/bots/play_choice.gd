class_name PlayChoice
extends RefCounted
## How a villager chooses from a ranking of its plays by its traits. A play's worth is its
## win estimate, plus the villager's liking for its hand type, plus, for a peasant, its room
## weight times the play's room. The play of highest worth is taken, the policy's on ties.
## A liking never counts for a bomb on the partner's play: only a win estimate or spite
## takes the trick from the partner that way.


## Returns true when a ranking could take a play other than the policy's: the tier takes
## stronger plays, the seat is a peasant with a room weight, or a ranked play is of a type
## the villager likes more than the policy's.
static func can_differ(ranking: PlayRanking) -> bool:
	var config: BotConfig = ranking.position.config
	if config.takes_stronger_plays() or room_weight(ranking.position) != 0.0:
		return true
	var policy_liking: float = liking(ranking.position, ranking.plays[PlayRanking.POLICY])
	for play: Pattern in ranking.plays:
		if liking(ranking.position, play) > policy_liking:
			return true
	return false


## Returns what the seat at `position` adds to the worth of `play` for liking its hand type:
## nothing for a bomb on its partner's play.
static func liking(position: BotPosition, play: Pattern) -> float:
	if play.is_bomb() and position.teammate != Seats.NONE:
		if position.trick_owner() == position.teammate:
			return 0.0
	return position.config.liking_for(play.type)


## Returns the room weight of the seat at `position`: the config's for a peasant beside its
## teammate, 0 for the landlord.
static func room_weight(position: BotPosition) -> float:
	if position.teammate == Seats.NONE:
		return 0.0
	return position.config.room_weight(position.teammate)


## Returns each ranked play's worth, in the order of the ranking's plays.
static func worths(ranking: PlayRanking) -> PackedFloat64Array:
	var weight: float = room_weight(ranking.position)
	var estimates: PackedFloat64Array = ranking.estimates()
	var rooms: PackedFloat64Array = ranking.rooms()
	var found: PackedFloat64Array = PackedFloat64Array()
	for index: int in ranking.plays.size():
		var liked: float = liking(ranking.position, ranking.plays[index])
		found.append(estimates[index] + liked + weight * rooms[index])
	return found


## Returns the play taken from a ranking whose results are read: the highest worth, the
## policy's play on ties and otherwise the earlier in the ranking's order.
static func choose(ranking: PlayRanking) -> BotPlay:
	var worth: PackedFloat64Array = worths(ranking)
	var best: int = PlayRanking.POLICY
	for index: int in ranking.order():
		if worth[index] > worth[best]:
			best = index
	if best == PlayRanking.POLICY:
		return ranking.policy
	return BotPlay.new(ranking.plays[best], BotRationale.Code.SEARCHED)
