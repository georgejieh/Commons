class_name CountKey
extends RefCounted
## Packs a 15-slot count vector into one integer, 4 bits per rank, for memoization.

## Bits one rank's count takes in a key.
const BITS_PER_RANK: int = 4
## Largest count a rank can hold in a key; a larger one overflows into the next rank.
const MAX_COUNT: int = 15
## Mask for one rank's count in a key.
const RANK_MASK: int = 0xF


## Packs `counts` into one integer, rank 0 in the lowest bits.
static func encode(counts: PackedByteArray) -> int:
	var key: int = 0
	for rank: int in Ranks.COUNT:
		key |= counts[rank] << (rank * BITS_PER_RANK)
	return key


## Returns the counts a key encodes; the inverse of `encode`.
static func decode(key: int) -> PackedByteArray:
	var counts: PackedByteArray = PackedByteArray()
	counts.resize(Ranks.COUNT)
	for rank: int in Ranks.COUNT:
		counts[rank] = (key >> (rank * BITS_PER_RANK)) & RANK_MASK
	return counts
