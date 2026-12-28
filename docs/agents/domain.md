# Domain documentation

The macOS overlay and optional Chrome extension share a single domain for Hearthstone mulligan recommendations.

Before exploring the code, read `GLOSSARY.md` at the repository root and any relevant architecture decision records (ADRs) in `docs/adr/`. If either is absent, continue without creating placeholders. The [README](../../README.md) explains the current filters and recommendations.

Use the glossary’s terms in issues, tests, code reviews and design discussions. Keep per-card sample counts distinct from matchup game counts. A card’s starting position filter can differ from the player’s position when Auto uses both positions.

Use the `domain-modeling` skill to record agreed terms in `GLOSSARY.md` and architecture decisions in `docs/adr/` as they arise. If a proposal conflicts with an existing ADR, identify the record and explain the conflict before proceeding.
