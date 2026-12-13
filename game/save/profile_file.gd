class_name ProfileFile
extends RefCounted
## Writes entries into the family's file as soon as an offence is acted on, so quitting does
## not avoid it. An entry is filed once per key, and each new entry adds corruption. Nothing
## here removes an entry.


## Files the entry and adds its corruption in one write. Returns OK if the entry was new
## and the write succeeded, ERR_ALREADY_EXISTS (nothing written) if its key is already
## filed, or the write's error.
static func add(
	profile: SaveService, entry: FileEntry, params: BooksParams = RunBooks.DEFAULT_PARAMS
) -> Error:
	var data: ProfileData = Profile.read(profile)
	if data.has_entry(entry.key):
		return ERR_ALREADY_EXISTS
	data.file.append(entry)
	data.corruption = corrupted(data.corruption, params)
	return Profile.write(profile, data)


## Corruption after one more entry: the entry's amount scaled by (1 + growth * corruption /
## 100), as CorruptionEvents does for every event, clamped.
static func corrupted(corruption: float, params: BooksParams = RunBooks.DEFAULT_PARAMS) -> float:
	var growth: float = CorruptionEvents.DEFAULT_PARAMS.growth
	var value: float = clampf(corruption, 0.0, CorruptionEvents.MAX_VALUE)
	var step: float = params.entry_corruption * (1.0 + growth * value / CorruptionEvents.MAX_VALUE)
	return clampf(value + step, 0.0, CorruptionEvents.MAX_VALUE)


## The entries currently in the profile's file.
static func entries(profile: SaveService) -> Array[FileEntry]:
	return Profile.read(profile).file
