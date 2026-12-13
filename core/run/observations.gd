class_name Observations
extends RefCounted
## Counts of what the player has seen each family do at the table this run, by Kind.
## It holds only observed actions.

## SHIFTED_CLAIMS counts claims above the fair half made while one of the family's honesty
## shifts was active.
enum Kind { BIDS, CALLS, BOMBS, PASSES, BEAT_TEAMMATE, WENT_OUT, LANDLORD_ROUNDS, SHIFTED_CLAIMS }

## Family ID to counts indexed by Kind.
var counts: Dictionary[String, PackedInt64Array] = {}


## Rebuilds the counts from the run save; a short saved row is padded with zeros.
static func from_dict(data: Dictionary) -> Observations:
	var observations: Observations = Observations.new()
	for family_id: String in data:
		var row: PackedInt64Array = []
		row.resize(Kind.size())
		var saved: Array = data[family_id]
		for index: int in mini(saved.size(), Kind.size()):
			row[index] = int(saved[index])
		observations.counts[family_id] = row
	return observations


## Adds `amount` to a family's count of `kind`, creating its row if needed.
func add(family_id: String, kind: Kind, amount: int = 1) -> void:
	if not counts.has(family_id):
		var row: PackedInt64Array = []
		row.resize(Kind.size())
		counts[family_id] = row
	counts[family_id][kind] += amount


## A family's count of `kind`; 0 for a family never seen.
func count(family_id: String, kind: Kind) -> int:
	if not counts.has(family_id):
		return 0
	return counts[family_id][kind]


## True when the family has any recorded counts.
func has_family(family_id: String) -> bool:
	return counts.has(family_id)


## The counts as arrays in Kind order, for the run save.
func to_dict() -> Dictionary:
	var saved: Dictionary[String, Array] = {}
	for family_id: String in counts:
		saved[family_id] = Array(counts[family_id])
	return saved
