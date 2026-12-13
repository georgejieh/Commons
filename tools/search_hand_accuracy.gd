class_name SearchHandAccuracy
extends RefCounted
## Measures how close the hands a ranking deals to the other seats are to the hands they
## hold. The distance of a dealt hand from the true one is the sum over ranks of the
## difference in count, over twice the hand size: 0 for the true hand, 1 for one that shares
## no card. Means are kept by the searching seat's side, the other seat's relation to it, the
## cards played so far and whether the deals were drawn by inference.

## Cards played so far that each band of the game spans; the last band is open.
const BAND_CARDS: int = 10
## Bands of the game.
const BANDS: int = 4
## Index of the uniform deals in the tallies.
const UNIFORM: int = 0
## Index of the deals drawn by inference in the tallies.
const INFERRED: int = 1
## Names of the searching seat's side, by index.
const SIDES: PackedStringArray = ["landlord", "peasant"]
## Names of the other seat's relation to the searching seat, by index.
const RELATIONS: PackedStringArray = ["partner", "opponent"]
## Names of the ways of dealing, by index.
const DEALINGS: PackedStringArray = ["uniform", "inferred"]
## Index of the searching seat's partner in RELATIONS.
const PARTNER: int = 0
## Index of an opponent in RELATIONS.
const OPPONENT: int = 1
## Header of the rows `lines` writes.
const CSV_HEAD: String = "dealing,side,other,cards_played,decisions,distance"

## Decisions measured with deals drawn by inference.
var inferred_decisions: int = 0
## Sum over those decisions of the share of their deals that are distinct.
var distinct_share_sum: float = 0.0

# Sum of distances and count of seat measurements, by `_slot`.
var _sums: PackedFloat64Array = PackedFloat64Array()
var _counts: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_sums.resize(DEALINGS.size() * SIDES.size() * RELATIONS.size() * BANDS)
	_counts.resize(_sums.size())


## Adds one decision: the seat at `view` was dealt `worlds` (three hands of per-rank counts
## per deal, in seat order), drawn by inference when `inferred`, where the seats hold `truth`.
func add(
	view: SeatView, truth: Array[PackedByteArray], worlds: PackedByteArray, inferred: bool
) -> void:
	var world_size: int = Seats.COUNT * Ranks.COUNT
	@warning_ignore("integer_division")
	var count: int = worlds.size() / world_size
	if count == 0:
		return
	var public: PublicView = view.public
	var side: int = 0 if view.seat == public.landlord else 1
	@warning_ignore("integer_division")
	var band: int = mini(_cards_played(public) / BAND_CARDS, BANDS - 1)
	for other: int in Seats.COUNT:
		if other == view.seat or public.remaining[other] == 0:
			continue
		var is_partner: bool = view.seat != public.landlord and other != public.landlord
		var total: float = 0.0
		for world: int in count:
			var offset: int = world * world_size + other * Ranks.COUNT
			var differ: int = 0
			for rank: int in Ranks.COUNT:
				differ += absi(worlds[offset + rank] - truth[other][rank])
			total += differ / (2.0 * public.remaining[other])
		var slot: int = _slot(
			INFERRED if inferred else UNIFORM, side, PARTNER if is_partner else OPPONENT, band
		)
		_sums[slot] += total / count
		_counts[slot] += 1
	if inferred:
		inferred_decisions += 1
		distinct_share_sum += _distinct(worlds, count) / float(count)


## Returns the mean distance over every band and side for `dealing` (UNIFORM or INFERRED)
## and `relation` (PARTNER or OPPONENT), or -1 when nothing was measured.
func mean(dealing: int, relation: int) -> float:
	var total: float = 0.0
	var measured: int = 0
	for side: int in SIDES.size():
		for band: int in BANDS:
			var slot: int = _slot(dealing, side, relation, band)
			total += _sums[slot]
			measured += _counts[slot]
	return total / measured if measured > 0 else -1.0


## Returns the mean share of distinct deals among those drawn by inference, or -1 for none.
func distinct_share() -> float:
	return distinct_share_sum / inferred_decisions if inferred_decisions > 0 else -1.0


## Returns a CSV header and one row per dealing, side, relation and band measured.
func lines() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray([CSV_HEAD])
	for dealing: int in DEALINGS.size():
		for side: int in SIDES.size():
			for relation: int in RELATIONS.size():
				for band: int in BANDS:
					var slot: int = _slot(dealing, side, relation, band)
					if _counts[slot] == 0:
						continue
					var cells: PackedStringArray = [
						DEALINGS[dealing],
						SIDES[side],
						RELATIONS[relation],
						_band_name(band),
						str(_counts[slot]),
						"%.4f" % (_sums[slot] / _counts[slot]),
					]
					found.append(",".join(cells))
	return found


static func _band_name(band: int) -> String:
	if band == BANDS - 1:
		return "%d+" % (band * BAND_CARDS)
	return "%d-%d" % [band * BAND_CARDS, (band + 1) * BAND_CARDS - 1]


static func _cards_played(public: PublicView) -> int:
	var played: int = 0
	for play: PublicPlay in public.history:
		played += play.pattern.card_count
	return played


static func _distinct(worlds: PackedByteArray, count: int) -> int:
	var world_size: int = Seats.COUNT * Ranks.COUNT
	var seen: Dictionary[String, bool] = {}
	for world: int in count:
		seen[worlds.slice(world * world_size, (world + 1) * world_size).hex_encode()] = true
	return seen.size()


func _slot(dealing: int, side: int, relation: int, band: int) -> int:
	return ((dealing * SIDES.size() + side) * RELATIONS.size() + relation) * BANDS + band
