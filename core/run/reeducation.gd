class_name Reeducation
extends RefCounted
## What reeducation does to the player: swaps one held Cadre, in its slot, for one they do
## not hold. Nothing changes if they hold none or the pool has nothing left.


## Returns [old ID, new ID], or an empty array when nothing changed.
static func change_cadre(
	inventory: RunInventory, pool: Array[ModifierDef], stream: RandomStream
) -> PackedStringArray:
	if inventory.cadres.is_empty():
		return PackedStringArray()
	var open: Array[String] = []
	for definition: ModifierDef in pool:
		if not inventory.cadres.has(definition.id):
			open.append(definition.id)
	if open.is_empty():
		return PackedStringArray()
	var slot: int = stream.next_int(0, inventory.cadres.size() - 1)
	var replacement: String = open[stream.next_int(0, open.size() - 1)]
	var old: String = inventory.cadres[slot]
	inventory.cadres[slot] = replacement
	return PackedStringArray([old, replacement])
