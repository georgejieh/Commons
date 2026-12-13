class_name ExchangeChoice
extends DeckChoice
## Deck sheet choice for picking the deck card that a newly bought card replaces. Once a card
## is picked the sheet shows both, such as "In: King of Spades, Model. Out: 3 of Hearts.".

var _card: CardInstance
var _confirm: String
## Takes the picked deck card's id and returns the string key of the refusal, or "".
var _refuse: Callable
## Takes the picked deck card's id, makes the exchange and returns a RunController result.
var _act: Callable


func _init(card: CardInstance, confirm: String, refuse: Callable, act: Callable) -> void:
	_card = card
	_confirm = confirm
	_refuse = refuse
	_act = act


## Name of `card` with its enhancement, such as "King of Spades, Model", or the name alone.
static func card_text(card: CardInstance) -> String:
	var card_name: String = CardName.of(card)
	if not CardMark.draws(card.enhancement_id()):
		return card_name
	var mark: String = DeckSheet.mark_name(card.enhancement_id())
	return TranslationServer.translate("exchange.card").format({"card": card_name, "mark": mark})


## Text above the heading.
func eyebrow() -> String:
	return tr("exchange.eyebrow")


## Heading shown while the card to give up is picked.
func title() -> String:
	return tr("exchange.title")


## The incoming card, shown beside the heading.
func incoming() -> CardInstance:
	return _card


## Instruction shown before a card is picked, naming the incoming card.
func how() -> String:
	return tr("exchange.how").format({"card": card_text(_card)})


## Text of the confirm button.
func confirm_text() -> String:
	return _confirm


## Why `card` cannot be given up, or "" when it can.
func refusal(card: CardInstance) -> String:
	var key: String = str(_refuse.call(card.id()))
	return "" if key.is_empty() else tr(key)


## Text shown once `card` is picked: the card in, the card out and the marks it carries.
func change(card: CardInstance) -> String:
	var values: Dictionary[String, Variant] = {"in": card_text(_card), "out": CardName.of(card)}
	var marks: PackedStringArray = DeckSheet.marks(card)
	if marks.is_empty():
		return tr("exchange.change").format(values)
	values["marks"] = marks[0]
	if marks.size() > 1:
		values["marks"] = tr("exchange.marks.both").format({"first": marks[0], "second": marks[1]})
	return tr("exchange.change.marked").format(values)


## Makes the exchange for `card_id`; false when the run refuses it.
func commit(_controller: RunController, card_id: int) -> bool:
	return int(_act.call(card_id)) == RunController.OK
