class_name RunDebuffs
extends RefCounted
## Debuff effects beyond their hooks: the Slogan's hand type, confiscated Cadres, logged
## card moves, seized plot cards, the plot swap cap, the cut from the player's bank, the
## meters a lost round raises, and the Cadres Short Supply keeps out of the next store.
## State lasts one round; replaying the Set's commands rebuilds it.

## ID of the Slogan debuff, whose hand type is drawn with the ladder.
const SLOGAN_ID: String = "slogan_of_the_week"

## The round's cap on plot swaps, or RoundContext.NO_CAP.
var swap_cap: int = RoundContext.NO_CAP
## What debuffs take from the player's bank this round; set at the round's end.
var cut: BankCut = BankCut.new()
## Meter table sources the round's end raises.
var meter_sources: Array[String] = []
## The Cadres confiscated for this round.
var confiscated: Array[ActiveModifier] = []

var _state: RunState
var _stack: ModifierStack
var _log: SetLog
var _player: int


func _init(state: RunState, stack: ModifierStack, set_log: SetLog, player: int) -> void:
	_state = state
	_stack = stack
	_log = set_log
	_player = player


## Draws the Slogan's hand type for a new ladder on the ladder's stream, after the ladder's
## own draws; RunState.NO_SLOGAN when the ladder has no Slogan.
static func draw_slogan(ladder: Array[String], stream: RandomStream) -> int:
	if not ladder.has(SLOGAN_ID):
		return RunState.NO_SLOGAN
	return SloganEffect.draw(stream)


## Number of Cadres Short Supply removes from the state store visit after a Quota, from
## running the shop open hook of every debuff that came into force in it.
static func store_cut(
	state: RunState, definitions: Dictionary[String, ModifierDef], player: int
) -> int:
	var stack: ModifierStack = ModifierStack.new()
	var reached: int = mini(state.round_index, state.debuff_ladder.size())
	for round_index: int in range(1, reached):
		var debuff_id: String = state.debuff_ladder[round_index]
		if debuff_id != RunState.NO_DEBUFF:
			stack.add(definitions[debuff_id], player)
	var context: ShopContext = ShopContext.new(player)
	stack.run_shop_open(context)
	return context.cadre_cut


## Called after the round's stack is built: resets round state, binds the Slogan's type
## and confiscates Cadres chosen on the debuff stream.
func rebuilt() -> void:
	swap_cap = RoundContext.NO_CAP
	cut = BankCut.new()
	meter_sources.clear()
	confiscated.clear()
	var cadres: Array[ActiveModifier] = []
	var takers: Array[ConfiscationEffect] = []
	for entry: ActiveModifier in _stack.ordered_entries():
		if entry.definition.kind == ModifierDef.Kind.CADRE:
			cadres.append(entry)
		if entry.effect is SloganEffect:
			entry.effect.parameters[SloganEffect.TYPE] = _state.slogan_type
		if entry.effect is ConfiscationEffect:
			takers.append(entry.effect as ConfiscationEffect)
	var stream: RandomStream = _state.streams.stream(RandomStreams.DEBUFF)
	for taker: ConfiscationEffect in takers:
		if cadres.is_empty():
			return
		for slot: int in taker.choose(cadres.size(), stream):
			_confiscate(cadres[slot], slot)


## Builds the round start hook's context from the round after the kitty, its rules, the
## deal stream and `arrived`, the debuff that came into force this round.
func round_context(
	round_state: RoundState, table: SeatRules, arrived: ActiveModifier
) -> RoundContext:
	var context: RoundContext = RoundContext.new(
		round_state.landlord(), Seats.NONE, RoundEvent.Finish.NORMAL
	)
	context.round_state = round_state
	context.table = table
	context.stream = _state.streams.stream(RandomStreams.DEAL)
	context.arrived = arrived.effect if arrived != null else null
	return context


## After the round start hook: keeps its swap cap, logs moved cards and destroys seized
## plot cards, chosen on the deal stream.
func started(context: RoundContext) -> void:
	swap_cap = context.swap_cap
	for moved: CardPass in context.moves:
		var ids: PackedStringArray = []
		for card_id: int in moved.card_ids:
			ids.append(str(card_id))
		var passed: RunEvent = RunEvent.new(
			RunEvent.Type.CARDS_PASSED, moved.from_seat, moved.to_seat, 0.0, ",".join(ids)
		)
		passed.debuff = moved.debuff
		_log.add(passed)
	var plot: Array[CardInstance] = _state.inventory.plot
	for _card: int in context.seize_plot:
		if plot.is_empty():
			return
		var card: CardInstance = plot.pop_at(context.stream.next_int(0, plot.size() - 1))
		var rank_and_suit: String = "%d,%d" % [card.base_rank(), card.suit()]
		_log.add(RunEvent.new(RunEvent.Type.PLOT_SEIZED, _player, card.id(), 0.0, rank_and_suit))


## Plot swaps the round allows: `base`, limited by the swap cap.
func swaps(base: int) -> int:
	return base if swap_cap == RoundContext.NO_CAP else mini(base, swap_cap)


## After the round end hook: keeps the bank cut and the meters it raises.
func ended(context: RoundContext) -> void:
	cut = BankCut.new(context.bank_voided, context.tax_percent)
	meter_sources = context.meter_sources.duplicate()


## Applies the bank cut to a landlord player's total, after any Campaign stake.
func settle(totals: PackedFloat64Array, landlord: int) -> void:
	if landlord == _player:
		totals[_player] = cut.apply(totals[_player], _player, _log.events())
		_log.flush()


## After a Campaign: if Appeal turned off a Confiscation debuff, hands its Cadres back
## with the round's deal.
func after_campaign(round_debuff: ActiveModifier, deal: DealResult) -> void:
	if round_debuff == null or round_debuff.enabled or confiscated.is_empty():
		return
	if not round_debuff.effect is ConfiscationEffect:
		return
	for entry: ActiveModifier in confiscated:
		entry.effect.handed_back(deal)
	round_over()


## At the round's end, re-enables the confiscated Cadres so Quota payout and the shops
## treat them like the others.
func round_over() -> void:
	for entry: ActiveModifier in confiscated:
		_stack.set_enabled(entry, true)
	confiscated.clear()


## IDs of the Cadres confiscated this round.
func confiscated_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry: ActiveModifier in confiscated:
		ids.append(entry.definition.id)
	return ids


func _confiscate(entry: ActiveModifier, slot: int) -> void:
	_stack.set_enabled(entry, false)
	confiscated.append(entry)
	_log.add(RunEvent.new(RunEvent.Type.CADRE_CONFISCATED, _player, slot, 0.0, entry.definition.id))
