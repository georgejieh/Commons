class_name FileEntry
extends RefCounted
## One entry in the family's file: an offence the game detected and acted on, with the
## detector, run, generation, Year, Quota and the corrected figures. `key` identifies the
## offence so a replay or second load never files it twice.

## Detector that compared the second book with the run's figures.
const BOOK: String = "book"
## Detector that found a save's seal missing or wrong.
const SEAL: String = "seal"
## Detector that found the private ledger holding a number the save does not.
const BAIT: String = "bait"
## Every detector; an entry read from a file must name one of them.
const DETECTORS: Array[String] = [BOOK, SEAL, BAIT]

## Which detector found the offence, one of DETECTORS.
var detector: String = BOOK
## ID of the run the offence happened in.
var run_id: String = ""
## Generation of that run.
var generation: int = 0
## The Year of the offence, from 1, or 0 with no run.
var year: int = 0
## The Quota of the offence, counted from 0 across the run, or 0 with no run.
var quota: int = 0
## The changed figures by RunCorrections name, with the corrected values; empty if the
## offence has no figure.
var figures: Dictionary[String, float] = {}
## Identifies the offence, so the same one is never filed twice.
var key: String = ""


## Creates the entry from its saved dictionary.
static func from_dict(data: Dictionary) -> FileEntry:
	var entry: FileEntry = FileEntry.new()
	entry.detector = str(data["detector"])
	entry.run_id = str(data["run_id"])
	entry.generation = int(data["generation"])
	entry.year = int(data["year"])
	entry.quota = int(data["quota"])
	var saved: Dictionary = data["figures"]
	for figure: String in saved:
		entry.figures[figure] = float(saved[figure])
	entry.key = str(data["key"])
	return entry


## The entry as a dictionary for saving in the profile.
func to_dict() -> Dictionary:
	return {
		"detector": detector,
		"run_id": run_id,
		"generation": generation,
		"year": year,
		"quota": quota,
		"figures": figures.duplicate(),
		"key": key,
	}


## True when `value` is a dictionary with every field present and of the right type.
static func is_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	if not DETECTORS.has(data.get("detector")):
		return false
	if not data.get("run_id") is String or not data.get("key") is String:
		return false
	for count: String in ["generation", "year", "quota"]:
		if not ProfileData.is_count(data.get(count)):
			return false
	if not data.get("figures") is Dictionary:
		return false
	var saved: Dictionary = data["figures"]
	for figure: Variant in saved:
		var number: Variant = saved[figure]
		if not RunCorrections.FIGURES.has(figure) or not (number is int or number is float):
			return false
	return true
