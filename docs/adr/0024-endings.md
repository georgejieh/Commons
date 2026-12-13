# ADR 0024: Endings and epilogues

- Status: Accepted (2026-11-15).

## Context

The design gives a grid of six endings and says a "mostly collective" run earns a rare variant of The Secret Contract. It does not say what counts as a high meter, what breaks a tie, what "mostly collective" measures, what a run that dies shows, or how a villager's memory becomes a line of text.

## Decision

An ending is for a run that survives its last Year. `Endings.outcome` chooses it from the final `RunState` alone, so the ending screen can be rebuilt from a save.

- **Class.** Landlord if the player was landlord in at least half of the rounds played in the final Year, peasant otherwise. The landlord seat is cleared when each Quota ends, so two counters in `RunState`, reset at each Year's start, keep the rounds played and the rounds as landlord. One last round does not decide the class.
- **Meter in its high band.** A meter is high at or above `high` in `data/run/meters.tres`. If both are high, the larger value decides, and Denunciation decides a tie.

| Ending | Class | Meters |
| --- | --- | --- |
| The Secret Contract | Peasant | Neither high |
| The Commons | Peasant | Neither high, and the collective condition |
| Lean Years | Peasant | Famine high |
| Labeled | Peasant | Denunciation high |
| The Benevolent Landlord | Landlord | Neither high |
| Full Granary, Empty Village | Landlord | Famine high |
| Struggled | Landlord | Denunciation high |

- **Collective condition.** The Commons replaces The Secret Contract when the run ends with Resentment at or below `collective_resentment` and both meters below their `mid` threshold. Black-market purchases, private Cadres, scoring stamped cards, holding the landlord seat, overfulfilling a Quota and some Campaigns raise Resentment and nothing lowers it, so a low final Resentment measures a run played through the collective without standing out. Values are in `data/run/endings.tres` (`EndingParams`).
- **Death.** A run that dies gets no ending and no epilogue: a short record, `death_famine` or `death_denunciation`. The meter is read from the saved meters, Denunciation first if both are at their death threshold.
- **Epilogues.** Every family in the roster that is not dead is named in exactly one line. Families that would get the same line share it, their surnames joined in roster order, so a village of fourteen reads as a short record and not the same sentence four times. A family in reeducation or deposed gets the line for that state. Every other family gets a line chosen by the ending and by its disposition, read from the family's memory of the player (`VillageMemory`, `MemoryParams`): warm if its weighted grudge is below zero, bitter if its `pull` is at or above `bitter_pull`, wary otherwise (including a family with no history). Lean Years and Full Granary, Empty Village add one line naming the dead families.
- **Text.** Endings, deaths and epilogue lines are keys in `data/strings/strings.csv` (`ending.*`, `epilogue.*`). Lines are templates with `{name}` (one surname or several joined) and `{surname}` (the player's), and read the same for one family or several. The voice is a plain past-tense record, with each ending stating its cost as a fact and stopping. Chinese characters appear only as decoration (`seals` in `EndingParams`: Struggled's card reads 斗地主).
- **Historical note.** The Secret Contract and The Commons end with one line (`ending.note.xiaogang`) on the 1978 agreement of eighteen households in Xiaogang, Anhui, to farm their team's land by household, endorsed by the central government in 1982. It is the game's one historical anchor. The Secret Contract's text takes two details from the published agreement: it was marked with fingerprints and seals, and it pledged that the team's leaders' children would be raised if the leaders were jailed or executed. Whether the sheet in the museum is the original is disputed, so the note describes the agreement, not the artifact.

## Consequences

- The ending screen shows the title and text, the two meters, the epilogue lines in turn, and the way back to the title.
- The profile stores the ending's ID ([ADR 0025](0025-meta-progression.md)).
- Tests reach all seven endings and both deaths, and check that every surviving villager gets exactly one line.
- Rejected: reading class from the final round (one round should not decide it); one epilogue line per family (repeats).
