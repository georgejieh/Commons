class_name FlickerDef
extends Resource
## A brief flicker on the board, such as a portrait blinking or an extra chair appearing. It
## fires only while its layer is above `min_weight`, then waits a cooldown. The no-flash setting
## disables every flicker.

## What flickers.
enum Kind {
	## A villager's portrait blinks.
	PORTRAIT_BLINK,
	## An extra chair flashes at the table.
	EXTRA_CHAIR,
}

## What flickers.
@export var kind: Kind = Kind.PORTRAIT_BLINK
## Index in `HorrorConfig.layers` of the layer that gates it.
@export var layer: int = 0
## Layer weight (0 to 1) the flicker needs to exceed to fire.
@export var min_weight: float = 0.5
## Seconds between flickers: a random value from x to y.
@export var cooldown: Vector2 = Vector2(20.0, 40.0)
## Seconds the flicker lasts.
@export var duration: float = 0.12
