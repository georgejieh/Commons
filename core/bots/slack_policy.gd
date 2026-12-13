class_name SlackPolicy
extends RefCounted
## Play of a bot that is not trying: it passes when following and leads its weakest move.
## It still plays only legal moves.

## Salt that keeps the effort roll independent of the cooperation roll.
const SALT: int = 0x5A1AC


## Returns true when the bot does not try on this decision, from its own salted roll.
static func slacks(view: SeatView, config: BotConfig) -> bool:
	return config.effort < 1.0 and BotPosition.roll_for(view, config, SALT) >= config.effort


## Returns the play of a bot that is not trying. `legal` must not be empty when leading.
static func choose(view: SeatView, legal: Array[Pattern]) -> BotPlay:
	if view.public.current_play != null:
		return BotPlay.new(Pattern.pass_play(), BotRationale.Code.SLACKED)
	var weakest: Pattern = legal[0]
	for move: Pattern in legal:
		if move.key < weakest.key:
			weakest = move
	return BotPlay.new(weakest, BotRationale.Code.SLACKED)
