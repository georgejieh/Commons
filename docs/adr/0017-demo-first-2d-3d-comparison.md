# ADR 0017: Demo first, 2D only

- Status: Accepted (2026-11-03). Revised 2026-11-04: the 3D table is dropped.

## Context

A playable demo was wanted early, with two candidate tables to compare: the full-2D table the design had chosen, and a 3D table built from Blender models. Building every planned screen, dread layer and voice first would have delayed anything playable.

## Decision

Build a one-Year demo first (3 Sets, a state store and about 10 Cadres), pulling in only what it needs: the table, hand, play controls, scoring, a minimal shop and the Cadres and debuffs the current hooks support.

- The table is a view of one game layer (`RunController` and `HandModel`), so a second view could share it. Menus and other screens are 2D in any case.
- Demo-only work is tagged `DEMO` in commit messages.
- Dev-only autoloads are allowed by the autoload check, because export presets exclude the Godot AI add-on that provides one.

The 3D table was an experiment against the 2D decision. After the 2D demo was played it was judged good enough, and the 3D table was dropped before any of it was built. The 3D export preset is removed and Blender is not a dependency.

## Consequences

- The full-2D table stands. Art follows [ADR 0015](0015-art-direction.md).
- The presentation layer stays separate from game state, so a different table view remains possible, but none is planned.
- Rejected: building the whole table, dread layers and voices before any demo.
