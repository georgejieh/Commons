class_name RunCadres
extends RefCounted
## The run loop's handling of Cadres: turn hooks after plays and passes, Commons scaling,
## rank checks on purchase, and logging each Cadre that fired.


## Runs the turn taken hook for a PLAYED or PASSED round event and pays the player the
## coupons it earned. The caller applies the Resentment in the returned context.
static func take_turn(
	stack: ModifierStack, state: RunState, event: RoundEvent, round_state: RoundState, player: int
) -> TurnContext:
	var pattern: Pattern = event.pattern if event.type == RoundEvent.Type.PLAYED else null
	var turn: TurnContext = TurnContext.new(
		event.seat, round_state.landlord(), pattern, round_state.remaining()[event.seat], player
	)
	stack.run_turn_taken(turn)
	state.coupons += turn.coupons
	return turn


## Runs the need settled hook after a round's Commons split and pays the player the
## coupons it earned. `declared` is NeedContext.NOT_DECLARED when the player was
## landlord. The caller lowers Resentment by the fall in the returned context.
static func settle_need(
	stack: ModifierStack,
	state: RunState,
	player: int,
	declared: int,
	true_need: int,
	caught: Array[int]
) -> NeedContext:
	var settled: NeedContext = NeedContext.new(
		player, state.landlord_seat, declared, true_need, caught
	)
	stack.run_need_settled(settled)
	state.coupons += settled.coupons
	return settled


## Runs the shop open hook over each held Cadre, with its saved state, and returns what
## they change about the shops.
static func shop_rules(
	state: RunState, definitions: Dictionary[String, ModifierDef], player: int
) -> ShopContext:
	var stack: ModifierStack = ModifierStack.new()
	for cadre_id: String in state.inventory.cadres:
		stack.add(definitions[cadre_id], player, state.cadre_memos.peek(cadre_id))
	var context: ShopContext = ShopContext.new(player)
	stack.run_shop_open(context)
	return context


## Multiplies the peasants' round totals before they fill the Commons.
static func scale_commons(totals: PackedFloat64Array, landlord: int, scale: float) -> void:
	if is_equal_approx(scale, 1.0):
		return
	for seat: int in Seats.COUNT:
		if seat != landlord:
			totals[seat] = Scorer.clamp_score(totals[seat] * scale)


## Logs CADRE_FIRED for every held Cadre that fired since the last call: the event value
## is what it fired for and its text is the Cadre ID.
static func announce(state: RunState, set_log: SetLog, player: int) -> void:
	for cadre_id: String in state.inventory.cadres:
		if not state.cadre_memos.has(cadre_id):
			continue
		var memo: CadreMemo = state.cadre_memos.entry(cadre_id)
		if memo.fired:
			set_log.add(
				RunEvent.new(RunEvent.Type.CADRE_FIRED, player, memo.take_fired(), 0.0, cadre_id)
			)


## True when a purchase may proceed with `rank`: any rank for a Cadre that needs none, a
## rank from 3 to 2 for one that does.
static func rank_fits(definition: ModifierDef, rank: int) -> bool:
	if definition == null or not definition.needs_rank:
		return true
	return rank >= Ranks.THREE and rank <= Ranks.TWO


## Resets the bought Cadre's state, storing the picked rank if it needs one.
static func bought(state: RunState, definition: ModifierDef, rank: int) -> void:
	var memo: CadreMemo = state.cadre_memos.reset(definition.id)
	if definition.needs_rank:
		memo.put(CadreMemo.RANK, rank)
