class_name HorrorLayer
extends Resource
## One dread layer: the board input it reads, how strongly it responds, and what it changes on
## the board. Weights run 0 to 1. Purely cosmetic: a layer never affects cards, counts, ranks or
## score.

## A layer's texture swaps appear once its weight reaches this.
const SWAP_AT: float = 0.5

## The board input that drives the layer: one of `BoardState.INPUTS`.
@export var input: String = ""
## Maps the input (0 to 1) to the layer's weight (0 to 1): points sorted by x, joined by
## straight lines.
@export var response: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(1, 1)])
## A second input whose response multiplies the weight, or empty for none. A layer gated by
## corruption stage shows nothing on a clean profile, however high its meter.
@export var gate: String = ""
## Maps the gate's input (0 to 1) to the share of the weight let through, as `response` does.
@export var gate_response: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(1, 1)])

## "target:parameter" to the value at weight 0 (x) and weight 1 (y). Targets are the table's
## shader materials: post, lamp, watchers, spotlight.
@export var shader_params: Dictionary[String, Vector2] = {}
## Set-dressing pieces shown at the layer's weight: chairs, poster, redaction, spotlight, gilt.
@export var dressing: Array[String] = []
## The slow effects the layer drives, by `DreadEffects` name.
@export var effects: Array[String] = []
## Slot name to the texture shown there once the layer's weight passes `SWAP_AT`. Slots are the
## table's swappable art, such as table_surface.
@export var texture_swaps: Dictionary[String, Texture2D] = {}
## Names of the music stems this layer fades and the ambience beds it raises.
@export var audio_stems: Array[String] = []


## Returns the value at x = `value` of the curve `points` (sorted by x), flat beyond either end.
static func along(points: PackedVector2Array, value: float) -> float:
	if points.is_empty():
		return 0.0
	if value <= points[0].x:
		return points[0].y
	for index: int in range(1, points.size()):
		var right: Vector2 = points[index]
		if value <= right.x:
			var left: Vector2 = points[index - 1]
			var span: float = maxf(0.0001, right.x - left.x)
			return lerpf(left.y, right.y, (value - left.x) / span)
	return points[-1].y


## Returns the layer's weight for an input value from 0 to 1. Does not allocate.
func weight_for(value: float) -> float:
	return HorrorLayer.along(response, value)


## Returns the share of the weight the gate lets through for an input value from 0 to 1, or 1
## when the layer has no gate.
func gate_for(value: float) -> float:
	return 1.0 if gate.is_empty() else HorrorLayer.along(gate_response, value)
