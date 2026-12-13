class_name RoundBanking
extends RefCounted
## Banks a finished round. The landlord keeps their own total; peasant totals go into the
## Commons pool, which is split by declared need. Only what reaches the player counts
## toward the Set's target.


## Logs each seat's total, banks the landlord's and fills the Commons pool.
static func bank(
	state: RunState, totals: PackedFloat64Array, player: int, events: Array[RunEvent]
) -> void:
	var landlord: int = state.landlord_seat
	for seat: int in Seats.COUNT:
		events.append(RunEvent.new(RunEvent.Type.ROUND_SCORED, seat, 0, totals[seat]))
	events.append(RunEvent.new(RunEvent.Type.BANKED, landlord, 0, totals[landlord]))
	if landlord == player:
		state.set_progress += totals[landlord]
	for seat: int in Seats.COUNT:
		if seat != landlord:
			# Clamp before adding so saturated totals cannot overflow past 2^63.
			var room: int = Banking.MAX_POOL - state.commons_pool
			state.commons_pool += mini(Banking.to_pool_units(totals[seat]), room)


## Splits the Commons pool by declared need. Bots declare on the ai stream; the player's
## need counts only as a peasant. A debuff's `cut` reduces the player's share first.
## Each claim is audited (a roll at or below `audit_faces` checks it); caught seats are
## appended to `caught` and paid nothing. If every claim is caught, nobody is paid and
## COMMONS_FORFEITED is logged. Returns true on a Commons shortfall: the pool fell short
## of the standing needs, or no claim stood.
static func split(
	state: RunState,
	player: int,
	player_need: int,
	configs: Array[BotConfig],
	params: RunParams,
	events: Array[RunEvent],
	audit_faces: int = 0,
	caught: Array[int] = [],
	audit: AuditParams = RunPools.AUDIT,
	cut: BankCut = null
) -> bool:
	var peasants: Array[int] = []
	var needs: PackedInt64Array = PackedInt64Array()
	for seat: int in Seats.COUNT:
		if seat == state.landlord_seat:
			continue
		var need: int = player_need
		if seat != player:
			need = Bot.declare_need(
				params.base_need,
				configs[seat],
				state.streams.stream(RandomStreams.AI),
				BotBudget.unlimited()
			)
		peasants.append(seat)
		needs.append(need)
		events.append(RunEvent.new(RunEvent.Type.NEED_DECLARED, seat, need))
	var stream: RandomStream = state.streams.stream(RandomStreams.AUDIT)
	var caught_now: Array[int] = NeedAudit.run(
		peasants,
		needs,
		params.base_need,
		audit_faces,
		audit.die_sides,
		stream,
		events,
		audit.shown_faces
	)
	caught.append_array(caught_now)
	var declared: int = 0
	for need: int in needs:
		declared += clampi(need, 0, Banking.MAX_NEED)
	# Every claim caught: nobody is paid and the pool is forfeited.
	var forfeited: bool = caught_now.size() == peasants.size()
	var short: bool = forfeited or state.commons_pool < declared
	if forfeited:
		events.append(RunEvent.new(RunEvent.Type.COMMONS_FORFEITED, Seats.NONE, state.commons_pool))
	var shares: PackedInt64Array = _shares(state.commons_pool, peasants, needs, caught_now)
	for index: int in peasants.size():
		events.append(RunEvent.new(RunEvent.Type.SHARE_PAID, peasants[index], shares[index]))
		state.commons_paid = mini(state.commons_paid + shares[index], Banking.MAX_POOL)
		if peasants[index] == player:
			var kept: float = shares[index]
			if cut != null:
				kept = cut.apply(kept, player, events)
			state.set_progress += kept
			state.commons_received = mini(state.commons_received + shares[index], Banking.MAX_POOL)
	state.commons_pool = 0
	return short


## Each claim's share of `pool`: uncaught claims split it by need; caught claims get
## nothing.
static func _shares(
	pool: int, peasants: Array[int], needs: PackedInt64Array, caught: Array[int]
) -> PackedInt64Array:
	var shares: PackedInt64Array = PackedInt64Array()
	shares.resize(peasants.size())
	var standing: PackedInt64Array = PackedInt64Array()
	var slots: Array[int] = []
	for index: int in peasants.size():
		if not caught.has(peasants[index]):
			standing.append(needs[index])
			slots.append(index)
	if slots.is_empty():
		return shares
	var divided: PackedInt64Array = Banking.split(pool, standing)
	for index: int in slots.size():
		shares[slots[index]] = divided[index]
	return shares
