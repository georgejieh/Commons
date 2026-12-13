class_name BalanceSetup
extends RefCounted
## Settings and timing of a balance harness run, shown at the top of its report.

## Seeds that every strategy finished.
var seeds: int = 0
var first_seed: int = 0
var stake: int = 0
## Time budget in minutes; 0 for none.
var minutes: float = 0.0
var jobs: int = 1
var wall_seconds: float = 0.0
## Deals an Expert villager sampled; 0 for the game's default.
var expert_samples: int = 0
