class_name DirectiveSheet
extends RefCounted
## Rate lines of a Directive document, shared by the store's Directive column and the
## envelope choices.

## String key of the eyebrow above a Directive's document.
const EYEBROW: String = "directive.eyebrow"


## Rate line for `type`, such as "Pair: Rate 3 to 8"; just the Rate at the top level.
static func rate_line(controller: RunController, type: int) -> String:
	var level: int = controller.figures.hand_level(type)
	var rate: int = controller.figures.hand_rate(type, level)
	if level >= controller.figures.max_hand_level():
		return TranslationServer.translate("directive.rate.top").format(
			{"type": type_name(type), "rate": rate}
		)
	var next: int = controller.figures.hand_rate(type, level + 1)
	return TranslationServer.translate("directive.rate").format(
		{"type": type_name(type), "from": rate, "to": next}
	)


## Rate line shown while it counts: the Rate `value` alone.
static func ticked(controller: RunController, value: float, type: int) -> String:
	var key: String = "directive.rate.now"
	if controller.figures.hand_level(type) >= controller.figures.max_hand_level():
		key = "directive.rate.top"
	return TranslationServer.translate(key).format({"type": type_name(type), "rate": roundi(value)})


## Player-facing name of hand type `type`.
static func type_name(type: int) -> String:
	return TranslationServer.translate("pattern." + ReadingText.type_key(type as Pattern.Type))


## Current Rate of each type the Directive raises.
static func rates(controller: RunController, directive_id: String) -> Array[int]:
	var current: Array[int] = []
	for type: int in controller.items.directive_types(directive_id):
		current.append(controller.figures.hand_rate(type, controller.figures.hand_level(type)))
	return current


## Adds callbacks to `tween` that count each Rate line from its `before` value to its
## current Rate, `stagger` seconds apart.
static func tick(
	tween: Tween,
	controller: RunController,
	directive_id: String,
	lines: Array[Label],
	before: Array[int],
	stagger: float
) -> void:
	var types: Array[int] = controller.items.directive_types(directive_id)
	for index: int in mini(types.size(), lines.size()):
		var type: int = types[index]
		var after: int = controller.figures.hand_rate(type, controller.figures.hand_level(type))
		var line: Label = lines[index]
		var from: int = before[index]
		var format_value: Callable = func(value: float) -> String:
			return ticked(controller, value, type)
		tween.tween_callback(func() -> void: UiMotion.count(line, from, after, format_value))
		tween.tween_interval(stagger)
