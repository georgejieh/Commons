# ADR 0018: Hidden corruption

- Status: Accepted (2026-11-04).

## Context

The Famine and Denunciation meters rise and fall within a run, so the board can recover from them. The art direction ([ADR 0015](0015-art-direction.md)) already makes every asset propaganda distorted by horror. The game needs a longer arc: it starts nearly normal, with a slight dark undertone, and gets darker and stranger as the player's harm builds across a playthrough and across playthroughs, until it is full cosmic horror. Cookie Clicker's slow reveal is the reference.

## Decision

- **One hidden value for the profile.** Corruption runs from 0 to 100 (`ProfileData.CORRUPTION_MAX`) and is stored in the profile save, one value for all runs. Harm from earlier runs carries forward.
- **Only harm the player causes raises it.** `CorruptionEvents` detects the events at the end of each Quota from the Quota's log and the run state: declaring a need above the true one, being caught lying in an audit, bombing the other peasant, using a hostile Campaign, holding the landlord seat in every round of the Quota, buying at the black market while Famine is high, the village starving while the player holds a surplus of coupons, and a family sent to reeducation after the player bombed or denounced it. The same act by an AI villager does not count.
- **Exponential, with heavier events.** Each event adds `weight * (1 + growth * corruption / 100)`. The same harm moves the value faster as corruption builds, and severe events weigh more. The weights, growth, coupon threshold and hostile Campaigns are in `data/run/corruption.tres` (`CorruptionParams`).
- **Ten stages.** The look changes every 10 points, stages 0 to 9 (`BoardState.CORRUPTION_STAGES`). Stage 0 is propaganda with a slight undertone; stage 9 is the full cosmic horror of ADR 0015. Key assets have a variant per stage (backdrops, card back, Cadre art, paper, interface chrome), and `ArtStages` picks the file for a stage. [art/STYLE.md](../../art/STYLE.md) defines the stages, and `audio/music/CUES.md` the music cues per stage.
- **Meters sit on top.** Famine and Denunciation still decay the board within a run, starting from the current stage (`BoardState.set_inputs`).
- **Reset.** The collective ending resets corruption to 0 ([ADR 0025](0025-meta-progression.md)). Nothing else lowers it, and a new profile starts at 0.
- **Hidden.** No bar, number or hint shows corruption. Development builds have a debug override to view each stage.
- **Portraits from memory.** A family's memory of the player picks the expression of its generation's portrait (grudge, debts, favours owed, what the player did to it), and the corruption stage distorts the chosen face. A family has one base face, a few memory expressions and per-stage overlays, not a full set of variants.
- **Horror rules.** The layer never lies about game state, except where [ADR 0022](0022-the-file-and-unofficial-builds.md) says otherwise. The horror-intensity setting (`horror_intensity`) caps how much of the stage is shown. The never-used list of ADR 0015 applies.

## Consequences

- The profile save stores corruption, and each listed event must leave a player-caused record that `CorruptionEvents` can read. The run state keeps the Quota's events until the profile applies them once.
- Stages multiply the art budget, so the style guide fixes all ten before large-scale art is made.
- Rejected: one value per run (earlier harm would not carry forward); showing the value to the player (it would turn into a score to manage).
