class_name VillagerStates
extends RefCounted
## A villager family's own two counts (ADR 0048): its hunger, which its household's own
## Quota moves at each Quota's close, and its Denunciation, which a caught lie raises.
## Each has two bands in the meter table. A hungry family claims more, a starving one
## most, and a watched one less, so a claim reads both as they stand when it is made; and
## the bands move how it bids, bombs and backs its teammate (ADR 0049). Nothing here draws
## a random number.

## How hungry a family is.
enum Hunger { NONE, HUNGRY, STARVING }
## How closely the brigade watches a family.
enum Watch { NONE, WATCHED, MARKED }

## The meter a villager family's hunger rows name.
const HUNGER_METER: String = "villager_hunger"
## The meter a villager family's own Denunciation row names.
const DENUNCIATION_METER: String = "villager_denunciation"
## The meter-table row a caught lie adds to the villager's own Denunciation.
const CAUGHT_LIE: String = "villager_caught_lie"
## The row for a household that met its own Quota.
const MET: String = "villager_met"
## The row for a household that missed its own Quota.
const MISSED: String = "villager_missed"
## How each band moves a family's trait levels (ADR 0049).
const MOVES: StateMoves = preload("res://data/villagers/state_moves.tres")


## The family's hunger band.
static func hunger(state: RunState, family_id: String, meters: MeterTable) -> Hunger:
	return hunger_at(state.villager_hunger.get(family_id, 0), meters)


## The hunger band a hunger of value falls in.
static func hunger_at(value: int, meters: MeterTable) -> Hunger:
	if value >= meters.villager_starving:
		return Hunger.STARVING
	if value >= meters.villager_hungry:
		return Hunger.HUNGRY
	return Hunger.NONE


## The family's watch band.
static func watch(state: RunState, family_id: String, meters: MeterTable) -> Watch:
	return watch_at(state.villager_denunciation.get(family_id, 0), meters)


## The watch band a villager's own Denunciation of value falls in.
static func watch_at(value: int, meters: MeterTable) -> Watch:
	if value >= meters.villager_marked:
		return Watch.MARKED
	if value >= meters.villager_watched:
		return Watch.WATCHED
	return Watch.NONE


## A trait's level as the family's counts stand, from its own (ADR 0048, ADR 0049): its
## hunger's band moves it first, then its watch's, by MOVES, and it is clamped between the
## scale's ends only once both have moved it. A move the length of the scale sets the level
## at that end, so the watch moves it from there. Honesty and every trait a state moves in
## play are worked out here.
static func level(
	trait_name: String,
	own: Personality.Level,
	state: RunState,
	family_id: String,
	meters: MeterTable
) -> Personality.Level:
	var at: int = _step(own, _hunger_move(trait_name, hunger(state, family_id, meters)))
	at = _step(at, _watch_move(trait_name, watch(state, family_id, meters)))
	return clampi(at, Personality.Level.LOW, Personality.Level.HIGH) as Personality.Level


## The honesty a family with its own level claims at as its counts stand: one level lower
## while hungry, the lowest while starving, then one level higher while watched or marked.
static func honesty(
	own: Personality.Level, state: RunState, family_id: String, meters: MeterTable
) -> Personality.Level:
	return level(TraitShifts.HONESTY, own, state, family_id, meters)


## A copy of traits with every trait but honesty moved as the family's counts stand (ADR
## 0049): how a hungry family plays for the seat and spends its Bombs, and a watched one
## keeps its head down. Honesty is left as it is, since its order with a family's shift is
## its own (ADR 0048).
static func in_play(
	traits: Personality, state: RunState, family_id: String, meters: MeterTable
) -> Personality:
	var moved: Personality = traits.duplicate() as Personality
	for trait_name: String in VillageDrift.TRAITS:
		if trait_name != TraitShifts.HONESTY:
			var own: Personality.Level = int(traits.get(trait_name)) as Personality.Level
			moved.set(trait_name, level(trait_name, own, state, family_id, meters))
	return moved


## The work points that reached each seated villager family in a Quota whose events are
## events (ADR 0048): what it banked as landlord and every Commons share it was paid, read
## from BANKED and SHARE_PAID as the player's own progress is counted. A caught claim is
## paid nothing, so it adds nothing. Keyed by the family in each seat of table.
static func takes(
	events: Array[RunEvent], table: Array[String], player: int
) -> Dictionary[String, float]:
	var took: Dictionary[String, float] = {}
	for event: RunEvent in events:
		var paid: float = 0.0
		if event.type == RunEvent.Type.BANKED:
			paid = event.amount
		elif event.type == RunEvent.Type.SHARE_PAID:
			paid = event.value
		else:
			continue
		if event.seat == player or event.seat < 0 or event.seat >= table.size():
			continue
		var family_id: String = table[event.seat]
		took[family_id] = took.get(family_id, 0.0) + paid
	return took


## A villager household's own Quota (ADR 0048): percent of the curve's target for the Year
## and Set type, with no norm, file, report or boss on it, for the rounds the Quota ran.
static func household_quota(
	sets: SetConfig, year: int, set_type: RunState.SetType, rounds: int, percent: int
) -> float:
	var whole: float = sets.target(year, set_type) * percent / 100.0
	return whole * rounds / sets.max_rounds()


## Moves each seated villager household's hunger once, at its Quota's close (ADR 0048):
## down by the met row when what reached it this Quota, read from events, is at or over
## its own Quota, up by the missed row when under. A boss's seat and the player's are not
## moved, nor anyone in a run with no roster. Logs VILLAGER_HUNGER for each household.
static func close_quota(
	state: RunState,
	player: int,
	sets: SetConfig,
	events: Array[RunEvent],
	meters: MeterTable,
	most: int
) -> void:
	if state.roster.is_empty():
		return
	var quota: float = household_quota(
		sets, state.year, state.set_type, state.round_index, meters.villager_quota_percent
	)
	var took: Dictionary[String, float] = takes(events, state.table, player)
	for seat: int in state.table.size():
		var family_id: String = state.table[seat]
		if seat == player or family_id == state.boss_family:
			continue
		var row: String = MET if took.get(family_id, 0.0) >= quota else MISSED
		_move(state, seat, row, meters, most, events)


## Raises a caught villager's own Denunciation by the villager's caught-lie row, and logs
## VILLAGER_DENOUNCED with the change and the count it reached.
static func denounce(
	state: RunState, seat: int, meters: MeterTable, most: int, events: Array[RunEvent]
) -> void:
	var family_id: String = state.table[seat]
	var before: int = state.villager_denunciation.get(family_id, 0)
	var after: int = clampi(before + meters.source(CAUGHT_LIE).amount, 0, most)
	state.villager_denunciation[family_id] = after
	events.append(
		RunEvent.new(RunEvent.Type.VILLAGER_DENOUNCED, seat, after - before, after, family_id)
	)


static func _hunger_move(trait_name: String, band: Hunger) -> int:
	match band:
		Hunger.HUNGRY:
			return MOVES.hungry.get(trait_name, 0)
		Hunger.STARVING:
			return MOVES.starving.get(trait_name, 0)
	return 0


static func _watch_move(trait_name: String, band: Watch) -> int:
	match band:
		Watch.WATCHED:
			return MOVES.watched.get(trait_name, 0)
		Watch.MARKED:
			return MOVES.marked.get(trait_name, 0)
	return 0


## A level moved by steps, or set at an end by a move as long as the scale or longer. Not
## clamped: a level moved past an end comes back by as many steps.
static func _step(at: int, steps: int) -> int:
	var span: int = Personality.Level.HIGH - Personality.Level.LOW
	if steps >= span:
		return Personality.Level.HIGH
	if steps <= -span:
		return Personality.Level.LOW
	return at + steps


static func _move(
	state: RunState, seat: int, row: String, meters: MeterTable, most: int, events: Array[RunEvent]
) -> void:
	var family_id: String = state.table[seat]
	var before: int = state.villager_hunger.get(family_id, 0)
	var after: int = clampi(before + meters.source(row).amount, 0, most)
	state.villager_hunger[family_id] = after
	events.append(
		RunEvent.new(RunEvent.Type.VILLAGER_HUNGER, seat, after - before, after, family_id)
	)
