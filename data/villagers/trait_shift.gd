class_name TraitShift
extends Resource
## A family trait that changes with a run meter: while the meter is in the band or above it, the
## family plays with this level of the trait instead of its own. Any family may carry shifts, so
## an expansion's family needs no new code.

## A meter ID as `RunMeters` names them: "famine" or "denunciation".
@export var meter: String = "famine"
## The band of the meter from which the shift holds, and above.
@export var band: MeterBands.Band = MeterBands.Band.HIGH
## One of the five personality traits, as `VillageDrift.TRAITS` names them.
@export var trait_name: String = "honesty"
## The level the trait takes while the shift holds.
@export var level: Personality.Level = Personality.Level.LOW
## String key of the dossier line shown once the player has seen the shift at work: {count} is
## the times seen, {at} the least value of the band.
@export var seen_key: String = ""
