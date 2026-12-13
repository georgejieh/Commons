class_name DemoParams
extends Resource
## The demo's run: one Year, with two villagers at the table.

## The demo's Years, targets and rewards.
@export var sets: SetParams
## Bot strength per seat; the player's entry is unused.
@export var tiers: Array[BotConfig.Tier] = [
	BotConfig.Tier.MEDIUM, BotConfig.Tier.MEDIUM, BotConfig.Tier.HARD
]
## Display name keys per seat.
@export var name_keys: Array[String] = ["seat.you", "villager.wang", "villager.zhao"]
## Portrait per seat; the player's entry is unused.
@export var portraits: Array[Texture2D] = []
## Face area of each portrait, from the top of the hair to the chin and from ear to ear, as
## fractions of the image. Portrait crops are centred on it so a face is never cut off.
@export var portrait_faces: Array[Rect2] = []
## Most need a declaration may claim.
@export var need_cap: int = 40
## Coupons at the start, so the first store visit has something to buy.
@export var starting_coupons: int = 4
