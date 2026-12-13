class_name IntelText
extends RefCounted
## Text for a seat from the information Cadres: the Informant lists the hand types an
## opponent holds, and Peek lists the cards of the player closest to going out.

## Hand types in listing order, strongest first.
const ORDER: Array[int] = [
	Pattern.Type.ROCKET,
	Pattern.Type.BOMB,
	Pattern.Type.FOUR_TWO_PAIRS,
	Pattern.Type.FOUR_TWO_SINGLES,
	Pattern.Type.AIRPLANE_PAIRS,
	Pattern.Type.AIRPLANE_SINGLES,
	Pattern.Type.AIRPLANE,
	Pattern.Type.PAIR_CHAIN,
	Pattern.Type.STRAIGHT,
	Pattern.Type.TRIO_PAIR,
	Pattern.Type.TRIO_SINGLE,
	Pattern.Type.TRIO,
	Pattern.Type.PAIR,
	Pattern.Type.SINGLE,
]


## Text shown for `seat`: its hand types and, for the villager closest to going out, its
## cards. Empty if `info` is null or has nothing for the seat.
static func for_seat(info: InfoView, seat: int) -> String:
	if info == null:
		return ""
	var lines: PackedStringArray = []
	if info.opponent_types.has(seat):
		var held: String = types_text(info.opponent_types[seat])
		if not held.is_empty():
			lines.append(TranslationServer.translate("intel.types").format({"list": held}))
	if info.closest_seat == seat and not info.closest_counts.is_empty():
		var cards: String = cards_text(info.closest_counts)
		lines.append(TranslationServer.translate("intel.cards").format({"list": cards}))
	return "\n".join(lines)


## Hand type counts as "2 Pair, 1 Straight", omitting types not held.
static func types_text(types: PackedInt32Array) -> String:
	var parts: PackedStringArray = []
	for type: int in ORDER:
		if type < types.size() and types[type] > 0:
			parts.append("%d %s" % [types[type], DirectiveSheet.type_name(type)])
	return ", ".join(parts)


## Card glyphs by rank, lowest first, such as "3 3 7 K 2".
static func cards_text(counts: PackedByteArray) -> String:
	var glyphs: PackedStringArray = []
	for rank: int in counts.size():
		for _copy: int in counts[rank]:
			glyphs.append(TranslationServer.translate(CardView.RANK_KEYS[rank]))
	return " ".join(glyphs)
