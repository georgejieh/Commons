class_name RunItemsView
extends RefCounted
## View of the run's Cadres, Campaigns, Reforms, Directives and debuffs: which are held or in
## force, what each needs, and whether a held Campaign can be used. Every list is a copy.
## Built by RunController as controller.items.

var _loop: RunLoop


func _init(loop: RunLoop) -> void:
	_loop = loop


## Returns the Campaigns the player holds, in slot order.
func held_campaigns() -> Array[String]:
	return _loop.state.inventory.consumables.duplicate()


## Returns the Reforms in force, in the order enacted.
func held_reforms() -> Array[String]:
	return _loop.state.reforms.duplicate()


## Returns the modifiers in play: Cadres in slot order, then this Set's debuffs so far.
func active_modifier_ids() -> Array[String]:
	var ids: Array[String] = _loop.state.inventory.cadres.duplicate()
	ids.append_array(active_debuff_ids())
	return ids


## Returns this Set's debuffs so far, in the order they arrived.
func active_debuff_ids() -> Array[String]:
	var state: RunState = _loop.state
	var ids: Array[String] = []
	for round_index: int in range(1, mini(state.round_index + 1, state.debuff_ladder.size())):
		if state.debuff_ladder[round_index] != RunState.NO_DEBUFF:
			ids.append(state.debuff_ladder[round_index])
	return ids


## Returns the Set's debuff ladder: one debuff id per round, round 1 always empty.
func ladder() -> Array[String]:
	return _loop.state.debuff_ladder.duplicate()


## Returns the current Set's boss twist id, or empty outside boss Sets.
func boss() -> String:
	return _loop.state.boss_id


## Returns the held Reforms that change the player's play rules, such as Industrialization.
func table_rule_reforms() -> Array[String]:
	return RunReforms.table_rule_ids(_loop.state)


## Returns the held Cadres a Confiscation left out of this round.
func confiscated_cadres() -> Array[String]:
	return _loop.debuffs.confiscated_ids()


## Returns the id of the debuff Appeal lifted this round, or empty.
func lifted_debuff() -> String:
	return _loop.campaigns.flags.lifted


## True when the Cadre's scoring also applies to the teammate's plays while the player is a
## peasant.
func counts_for_teammate(modifier_id: String) -> bool:
	var definition: ModifierDef = RunDefinitions.modifiers[modifier_id]
	return definition.counts_for_teammate


## True when buying the Cadre requires choosing a rank first.
func needs_rank(cadre_id: String) -> bool:
	return RunDefinitions.modifiers.has(cadre_id) and RunDefinitions.modifiers[cadre_id].needs_rank


## Returns a held Cadre's state line and badge count, both empty when it keeps no state or
## is not held.
func cadre_standing(cadre_id: String) -> CadreStanding:
	var state: RunState = _loop.state
	if not RunDefinitions.modifiers.has(cadre_id) or not state.inventory.cadres.has(cadre_id):
		return CadreStanding.new()
	return CadreStanding.of(RunDefinitions.modifiers[cadre_id], state.cadre_memos.peek(cadre_id))


## Returns the hand types a Directive raises, as Pattern.Type values.
func directive_types(directive_id: String) -> Array[int]:
	return RunDefinitions.directives[directive_id].hand_types.duplicate()


## Returns why the held Campaign in `slot` cannot be used, as a CampaignEffect.Reason, or
## CAMPAIGN_OK. The chosen `card_ids` are checked only when `check_cards` is true.
func campaign_reason(slot: int, card_ids: Array[int] = [], check_cards: bool = false) -> int:
	return _loop.campaign_reason(slot, card_ids.duplicate(), check_cards)


## Returns the fewest and most hand cards a Campaign needs, as x and y.
func campaign_cards(campaign_id: String) -> Vector2i:
	var definition: CampaignDef = RunDefinitions.campaigns[campaign_id]
	return Vector2i(definition.min_cards, definition.max_cards)


## Returns the Campaign's data number `key`, or 0 when it has none.
func campaign_parameter(campaign_id: String, key: String) -> int:
	return RunDefinitions.campaigns[campaign_id].parameters.get(key, 0)


## True when the Campaign is tagged private.
func is_private_campaign(campaign_id: String) -> bool:
	return RunDefinitions.campaigns[campaign_id].tag == ModifierDef.Tag.PRIVATE
