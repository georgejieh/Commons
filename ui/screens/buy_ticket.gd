class_name BuyTicket
extends RefCounted
## Text of a shop's Buy button. An enabled button shows "Buy" and the price. A disabled one
## shows the reason instead, without a price so it fits a counter paper at the largest text
## size. Disabled text is dark ink that stays readable in colour and grayscale.

## Why a Buy ticket cannot be pressed: NONE when it can, otherwise too few coupons, no room, an
## empty place, an item sold back this visit, or a rank already held at its maximum.
enum Why { NONE, POOR, FULL, EMPTY, SOLD_BACK, AT_MOST }

## Ink on a disabled ticket: dark enough to read, slightly faded.
const OFF_INK: Color = Color(0.118, 0.102, 0.086, 0.82)


## Sets up `button` for an item costing `price`. It is enabled when `can_buy`. Otherwise it is
## disabled with a reason: too few coupons if `coupons` is below `price`, else `fallback`.
static func dress(
	button: Button, can_buy: bool, price: int, coupons: int, fallback: Why = Why.FULL
) -> void:
	button.disabled = not can_buy
	var why: Why = Why.NONE
	if not can_buy:
		var is_final: bool = fallback == Why.SOLD_BACK or fallback == Why.AT_MOST
		why = Why.POOR if coupons < price and not is_final else fallback
	button.text = words(why, price)
	readable(button)


## Returns the Buy button text for `why`, with `price` filled in.
static func words(why: Why, price: int) -> String:
	var key: String = "store.buy"
	match why:
		Why.POOR:
			key = "store.buy.poor"
		Why.FULL:
			key = "store.buy.full"
		Why.EMPTY:
			key = "store.buy.empty"
		Why.SOLD_BACK:
			key = "store.buy.sold_back"
		Why.AT_MOST:
			key = "store.buy.at_most"
	return TranslationServer.translate(key).format({"price": price})


## Makes the disabled text of `button` readable.
static func readable(button: Button) -> void:
	button.add_theme_color_override("font_disabled_color", OFF_INK)
