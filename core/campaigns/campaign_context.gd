class_name CampaignContext
extends RefCounted
## What one use of a Campaign reads and changes: the run, the round (if any), the round's
## Campaign flags, the chosen cards and the event log.

## When in the run a Campaign is checked.
enum Moment { ELSEWHERE, OPENING, TURN, SHOP }

## Source ID of the meter row a Campaign's Famine moves through.
const FAMINE_SOURCE: String = "campaign_famine"
## Source ID of the meter row a Campaign's Denunciation moves through.
const DENUNCIATION_SOURCE: String = "campaign_denunciation"

## The Campaign being used.
var definition: CampaignDef
## The run state a Campaign changes when it applies.
var state: RunState
## Null in a shop.
var round_state: RoundState = null
## The round's seat rules, for Campaigns that change wild ranks or read rank order.
var table: SeatRules
## The Set's modifier stack; a Campaign may disable an entry in it.
var stack: ModifierStack
## The meter table Famine and Denunciation changes go through.
var meters: MeterTable
## The run's parameters, used when a meter moves.
var params: RunParams
## Per-round Campaign state that effects set and read.
var flags: CampaignRound
## The Set's event log; every Campaign event is added here.
var set_log: SetLog
## Current moment: between rounds, at the opening, on a turn or in a shop.
var moment: Moment = Moment.ELSEWHERE
## True before the round's first play.
var opening: bool = false
## IDs of the cards the player chose for this use; empty for a Campaign that takes none.
var card_ids: Array[int] = []
## The player's seat.
var player: int = 0
## The current Quota's target; 0 when none was given.
var target: float = 0.0


## Returns copies of the player's cards, or an empty array outside a round.
func hand() -> Array[CardInstance]:
	if round_state == null:
		return []
	return round_state.view_for(player).own_cards


## Returns the rules and rank order `seat` plays under, for a bot's choice.
func seat_table(seat: int) -> BotTable:
	table.refresh()
	return BotTable.of_seat(table, seat)


## Adds `event` to the Set's log.
func add_event(event: RunEvent) -> void:
	set_log.add(event)


## Raises Resentment by `amount`; 0 does nothing.
func resent(amount: int) -> void:
	if amount != 0:
		Resentment.add(state, amount, Resentment.CAMPAIGN, RunDefaults.RESENTMENT, set_log.events())


## Lowers Resentment by `amount`; 0 does nothing.
func relent(amount: int) -> void:
	if amount != 0:
		Resentment.lower(
			state, amount, Resentment.CAMPAIGN, RunDefaults.RESENTMENT, set_log.events()
		)


## Moves a meter through the row `source_id`: a rise for a positive `amount`, a fall for a
## negative one.
func move_meter(source_id: String, amount: int) -> void:
	var logged_events: Array[RunEvent] = set_log.events()
	if amount < 0:
		RunMeters.lower(state, source_id, -amount, meters, stack, params, player, logged_events)
	elif amount > 0:
		RunMeters.apply_amount(
			state, source_id, amount, meters, stack, params, player, logged_events
		)


## Swaps the player's `given` cards for `seat`'s `taken` cards and logs both directions.
func trade(seat: int, given: Array[int], taken: Array[int]) -> void:
	var reason: RoundState.Reason = round_state.trade(player, given, seat, taken)
	assert(reason == RoundState.Reason.OK, "A checked trade was refused")
	add_event(RunEvent.new(RunEvent.Type.CARDS_MOVED, player, seat, 0.0, _joined(given)))
	add_event(RunEvent.new(RunEvent.Type.CARDS_MOVED, seat, player, 0.0, _joined(taken)))


## Marks each chosen card for the rest of the run with `enhancement_id`, or with the
## player's stamp when it is CardInstance.NO_ID.
func mark_chosen(enhancement_id: String) -> void:
	var stamping: bool = enhancement_id == CardInstance.NO_ID
	var mark: Callable = _stamp if stamping else _enhance.bind(enhancement_id)
	for card_id: int in card_ids:
		round_state.mark(player, card_id, mark)
	var value: int = CardInstance.mark_value(enhancement_id)
	add_event(RunEvent.new(RunEvent.Type.CARDS_MARKED, player, value, 0.0, _joined(card_ids)))


func _stamp(card: CardInstance) -> void:
	CardMarks.stamp(state, card, player)


func _enhance(card: CardInstance, enhancement_id: String) -> void:
	CardMarks.enhance(state, card, enhancement_id)


static func _joined(ids: Array[int]) -> String:
	var parts: PackedStringArray = []
	for card_id: int in ids:
		parts.append(str(card_id))
	return ",".join(parts)
