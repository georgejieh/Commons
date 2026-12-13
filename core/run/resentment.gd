class_name Resentment
extends RefCounted
## The village's Resentment of the player's private gains. It rises from private
## purchases, private Cadres, stamped cards and grabbing the landlord seat, adds
## Denunciation at each Set's end and sharpens every bot's grudge.

## The cause logged for Resentment from a black-market purchase.
const PRIVATE_PURCHASE: String = "private_purchase"
## The cause logged for Resentment from private Cadres held at a Set's end.
const PRIVATE_CADRE: String = "private_cadre"
## The cause logged for Resentment from a stamped card scored.
const STAMPED_CARD: String = "stamped_card"
## The cause logged for Resentment from grabbing the landlord seat.
const GRAB: String = "grab"
## The cause logged for Resentment from each step a Quota was beaten by.
const OVERFULFILMENT: String = "overfulfilment"
## The cause logged for a private Campaign used.
const CAMPAIGN: String = "campaign"
## The cause logged for a Cadre that adds Resentment, such as Show Trial or Steel Target.
const CADRE: String = "cadre"


## Raises Resentment by `amount`, capped by the params, and logs the change with `cause`.
static func add(
	state: RunState, amount: int, cause: String, params: ResentmentParams, events: Array[RunEvent]
) -> void:
	var before: int = state.resentment
	state.resentment = clampi(before + amount, 0, params.cap)
	if state.resentment != before:
		events.append(
			RunEvent.new(
				RunEvent.Type.RESENTMENT, Seats.NONE, state.resentment - before, 0.0, cause
			)
		)


## Lowers Resentment by `amount`, never below 0, and logs RESENTMENT with a negative value.
## A fall from 0 changes and logs nothing.
static func lower(
	state: RunState, amount: int, cause: String, params: ResentmentParams, events: Array[RunEvent]
) -> void:
	assert(amount >= 0, "A fall is given as a positive amount")
	add(state, -amount, cause, params, events)


## Private Cadres held at a Set's end.
static func private_cadres(cadres: Array[String], pool: Array[ModifierDef]) -> int:
	var count: int = 0
	for definition: ModifierDef in pool:
		if definition.tag == ModifierDef.Tag.PRIVATE and cadres.has(definition.id):
			count += 1
	return count


## Number of scored cards carrying `seat`'s stamp. Kickers do not score, so they do not
## count.
static func stamped(cards: Array[CardInstance], seat: int, pattern: Pattern = null) -> int:
	var count: int = 0
	var body: Array[bool] = []
	if pattern != null:
		body = Scorer.body_flags(cards, pattern)
	for index: int in cards.size():
		if cards[index].owner_stamp() != seat:
			continue
		if pattern == null or body[index]:
			count += 1
	return count


## Denunciation added at a Set's end for this Resentment.
static func denunciation(resentment: int, params: ResentmentParams) -> int:
	return roundi(params.denunciation.sample(float(resentment) / params.cap))


## Grudge every bot holds against the player at this Resentment.
static func grudge(resentment: int, params: ResentmentParams) -> float:
	return params.grudge_at_max * resentment / params.cap
