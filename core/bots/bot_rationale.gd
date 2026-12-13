class_name BotRationale
extends RefCounted
## Codes recording why a bot made a play; the text for them lives in tools.

## Which rule picked a play. SEARCHED is a play taken from a ranking over the policy's,
## SLACKED a bot not trying, NONE a play with no recorded rule.
enum Code {
	NONE,
	PASS_NOTHING_BEATS,
	BEST_SCORE,
	GO_OUT,
	FORCED_WIN,
	FEED_TEAMMATE,
	WEAKEST_GROUP,
	PASS_TEAMMATE,
	BLOCK_OPPONENT,
	BLOCK_FOR_TEAMMATE,
	BLOCK_LANDLORD,
	GREEDY,
	SEARCHED,
	SLACKED,
}
