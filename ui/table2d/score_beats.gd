class_name ScoreBeats
extends RefCounted
## Timing of a scored play: one beat per score step, then the total's roll and stamp.
## Each tick and score-changing step is score_quicken times the previous one, down to a
## minimum, and the whole is capped at score_most. Pure; it only reads the presets.

## What a beat shows: entrance, a card tick, the Rate or Zeal stamp, another score-changing
## step, the total's roll, or the total's stamp.
enum Kind { ENTER, TICK, RATE, ZEAL, STEP, ROLL, STAMP }

## Each beat's kind, in order.
var kinds: Array[Kind] = []
## The step each beat shows, or -1 for none, in the order of kinds.
var step_index: Array[int] = []
## Each beat's seconds, in the order of kinds.
var seconds: Array[float] = []


## Returns the beats for `steps` at `pace`, where 1 is the player's own play at Standard.
static func lay_out(steps: Array[ScoreStep], pace: float) -> ScoreBeats:
	var beats: ScoreBeats = ScoreBeats.new()
	beats._add(Kind.ENTER, -1, UiMotion.PRESETS.score_enter)
	var ticks: int = 0
	var changes: int = 0
	for index: int in steps.size():
		var step: ScoreStep = steps[index]
		match step.source:
			ScoreStep.Source.CARD:
				var tick: float = (
					UiMotion.PRESETS.score_tick * pow(UiMotion.PRESETS.score_quicken, ticks)
				)
				beats._add(Kind.TICK, index, maxf(UiMotion.PRESETS.score_least_tick, tick))
				ticks += 1
			ScoreStep.Source.HAND:
				beats._add(Kind.RATE, index, UiMotion.PRESETS.score_land)
			ScoreStep.Source.START:
				beats._add(Kind.ZEAL, index, UiMotion.PRESETS.score_land)
			_:
				var step_time: float = (
					UiMotion.PRESETS.score_step * pow(UiMotion.PRESETS.score_quicken, changes)
				)
				beats._add(Kind.STEP, index, maxf(UiMotion.PRESETS.score_least_step, step_time))
				changes += 1
	beats._add(Kind.ROLL, -1, UiMotion.PRESETS.score_roll)
	beats._add(Kind.STAMP, -1, UiMotion.PRESETS.score_stamp)
	var whole: float = beats.total()
	var cap_scale: float = minf(1.0, UiMotion.PRESETS.score_most / whole) if whole > 0.0 else 1.0
	for index: int in beats.seconds.size():
		beats.seconds[index] *= cap_scale * pace
	return beats


## Returns the seconds from the first beat to the end of the stamp.
func total() -> float:
	var sum: float = 0.0
	for beat_seconds: float in seconds:
		sum += beat_seconds
	return sum


## Returns the semitone offset from the first of the `order`-th tick or chime of a play.
static func semitones(order: int) -> int:
	var ladder: Array[int] = UiMotion.PRESETS.score_scale_steps
	if ladder.is_empty():
		return 0
	return ladder[clampi(order, 0, ladder.size() - 1)]


func _add(kind: Kind, index: int, duration: float) -> void:
	kinds.append(kind)
	step_index.append(index)
	seconds.append(duration)
