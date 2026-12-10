class_name LedgerLines
extends RefCounted
## The rows the ledger writes under Plays, as BBCode: a bold head on one line, then the
## figures on the next in the condensed faces, ending in the score so a score is never
## left alone on a line. A play's row is who played what over its Grain × Rate × Zeal; the
## round's stakes are a row of their own (ADR 0047), so the totals above still add up: who
## paid over how much went to whom, under a heavier rule (LedgerRules.transfer_rules).


## A scored play's row: who played the hand type, and its Grain × Rate × Zeal = total.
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


## The round's stakes: rent the peasants paid the landlord, or what was seized from the
## landlord, and on the line under it how much went to whom, the figure in the scores'
## face.
static func stakes(rent: bool, amount: float) -> String:
	var head: String = TranslationServer.translate("ledger.rent" if rent else "ledger.seized")
	var to: String = TranslationServer.translate("ledger.rent_to" if rent else "ledger.seized_to")
	var figure: String = "[font=%s]%s[/font]" % [Ledger.SCORE_FACE, Strings.score(amount)]
	var words: PackedStringArray = []
	for part: String in to.split("{amount}"):
		words.append("[font=%s]%s[/font]" % [Ledger.SUM_FACE, Keywords.mark(part)])
	return _lines(head, figure.join(words))


## Whether a row's head is the stakes', a transfer between the sides and not a play.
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
static func _lines(head: String, faced: String) -> String:
	var line: String = "[font_size=%d]%s[/font_size]" % [TextSize.px(Ledger.SUM_SIZE), faced]
	return "[b]%s[/b]\n%s" % [Keywords.escape(head), line]
