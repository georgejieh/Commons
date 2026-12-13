class_name VillageMemory
extends RefCounted
## What each family remembers of the player across runs: counts of being fed, bombed, denounced
## and betrayed, built from Set summaries. Counts fade by a data rate at each new run.

## Counts by family ID, each indexed by SetSummary.Kind.
var counts: Dictionary[String, PackedFloat64Array] = {}


## Rebuilds the memory from its save data; each float is read from its exact text.
static func from_dict(data: Dictionary) -> VillageMemory:
	var memory: VillageMemory = VillageMemory.new()
	for family_id: String in data:
		var row: PackedFloat64Array = []
		for value: Variant in data[family_id]:
			row.append(RunState.float_from_text(str(value)))
		memory.counts[family_id] = row
	return memory


## Returns the memory as save data, with each count as exact text.
func to_dict() -> Dictionary:
	var saved: Dictionary[String, Array] = {}
	for family_id: String in counts:
		var row: Array[String] = []
		for value: float in counts[family_id]:
			row.append(RunState.float_text(value))
		saved[family_id] = row
	return saved


## Adds the counts from one Set's summary.
func record(summary: SetSummary) -> void:
	for family_id: String in summary.counts:
		if not counts.has(family_id):
			var row: PackedFloat64Array = []
			row.resize(SetSummary.Kind.size())
			counts[family_id] = row
		for kind: int in SetSummary.Kind.size():
			counts[family_id][kind] += summary.counts[family_id][kind]


## Returns a family's count of `kind`, or 0 for a family with no history.
func count(family_id: String, kind: SetSummary.Kind) -> float:
	if not counts.has(family_id):
		return 0.0
	return counts[family_id][kind]


## Returns a copy for a new run with every count scaled by the share kept per run.
func carried(params: MemoryParams) -> VillageMemory:
	var next: VillageMemory = VillageMemory.new()
	for family_id: String in counts:
		var row: PackedFloat64Array = counts[family_id].duplicate()
		for kind: int in row.size():
			row[kind] *= params.kept_per_run
		next.counts[family_id] = row
	return next


## Returns the family's grudge score: each count times its kind's weight.
func grudge(family_id: String, params: MemoryParams) -> float:
	var score: float = 0.0
	for kind: int in SetSummary.Kind.size():
		score += count(family_id, kind as SetSummary.Kind) * params.weight(kind)
	return score


## Returns how strongly the family holds a grudge against the player at the table, 0 to 1.
func pull(family_id: String, params: MemoryParams) -> float:
	return clampf(grudge(family_id, params) / params.full_grudge, 0.0, 1.0)


## Returns how warmly the family regards the player, 0 to 1: its negative grudge over the full
## grudge, the mirror of pull().
func warmth(family_id: String, params: MemoryParams) -> float:
	return clampf(-grudge(family_id, params) / params.full_grudge, 0.0, 1.0)
