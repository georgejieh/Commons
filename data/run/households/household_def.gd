class_name HouseholdDef
extends Resource
## One household a full run can start as. Picked at run setup, it sets only what the run begins
## with; a stronger start costs Resentment, Denunciation or Famine. `RunOpening` applies it
## before the first checkpoint.

## The ID that pools, saves and the profile history use.
@export var id: String
## Finished runs needed before it can be picked.
@export var unlock_tier: int = 0
## String key of its name.
@export var name_key: String
## String key of its rules line, filled from `text_values()`.
@export var text_key: String
## Coupons added to the run's starting coupons.
@export var coupons: int = 0
## Number of plain cards added to the private plot, each with a rank from `plot_low_rank` to
## `plot_high_rank` and an evenly drawn suit.
@export var plot_cards: int = 0
## Lowest rank of those cards, as a `Ranks` value: 7 is 10.
@export var plot_low_rank: int = 7
## Highest rank of those cards, as a `Ranks` value: 10 is K.
@export var plot_high_rank: int = 10
## ID of a Cadre held from the start, or empty for none.
@export var cadre_id: String = ""
## Resentment the village holds from the first deal.
@export var resentment: int = 0
## Denunciation the village holds from the first deal.
@export var denunciation: int = 0
## Famine the village starts at.
@export var famine: int = 0


## Returns the numbers its rules line prints, with coupons as the full starting amount.
func text_values(base_coupons: int) -> Dictionary[String, Variant]:
	return {
		"coupons": base_coupons + coupons,
		"cards": plot_cards,
		"resentment": resentment,
		"denunciation": denunciation,
		"famine": famine,
	}
