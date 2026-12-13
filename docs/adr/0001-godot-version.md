# ADR 0001: Pin Godot 4.7.2

- Status: Accepted (2026-10-30)

## Context

The project needs one Godot version for the editor, export templates and CI. 4.7.2-stable (released 2026-08-18) was the latest stable 4.x release when this was decided. The Godot AI add-on requires 4.7 or newer.

## Decision

- Godot 4.7.2-stable.
- The Compatibility renderer (`gl_compatibility` in `project.godot`): it runs on the widest range of hardware and is enough for a 2D game.

## Consequences

- The editor, export templates and the CI image (`barichello/godot-ci:4.7.2`) must all stay on 4.7.2.
- An upgrade changes this record, CI and the release workflow together.
- Rejected: an older 4.x release, which has no advantage for a new project.
