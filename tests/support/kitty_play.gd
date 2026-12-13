class_name KittyPlay
extends RefCounted
## One play read back from a Set's log, for Landlord's Ledger tests: who played what, the
## round's kitty, the PLAY_SCORED event and the Ledger's CADRE_FIRED value after it.

## The Ledger's ID, as carried by its trail steps and CADRE_FIRED events.
const LEDGER: String = "landlords_ledger"

## The round's index in the log, from 0.
var round_number: int = 0
## The round's landlord.
var landlord: int = Seats.NONE
## The kitty's card IDs, from the round's KITTY_TAKEN event.
var kitty: Array[int] = []
## The seat that played.
var seat: int = Seats.NONE
## The cards played, in play order.
var cards: Array[CardInstance] = []
## The play's classified pattern.
var pattern: Pattern = null
## The play's PLAY_SCORED event.
var scored: RunEvent = null
## Value of the Ledger's CADRE_FIRED logged after the play, or -1 if none.
var fired: int = -1


## Returns every play in `events`, in order.
static func read(events: Array[RunEvent]) -> Array[KittyPlay]:
	var plays: Array[KittyPlay] = []
	var round_index: int = -1
	var landlord_now: int = Seats.NONE
	var kitty_now: Array[int] = []
	var last: KittyPlay = null
	for event: RunEvent in events:
		var played: RoundEvent = event.round_event
		if played != null:
			match played.type:
				RoundEvent.Type.ROUND_STARTED:
					round_index += 1
					landlord_now = played.seat
					kitty_now = []
				RoundEvent.Type.KITTY_TAKEN:
					kitty_now = played.card_ids.duplicate()
				RoundEvent.Type.PLAYED:
					last = KittyPlay.new()
					last.round_number = round_index
					last.landlord = landlord_now
					last.kitty = kitty_now.duplicate()
					last.seat = played.seat
					last.cards = played.cards.duplicate()
					last.pattern = played.pattern
					plays.append(last)
			continue
		if last == null:
			continue
		if event.type == RunEvent.Type.PLAY_SCORED and last.scored == null:
			last.scored = event
		elif event.type == RunEvent.Type.CADRE_FIRED and event.text == LEDGER:
			last.fired = event.value
	return plays


## Returns the IDs of the cards the play's trail shows the Ledger doubled.
func doubled() -> Array[int]:
	var found: Array[int] = []
	for step: ScoreStep in scored.steps:
		if step.source_id == LEDGER:
			found.append(step.card_id)
	return found


## Returns the Grain the Ledger's steps added to the play.
func doubled_grain() -> float:
	var added: float = 0.0
	for step: ScoreStep in scored.steps:
		if step.source_id == LEDGER:
			added += step.value
	return added


## Returns the IDs of the play's body cards that came from the kitty, which the Ledger
## doubles when its holder is the landlord who played them.
func kitty_body() -> Array[int]:
	var found: Array[int] = []
	var body: Array[bool] = Scorer.body_flags(cards, pattern)
	for index: int in cards.size():
		if body[index] and kitty.has(cards[index].id()):
			found.append(cards[index].id())
	return found


## Returns the extra Grain those cards score: each card's own Grain with its mark's raise.
func kitty_grain(params: ScoreParams = Scorer.DEFAULT_PARAMS) -> float:
	var added: float = 0.0
	for card: CardInstance in cards:
		if kitty_body().has(card.id()):
			added += Scorer.marked_grain(card, params.card_grain[card.base_rank()], params)
	return added
