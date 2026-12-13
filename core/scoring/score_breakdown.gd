class_name ScoreBreakdown
extends RefCounted
## One play's score and, for a real play, the trail of every change to it.

## The play's Grain.
var grain: float = 0.0
## The play's Rate.
var rate: float = 0.0
## The play's Zeal.
var zeal: float = 0.0
## The play's score: Grain, Rate and Zeal multiplied, after any total hook, kept in range.
var total: float = 0.0
## False when a hook waived the Resentment the play's stamped cards add.
var stamps_resented: bool = true
## IDs of the scored Surplus cards, in play order; they pay the player coupons.
var surplus_cards: Array[int] = []
## Every change to the score, in order, for the table to act out. Empty unless the scorer was
## asked to record, which a real play does and a preview does not.
var trail: Array[ScoreStep] = []
