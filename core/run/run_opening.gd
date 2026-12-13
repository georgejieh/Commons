class_name RunOpening
extends RefCounted
## Applies the chosen household and the stake to a new run's opening state, before the first
## checkpoint. Starting meters fire no setback, since nothing has risen through mid yet.

## Name of the random stream the household's plot cards are drawn from.
const HOUSEHOLD_STREAM: String = "household"
## Cause under which starting Resentment is logged.
const OPENING: String = "household"


## Adds the household's coupons, plot cards, Cadre, Resentment, Denunciation and Famine.
## `cadre` is the definition of the household's Cadre, or null for none.
static func household(
	state: RunState, chosen: HouseholdDef, cadre: ModifierDef, run: RunParams
) -> void:
	state.coupons += chosen.coupons
	var stream: RandomStream = RandomStream.new(
		RandomStreams.derive_seed(state.run_seed, HOUSEHOLD_STREAM)
	)
	plot_cards(state, chosen.plot_cards, chosen.plot_low_rank, chosen.plot_high_rank, stream, run)
	if cadre != null and not state.inventory.cadres.has(cadre.id):
		state.inventory.cadres.append(cadre.id)
		RunCadres.bought(state, cadre, Ranks.INVALID)
	resent(state, chosen.resentment)
	raise(state, RunMeters.DENUNCIATION, chosen.denunciation, run)
	raise(state, RunMeters.FAMINE, chosen.famine, run)


## Adds the stake's starting Famine and Denunciation.
static func stake(state: RunState, stake_def: StakeDef, run: RunParams) -> void:
	raise(state, RunMeters.FAMINE, stake_def.famine, run)
	raise(state, RunMeters.DENUNCIATION, stake_def.denunciation, run)


## Adds `count` new plot cards with ranks from `low` to `high`, random suits, and no
## rank-and-suit pair the plot already holds.
static func plot_cards(
	state: RunState, count: int, low: int, high: int, stream: RandomStream, run: RunParams
) -> void:
	var open: Array[Vector2i] = []
	for rank: int in range(low, high + 1):
		for suit: int in Deck.SUITS:
			if not _in_plot(state, rank, suit):
				open.append(Vector2i(rank, suit))
	for _card: int in count:
		if open.is_empty():
			return
		var drawn: Vector2i = open.pop_at(stream.next_int(0, open.size() - 1))
		var card: CardInstance = CardInstance.new(
			state.take_plot_id(), drawn.x, drawn.y, CardInstance.Origin.PLOT
		)
		if not PlotSwap.store(state, card, run):
			return


## Raises a meter by `amount`, capped at the run's maximum. A start at or past mid does not
## count as a rise through it, so the setback stays unarmed until the meter falls and rises again.
static func raise(state: RunState, meter: String, amount: int, run: RunParams) -> void:
	if amount == 0:
		return
	var bands: MeterBands = RunDefaults.METERS.bands(meter)
	var new_value: int = clampi(RunMeters.value(state, meter) + amount, 0, run.meter_max)
	var armed: bool = new_value < bands.mid
	if meter == RunMeters.FAMINE:
		state.famine = new_value
		state.famine_armed = armed
	else:
		state.denunciation = new_value
		state.denunciation_armed = armed


## Raises Resentment by `amount`; no round log exists yet to record it in.
static func resent(state: RunState, amount: int) -> void:
	var unseen: Array[RunEvent] = []
	Resentment.add(state, amount, OPENING, RunDefaults.RESENTMENT, unseen)


static func _in_plot(state: RunState, rank: int, suit: int) -> bool:
	for card: CardInstance in state.inventory.plot:
		if card.base_rank() == rank and card.suit() == suit:
			return true
	return false
