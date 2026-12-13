class_name ModifierValidator
extends RefCounted
## Validates modifier, Directive, Campaign, Reform and envelope definitions against the hook
## list, effect scripts and string table.


## Returns one message per problem. `string_keys` holds the string table's keys, passed in
## because core does no file reading.
static func validate(
	definition: ModifierDef, string_keys: Dictionary[String, bool]
) -> PackedStringArray:
	var problems: PackedStringArray = []
	for hook: String in definition.hooks:
		if not Hooks.ALL.has(hook):
			problems.append("%s: unknown hook %s" % [definition.id, hook])
	var keys: Array[String] = [definition.name_key, definition.text_key]
	if not definition.step_key.is_empty():
		keys.append(definition.step_key)
	for key: String in keys:
		if not string_keys.has(key):
			problems.append("%s: missing string key %s" % [definition.id, key])
	var is_debuff: bool = definition.kind == ModifierDef.Kind.DEBUFF
	var tier_ok: bool = definition.tier >= 1 and definition.tier <= ModifierDef.MAX_TIER
	if (is_debuff and not tier_ok) or (not is_debuff and definition.tier != 0):
		problems.append("%s: bad tier %d" % [definition.id, definition.tier])
	if not EffectRegistry.has_effect(definition.id):
		problems.append("%s: no effect script" % definition.id)
		return problems

	var effect: ModifierEffect = EffectRegistry.create(definition, Seats.NONE)
	for parameter: String in effect.required_parameters():
		if not definition.parameters.has(parameter):
			problems.append("%s: missing parameter %s" % [definition.id, parameter])
	for parameter: String in effect.rank_parameters():
		if not Ranks.is_valid(definition.parameters.get(parameter, 0)):
			problems.append("%s: bad rank in %s" % [definition.id, parameter])
	var own_methods: Array[String] = []
	var script: Script = effect.get_script()
	for method: Dictionary in script.get_script_method_list():
		own_methods.append(method["name"])
	for hook: String in definition.hooks:
		# The list repeats a method the script overrides, once per class that defines it.
		if Hooks.ALL.has(hook) and own_methods.count(hook) < 2:
			problems.append("%s: does not implement %s" % [definition.id, hook])
	problems.append_array(_cadre_problems(definition, effect, string_keys))
	if definition.counts_for_teammate and not _scores_for_a_side(definition):
		problems.append(
			"%s: counts for a teammate but is no collective scoring Cadre" % definition.id
		)
	return problems


# Only a collective Cadre with a scoring hook may pay on the teammate's plays.
static func _scores_for_a_side(definition: ModifierDef) -> bool:
	var scores: bool = (
		definition.hooks.has(Hooks.PLAY_SCORED) or definition.hooks.has(Hooks.CARD_SCORED)
	)
	return (
		scores
		and definition.kind == ModifierDef.Kind.CADRE
		and definition.tag == ModifierDef.Tag.COLLECTIVE
	)


# A Cadre needs an unlock tier. One that keeps run state needs a state line. One that asks
# for a rank needs a rank in its data, for runs where none was picked.
static func _cadre_problems(
	definition: ModifierDef, effect: ModifierEffect, string_keys: Dictionary[String, bool]
) -> PackedStringArray:
	var problems: PackedStringArray = []
	if definition.kind != ModifierDef.Kind.CADRE:
		return problems
	if definition.unlock_tier < 0 or definition.unlock_tier > RunUnlocks.LAST_TIER:
		problems.append("%s: bad unlock tier %d" % [definition.id, definition.unlock_tier])
	# State is read through the parameters, whose problems the checks above already report.
	for parameter: String in effect.required_parameters():
		if not definition.parameters.has(parameter):
			return problems
	var keeps_state: bool = not effect.state_values().is_empty()
	if keeps_state and not string_keys.has(definition.state_key):
		problems.append("%s: missing state key %s" % [definition.id, definition.state_key])
	if not keeps_state and not definition.state_key.is_empty():
		problems.append("%s: state key without state" % definition.id)
	if definition.needs_rank and not definition.parameters.has(CadreMemo.RANK):
		problems.append("%s: needs a rank but has no rank to fall back on" % definition.id)
	return problems


## Checks a Directive's strings, cost, unlock tier and hand types (all real, none repeated).
static func validate_directive(
	definition: DirectiveDef, string_keys: Dictionary[String, bool]
) -> PackedStringArray:
	var problems: PackedStringArray = _bought(
		definition.id,
		PackedStringArray([definition.name_key, definition.text_key]),
		definition.cost,
		definition.unlock_tier,
		string_keys
	)
	if definition.hand_types.is_empty():
		problems.append("%s: raises no hand type" % definition.id)
	var seen: Dictionary[int, bool] = {}
	for type: int in definition.hand_types:
		if type <= Pattern.Type.PASS or type >= Pattern.Type.size() or seen.has(type):
			problems.append("%s: bad hand type %d" % [definition.id, type])
		seen[type] = true
	return problems


## Checks a Campaign's strings, cost, unlock tier, card count, effect script and parameters.
static func validate_campaign(
	definition: CampaignDef, string_keys: Dictionary[String, bool]
) -> PackedStringArray:
	var problems: PackedStringArray = _bought(
		definition.id,
		PackedStringArray([definition.name_key, definition.text_key, definition.prompt_key]),
		definition.cost,
		definition.unlock_tier,
		string_keys
	)
	var counts_ok: bool = definition.min_cards >= 0 and definition.min_cards <= definition.max_cards
	if not counts_ok or definition.max_cards > Dealer.HAND_SIZE:
		problems.append("%s: bad card count" % definition.id)
	if not CampaignRegistry.has_effect(definition.id):
		problems.append("%s: no effect script" % definition.id)
		return problems
	for parameter: String in CampaignRegistry.create(definition).required_parameters():
		if not definition.parameters.has(parameter):
			problems.append("%s: missing parameter %s" % [definition.id, parameter])
	return problems


## Checks a Reform's strings, cost, unlock tier, effect script and parameters.
static func validate_reform(
	definition: ReformDef, string_keys: Dictionary[String, bool]
) -> PackedStringArray:
	var problems: PackedStringArray = _bought(
		definition.id,
		PackedStringArray([definition.name_key, definition.text_key]),
		definition.cost,
		definition.unlock_tier,
		string_keys
	)
	if not ReformRegistry.has_effect(definition.id):
		problems.append("%s: no effect script" % definition.id)
		return problems
	for parameter: String in ReformRegistry.create(definition).required_parameters():
		if not definition.parameters.has(parameter):
			problems.append("%s: missing parameter %s" % [definition.id, parameter])
	return problems


## Checks an envelope kind's strings, cost, unlock tier, choices and contents (real kinds,
## none repeated, each with a weight above 0).
static func validate_envelope(
	definition: EnvelopeDef, string_keys: Dictionary[String, bool]
) -> PackedStringArray:
	var problems: PackedStringArray = _bought(
		definition.id,
		PackedStringArray([definition.name_key, definition.text_key]),
		definition.cost,
		definition.unlock_tier,
		string_keys
	)
	if definition.choices <= 0:
		problems.append("%s: bad choices %d" % [definition.id, definition.choices])
	if definition.contents.is_empty():
		problems.append("%s: holds nothing" % definition.id)
	if definition.weights.size() != definition.contents.size():
		problems.append("%s: one weight per content needed" % definition.id)
	var seen: Dictionary[int, bool] = {}
	for index: int in definition.contents.size():
		var kind: int = definition.contents[index]
		if kind < 0 or kind >= EnvelopeDef.Content.size() or seen.has(kind):
			problems.append("%s: bad content %d" % [definition.id, kind])
		seen[kind] = true
		if index < definition.weights.size() and definition.weights[index] <= 0:
			problems.append("%s: bad weight for content %d" % [definition.id, kind])
	if definition.wrapping < 0 or definition.wrapping >= EnvelopeDef.Wrapping.size():
		problems.append("%s: bad wrapping %d" % [definition.id, definition.wrapping])
	return problems


# Checks what every purchasable definition needs: string keys, a cost above 0 and a valid
# unlock tier.
static func _bought(
	id: String,
	keys: PackedStringArray,
	cost: int,
	unlock_tier: int,
	string_keys: Dictionary[String, bool]
) -> PackedStringArray:
	var problems: PackedStringArray = []
	for key: String in keys:
		if not string_keys.has(key):
			problems.append("%s: missing string key %s" % [id, key])
	if cost <= 0:
		problems.append("%s: bad cost %d" % [id, cost])
	if unlock_tier < 0 or unlock_tier > RunUnlocks.LAST_TIER:
		problems.append("%s: bad unlock tier %d" % [id, unlock_tier])
	return problems
