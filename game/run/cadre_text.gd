class_name CadreText
extends RefCounted
## Formats a modifier's values for its rules text: ranks as labels, decimals as text. A
## value is a rank when its name is "rank", starts with "rank" or ends with "_rank".

## Value names that count things in a rules text; when one is 1, the text's ".one" form is
## used if the table has it.
const ONE_COUNTS: Array[String] = ["cards", "count"]


## Returns the modifier's rules text with its parameters and any `extra` values from the
## run (such as a Slogan's hand type) filled in.
static func rules(definition: ModifierDef, extra: Dictionary[String, Variant] = {}) -> String:
	var values: Dictionary[String, Variant] = definition.text_values()
	values.merge(extra, true)
	return TranslationServer.translate(_text_key(definition.text_key, values)).format(words(values))


# The ".one" form of `key` when the table has one and a count in ONE_COUNTS is 1, else `key`.
static func _text_key(key: String, values: Dictionary[String, Variant]) -> String:
	var one: String = key + ".one"
	if TranslationServer.translate(one) == one:
		return key
	for count: String in ONE_COUNTS:
		if values.get(count) is int and int(values[count]) == 1:
			return one
	return key


## Returns `values` with every rank as its label and every decimal as text.
static func words(values: Dictionary[String, Variant]) -> Dictionary[String, Variant]:
	var converted: Dictionary[String, Variant] = {}
	for key: String in values:
		var value: Variant = values[key]
		if is_rank(key) and value is int and Ranks.is_valid(value):
			converted[key] = TranslationServer.translate(Ranks.label_key(value))
		elif value is float:
			converted[key] = String.num(value)
		else:
			converted[key] = value
	return converted


## True when `key` names a rank: "rank", a name starting with it, or ending in "_rank".
static func is_rank(key: String) -> bool:
	return key.begins_with("rank") or key.ends_with("_rank")
