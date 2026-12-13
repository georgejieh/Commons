class_name RunRequest
extends RefCounted
## Describes a new run: its kind, seed, household, stake and lineage, and whether it writes
## the profile. Every run is started from one of these through RunStarter.

## Kind of the demo run.
const DEMO: RunIdentity.Kind = RunIdentity.Kind.DEMO
## Kind of the full run.
const FULL: RunIdentity.Kind = RunIdentity.Kind.FULL
## Kind of the tutorial run: authored, never saved and never written to the profile.
const TUTORIAL: RunIdentity.Kind = RunIdentity.Kind.TUTORIAL

## Which kind of run this is: FULL, DEMO or TUTORIAL.
var kind: RunIdentity.Kind = FULL
## The seed every stream of the run is derived from.
var seed_value: int = 0
## Seconds since the epoch when the run starts; with the seed it makes the run id. 0 uses
## the clock.
var start_time: int = 0
## The household's id, or empty for none. RunStarter refuses one the profile has not
## unlocked.
var household: String = ""
## The stake, from 0. RunStarter refuses one past the highest the profile has unlocked.
var stake: int = 0
## Kind of lineage a run outside the profile inherits. A run that reads the profile uses the
## profile's lineage instead.
var lineage_kind: String = ""
## Values of that lineage, as its kind defines them.
var lineage_values: Dictionary = {}
## Surname of a run outside the profile; empty uses the fallback. A run that reads the
## profile uses the profile's.
var surname: String = ""
## Generation number of a run outside the profile; 0 means the first. A run that reads the
## profile uses the profile's.
var generation: int = 0
## False for a run that must leave the profile unchanged, such as the balance harness.
var writes_profile: bool = true
## Opens every unlock tier, family and stake, as if no profile limited the run. Only the
## balance harness sets it, and only for a run that reads no profile; RunStarter refuses it
## with one.
var all_open: bool = false


func _init(run_kind: RunIdentity.Kind = FULL, seed_in: int = 0, start: int = 0) -> void:
	kind = run_kind
	seed_value = seed_in
	start_time = start
