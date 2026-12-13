class_name ModelWorkerEffect
extends CampaignEffect
## Model Worker: before the first play, one rank from 3 to 2 becomes wild for the player's
## seat only, this round, in addition to any already wild. Unusable when two ranks are
## wild. The rank is drawn from the deal stream and takes effect immediately.


## Refuses when two ranks are already wild.
func check(context: CampaignContext) -> Reason:
	return Reason.OK if RunWild.has_room(context.state) else Reason.WILD_FULL


## Draws a wild rank, logs it and makes it wild for the player's seat.
func apply(context: CampaignContext) -> void:
	var rank: int = RunWild.add(context.state, context.state.streams.stream(RandomStreams.DEAL))
	context.add_event(RunWild.event(context.state, rank))
	context.table.set_wild_ranks(context.state.wild_ranks, context.player)
	context.table.refresh()
