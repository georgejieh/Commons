class_name AppealEffect
extends CampaignEffect
## Appeal: before the first play, disables this round's debuff in the modifier stack for
## the rest of the round. Boss rules are not debuffs, and a deal the debuff already changed
## stays as dealt.


## Refuses when the round has no debuff or it is already disabled.
func check(context: CampaignContext) -> Reason:
	var debuff: ActiveModifier = context.flags.round_debuff
	if debuff == null or not debuff.enabled:
		return Reason.NO_DEBUFF
	return Reason.OK


## Disables the round's debuff and logs it as lifted.
func apply(context: CampaignContext) -> void:
	var debuff: ActiveModifier = context.flags.round_debuff
	context.stack.set_enabled(debuff, false)
	context.flags.lifted = debuff.definition.id
	context.add_event(
		RunEvent.new(
			RunEvent.Type.DEBUFF_LIFTED,
			context.player,
			context.state.round_index,
			0.0,
			debuff.definition.id
		)
	)
