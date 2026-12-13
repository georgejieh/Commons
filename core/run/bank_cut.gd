class_name BankCut
extends RefCounted
## Cuts debuffs make to what the player banks in one round: Overtime voids it when their
## side lost, then Grain Tax takes a share, rounded against the player. Each cut that takes
## something is logged as an event.

## Divisor that turns a whole-number percent into a fraction.
const PERCENT: float = 100.0

## True when Overtime voids what the player banks this round.
var voided: bool = false
## Grain Tax's share of what is banked, in whole percent; 0 means no tax.
var tax_percent: int = 0


func _init(voided_value: bool = false, tax_value: int = 0) -> void:
	voided = voided_value
	tax_percent = tax_value


## Returns what is left of `amount` after the cuts, appending an event to `events` for
## each cut that takes something.
func apply(amount: float, player: int, events: Array[RunEvent]) -> float:
	var kept: float = amount
	if voided and kept > 0.0:
		events.append(RunEvent.new(RunEvent.Type.BANK_VOIDED, player, 0, kept))
		kept = 0.0
	if tax_percent > 0 and kept > 0.0:
		var tax: float = minf(ceilf(kept * tax_percent / PERCENT), kept)
		kept -= tax
		events.append(RunEvent.new(RunEvent.Type.GRAIN_TAXED, player, tax_percent, tax))
	return kept
