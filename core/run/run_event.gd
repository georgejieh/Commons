class_name RunEvent
extends RefCounted
## One thing that happened in a run. Round play arrives wrapped as ROUND events.

## The kind of event; each member's comment says what seat, value, amount and text hold.
enum Type {
	SET_STARTED,
	DEBUFF_ADDED,
	DEALT,
	REDEALT,
	BID,
	LANDLORD_CHOSEN,
	SWAPPED,
	ROUND,
	PLAY_SCORED,
	ROUND_SCORED,
	BANKED,
	NEED_DECLARED,
	SHARE_PAID,
	SEAT_KEPT,
	SEAT_LOST,
	METER_CHANGED,
	SET_ENDED,
	## value 1 when a setback starts, 0 when it lifts; text names it.
	SETBACK,
	## A meter reached its death threshold; text names the meter.
	RUN_DIED,
	REEDUCATED,
	## value is the change; text names the cause.
	RESENTMENT,
	## A declared need was checked: value 1 for a lie, 0 for an honest claim.
	AUDITED,
	## A villager's own Denunciation changed; value is the change, amount the count it
	## reached, text the family.
	VILLAGER_DENOUNCED,
	## A family's roster status changed: value is the status, text the family.
	ROSTER_CHANGED,
	## A boss Set began: text is the boss ID.
	BOSS_CHOSEN,
	## The Purge destroyed a Cadre: text is its ID.
	CADRE_PURGED,
	## A declaring seat rolled the audit die: value is the face shown, amount the number
	## of faces that mean an audit. Every roll comes before any AUDITED.
	AUDIT_ROLLED,
	## A met Quota beat its target by a step or more: value is the steps earned.
	OVERFULFILLED,
	## The player used a held Campaign: value is its slot, text its ID.
	CAMPAIGN_USED,
	## Cards in the player's hand took a mark for the run: value is CardInstance.mark_value()
	## of the mark (0 for the player's stamp); text is the card IDs, comma-separated.
	CARDS_MARKED,
	## Cards moved from seat to the seat in value mid-round; text is their IDs.
	CARDS_MOVED,
	## An Anonymous Letter makes seat pass the play it was answering.
	PASS_FORCED,
	## An Anonymous Letter was spent for nothing: seat is the seat it was sent to.
	LETTER_LAPSED,
	## A staked Campaign settled the landlord's bank: value 1 when it multiplied, 0 when it
	## was voided; amount is what is banked.
	STAKE_SETTLED,
	## Appeal lifted this round's debuff: value is the round, text the debuff ID.
	DEBUFF_LIFTED,
	## The player gained coupons outside a Set's reward: value is how many.
	COUPONS_GAINED,
	## A held Cadre fired visibly: value is what it fired for, such as coupons paid or 1 for
	## a count that grew; text is its ID.
	CADRE_FIRED,
	## A debuff moved cards before play: from `seat` to the seat in value; text is their
	## IDs, comma-separated, and `debuff` the ID of the debuff that moved them.
	CARDS_PASSED,
	## Confiscation left a held Cadre out of the round: value is its slot, text its ID.
	CADRE_CONFISCATED,
	## Plot Seized destroyed a plot card for the run: value is its ID, text its rank and
	## suit, joined by a comma.
	PLOT_SEIZED,
	## Grain Tax took from what the player banked: value is the percent, amount what was
	## taken.
	GRAIN_TAXED,
	## Overtime voided the player's bank for a lost round: amount is what was voided.
	BANK_VOIDED,
	## A seated family starved at a Quota's end: seat is where it sat, value its fed count
	## that Quota, text its family ID. It is dead for the rest of the run.
	STARVED,
	## A risen villager was removed from the landlord's seat after the player met its boss
	## Quota: seat is where it sat, text its family ID.
	DEPOSED,
	## A Quota ended without the player holding the landlord's seat, at or past the grace:
	## value is the steps it cost (0 on the last free Quota), amount the Famine it added.
	STOOD_BY,
	## A rank became wild for the player's seat this round, drawn by Mass Line after the
	## deal or by Model Worker: value is the rank, text every wild rank so far,
	## comma-separated in draw order.
	WILD_RANKS,
	## Figures reported from outside the game were accepted: value is the run's count of
	## corrections, text the figures that differed (comma-separated), and `correction` says
	## what each was and what followed. An offence with nothing to correct, such as a failed
	## seal, has an empty correction.
	BOOKS_CORRECTED,
	## The player sold a held Cadre back at a shop: value is the coupons paid, text its ID.
	CADRE_SOLD,
	## The player sold a held Campaign back at a shop: value is the coupons paid, text its ID.
	CAMPAIGN_SOLD,
	## A shop desk marked a deck card for the run: value is CardInstance.mark_value() of the
	## mark (0 for the player's stamp), amount the coupons paid, text the card's ID.
	DECK_CARD_MARKED,
	## A boss twist set the player's cards aside face up before the bid: text is their IDs,
	## comma-separated.
	CARDS_SET_ASIDE,
	## The player's information Cadre showed them the kitty before the bid: text is its
	## cards' IDs, comma-separated.
	KITTY_SEEN,
	## The losing side gave the winners its share of the round: seat is the landlord, value
	## 1 when the landlord won and took rent from the peasants and 0 when the peasants won
	## and seized it from the landlord, amount what moved.
	STAKES_PAID,
	## Every claim on the Commons was caught, so the split paid nobody and the pool was
	## forfeited: value is the pool lost.
	COMMONS_FORFEITED,
	## A villager household's hunger changed at its Quota's close, depending on whether it
	## met its own Quota: seat is where it sits, value the change, amount the hunger it
	## reached, text the family.
	VILLAGER_HUNGER,
}

## The event kind, which decides what the other fields hold.
var type: Type
## The seat that acted, or Seats.NONE for an event no seat caused.
var seat: int
## A whole number whose meaning depends on `type`.
var value: int
## A fractional number whose meaning depends on `type`, such as what was banked.
var amount: float
## A string whose meaning depends on `type`, such as an ID or a list of IDs.
var text: String
## Set only for ROUND events.
var round_event: RoundEvent
## Set only for PLAY_SCORED: the play's Grain. `amount` is Grain, Rate and Zeal
## multiplied, times any total scale a hook set.
var grain: float = 0.0
## Set only for PLAY_SCORED: the play's Rate.
var rate: float = 0.0
## Set only for PLAY_SCORED: the play's Zeal.
var zeal: float = 0.0
## Set only for PLAY_SCORED: every change to the play's score, in order. Never saved.
var steps: Array[ScoreStep] = []
## Set only for BOOKS_CORRECTED.
var correction: BooksCorrection = null
## Set only for CARDS_PASSED: the ID of the debuff that moved the cards.
var debuff: String = ""


func _init(
	event_type: Type,
	acting_seat: int = Seats.NONE,
	event_value: int = 0,
	event_amount: float = 0.0,
	event_text: String = ""
) -> void:
	type = event_type
	seat = acting_seat
	value = event_value
	amount = event_amount
	text = event_text


## The comma-separated whole numbers in `text`, such as card IDs or ranks.
func listed() -> Array[int]:
	var found: Array[int] = []
	for part: String in text.split(",", false):
		found.append(part.to_int())
	return found


## Wraps a round event as a ROUND event for its seat.
static func wrap(event: RoundEvent) -> RunEvent:
	var wrapped: RunEvent = RunEvent.new(Type.ROUND, event.seat)
	wrapped.round_event = event
	return wrapped


## One line for golden logs.
func describe() -> String:
	if round_event != null:
		return "  " + round_event.describe()
	var line: String = "%s seat=%d value=%d" % [Type.keys()[type], seat, value]
	if amount != 0.0:
		line += " amount=%.3f" % amount
	if not text.is_empty():
		line += " " + text
	if not debuff.is_empty():
		line += " debuff=" + debuff
	if correction != null and not correction.is_empty():
		line += " [%s]" % correction.describe()
	return line
