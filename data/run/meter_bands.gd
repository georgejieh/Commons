class_name MeterBands
extends Resource
## One meter's thresholds. A value at or above a threshold is in that band. The setback fires on
## the way up through `mid` and re-arms only once the meter falls below `mid - rearm_margin`,
## so a meter hovering at `mid` triggers it once.

## Where a meter's value sits against its thresholds, from CALM (below `low`) to DEATH.
enum Band { CALM, LOW, MID, HIGH, DEATH }

## Value at which a meter enters the low band.
@export var low: int = 25
## Value at which a meter enters the mid band, where its setback fires.
@export var mid: int = 50
## Value at which a meter enters the high band.
@export var high: int = 75
## Value at which the run ends.
@export var death: int = 100
## How far below `mid` a meter must fall before its setback can fire again.
@export var rearm_margin: int = 5


## Returns the band a meter value sits in.
func band(value: int) -> Band:
	if value >= death:
		return Band.DEATH
	if value >= high:
		return Band.HIGH
	if value >= mid:
		return Band.MID
	if value >= low:
		return Band.LOW
	return Band.CALM


## Returns the lowest value in `of_band`, or 0 for CALM.
func least(of_band: Band) -> int:
	match of_band:
		Band.LOW:
			return low
		Band.MID:
			return mid
		Band.HIGH:
			return high
		Band.DEATH:
			return death
	return 0


## Returns the thresholds a meter rises past into a worse band: low, mid and high.
func marks() -> Array[int]:
	return [low, mid, high]


## Returns true when a meter at `value` has fallen far enough below `mid` to fire its setback
## again.
func rearms_at(value: int) -> bool:
	return value < mid - rearm_margin
