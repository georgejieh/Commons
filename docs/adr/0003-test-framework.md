# ADR 0003: gdUnit4 for tests

- Status: Accepted (2026-10-30)

## Context

The project needs one headless command that runs every test and exits non-zero on failure.

## Decision

gdUnit4 v6.2.2 (MIT), vendored in `addons/gdUnit4` and run through `tools/test.sh`, which CI also uses. Its compatibility table stops at Godot 4.7.1, so it was tested directly against 4.7.2.

## Consequences

- Each gdUnit4 upgrade needs a re-check against the pinned Godot version ([ADR 0001](0001-godot-version.md)).
- The add-on is excluded from exports. The command-line runner does not use its update checker or editor UI.
- Rejected: a hand-written `SceneTree` runner, which has no dependency but no assertions, mocks or reports.
