class_name ProfileSeen
extends RefCounted
## Reads and writes the profile's seen list: the tutorial, finished or skipped, and each
## one-time tooltip. Marking the tutorial on a first launch writes the profile's first save.

## Seen-list entry for the tutorial, written when it is finished or skipped.
const TUTORIAL: String = "tutorial"
## Seen-list entries of the one-time tooltips.
const TIPS: Array[String] = ["tip.plot", "tip.debuffs", "tip.memory"]


## True when a profile save or its backup file exists, readable or not.
static func exists(profile: SaveService) -> bool:
	return FileAccess.file_exists(profile.path()) or FileAccess.file_exists(profile.backup_path())


## True when the profile's seen list contains `id`.
static func has(profile: SaveService, id: String) -> bool:
	return Profile.read(profile).seen.has(id)


## Adds `id` to the seen list, leaving the rest of the profile unchanged. Writes nothing if
## it is already there.
static func mark(profile: SaveService, id: String) -> Error:
	var data: ProfileData = Profile.read(profile)
	if data.seen.has(id):
		return OK
	data.seen.append(id)
	return Profile.write(profile, data)


## Ends or skips the tutorial on a first launch: one profile write marking it seen and
## saving `surname`. An empty surname leaves the stored one unchanged.
static func arrive(profile: SaveService, surname: String) -> Error:
	var data: ProfileData = Profile.read(profile)
	if not data.seen.has(TUTORIAL):
		data.seen.append(TUTORIAL)
	if not surname.is_empty():
		data.surname = surname
	return Profile.write(profile, data)
