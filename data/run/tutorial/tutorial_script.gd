class_name TutorialScript
extends Resource
## The whole authored tutorial: its seed, its one Quota, both deals and what the villagers do
## in them, what the two counters hold, the scripted Denunciation, and the ordered steps.

## Seed of the run's random streams.
@export var seed_value: int = 0
## The Quota: two rounds and a target the authored plays fall short of. The target is a real,
## readable figure (the plays score under half of it).
@export var sets: SetParams
## Coupons the player starts with.
@export var starting_coupons: int = 10
## A ladder with no budget, so no round draws a debuff.
@export var ladder: LadderParams
## The state store's numbers.
@export var store: ShopParams
## ID of the one Cadre the state store holds.
@export var store_cadre: String = ""
## The black market's numbers: no Cadres, nothing drawn.
@export var market: ShopParams
## The one plot card on the black market's stall.
@export var plot_cards: CardStallParams
## Each round's authored deal and what the villagers do in it.
@export var rounds: Array[TutorialRound] = []
## Denunciation that buying the plot card adds, through its own meter table row.
@export var denunciation: int = 10
## The ordered steps.
@export var steps: Array[TutorialStep] = []
