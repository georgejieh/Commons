class_name CardName
extends RefCounted
## Names a card in text: "9 of Spades", or a joker by its rank alone.

## String keys of the suit names, in suit order: spade, heart, club, diamond.
const SUIT_KEYS: Array[String] = ["suit.spades", "suit.hearts", "suit.clubs", "suit.diamonds"]


## Returns the name of `card` by its printed rank.
static func of(card: CardInstance) -> String:
	return of_rank(card.base_rank(), card.suit())


## Returns the name of the card with `rank` and `suit`.
static func of_rank(rank: int, suit: int) -> String:
	var rank_name: String = TranslationServer.translate(Ranks.label_key(rank))
	if rank >= Ranks.SMALL_JOKER:
		return rank_name
	var suit_name: String = TranslationServer.translate(SUIT_KEYS[suit])
	return TranslationServer.translate("card.name").format({"rank": rank_name, "suit": suit_name})
