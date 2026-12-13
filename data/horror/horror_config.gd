class_name HorrorConfig
extends Resource
## Every dread layer and flicker, the weight easing speed, and each key asset's art by
## corruption stage.

## Every dread layer.
@export var layers: Array[HorrorLayer] = []
## Each key asset's art at each corruption stage.
@export var art: Array[ArtVariant] = []
## Every flicker.
@export var flickers: Array[FlickerDef] = []
## Thresholds and sizes of the slow effects.
@export var effect_tuning: DreadEffects = DreadEffects.new()
## Seconds for a weight to ease from 0 to 1.
@export var ease_seconds: float = 4.0
## The last Year whose brigade notices are plain and welcoming.
@export var notice_early_until: int = 2
## The last Year whose brigade notices are slightly wrong; later ones are further wrong. A Year's
## boss Quota posts from the stretch after that Year's.
@export var notice_mid_until: int = 5
