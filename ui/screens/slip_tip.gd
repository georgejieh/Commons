class_name SlipTip
extends Control
## Control whose tooltip is a Keywords.slip: wrapped text with keywords explained.
## TipPlacer keeps the slip off this control, off `stands_on` and off everything above that
## card. With `within` set, the slip is placed under the card (see `tip_at`).

## The card this control lies on; the tip avoids it and everything above it. Null avoids
## only this control.
var stands_on: Control = null
## Screen rect the tip must lie wholly inside; empty leaves placement to SlipPlacer. With
## `stands_on` set, the tip goes under the card, left-aligned if it fits, else right-aligned.
var within: Rect2 = Rect2()


## The slip shown as the tooltip, built from the tooltip text.
func tip() -> Control:
	return Keywords.slip(tooltip_text)


func _make_custom_tooltip(_for_text: String) -> Object:
	return tip()


## Screen rect the tip must avoid: this control, its card and everything above the card.
func tip_keep() -> Rect2:
	var keep: Rect2 = SlipPlacer.on_screen(self)
	if stands_on == null:
		return keep
	var card: Rect2 = SlipPlacer.on_screen(stands_on)
	return keep.merge(card).merge(Rect2(card.position.x, 0.0, card.size.x, 0.0))


## Position for a tip of `tip_size`, `gap` pixels below the kept area: aligned to the card's
## left edge, or its right edge if the left overflows `within`, then clamped into `within`.
## Only valid when `stands_within()`.
func tip_at(tip_size: Vector2, gap: float) -> Vector2:
	var card: Rect2 = SlipPlacer.on_screen(stands_on)
	var tip_position: Vector2 = Vector2(card.position.x, tip_keep().end.y + gap)
	if tip_position.x + tip_size.x > within.end.x:
		tip_position.x = card.end.x - tip_size.x
	tip_position.x = clampf(
		tip_position.x, within.position.x, maxf(within.position.x, within.end.x - tip_size.x)
	)
	tip_position.y = clampf(
		tip_position.y, within.position.y, maxf(within.position.y, within.end.y - tip_size.y)
	)
	return tip_position


## True when the tip is placed by `tip_at` rather than SlipPlacer.
func stands_within() -> bool:
	return stands_on != null and within.has_area()
