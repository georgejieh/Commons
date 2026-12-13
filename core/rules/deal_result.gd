class_name DealResult
extends RefCounted
## The three seats' hands and the kitty after a deal.

## Hands by seat. The landlord has not yet taken the kitty into theirs.
var hands: Array[Hand] = []
## The three cards left over, which the landlord takes.
var kitty: Array[CardInstance] = []
## Cards of each rank in the round as dealt, minus any set aside face up. Seats count
## unseen cards against it (see UnseenCards).
var deck_counts: PackedByteArray = PackedByteArray()
## Cards taken out of the round face up before the bid. No hand holds them, and the next
## deal deals them again.
var set_aside: Array[CardInstance] = []
