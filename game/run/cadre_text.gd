class_name CadreText
extends RefCounted
## Turns a modifier's numbers into what its texts print (ADR 0021): a rank as its label,
## a decimal as a decimal. A value is a rank when its name is "rank", starts with
## "rank" or ends with "_rank".

## The values that count things in a rules text: when one is 1, the text's ".one" form is
## shown where the table has it.
const ONE_COUNTS: Array[String] = ["cards", "count"]


## The modifier's rules with its parameters filled in, and any values the run supplies,
## such as the hand type a Slogan names.
static func rules(definition: ModifierDef, extra: Dictionary[String, Variant] = {}) -> String:
	var values: Dictionary[String, Variant] = definition.text_values()
	values.merge(extra, true)
	return TranslationServer.translate(_text_key(definition.text_key, values)).format(words(values))


## The key of a rules text for its values: its ".one" form where the table has one and the
## count it names (ONE_COUNTS) is 1, so one card reads "1 card", else the key itself.
static func _text_key(key: String, values: Dictionary[String, Variant]) -> String:
	var one: String = key + ".one"
	if TranslationServer.translate(one) == one:
		return key
	for count: String in ONE_COUNTS:
		if values.get(count) is int and int(values[count]) == 1:
			return one
	return key


## The values with every rank written as its label and every decimal as text.
static func words(values: Dictionary[String, Variant]) -> Dictionary[String, Variant]:
	var written: Dictionary[String, Variant] = {}
	for key: String in values:
		var value: Variant = values[key]
		if is_rank(key) and value is int and Ranks.is_valid(value):
			written[key] = TranslationServer.translate(Ranks.label_key(value))
		elif value is float:
			written[key] = String.num(value)
		else:
			written[key] = value
	return written


## True when a value's name says it is a rank: "rank", a name starting with it or ending "_rank".
static func is_rank(key: String) -> bool:
	return key.begins_with("rank") or key.ends_with("_rank")
