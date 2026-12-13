class_name RunDefaults
extends RefCounted
## The data resources a run plays by, each preloaded under one name: run parameters, plot
## upgrades, meters, Resentment, free riding, the village and its memory.

## Run parameters.
const PARAMS: RunParams = preload("res://data/run/default_run.tres")
## Plot upgrade prices and limits.
const PLOT_UPGRADES: PlotUpgradeParams = preload("res://data/run/plot_upgrades.tres")
## Famine and Denunciation meter bands and death thresholds.
const METERS: MeterTable = preload("res://data/run/meters.tres")
## How Resentment rises, is capped and converts to Denunciation.
const RESENTMENT: ResentmentParams = preload("res://data/run/resentment.tres")
## Free riding parameters.
const FREE_RIDE: FreeRideParams = preload("res://data/run/free_ride.tres")
## The village's families and youth, and opponents seated per Set.
const VILLAGE: VillageBook = preload("res://data/villagers/village.tres")
## Weights for what the village remembers of the player.
const MEMORY: MemoryParams = preload("res://data/villagers/memory.tres")
