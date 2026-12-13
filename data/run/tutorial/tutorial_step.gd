class_name TutorialStep
extends Resource
## One tutorial step: the single action the player must take, what it points at, the line that
## asks for it and the line that follows.

## What the step asks of the player: a bid or pass in the bidding, a play, a pass, a need, or
## a press of a named button.
enum Action { BID_CALL, BID_PASS, PLAY, PASS, NEED, BUTTON }

## The step's number as its string keys write it: "01" to "21".
@export var id: String = ""
## The action the step asks for.
@export var action: Action = Action.BUTTON
## For PLAY: the exact card IDs.
@export var cards: PackedInt32Array = PackedInt32Array()
## For NEED: the need to declare.
@export var need: int = 0
## For BUTTON: the name of the button to press.
@export var button: String = ""
## The slot the named button belongs to, or -1.
@export var slot: int = -1
## The screen the step's prompt shows on.
@export var screen: String = "table"
## The target the step's prompt highlights.
@export var highlight: String = ""
## A button allowed on the way to the action, which keeps the step active.
@export var via: String = ""
## The screen the `via` button is on.
@export var via_screen: String = ""
## A button that ends the step once its follow-up shows, or empty when the action ends it.
@export var until: String = ""
## String key of the line that asks for the action.
@export var prompt_key: String = ""
## String key of the line that follows the action, or empty for none.
@export var then_key: String = ""
