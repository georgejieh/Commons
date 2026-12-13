class_name NeedAudit
extends RefCounted
## Checks declared needs before a Commons split. Each declaring seat rolls a die on the
## audit stream; a roll at or below the audit faces checks its claim. A checked claim above
## the true need is a caught lie and counts as 0 in the split.


## Number of die faces that trigger an audit this split, from 0 to `max_faces`.
static func faces(state: RunState, params: AuditParams, stack: ModifierStack) -> int:
	var base: int = params.base_faces
	if informer_present(state, params):
		base += params.informer_faces
	var context: AuditContext = AuditContext.new(base)
	stack.run_audit(context)
	return clampi(context.faces, 0, mini(params.max_faces, params.die_sides))


## Chance, 0 to 1, that each declaration is checked: faces over die sides.
static func chance(state: RunState, params: AuditParams, stack: ModifierStack) -> float:
	return float(faces(state, params, stack)) / maxi(params.die_sides, 1)


## True when an informer family is seated or active on the roster.
static func informer_present(state: RunState, params: AuditParams) -> bool:
	for family_id: String in state.table:
		if params.informer_families.has(family_id):
			return true
	for entry: RosterEntry in state.roster:
		var active: bool = entry.status == RosterEntry.Status.ACTIVE
		if active and params.informer_families.has(entry.family_id):
			return true
	return false


## Checks each declaration in place: `needs[i]` becomes 0 when `seats[i]` is caught.
## Every seat rolls once whether or not it lied. Rolls are logged as AUDIT_ROLLED (value
## the face, amount the audit faces), all before any AUDITED. Returns the caught seats.
## `shown_faces` overrides the face shown for a seat's roll; the stream still rolls.
static func run(
	seats: Array[int],
	needs: PackedInt64Array,
	true_need: int,
	audit_faces: int,
	sides: int,
	stream: RandomStream,
	events: Array[RunEvent],
	shown_faces: PackedInt32Array = PackedInt32Array()
) -> Array[int]:
	var rolls: PackedInt64Array = PackedInt64Array()
	for index: int in seats.size():
		var seat: int = seats[index]
		var face: int = stream.next_int(1, sides)
		if index < shown_faces.size():
			face = shown_faces[index]
		rolls.append(face)
		events.append(RunEvent.new(RunEvent.Type.AUDIT_ROLLED, seat, face, float(audit_faces)))
	var caught: Array[int] = []
	for index: int in seats.size():
		if rolls[index] > audit_faces:
			continue
		var lied: bool = needs[index] > true_need
		events.append(RunEvent.new(RunEvent.Type.AUDITED, seats[index], 1 if lied else 0))
		if lied:
			needs[index] = 0
			caught.append(seats[index])
	return caught
