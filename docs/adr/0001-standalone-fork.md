# ADR 0001: the fork stands on its own

- Status: accepted
- Date: 2026-12-10

## Context

StellarVisor was forked from [estebanarosemena/StellarVisor](https://github.com/estebanarosemena/StellarVisor)
into alexshlag/stellar-visor. The original is actively developed (2.2.0 released 2026-12-05, daily commits).
The fork's purpose is full optimisation for Linux/NixOS/Wayland, plus its own design direction and features
(see docs/fork-charter.md). A fork of an active upstream must decide how it relates to it, or the divergence
becomes unmanageable by accident rather than by choice.

## Decision

- **alexshlag/stellar-visor is our upstream.** Day-to-day development happens here.
- **The original is a parallel, independent process.** We do not merge from it on a schedule. We look at it;
  when something there is interesting, we consider it and take it as individual cherry-picks as needed.
- **No upstream pull requests for now.** The owner is not yet sure the fork's direction has value for other
  users; that question is revisited separately.
- **If the fork proves itself**, it is presented to the world as an independent, not-fully-compatible fork —
  not as a patch set of the original.

## Consequences

- No merge-conflict budget against the original: updates from it are manual cherry-picks, evaluated one by one.
- Upstream bug fixes and new viewers reach us only when someone chooses to take them; the fork owns the cost
  of any drift it accepts.
- Areas we change deeply (design layer, network features) will simply differ from the original; this is intended.
- The "present it to the world" outcome keeps both histories readable: the fork's own commits tell its own story.