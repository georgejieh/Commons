class_name KeyBindings
extends RefCounted
## The keyboard keys of the table actions. Each action has one bare key, stored as a
## physical keycode so it is in the same place on any layout. Binding a key already in use
## swaps the two actions' keys. Escape and modifier keys are never bound. The Settings
## autoload holds one instance and saves it in its own section of the settings file.

## Action that plays the selected cards, or calls for the landlord seat.
const PLAY: String = "commons_play"
## Action that passes the turn, or declines the seat.
const PASS: String = "commons_pass"
## Action that shows a hint play.
const HINT: String = "commons_hint"
## Action that changes how the hand is sorted.
const SORT: String = "commons_sort"
## Action that opens the rules of the round.
const RULES: String = "commons_rules"
## Action that opens the Campaign tray.
const CAMPAIGN: String = "commons_campaign"
## Action that opens the deck.
const DECK: String = "commons_deck"
## Action that selects the card under the cursor.
const SELECT: String = "commons_select"
## Action that moves the cursor left along the hand.
const CURSOR_LEFT: String = "commons_cursor_left"
## Action that moves the cursor right along the hand.
const CURSOR_RIGHT: String = "commons_cursor_right"
## Action that sits out a trick the player cannot answer.
const SIT_OUT: String = "commons_sit_out"
## Actions that move a board's cursor, the engine's arrows and the table's own. The
## direction is the end of each name.
const CURSOR_STEPS: Array[String] = ["ui_left", CURSOR_LEFT, "ui_right", CURSOR_RIGHT]
## Actions whose keys can change, in the order the Controls page lists them.
const ACTIONS: Array[String] = [
	PLAY,
	PASS,
	HINT,
	SORT,
	RULES,
	CAMPAIGN,
	DECK,
	SELECT,
	CURSOR_LEFT,
	CURSOR_RIGHT,
	SIT_OUT,
]
## Section of the settings file the bindings are stored in.
const SECTION: String = "keys"
## Keys that cannot be bound: Escape and the modifier keys.
const REFUSED: Array[Key] = [KEY_ESCAPE, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]

var _keys: Dictionary[String, Key] = {}


## Returns the direction `event` moves a board's cursor: -1 left, 1 right, 0 for neither.
static func cursor_step(event: InputEvent) -> int:
	for action: String in CURSOR_STEPS:
		if event.is_action_pressed(action, true):
			return -1 if action.ends_with("left") else 1
	return 0


## True for a press that picks the card under a board's cursor: accept or the select key.
static func is_pick(event: InputEvent) -> bool:
	return event.is_action_pressed("ui_accept") or event.is_action_pressed(SELECT)


## Returns every action's default key, as set in the project's input settings.
static func defaults() -> Dictionary[String, Key]:
	var keys: Dictionary[String, Key] = {}
	for action: String in ACTIONS:
		keys[action] = default_key(action)
	return keys


## Returns the physical key of `action`'s first key event in the project's input settings.
static func default_key(action: String) -> Key:
	var setting: Dictionary = ProjectSettings.get_setting("input/" + action, {})
	var events: Array = setting.get("events", [])
	for event: InputEvent in events:
		var key_event: InputEventKey = event as InputEventKey
		if key_event != null:
			return key_of(key_event)
	return KEY_NONE


## True when `keycode` can be bound: a real key without modifiers, not Escape or a modifier.
static func allowed(keycode: int) -> bool:
	if keycode <= 0 or keycode & KEY_MODIFIER_MASK != 0 or REFUSED.has(keycode):
		return false
	return OS.find_keycode_from_string(OS.get_keycode_string(keycode)) == keycode


## Returns the physical key of `event`, or its keycode when it has no physical key.
static func key_of(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


## Returns the name printed on `keycode` in the player's layout, or the key's own name when
## the display server cannot say (headless).
static func label(keycode: Key) -> String:
	var printed: Key = KEY_NONE
	if DisplayServer.get_name() != "headless":
		printed = DisplayServer.keyboard_get_label_from_physical(keycode)
	var text: String = OS.get_keycode_string(printed) if printed != KEY_NONE else ""
	return text if not text.is_empty() else OS.get_keycode_string(keycode)


func _init() -> void:
	_keys = defaults()


## Returns the key bound to `action`.
func key(action: String) -> Key:
	assert(_keys.has(action), "Unknown action")
	return _keys[action]


## Returns the action bound to `keycode`, or "" when none.
func action_on(keycode: Key) -> String:
	for action: String in ACTIONS:
		if _keys[action] == keycode:
			return action
	return ""


## Binds `keycode` to `action` and applies it; an action that had the key takes `action`'s
## old key. Returns false and changes nothing for a key that cannot be bound.
func bind(action: String, keycode: Key) -> bool:
	assert(_keys.has(action), "Unknown action")
	if not allowed(keycode):
		return false
	var other: String = action_on(keycode)
	if not other.is_empty():
		_keys[other] = _keys[action]
	_keys[action] = keycode
	apply()
	return true


## Resets every action to its default key and applies them.
func restore_defaults() -> void:
	_keys = defaults()
	apply()


## Reads the bindings from `file`. A missing or unbindable value falls back to the action's
## default; if two actions then share a key, every binding is reset to its default.
func read(file: ConfigFile) -> void:
	var read_keys: Dictionary[String, Key] = defaults()
	for action: String in ACTIONS:
		if not file.has_section_key(SECTION, action):
			continue
		var value: Variant = file.get_value(SECTION, action)
		if value is int and allowed(value):
			read_keys[action] = value
	var seen: Dictionary[Key, bool] = {}
	for action: String in ACTIONS:
		seen[read_keys[action]] = true
	_keys = read_keys if seen.size() == ACTIONS.size() else defaults()


## Writes every action's key into `file` under SECTION.
func write(file: ConfigFile) -> void:
	for action: String in ACTIONS:
		file.set_value(SECTION, action, int(_keys[action]))


## Replaces each action's key event in the InputMap with its bound key, keeping its other
## events such as the gamepad button.
func apply() -> void:
	for action: String in ACTIONS:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		var bound: InputEventKey = InputEventKey.new()
		bound.physical_keycode = _keys[action]
		InputMap.action_add_event(action, bound)
