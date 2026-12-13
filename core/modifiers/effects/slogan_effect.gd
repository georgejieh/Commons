class_name SloganEffect
extends ModifierEffect
## Scores the holder's plays of one hand type at a share of their Rate, rounded up, before
## any Rate cap. The run binds the type from the ladder's draw.

## Parameter key bound by the run from the ladder's draw; never set in data.
const TYPE: String = "type"
## Parameter key: share of its Rate a play of the named type keeps, in percent.
const RATE_PERCENT: String = "rate_percent"
## Type value when the run has bound none; no play matches it.
const NO_TYPE: int = -1
## First hand type a slogan may name. Every type from Single to Bomb is allowed, never a
## pass or the Rocket.
const FIRST_TYPE: int = Pattern.Type.SINGLE
## Last hand type a slogan may name: Bomb.
const LAST_TYPE: int = Pattern.Type.BOMB


## Draws the named hand type from `stream`.
static func draw(stream: RandomStream) -> int:
	return stream.next_int(FIRST_TYPE, LAST_TYPE)


## Requires the Rate share; the run binds the type.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([RATE_PERCENT])


## Caps the Rate share of the holder's plays of the named type.
func play_scored(context: PlayContext) -> void:
	var target_type: int = parameters.get(TYPE, NO_TYPE)
	if context.seat != holder_seat or context.pattern.type != target_type:
		return
	context.rate_percent = mini(context.rate_percent, parameters[RATE_PERCENT])
