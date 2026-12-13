class_name ScoreTrail
extends RefCounted
## Records the steps that change a play's score so the table can act them out. The modifier
## stack calls it after each hook and it diffs the play context against what it saw last.
## Steps are ordered, and a figure's steps add up to the play's final figures. Previews keep none.

## Number of figures a step can change: Grain, Rate, Zeal and the total.
const FIGURES: int = 4
## Index of the Grain a play hook adds, in a play hook's fields.
const ADD_GRAIN: int = 0
## Index of the Zeal a play hook adds.
const ADD_ZEAL: int = 1
## Index of the factor a play hook multiplies Zeal by.
const MUL_ZEAL: int = 2
## Index of the percent of the hand's Rate a play hook leaves.
const RATE_PERCENT: int = 3
## Index of the cap a play hook puts on Rate.
const RATE_CAP: int = 4
## Index of the factor a play hook scales the total by.
const TOTAL_SCALE: int = 5

## The recorded steps, in the order the table acts them out.
var steps: Array[ScoreStep] = []

## Card steps after the printed Grain, held until finish() lays out the base steps.
var _card_steps: Array[ScoreStep] = []
## Each play hook that moved a field of the play context, and the fields after it.
var _hook_defs: Array[ModifierDef] = []
var _hook_fields: Array[PackedFloat64Array] = []
## The play context's fields before any play hook ran, and after the last one.
var _start: PackedFloat64Array = PackedFloat64Array()
var _last: PackedFloat64Array = PackedFloat64Array()
## Zeal the cards' marks gave the play, in its add_zeal before any hook ran.
var _mark_zeal: float = 0.0


## Records a scored card's printed Grain.
func card(card_id: int, printed: float) -> void:
	var step: ScoreStep = _add(ScoreStep.Figure.GRAIN, ScoreStep.Source.CARD, printed)
	step.card_id = card_id
	steps.append(step)


## Records that a card's enhancement raised its Grain by `change`.
func mark(card_id: int, enhancement_id: String, change: float) -> void:
	if is_zero_approx(change):
		return
	var step: ScoreStep = _add(ScoreStep.Figure.GRAIN, ScoreStep.Source.MARK, change)
	step.card_id = card_id
	step.source_id = enhancement_id
	_card_steps.append(step)


## Records that a card's enhancement gave its play `change` Zeal.
func mark_zeal(card_id: int, enhancement_id: String, change: float) -> void:
	var step: ScoreStep = _add(ScoreStep.Figure.ZEAL, ScoreStep.Source.MARK, change)
	step.card_id = card_id
	step.source_id = enhancement_id
	_card_steps.append(step)
	_mark_zeal += change


## Records a card hook that changed a card's Grain from `grain_before` to the context's Grain.
func card_hook(definition: ModifierDef, context: CardContext, grain_before: float) -> void:
	var change: float = context.grain - grain_before
	if is_zero_approx(change):
		return
	var step: ScoreStep = _add(ScoreStep.Figure.GRAIN, ScoreStep.Source.MODIFIER, change)
	step.card_id = context.card.id()
	_card_steps.append(_named(step, definition))


## Starts recording the play hooks about to run on `context`.
func start_play(context: PlayContext) -> void:
	_start = _fields(context)
	_last = _start


## Records the play context's fields after a play hook ran, if it changed them.
func play_hook(definition: ModifierDef, context: PlayContext) -> void:
	var fields: PackedFloat64Array = _fields(context)
	if fields != _last:
		_hook_defs.append(definition)
		_hook_fields.append(fields)
		_last = fields


## Lays out every step once the scorer knows the hand's Rate: `base_rate` at the hand type's
## first level, `level_rate` at its current level. `min_zeal` is the data's Zeal floor.
func finish(base_rate: float, level_rate: float, min_zeal: float) -> void:
	steps.append(_put(ScoreStep.Figure.RATE, ScoreStep.Source.HAND, base_rate))
	steps.append(_put(ScoreStep.Figure.ZEAL, ScoreStep.Source.START, Scorer.STARTING_ZEAL))
	if level_rate != base_rate:
		steps.append(_add(ScoreStep.Figure.RATE, ScoreStep.Source.LEVEL, level_rate - base_rate))
	steps.append_array(_card_steps)
	var previous_fields: PackedFloat64Array = _start
	var start_zeal: float = Scorer.STARTING_ZEAL + _mark_zeal
	var running: PackedFloat64Array = PackedFloat64Array([level_rate, start_zeal])
	for index: int in _hook_defs.size():
		var fields: PackedFloat64Array = _hook_fields[index]
		for step: ScoreStep in _hook_steps(previous_fields, fields, level_rate, min_zeal, running):
			steps.append(_named(step, _hook_defs[index]))
		previous_fields = fields
	_chain()


## Returns the steps for what one play hook moved, from the `before` fields to the `now`
## fields. `running` holds the Rate and Zeal so far and is updated.
func _hook_steps(
	before: PackedFloat64Array,
	now: PackedFloat64Array,
	level_rate: float,
	min_zeal: float,
	running: PackedFloat64Array
) -> Array[ScoreStep]:
	var hook_changes: Array[ScoreStep] = []
	var modifier: ScoreStep.Source = ScoreStep.Source.MODIFIER
	if now[ADD_GRAIN] != before[ADD_GRAIN]:
		hook_changes.append(
			_add(ScoreStep.Figure.GRAIN, modifier, now[ADD_GRAIN] - before[ADD_GRAIN])
		)
	var rate: float = Scorer.rate_after(level_rate, int(now[RATE_PERCENT]), now[RATE_CAP])
	if rate != running[0]:
		var is_capped: bool = now[RATE_CAP] != before[RATE_CAP]
		hook_changes.append(
			_moved(ScoreStep.Figure.RATE, running[0], rate, not is_capped, is_capped)
		)
		running[0] = rate
	var zeal: float = maxf(min_zeal, (Scorer.STARTING_ZEAL + now[ADD_ZEAL]) * now[MUL_ZEAL])
	if zeal != running[1]:
		var is_scaled: bool = now[MUL_ZEAL] != before[MUL_ZEAL]
		hook_changes.append(_moved(ScoreStep.Figure.ZEAL, running[1], zeal, is_scaled, false))
		running[1] = zeal
	if now[TOTAL_SCALE] != before[TOTAL_SCALE]:
		var total: ScoreStep.Figure = ScoreStep.Figure.TOTAL
		hook_changes.append(_moved(total, before[TOTAL_SCALE], now[TOTAL_SCALE], true, false))
	return hook_changes


## Sets every step's before and after values, in order. Total steps start from the product of
## the final Grain, Rate and Zeal.
func _chain() -> void:
	var running: PackedFloat64Array = PackedFloat64Array()
	running.resize(FIGURES)
	for step: ScoreStep in steps:
		if step.figure >= ScoreStep.Figure.TOTAL:
			continue
		step.before = running[step.figure]
		step.after = ScoreStep.applied(step.op, step.before, step.value)
		running[step.figure] = step.after
	var total: float = running[ScoreStep.Figure.GRAIN] * running[ScoreStep.Figure.RATE]
	total *= running[ScoreStep.Figure.ZEAL]
	for step: ScoreStep in steps:
		if step.figure == ScoreStep.Figure.TOTAL:
			step.before = total
			step.after = ScoreStep.applied(step.op, total, step.value)
			total = step.after


static func _add(figure: ScoreStep.Figure, source: ScoreStep.Source, value: float) -> ScoreStep:
	return ScoreStep.new(figure, source, ScoreStep.Op.ADD, value, 0.0, 0.0)


static func _put(figure: ScoreStep.Figure, source: ScoreStep.Source, value: float) -> ScoreStep:
	return ScoreStep.new(figure, source, ScoreStep.Op.SET, value, 0.0, 0.0)


## Returns the step for a hook moving a figure from `old_value` to `new_value`: a multiply if
## `is_scaled`, a set if capped or if there was nothing to scale, otherwise an add.
static func _moved(
	figure: ScoreStep.Figure, old_value: float, new_value: float, is_scaled: bool, is_capped: bool
) -> ScoreStep:
	var source: ScoreStep.Source = ScoreStep.Source.MODIFIER
	if is_capped or (is_scaled and is_zero_approx(old_value)):
		return _put(figure, source, new_value)
	if is_scaled:
		return ScoreStep.new(figure, source, ScoreStep.Op.MUL, new_value / old_value, 0.0, 0.0)
	return _add(figure, source, new_value - old_value)


static func _named(step: ScoreStep, definition: ModifierDef) -> ScoreStep:
	if definition != null:
		step.source_id = definition.id
		step.modifier_kind = definition.kind
		step.label_key = definition.step_key
	return step


static func _fields(context: PlayContext) -> PackedFloat64Array:
	return PackedFloat64Array(
		[
			context.add_grain,
			context.add_zeal,
			context.mul_zeal,
			context.rate_percent,
			context.rate_cap,
			context.total_scale
		]
	)
