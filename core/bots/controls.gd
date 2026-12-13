class_name Controls
extends RefCounted
## Which of a hand's groups nothing unseen can beat. A bot that does not count cards treats
## only 2s, jokers and bombs as controls. A group is beaten if any rival's rules and
## standings let an unseen hand beat it; bombs use the post-bomb tables when given.

## One flag per group of the decomposition.
var flags: Array[bool] = []
## Plays the hand still needs: groups minus controls.
var effective_hands: int = 0


func _init(
	groups: Array[Pattern],
	unseen: PackedByteArray,
	largest_hand: int,
	table: BotTable,
	counts_cards: bool = true,
	rivals: Array[BotTable] = [],
	bombed: BombedSide = null,
) -> void:
	var answering: Array[BotTable] = rivals
	if answering.is_empty():
		answering = [table]
	var mask: int = UnseenCards.mask_of(unseen) if counts_cards else 0
	var controls: int = 0
	for group: Pattern in groups:
		var is_high: bool = table.rank_map[group.main_rank] >= Ranks.TWO
		var is_control: bool = is_high or group.type == Pattern.Type.BOMB
		if counts_cards:
			var own: BotTable = table
			var against: Array[BotTable] = answering
			if group.type == Pattern.Type.BOMB and bombed != null:
				own = bombed.own
				against = bombed.rivals
			is_control = _is_control(group, unseen, mask, largest_hand, own, against)
		flags.append(is_control)
		controls += 1 if is_control else 0
	effective_hands = groups.size() - controls


## Returns the opponents' rules that decide which unseen cards are wild: the rival with the
## most wild ranks, or this table's rules when there are none.
static func threat_rules(table: BotTable, rivals: Array[BotTable]) -> RuleSet:
	var found: RuleSet = table.rules
	for index: int in rivals.size():
		var rival: RuleSet = rivals[index].rules
		if index == 0 or rival.wild_ranks().size() > found.wild_ranks().size():
			found = rival
	return found


# A rival must hold the whole answer, so an answer larger than any hand does not count.
func _is_control(
	group: Pattern,
	unseen: PackedByteArray,
	mask: int,
	largest_hand: int,
	table: BotTable,
	answering: Array[BotTable]
) -> bool:
	if group.type == Pattern.Type.ROCKET:
		return true
	if group.card_count > largest_hand and group.type != Pattern.Type.BOMB:
		return true
	var played: Pattern = group.rekeyed(table.standing[group.main_rank])
	for rival: BotTable in answering:
		var beaters: Array[Pattern] = MoveGenerator.generate(
			unseen, mask, played, rival.rules, rival.standing
		)
		for beater: Pattern in beaters:
			var same_type: bool = beater.type == group.type
			var answers_bomb: bool = group.type == Pattern.Type.BOMB
			if (same_type or answers_bomb) and beater.card_count <= largest_hand:
				return false
	return true
