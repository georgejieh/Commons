class_name BalanceParams
extends Resource
## Numbers the balance strategies play by, and the harness's own limits. The harness loads
## balance_params.tres, which holds only values that differ from these defaults. The game
## never reads it.

## Coupons the mixed player keeps back at the state store.
@export var kept_back: int = 0
## The mixed player buys at the black market only while Resentment is under this.
@export var resentment_limit: int = 40
## How much more than the true need the mixed player claims, in percent, while at most
## `over_claim_faces` faces of the audit die trigger an audit.
@export var over_claim_percent: int = 50
@export var over_claim_faces: int = 1
## Campaigns collective and mixed never use.
@export var shunned_campaigns: Array[String] = ["anonymous_letter", "seizure_notice"]
## Campaigns that give cards away use the lowest cards; every other Campaign that takes
## cards uses the highest.
@export var giving_campaigns: Array[String] = ["mutual_aid"]
## Collective Campaigns are used only when they help: Relief Grain once Famine is at least
## `relief_famine_at`, Self-Criticism once Resentment is at least `criticism_resentment_at`,
## and never when its Denunciation would kill the meter.
@export var relief_famine_at: int = 6
@export var criticism_resentment_at: int = 6
## Commands one run may send before it fails as stuck.
@export var max_commands: int = 50000
## The run's start time, fixed so the run ID, and so the run, is the same each time.
@export var start_time: int = 1_763_200_000
## The household every run starts as.
@export var household: String = "poor_peasants"
