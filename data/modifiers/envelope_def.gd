class_name EnvelopeDef
extends Resource
## One kind of envelope, this game's pack: bought in a shop and opened at once, it shows a few
## items and the player keeps one or none. Each slot is drawn by weight from its contents;
## `EnvelopeContents` draws and applies each content kind.

## What a slot in an envelope can hold.
enum Content {
	## A Directive the counter offers, never one whose family is at the top level.
	DIRECTIVE,
	## A Campaign from the counter's Campaign pool.
	CAMPAIGN,
	## A new plot card carrying the player's stamp.
	STAMPED_CARD,
	## A new plot card with the Model enhancement.
	MODEL_CARD,
	## A card for the communal deck, replacing a deck card the player chooses.
	DECK_CARD,
	## A card for the communal deck with an enhancement, drawn evenly from all enhancements.
	MARKED_DECK_CARD,
}

## How an envelope looks on the counter and when opened.
enum Wrapping {
	## Manila, closed by a string wound round a button.
	STRING_TIE,
	## Brown paper, closed by a red wax seal.
	WAX_SEAL,
	## Wrapped in newspaper and tied with twine.
	PARCEL,
}

## The ID that registries, saves and pools use.
@export var id: String
## Cost at the counter, in coupons.
@export var cost: int
## Finished runs needed before it is offered; `RunUnlocks` reads it.
@export var unlock_tier: int = 0
## Items shown to choose from, before a Reform adds more.
@export var choices: int = 3
## What its slots can hold.
@export var contents: Array[Content] = []
## Weight of each entry in `contents`, in the same order.
@export var weights: Array[int] = []
## How it looks on the counter and when opened.
@export var wrapping: Wrapping = Wrapping.STRING_TIE
## String key of its name.
@export var name_key: String
## String key of its rules text.
@export var text_key: String
