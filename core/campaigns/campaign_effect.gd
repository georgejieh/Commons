class_name CampaignEffect
extends RefCounted
## Base class for a Campaign's behaviour. RunCampaigns checks the moment and the chosen
## cards; the effect checks its own conditions, such as the player's side, then applies.

## Why a Campaign cannot be used now.
enum Reason {
	OK,
	NO_SUCH_SLOT,
	## Not the moment its rule requires.
	NOT_NOW,
	NOT_PEASANT,
	NOT_LANDLORD,
	## The round's first play has been made.
	PLAY_STARTED,
	NO_DEBUFF,
	## Already used this round or turn.
	ALREADY_USED,
	CARD_COUNT,
	NOT_IN_HAND,
	ALREADY_MARKED,
	## A hand in the trade has only one card.
	HAND_TOO_SMALL,
	## Two ranks are already wild, the maximum.
	WILD_FULL,
}

## The definition's parameters, copied in by the registry. Only keys named by
## required_parameters() are read.
var parameters: Dictionary[String, int] = {}


## Returns the names of the parameters the definition must supply.
func required_parameters() -> PackedStringArray:
	return PackedStringArray()


## Returns OK if the Campaign can be used in `_context`, else the Reason. Changes nothing;
## the base accepts anything.
func check(_context: CampaignContext) -> Reason:
	return Reason.OK


## Applies the Campaign. Called only after check() returned OK; the base does nothing.
func apply(_context: CampaignContext) -> void:
	pass
