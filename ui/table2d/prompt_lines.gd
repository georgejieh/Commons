class_name PromptLines
extends RefCounted
## Lists every prompt the line above the action buttons can show, so the table can size the
## column for the tallest and tests can use the longest. While playing: the selection's
## reading or sum, why it cannot be played, the hint's pass, Night Shift's refusal and a
## Campaign's ask or refusal. While bidding: the call and the grab.

## A score as wide as any a prompt can print.
const WIDE_SCORE: float = 999999.0
## A bid cost as wide as any a prompt can print.
const WIDE_COST: int = 99
## A percentage as wide as any a prompt can print.
const WIDE_PERCENT: int = 150


## Every prompt the line can show, while bidding or playing, for sizing the column.
static func every(controller: RunController, bidding: bool) -> Array[String]:
	if bidding:
		var grab: String = TranslationServer.translate("table.grab_prompt")
		return [
			TranslationServer.translate("table.bid_prompt"),
			grab.format({"name": longest_seat_name(controller), "cost": WIDE_COST}),
		]
	var keys: Array[String] = HandModel.reason_keys()
	keys.append_array(RunTexts.campaign_reason_keys())
	keys.append_array(["hand.hint.pass", "table.must_play"])
	var texts: Array[String] = []
	for key: String in keys:
		texts.append(TranslationServer.translate(key))
	var score: String = Strings.score(WIDE_SCORE)
	var scaled: String = TranslationServer.translate("hand.scaled")
	for type: Pattern.Type in ReadingText.hand_types():
		var named: String = DirectiveSheet.type_name(type)
		texts.append(named)
		var sum: String = TranslationServer.translate("hand.sum").format(
			{
				"type": named,
				"break": "\n",
				"grain": score,
				"rate": score,
				"zeal": score,
				"total": score
			}
		)
		texts.append(sum + " " + scaled.format({"percent": WIDE_PERCENT}))
	texts.append_array(controller.texts.every_campaign_prompt())
	return texts


## The village's longest surname, since any villager may hold the seat.
static func longest_seat_name(controller: RunController) -> String:
	var longest: String = ""
	for name: String in controller.texts.every_surname():
		longest = name if name.length() > longest.length() else longest
	return longest
