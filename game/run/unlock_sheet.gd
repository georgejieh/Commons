class_name UnlockSheet
extends RefCounted
## One item on a between-runs page: the name and rules of an open item, or only the line
## saying when a locked item opens. A locked sheet holds nothing that names the item.

## The item's ID; empty for a locked sheet.
var id: String = ""
## Position in the item's list, such as a stake's number.
var index: int = 0
## True when the profile has unlocked the item.
var open: bool = false
## The open item's name; empty for a locked sheet.
var name: String = ""
## The open item's rules; empty for a locked sheet.
var text: String = ""
## ID of the Cadre whose art the item shows, or empty if it has none.
var art_id: String = ""
## Text saying when a locked item opens; empty for an open item.
var locked_line: String = ""


## Creates the sheet of an unlocked item.
static func opened(item_id: String, item_name: String, rules: String) -> UnlockSheet:
	var sheet: UnlockSheet = UnlockSheet.new()
	sheet.id = item_id
	sheet.open = true
	sheet.name = item_name
	sheet.text = rules
	return sheet


## Creates the sheet of a locked item, holding only `line`; its ID stays empty.
static func locked(line: String) -> UnlockSheet:
	var sheet: UnlockSheet = UnlockSheet.new()
	sheet.locked_line = line
	return sheet


## Text such as "Opens after 1 more run", for `count` runs remaining.
static func runs_line(count: int) -> String:
	if count == 1:
		return TranslationServer.translate("unlock.runs_one")
	return TranslationServer.translate("unlock.runs").format({"count": count})
