class_name VillagerStates
extends RefCounted
## A villager family's own two counts (ADR 0048): its hunger, which the Commons split
## moves, and its Denunciation, which a caught lie raises. Each has two bands in the meter
## table. A hungry family claims more, a starving one most, and a watched one less, so a
## claim reads both as they stand when it is made. Nothing here draws a random number.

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
## The row for a villager paid its fair share or more, or a villager landlord that won.
const FED: String = "villager_fed"
## The row for a villager paid less than its fair share.
const SHORT: String = "villager_short"
## The row for a villager paid nothing: caught, or the pool lost or empty.
const UNPAID: String = "villager_unpaid"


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


## The honesty a family with its own level claims at as its counts stand: one level lower
## while hungry, the lowest while starving, then one level higher while watched or marked.
static func honesty(
	own: Personality.Level, state: RunState, family_id: String, meters: MeterTable
) -> Personality.Level:
	var level: int = own
	match hunger(state, family_id, meters):
		Hunger.HUNGRY:
			level -= 1
		Hunger.STARVING:
			level = Personality.Level.LOW
	if watch(state, family_id, meters) != Watch.NONE:
		level += 1
	return clampi(level, Personality.Level.LOW, Personality.Level.HIGH) as Personality.Level


## Moves each seated villager's hunger after a split whose events start at from: a
## claimant by what it was paid against its fair share of pool, the share it would have
## had if every claimant claimed base_need, and the landlord's seat by fed_landlord, a
## villager landlord that won. Logs VILLAGER_HUNGER for each family moved. A run with no
## roster moves nobody.
static func after_split(
	state: RunState,
	player: int,
	events: Array[RunEvent],
	from: int,
	pool: int,
	base_need: int,
	fed_landlord: bool,
	meters: MeterTable,
	most: int
) -> void:
	if state.roster.is_empty():
		return
	var claimants: Array[int] = []
	var paid: Array[int] = []
	for index: int in range(from, events.size()):
		if events[index].type == RunEvent.Type.SHARE_PAID:
			claimants.append(events[index].seat)
			paid.append(events[index].value)
	var fair_needs: PackedInt64Array = PackedInt64Array()
	fair_needs.resize(claimants.size())
	fair_needs.fill(base_need)
	var fair: PackedInt64Array = Banking.split(pool, fair_needs)
	for index: int in claimants.size():
		if claimants[index] == player:
			continue
		var row: String = FED
		if paid[index] <= 0:
			row = UNPAID
		elif paid[index] < fair[index]:
			row = SHORT
		_move(state, claimants[index], row, meters, most, events)
	if fed_landlord and state.landlord_seat != player:
		_move(state, state.landlord_seat, FED, meters, most, events)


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
