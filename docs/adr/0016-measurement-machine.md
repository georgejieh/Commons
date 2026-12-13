# ADR 0016: The development PC as the early measurement machine

- Status: Accepted (2026-11-03). Superseded by [ADR 0036](0036-minimum-spec.md) for every budget.

## Context

Several early table features had to meet performance budgets "on minimum spec", but the minimum-spec machine was not yet defined.

## Decision

The development PC stood in as minimum spec for those features. A feature passed once it met its budget there, and each measurement was recorded with the machine it ran on.

The development PC: Intel Core i7-6700K at 4.0 GHz, NVIDIA GeForce GTX 1060 6 GB, 32 GB RAM, Windows 10 Pro 19045. It is faster than a low-power laptop with integrated graphics, especially the GPU.

## Consequences

- Early features did not wait on hardware.
- [ADR 0036](0036-minimum-spec.md) defines the real minimum-spec machines and re-measures every budget there. A result that misses on those machines is a performance fix, not a regression of the earlier work.
- Rejected: leaving the features blocked until the real definition; defining the minimum spec early.
