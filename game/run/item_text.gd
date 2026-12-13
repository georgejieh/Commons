class_name ItemText
extends RefCounted
## Rules text of each kind of shop item with its numbers filled in from data, for pages that
## show items outside a run's counters, such as the collection.


## Returns a Cadre's rules, with a note when it counts for the teammate.
static func cadre(definition: ModifierDef) -> String:
	var text: String = CadreText.rules(definition)
	if definition.counts_for_teammate:
		text += " " + TranslationServer.translate("modifier.counts_for_teammate")
	return text


## Returns a Campaign's rules with its numbers filled in.
static func campaign(definition: CampaignDef) -> String:
	return TranslationServer.translate(definition.text_key).format(definition.text_values())


## Returns a Directive's rules.
static func directive(definition: DirectiveDef) -> String:
	return TranslationServer.translate(definition.text_key)


## Returns a Reform's rules, including the new slot limits it gives.
static func reform(definition: ReformDef) -> String:
	var values: Dictionary[String, Variant] = definition.text_values()
	var limits: ShopParams = RunPools.STORE
	values["cadre_limit"] = limits.cadre_slots + definition.parameters.get("cadres", 0)
	values["campaign_limit"] = limits.campaign_slots + definition.parameters.get("campaigns", 0)
	return TranslationServer.translate(definition.text_key).format(values)


## Returns an envelope's rules for `choices` items.
static func envelope(definition: EnvelopeDef, choices: int) -> String:
	return TranslationServer.translate(definition.text_key).format({"choices": choices})
