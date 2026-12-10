class_name LedgerLines
extends RefCounted
## The rows the ledger writes under Plays, as BBCode: a bold head on one line, then the
## figures on the next in the condensed faces, ending in the score so a score is never
## left alone on a line. A play's row is who played what over its Grain × Rate × Zeal; the
## round's stakes are a row of their own (ADR 0047), so the totals above still add up.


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
## landlord for the Commons, and how much.
static func stakes(rent: bool, amount: float) -> String:
	var head: String = TranslationServer.translate("ledger.rent" if rent else "ledger.seized")
	return _row(head, "", amount)


static func _row(head: String, sum: String, total: float) -> String:
	var score: String = TranslationServer.translate("ledger.equals").format(
		{"total": Strings.score(total)}
	)
	var faces: Array[String] = [Ledger.SUM_FACE, sum, Ledger.SCORE_FACE, score]
	var faced: String = "[font=%s]%s [/font][font=%s]%s[/font]" % faces
	if sum.is_empty():
		faced = "[font=%s]%s[/font]" % [Ledger.SCORE_FACE, score]
	var line: String = "[font_size=%d]%s[/font_size]" % [TextSize.px(Ledger.SUM_SIZE), faced]
	return "[b]%s[/b]\n%s" % [Keywords.escape(head), line]
