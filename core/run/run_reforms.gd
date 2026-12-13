class_name RunReforms
extends RefCounted
## Reads the effects of the Reforms the player holds (RunState.reforms): slot counts, Quota
## pay and Famine, envelope size, deck gathering, wild ranks and seat rules. A held ID with no
## definition changes nothing.


## Returns every Reform the state store may sell.
static func all() -> Array[ReformDef]:
	return RunPools.REFORMS.reforms


## Returns how many Cadres the player can hold: the state store's number plus Reform bonuses.
static func cadre_slots(state: RunState) -> int:
	var extra: int = 0
	for effect: ReformEffect in _effects(state):
		extra += effect.extra_cadres()
	return RunPools.STORE.cadre_slots + extra


## Returns how many Campaigns the player can hold.
static func campaign_slots(state: RunState) -> int:
	var extra: int = 0
	for effect: ReformEffect in _effects(state):
		extra += effect.extra_campaigns()
	return RunPools.STORE.campaign_slots + extra


## Returns how many extra items every envelope offers to choose from.
static func extra_envelope_choices(state: RunState) -> int:
	var extra: int = 0
	for effect: ReformEffect in _effects(state):
		extra += effect.extra_envelope_choices()
	return extra


## Returns the extra coupons a met Quota pays on top of its reward.
static func quota_coupons(state: RunState) -> int:
	var extra: int = 0
	for effect: ReformEffect in _effects(state):
		extra += effect.quota_coupons()
	return extra


## Returns the Famine a missed Quota adds: `amount` minus the held Reforms' relief, at least 0.
static func missed_famine(state: RunState, amount: int) -> int:
	var relief: int = 0
	for effect: ReformEffect in _effects(state):
		relief += effect.famine_relief()
	return maxi(amount - relief, 0)


## True when the deck is gathered and cut, not shuffled, between a Quota's rounds.
static func gathers_deck(state: RunState) -> bool:
	for effect: ReformEffect in _effects(state):
		if effect.gathers_deck():
			return true
	return false


## Returns how many ranks are wild in every deal for the player's seat alone.
static func wild_ranks_per_round(state: RunState) -> int:
	var ranks: int = 0
	for effect: ReformEffect in _effects(state):
		ranks += effect.wild_ranks_per_round()
	return ranks


## Returns the seat rules the held Reforms give `holder`, in enactment order, as REFORM
## entries that run only their own hooks for that seat (SeatScope).
static func table_rules(state: RunState, holder: int) -> Array[ActiveModifier]:
	var rules: Array[ActiveModifier] = []
	for reform_id: String in state.reforms:
		var reform: ReformDef = RunDefinitions.reforms.get(reform_id)
		if reform == null or not ReformRegistry.has_effect(reform_id):
			continue
		var effect: ReformEffect = ReformRegistry.create(reform)
		if effect.rule_hooks().is_empty():
			continue
		var rule: ModifierDef = ModifierDef.new()
		rule.id = reform.id
		rule.kind = ModifierDef.Kind.REFORM
		rule.lever = ModifierDef.Lever.RULE
		rule.hooks.assign(effect.rule_hooks())
		rule.parameters = reform.parameters.duplicate()
		rule.name_key = reform.name_key
		rule.text_key = reform.text_key
		var rule_effect: ModifierEffect = effect.table_rule()
		rule_effect.holder_seat = holder
		rules.append(ActiveModifier.new(rule, rule_effect))
	return rules


## Returns the IDs of the held Reforms that give the player's seat a rule, in enactment order.
static func table_rule_ids(state: RunState) -> Array[String]:
	var ids: Array[String] = []
	for rule: ActiveModifier in table_rules(state, Seats.NONE):
		ids.append(rule.definition.id)
	return ids


static func _effects(state: RunState) -> Array[ReformEffect]:
	var effects: Array[ReformEffect] = []
	for reform_id: String in state.reforms:
		var reform: ReformDef = RunDefinitions.reforms.get(reform_id)
		if reform != null and ReformRegistry.has_effect(reform_id):
			effects.append(ReformRegistry.create(reform))
	return effects
