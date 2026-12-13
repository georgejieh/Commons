class_name HintSetting
extends RefCounted
## The setting that controls whether the table offers a Hint. When off, the Hint button is
## hidden, its key and gamepad button do nothing, and the Controls page omits it.

## Settings key.
const SETTING: String = "show_hint"


## True while the hint setting is on.
static func shown() -> bool:
	return bool(Settings.value(SETTING))
