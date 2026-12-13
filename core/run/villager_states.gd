class_name VillagerStates
extends RefCounted
## A villager family's own hunger and Denunciation counts. Hunger moves with the household's
## own Quota at each Quota's close; Denunciation rises when a lie is caught. Each has bands in
## the meter table that change how the family claims, bids, bombs and backs its teammate: a
## hungrier family claims more, a more watched one less. Nothing here draws random numbers.

## How hungry a family is.
enum Hunger { NONE, HUNGRY, STARVING }
## How closely the brigade watches a family.
enum Watch { NONE, WATCHED, MARKED }

## Meter named by a villager family's hunger rows.
const HUNGER_METER: String = "villager_hunger"
## Meter named by a villager family's own Denunciation row.
const DENUNCIATION_METER: String = "villager_denunciation"
## Meter-table row a caught lie adds to the villager's own Denunciation.
const CAUGHT_LIE: String = "villager_caught_lie"
## Meter-table row for a household that met its own Quota.
const MET: String = "villager_met"
## Meter-table row for a household that missed its own Quota.
const MISSED: String = "villager_missed"
## How each band moves a family's trait levels.
const MOVES: StateMoves = preload("res://data/villagers/state_moves.tres")


## Returns the family's hunger band.
static func hunger(state: RunState, family_id: String, meters: MeterTable) -> Hunger:
	return hunger_at(state.villager_hunger.get(family_id, 0), meters)


## Returns the hunger band for a hunger of `value`.
static func hunger_at(value: int, meters: MeterTable) -> Hunger:
	if value >= meters.villager_starving:
		return Hunger.STARVING
	if value >= meters.villager_hungry:
		return Hunger.HUNGRY
	return Hunger.NONE


## Returns the family's watch band.
static func watch(state: RunState, family_id: String, meters: MeterTable) -> Watch:
	return watch_at(state.villager_denunciation.get(family_id, 0), meters)


## Returns the watch band for a villager Denunciation of `value`.
static func watch_at(value: int, meters: MeterTable) -> Watch:
	if value >= meters.villager_marked:
		return Watch.MARKED
	if value >= meters.villager_watched:
		return Watch.WATCHED
	return Watch.NONE


## Returns a trait's level from `own_level` as the family's counts stand: the hunger band
## moves it first, then the watch band, by MOVES. The result is clamped to the scale only after
## both moves. A move as long as the scale sets the level at that end, and the next move starts
## from there.
static func level(
	trait_name: String,
	own_level: Personality.Level,
	state: RunState,
	family_id: String,
	meters: MeterTable
) -> Personality.Level:
	var moved_level: int = _step(
		own_level, _hunger_move(trait_name, hunger(state, family_id, meters))
	)
	moved_level = _step(moved_level, _watch_move(trait_name, watch(state, family_id, meters)))
	return clampi(moved_level, Personality.Level.LOW, Personality.Level.HIGH) as Personality.Level


## Returns the honesty level a family claims at, from `own_level` as its counts stand: one
## lower while hungry, the lowest while starving, then one higher while watched or marked.
static func honesty(
	own_level: Personality.Level, state: RunState, family_id: String, meters: MeterTable
) -> Personality.Level:
	return level(TraitShifts.HONESTY, own_level, state, family_id, meters)


## Returns a copy of `traits` with every trait but honesty moved as the family's counts stand.
## Honesty is left alone because it combines with the family's trait shift separately.
static func in_play(
	traits: Personality, state: RunState, family_id: String, meters: MeterTable
) -> Personality:
	var moved: Personality = traits.duplicate() as Personality
	for trait_name: String in VillageDrift.TRAITS:
		if trait_name != TraitShifts.HONESTY:
			var own_level: Personality.Level = int(traits.get(trait_name)) as Personality.Level
			moved.set(trait_name, level(trait_name, own_level, state, family_id, meters))
	return moved


## Returns the work points that reached each seated villager family in a Quota, keyed by
## family. Counts what the family banked as landlord (BANKED) and every Commons share paid
## to it (SHARE_PAID) in `events`. A caught claim is paid nothing. `table` maps seats to
## family IDs.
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


## Returns a villager household's Quota for the rounds it ran: `percent` of the target curve
## for the Year and Set type, with no norm, file, report or boss applied.
static func household_quota(
	sets: SetConfig, year: int, set_type: RunState.SetType, rounds: int, percent: int
) -> float:
	var whole: float = sets.target(year, set_type) * percent / 100.0
	return whole * rounds / sets.max_rounds()


## Moves each seated household's hunger once at a Quota's close: down by the met row if what
## reached it (from `events`) is at least its own Quota, up by the missed row if under. The
## player's and the boss's seats are not moved, nor is anyone in a run with no roster. Logs
## VILLAGER_HUNGER for each household. Hunger is capped at `meter_max`.
static func close_quota(
	state: RunState,
	player: int,
	sets: SetConfig,
	events: Array[RunEvent],
	meters: MeterTable,
	meter_max: int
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
		_move(state, seat, row, meters, meter_max, events)


## Raises a caught villager's own Denunciation by the caught-lie row, capped at `meter_max`,
## and logs VILLAGER_DENOUNCED with the change and the new count.
static func denounce(
	state: RunState, seat: int, meters: MeterTable, meter_max: int, events: Array[RunEvent]
) -> void:
	var family_id: String = state.table[seat]
	var before: int = state.villager_denunciation.get(family_id, 0)
	var after: int = clampi(before + meters.source(CAUGHT_LIE).amount, 0, meter_max)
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


## Returns `level_value` moved by `steps`, or the scale's end for a move as long as the scale.
## Not clamped otherwise: a level moved past an end can come back by moving the other way.
static func _step(level_value: int, steps: int) -> int:
	var span: int = Personality.Level.HIGH - Personality.Level.LOW
	if steps >= span:
		return Personality.Level.HIGH
	if steps <= -span:
		return Personality.Level.LOW
	return level_value + steps


static func _move(
	state: RunState,
	seat: int,
	row: String,
	meters: MeterTable,
	meter_max: int,
	events: Array[RunEvent]
) -> void:
	var family_id: String = state.table[seat]
	var before: int = state.villager_hunger.get(family_id, 0)
	var after: int = clampi(before + meters.source(row).amount, 0, meter_max)
	state.villager_hunger[family_id] = after
	events.append(
		RunEvent.new(RunEvent.Type.VILLAGER_HUNGER, seat, after - before, after, family_id)
	)
