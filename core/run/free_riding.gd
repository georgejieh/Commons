class_name FreeRiding
extends RefCounted
## Computes a teammate's effort from the player's share of all Commons payments to peasants.


## The player's share of payments, 0 to 1; 0 when nothing has been paid.
static func share(state: RunState) -> float:
	if state.commons_paid <= 0:
		return 0.0
	return float(state.commons_received) / state.commons_paid


## Effort is 1.0 up to the fair share and falls to `cooperation` at the full share.
static func effort(player_share: float, cooperation: float, params: FreeRideParams) -> float:
	var span: float = params.full_share - params.fair_share
	var weight: float = clampf((player_share - params.fair_share) / span, 0.0, 1.0)
	return lerpf(1.0, minf(cooperation, 1.0), weight)
