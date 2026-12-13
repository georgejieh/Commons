class_name RunSeating
extends RefCounted
## Seating for a Set: which roster families sit, the boss's effect on the seats, and each
## villager's grudge, memory and effort. Draws use the events stream and per-seat seeds.


## Seats two roster families and sets their bot configs from their personalities. Returns the
## families that came back from reeducation for the Set. A run with no roster keeps the seats
## and configs it was given.
static func seat_roster(state: RunState, configs: Array[BotConfig]) -> Array[String]:
	if state.roster.is_empty():
		return []
	var stream: RandomStream = state.streams.stream(RandomStreams.EVENTS)
	var returned: Array[String] = Roster.prepare_set(state, RunDefaults.VILLAGE, stream)
	for seat: int in range(1, Seats.COUNT):
		var entry: RosterEntry = Roster.entry(state, state.table[seat])
		configs[seat] = Roster.config_for(
			RunDefaults.VILLAGE, entry, _seat_seed(state, seat), state.drift
		)
		if Roster.definition(RunDefaults.VILLAGE, entry).mirrors_player:
			PlayerStyle.mirror(configs[seat], state.styles, RunPools.BOSSES)
	return returned


## Chooses the boss for a boss Set. A Purge destroys Cadres, a risen villager takes seat 1
## as landlord, and the New Landlord makes seat 1 play like the player.
static func choose_boss(
	state: RunState, configs: Array[BotConfig], years: int, set_log: SetLog
) -> void:
	state.boss_id = RunState.NO_BOSS
	state.boss_family = ""
	if state.set_type != RunState.SetType.BOSS:
		return
	var stream: RandomStream = state.streams.stream(RandomStreams.EVENTS)
	var boss: ModifierDef = Bosses.choose(state, RunPools.BOSSES, years, stream)
	state.boss_id = boss.id
	set_log.add(RunEvent.new(RunEvent.Type.BOSS_CHOSEN, Seats.NONE, 0, 0.0, boss.id))
	var purge: int = boss.parameters.get(BossMarkerEffect.PURGE, 0)
	for cadre_id: String in Bosses.purge(state.inventory, purge, stream):
		set_log.add(RunEvent.new(RunEvent.Type.CADRE_PURGED, RunLoop.PLAYER, 0, 0.0, cadre_id))
	state.cadre_memos.keep_only(state.inventory.cadres)
	if boss == RunPools.BOSSES.risen:
		# The risen family takes seat 1; if it already sits in seat 2, the two seats swap
		# so no family sits twice.
		if state.table[2] == state.boss_family:
			state.table[2] = state.table[1]
			var swapped_config: BotConfig = configs[1]
			configs[1] = configs[2]
			configs[2] = swapped_config
		state.table[1] = state.boss_family
		var entry: RosterEntry = Roster.entry(state, state.boss_family)
		if entry != null:
			configs[1] = Roster.config_for(
				RunDefaults.VILLAGE, entry, _seat_seed(state, 1), state.drift
			)
		state.landlord_seat = 1
	elif boss == RunPools.BOSSES.new_landlord:
		PlayerStyle.mirror(configs[1], state.styles, RunPools.BOSSES)


## Sets each bot's grudge against the player (the player's Resentment plus its family's
## memory). The player's teammate slacks as the player's Commons share grows and covers for
## the player more as its family's warmth grows.
static func aim_grudges(state: RunState, configs: Array[BotConfig]) -> void:
	var resentment_grudge: float = Resentment.grudge(state.resentment, RunDefaults.RESENTMENT)
	var share: float = FreeRiding.share(state)
	for seat: int in Seats.COUNT:
		if seat == RunLoop.PLAYER:
			continue
		var memory: PackedFloat32Array = configs[seat].memory
		memory[RunLoop.PLAYER] = (
			resentment_grudge + state.memory.pull(state.table[seat], RunDefaults.MEMORY)
		)
		configs[seat].memory = memory
		var is_teammate: bool = (
			state.landlord_seat != RunLoop.PLAYER and state.landlord_seat != seat
		)
		configs[seat].effort = 1.0
		# Only the player's teammate has loyalty.
		configs[seat].loyalty = 0.0
		if is_teammate:
			var warmth: float = state.memory.warmth(state.table[seat], RunDefaults.MEMORY)
			configs[seat].loyalty = warmth * RunDefaults.MEMORY.loyal_cooperation
			configs[seat].effort = FreeRiding.effort(
				share, configs[seat].team_cooperation(), RunDefaults.FREE_RIDE
			)


static func _seat_seed(state: RunState, seat: int) -> int:
	return RandomStreams.derive_seed(state.run_seed, "seat:%d:%d" % [state.set_number(), seat])
