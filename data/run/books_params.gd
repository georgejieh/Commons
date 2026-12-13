class_name BooksParams
extends Resource
## Limits for the figures reported from outside the game: how much they may raise Quota targets
## and shop prices over a run, what each figure's field can hold, and what each family-file
## entry costs every later run.

## Most that corrections can raise every later Quota target over a run, in percent of the
## target before them (900 is ten times). With the file's doubling and the norm's steps, targets
## stay within `Scorer.MAX_SCORE`.
@export var norm_cap_percent: int = 900
## Most that corrections can raise both shops' prices over a run, in percent.
@export var price_cap_percent: int = 900
## Most coupons a figure can report. Six digits; larger reports are clamped.
@export var coupons_max: int = 999_999
## Most overfulfilment steps the norm figure can report.
@export var norm_steps_max: int = 999
## Percent of their base by which every run's targets rise for each entry in the family's file,
## up to `entry_cap_percent`.
@export var entry_percent: int = 10
## Most the entries can raise a run's targets, in percent of their base.
@export var entry_cap_percent: int = 100
## Corruption each entry adds when written, before the growth that makes each act cost more as
## corruption rises (`CorruptionParams.growth`).
@export var entry_corruption: float = 5.0
