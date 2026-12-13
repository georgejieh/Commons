class_name BoardState
extends RefCounted
## The board's dread: turns meter, class and corruption values into a weight from 0 to 1 for
## each HorrorLayer, eased over time. It only reads the values it is given, so it never
## changes game state. Targets change in set_inputs() (called at round boundaries); step()
## eases the weights toward them.

## The input names a layer can read. Struggle is the lower of the two meters.
const INPUTS: Array[String] = ["famine", "denunciation", "struggle", "landlord", "corruption"]
## Number of hidden corruption stages, 0 to 9.
const CORRUPTION_STAGES: int = 10
## Maximum meter value, the divisor that turns a meter into a 0 to 1 input.
const METER_MAX: float = 100.0
## The seven named board states, as Famine, Denunciation and landlord (1) or not (0).
const BOARD_STATES: Dictionary[String, Vector3] = {
	"both_low": Vector3(10, 10, 0),
	"famine_mid": Vector3(55, 10, 0),
	"famine_high": Vector3(90, 10, 0),
	"denunciation_mid": Vector3(10, 55, 0),
	"denunciation_high": Vector3(10, 90, 0),
	"both_high": Vector3(90, 90, 0),
	"landlord": Vector3(10, 10, 1),
}

## Corruption stage the targets were set for, 0 to 9.
var stage: int = 0
## Current weight of each layer, 0 to 1, in the config's layer order.
var weights: PackedFloat32Array = []
## Weight each layer is easing toward, in the same order; set by set_inputs().
var targets: PackedFloat32Array = []

var _config: HorrorConfig


func _init(config: HorrorConfig) -> void:
	_config = config
	weights.resize(config.layers.size())
	targets.resize(config.layers.size())


## Sets new targets from the meters (0 to 100), the player's class and the corruption stage.
func set_inputs(famine: int, denunciation: int, landlord: bool, corruption_stage: int) -> void:
	stage = clampi(corruption_stage, 0, CORRUPTION_STAGES - 1)
	for index: int in _config.layers.size():
		var layer: HorrorLayer = _config.layers[index]
		var value: float = input_value(layer.input, famine, denunciation, landlord, stage)
		var gate: float = input_value(layer.gate, famine, denunciation, landlord, stage)
		targets[index] = clampf(layer.weight_for(value) * layer.gate_for(gate), 0.0, 1.0)


## Moves every weight toward its target by `delta` seconds; a full swing takes ease_seconds.
func step(delta: float) -> void:
	var rate: float = delta / maxf(0.001, _config.ease_seconds)
	for index: int in weights.size():
		weights[index] = move_toward(weights[index], targets[index], rate)


## Sets every weight to its target at once, for opening the table mid-run and for tests.
func settle() -> void:
	for index: int in weights.size():
		weights[index] = targets[index]


## Returns the weight of layer `index` scaled by the horror-intensity setting.
func shown(index: int, intensity: float) -> float:
	return weights[index] * clampf(intensity, 0.0, 1.0)


## Returns the 0 to 1 value of `input` (one of INPUTS) for the given meters, class and stage.
static func input_value(
	input: String, famine: int, denunciation: int, landlord: bool, corruption_stage: int
) -> float:
	match input:
		"famine":
			return famine / METER_MAX
		"denunciation":
			return denunciation / METER_MAX
		"struggle":
			return mini(famine, denunciation) / METER_MAX
		"landlord":
			return 1.0 if landlord else 0.0
		"corruption":
			return clampi(corruption_stage, 0, CORRUPTION_STAGES - 1) / float(CORRUPTION_STAGES - 1)
	return 0.0
