class_name MeterTable
extends Resource
## Every way the run's two meters move, and where their bands and setbacks sit, and a
## villager family's own hunger and Denunciation with their bands (ADR 0048).

## The Famine meter's bands.
@export var famine: MeterBands
## The Denunciation meter's bands.
@export var denunciation: MeterBands
## Every way a meter moves, each by its ID.
@export var sources: Array[MeterSource] = []
## Store slots lost while rationing is in force.
@export var rationing_shop_cut: int = 1
## A villager family's own Denunciation at which the brigade watches it (ADR 0048).
@export var villager_watched: int = 25
## A villager family's own Denunciation at which it is marked for reeducation at the
## Quota's close.
@export var villager_marked: int = 50
## A villager family's hunger at which it is hungry.
@export var villager_hungry: int = 40
## A villager family's hunger at which it is starving.
@export var villager_starving: int = 70
## A villager household's own Quota, in percent of the curve's target for the Set before
## any norm, file, report or boss raises it, for the rounds the Quota ran (ADR 0048).
@export var villager_quota_percent: int = 50


## The way a meter moves with this ID, or null.
func source(id: String) -> MeterSource:
	for row: MeterSource in sources:
		if row.id == id:
			return row
	return null


## The bands of the named meter: the Famine meter's, else the Denunciation meter's.
func bands(meter: String) -> MeterBands:
	return famine if meter == RunMeters.FAMINE else denunciation
