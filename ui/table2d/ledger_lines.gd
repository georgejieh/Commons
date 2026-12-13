class_name LedgerLines
extends RefCounted
## Builds the ledger's play rows as BBCode: a bold head line, then a line of figures that
## ends in the score. Plays show who played what and Grain × Rate × Zeal; the round's stakes
## get a row of their own, drawn under a heavier rule (LedgerRules.transfer_rules).


## Row for a scored play: who played which hand type, and Grain × Rate × Zeal = total.
static func play(
	who: String, type_text: String, grain: float, rate: float, zeal: float, total: float
) -> String:
	var head: String = TranslationServer.translate("ledger.play").format(
		{"who": who, "type": type_text}
	)
	var sum: String = (
		TranslationServer
		. translate("ledger.sum")
		. format(
			{
				"grain": Strings.score(grain),
				"rate": Strings.factor(rate),
				"zeal": Strings.factor(zeal),
			}
		)
	)
	var percent: int = ScoreTally.scale_percent(grain, rate, zeal, total)
	if percent != ScoreTally.WHOLE:
		sum += " " + TranslationServer.translate("ledger.scaled").format({"percent": percent})
	return _row(head, Keywords.mark(sum), total)


## Row for the round's stakes: rent paid to the landlord (`rent` true) or what was seized,
## with `amount` on the second line in the score font.
static func stakes(rent: bool, amount: float) -> String:
	var head: String = TranslationServer.translate("ledger.rent" if rent else "ledger.seized")
	var recipient_text: String = TranslationServer.translate(
		"ledger.rent_to" if rent else "ledger.seized_to"
	)
	var figure: String = "[font=%s]%s[/font]" % [Ledger.SCORE_FACE, Strings.score(amount)]
	var pieces: PackedStringArray = []
	for part: String in recipient_text.split("{amount}"):
		pieces.append("[font=%s]%s[/font]" % [Ledger.SUM_FACE, Keywords.mark(part)])
	return _lines(head, figure.join(pieces))


## True if `head` is a stakes row (a transfer between the sides), not a play.
static func is_transfer(head: String) -> bool:
	for key: String in ["ledger.rent", "ledger.seized"]:
		if head == TranslationServer.translate(key):
			return true
	return false


static func _row(head: String, sum: String, total: float) -> String:
	var score: String = TranslationServer.translate("ledger.equals").format(
		{"total": Strings.score(total)}
	)
	var faces: Array[String] = [Ledger.SUM_FACE, sum, Ledger.SCORE_FACE, score]
	return _lines(head, "[font=%s]%s [/font][font=%s]%s[/font]" % faces)


## A row's head in bold over its line of figures.
static func _lines(head: String, figures: String) -> String:
	var line: String = "[font_size=%d]%s[/font_size]" % [TextSize.px(Ledger.SUM_SIZE), figures]
	return "[b]%s[/b]\n%s" % [Keywords.escape(head), line]
