class_name CadreStanding
extends RefCounted
## A held Cadre's state in the run as views show it: a sentence for its rules text and a
## short count for its card. Both are empty for a Cadre that keeps no state.

## The Cadre's state as a sentence for its rules text, or empty when it keeps no state.
var line: String = ""
## Short count shown on the Cadre's card, or empty when it keeps no state.
var count: String = ""


## Returns the standing of a held Cadre, from the state its effect keeps in `memo`.
static func of(definition: ModifierDef, memo: CadreMemo) -> CadreStanding:
	var standing: CadreStanding = CadreStanding.new()
	var effect: ModifierEffect = EffectRegistry.create(definition, RunLoop.PLAYER, memo)
	var raw: Dictionary[String, Variant] = effect.state_values()
	if raw.is_empty():
		return standing
	var values: Dictionary[String, Variant] = definition.text_values()
	values.merge(raw, true)
	var words: Dictionary[String, Variant] = CadreText.words(values)
	standing.line = TranslationServer.translate(definition.state_key).format(words)
	standing.count = _count(raw, words)
	return standing


# Count as shown on the card: text unchanged, a number with a plus sign, a rank as its badge.
static func _count(raw: Dictionary[String, Variant], words: Dictionary[String, Variant]) -> String:
	if raw.has("count"):
		var given: Variant = raw["count"]
		if given is String:
			return given
		var text: String = String.num(given) if given is float else str(given)
		return "+" + text
	if raw.has("rank"):
		return TranslationServer.translate("cadre.rank_badge").format({"rank": words["rank"]})
	return ""
