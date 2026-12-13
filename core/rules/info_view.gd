class_name InfoView
extends RefCounted
## Extra information the player's view gains from upgrades. Only fields for flags that are
## on are filled; with none on, the view has no InfoView.

## Flag: each opponent's remaining hand by hand type. Flags combine as bits in a
## definition's info parameter.
const OPPONENT_TYPES: int = 1
## Flag: the other seat with the fewest cards, and its cards by rank.
const CLOSEST_HAND: int = 2
## Flag: the kitty while the landlord seat is bid for.
const KITTY: int = 4

## The flags that are on, combined as bits.
var flags: int = 0
## For OPPONENT_TYPES: each opponent's remaining hand, as counts per Pattern.Type.
var opponent_types: Dictionary[int, PackedInt32Array] = {}
## For CLOSEST_HAND: the other seat with the fewest cards.
var closest_seat: int = Seats.NONE
## For CLOSEST_HAND: that seat's cards, counted by rank.
var closest_counts: PackedByteArray = PackedByteArray()
## For KITTY: copies of the kitty's cards, as the deal left them.
var kitty: Array[CardInstance] = []
