class_name ReadingText
extends RefCounted
## Converts wild ranks and readings to text: "Sevens are wild", "Bomb of Nines", "Straight, 5
## to 9". Uses the string table's printed glyphs for run ends and singles and plural names for
## sets of one rank. Readings that would read the same are distinguished by their kickers.

## String-table key prefix of a rank's plural name.
const PLURAL_PREFIX: String = "rank.plural."
## String-table key prefix of a rank's printed glyph.
const LABEL_PREFIX: String = "rank."


## String-table key of a hand type: its enum name in lower case, such as "trio_pair".
static func type_key(type: Pattern.Type) -> String:
	return String(Pattern.Type.keys()[type]).to_lower()


## Every hand type a play can have (all except a pass), in enum order.
static func hand_types() -> Array[Pattern.Type]:
	var types: Array[Pattern.Type] = []
	for type: int in Pattern.Type.values():
		if type != Pattern.Type.PASS:
			types.append(type as Pattern.Type)
	return types


## Plural name of `rank`, such as "Sevens".
static func plural(rank: int) -> String:
	var suffix: String = Ranks.label_key(rank).trim_prefix(LABEL_PREFIX)
	return TranslationServer.translate(PLURAL_PREFIX + suffix)


## `rank` as printed on a card, such as "7" or "Q".
static func glyph(rank: int) -> String:
	return TranslationServer.translate(Ranks.label_key(rank))


## Text such as "Sevens are wild" or "Sevens and Queens are wild", in draw order; empty if
## there are none.
static func wild_line(ranks: Array[int]) -> String:
	if ranks.is_empty():
		return ""
	if ranks.size() == 1:
		return TranslationServer.translate("wild.one").format({"rank": plural(ranks[0])})
	var values: Dictionary = {"first": plural(ranks[0]), "second": plural(ranks[1])}
	return TranslationServer.translate("wild.two").format(values)


## One reading as text.
static func describe(reading: Pattern) -> String:
	var high: int = reading.main_rank + maxi(reading.chain_length, 1) - 1
	var values: Dictionary = {
		"rank": glyph(reading.main_rank) if reading.type != Pattern.Type.ROCKET else "",
		"ranks": plural(reading.main_rank) if reading.main_rank <= Ranks.TWO else "",
		"low": glyph(reading.main_rank) if reading.main_rank >= 0 else "",
		"high": glyph(high) if high >= 0 and high < Ranks.COUNT else "",
		"count": reading.card_count,
	}
	var key: String = "reading." + ReadingText.type_key(reading.type)
	if reading.type == Pattern.Type.BOMB and reading.card_count > Pattern.MIN_BOMB_WIDTH:
		key = "reading.bomb_big"
	return TranslationServer.translate(key).format(values)


## Every reading as text, in the given order; readings with identical text include their
## kickers.
static func describe_all(readings: Array[Pattern]) -> PackedStringArray:
	var plain: PackedStringArray = []
	for reading: Pattern in readings:
		plain.append(describe(reading))
	var lines: PackedStringArray = []
	for index: int in plain.size():
		var is_shared: bool = plain.count(plain[index]) > 1
		lines.append(_with_kickers(readings[index]) if is_shared else plain[index])
	return lines


static func _with_kickers(reading: Pattern) -> String:
	var kickers: PackedStringArray = []
	for rank: int in reading.kicker_ranks:
		kickers.append(glyph(rank))
	var values: Dictionary = {"reading": describe(reading), "kickers": " ".join(kickers)}
	return TranslationServer.translate("reading.kickers").format(values)
