class_name Surnames
extends RefCounted
## The player's surname: input cleaning, refusal of village surnames, the offered surnames
## and full-name formatting. Village surnames are string keys, so they are compared by
## their translated text.

## Maximum number of letters in a surname.
const LONGEST: int = 12
## String key for refusing a surname a village family already has.
const REFUSED_KEY: String = "surname.refused"
## String key for refusing a surname that is empty, too long or not plain letters.
const LENGTH_KEY: String = "surname.length"


## Translated text of every village and youth surname key, for naming a run.
static func texts(village: VillageBook = RunDefaults.VILLAGE) -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for family: FamilyDef in village.families + village.youth_templates:
		found[family.name_key] = TranslationServer.translate(family.name_key)
	for key: String in village.youth_surnames:
		found[key] = TranslationServer.translate(key)
	return found


## Cleans typed text: keeps Latin letters only, at most LONGEST, capitalising the first
## and lowercasing the rest.
static func clean(typed: String) -> String:
	var letters: String = ""
	for character: String in typed:
		var code: int = character.unicode_at(0)
		var is_upper: bool = code >= 65 and code <= 90
		var is_lower: bool = code >= 97 and code <= 122
		if (is_upper or is_lower) and letters.length() < LONGEST:
			letters += character
	if letters.is_empty():
		return ""
	return letters.left(1).to_upper() + letters.substr(1).to_lower()


## Player-facing reason a surname is refused (invalid, or a village family's), or "" if
## it is accepted.
static func refusal(surname: String) -> String:
	var cleaned: String = clean(surname)
	if cleaned.is_empty() or cleaned != surname:
		return TranslationServer.translate(LENGTH_KEY)
	if village_holds(surname):
		return TranslationServer.translate(REFUSED_KEY).format({"name": surname})
	return ""


## True when a village family has this surname, ignoring case.
static func village_holds(surname: String) -> bool:
	for family: FamilyDef in RunDefaults.VILLAGE.families:
		if TranslationServer.translate(family.name_key).to_lower() == surname.to_lower():
			return true
	return false


## The surnames offered to choose from on first launch.
static func offered() -> Array[String]:
	return RunNames.BOOK.offered_surnames.duplicate()


## One of the offered surnames, drawn from `seed_value`.
static func pick(seed_value: int) -> String:
	var stream: RandomStream = RandomStream.new(seed_value)
	return RunNames.BOOK.offered_surnames[stream.next_int(
		0, RunNames.BOOK.offered_surnames.size() - 1
	)]


## The profile's surname, or the fallback if it has none.
static func of_profile(profile: SaveService) -> String:
	return or_fallback(Profile.read(profile).surname)


## The surname, or the name book's fallback if it is empty.
static func or_fallback(surname: String) -> String:
	return RunNames.BOOK.fallback_surname if surname.is_empty() else surname


## Saves a new surname to the profile, leaving the rest unchanged. Returns false and writes
## nothing if the surname is refused or the write fails.
static func change(profile: SaveService, surname: String) -> bool:
	if not refusal(surname).is_empty():
		return false
	var data: ProfileData = Profile.read(profile)
	data.surname = surname
	return Profile.write(profile, data) == OK


## A full name such as "Jianguo Wang", or the surname alone if there is no given name.
static func full_name(given: String, surname: String) -> String:
	if given.is_empty():
		return surname
	return TranslationServer.translate("name.full").format({"given": given, "surname": surname})
