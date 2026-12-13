class_name PlayComparator
extends RefCounted
## Decides whether one play beats another by its reading. Tiers settle mixed matchups;
## within a tier the comparison key does. Bombs order by size, then kind (pure-wild above
## natural above soft), then rank. The rocket beats every bomb, except that the rules may
## put the pure-wild bomb above the rocket.

## Tiers of play, low to high. A play beats one of a lower tier whatever its shape.
enum Tier { PLAIN, BOMB, TOP, ABOVE_TOP }
## Bomb kinds, low to high.
enum BombKind { SOFT, NATURAL, PURE_WILD }

## Number of cards of one wild rank in a pure-wild bomb.
const PURE_WILD_CARDS: int = 4


## Returns true when `play` beats `current` under the rules. Anything beats a pass, so a
## lead is free; a pass beats nothing.
static func beats(play: Pattern, current: Pattern, rules: RuleSet) -> bool:
	if play.type == Pattern.Type.PASS:
		return false
	if current.type == Pattern.Type.PASS:
		return true
	var play_tier: Tier = tier(play, rules)
	var current_tier: Tier = tier(current, rules)
	if play_tier != current_tier:
		return play_tier > current_tier
	if play_tier == Tier.PLAIN and play.shape() != current.shape():
		return false
	if play.type == Pattern.Type.ROCKET:
		return false
	if play.type == Pattern.Type.BOMB and play.card_count == current.card_count:
		var play_kind: BombKind = bomb_kind(play)
		var current_kind: BombKind = bomb_kind(current)
		if play_kind != current_kind:
			return play_kind > current_kind
	return play.key > current.key


## Returns the bomb's kind: soft with any stand-in, pure-wild for exactly four cards of a
## wild rank, natural otherwise. Whether the rank is wild depends on the playing seat
## (Pattern.main_wild).
static func bomb_kind(bomb: Pattern) -> BombKind:
	if bomb.stand_ins() > 0:
		return BombKind.SOFT
	if bomb.card_count == PURE_WILD_CARDS and bomb.main_wild:
		return BombKind.PURE_WILD
	return BombKind.NATURAL


## Returns the tier of `pattern`. The rocket and a pure-wild bomb above it are the top
## tiers, in the order the rules set.
static func tier(pattern: Pattern, rules: RuleSet) -> Tier:
	if pattern.type == Pattern.Type.ROCKET:
		return Tier.ABOVE_TOP if rules.rocket_above_wild_bomb() else Tier.TOP
	if pattern.type != Pattern.Type.BOMB:
		return Tier.PLAIN
	if not rules.rocket_above_wild_bomb() and bomb_kind(pattern) == BombKind.PURE_WILD:
		return Tier.ABOVE_TOP
	return Tier.BOMB
