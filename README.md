# PC-9821 Xe10 Hardware Documentation, Probes, and Dev Tools

Companion repository to [MiSTer_PC9821](https://github.com/doublej472/MiSTer_PC9821). Holds the
real-hardware PC-9821Xe10 probe captures, developer documentation, backlog tracker, and
verification/analysis tooling split out from the core repository so the core repo stays focused on
RTL, Verilator benches, user documentation, and basic build/image tools.

## Contents

| path | contents |
|---|---|
| `docs/probes/` | Raw captures from a real PC-9821Xe10 and conformance CSVs (never edited) |
| `docs/dev/` | Architecture notes, build/fitting/testing guides, policies, and vendoring contracts |
| `docs/CONTRIBUTING.md` | Contributor guide and Single-Cycle Event Discipline summary |
| `TODO.md`, `todo/` | Open work items indexed by theme |
| `tools/hwprobe/` | DOS/real-mode probe programs built for the reference Xe10 |
| `tools/xe10/` | Linux SSH and audio capture runners for the reference Xe10 |
| `tools/fit/`, `tools/timing/` | Quartus seed sweeps, fit area/metrics, STA census and CDC/SDC audits |
| `tools/formal/`, `tools/equiv/` | SymbiYosys formal harnesses and equivalence checks |
| `tools/debug/`, `tools/unwedge/` | Debug-log/telemetry/CD-log decoders and scaler unwedge core builder |
| `tools/check/`, `tools/gen/` | Citation/todo/contract checkers and probe-capture vector regenerators |

## Pairing with the core repository

Place this checkout beside the core repository ([MiSTer_PC9821](https://github.com/doublej472/MiSTer_PC9821),
default sibling folder `../PC9821_docs` as seen from the core checkout), or point the core repo's optional
tools at it with `PC9821_DOCS=/path/to/PC9821_docs`.

Note that many scripts under `tools/` (`tools/hwprobe/Makefile`, `tools/fit/`, `tools/timing/`,
`tools/formal/`, `tools/unwedge/`, `tools/check/`, `tools/gen/`, and `tools/xe10/*core.py`) operate on
core RTL, `build_profile.py`, `src/`, `sys/`, or `tests/` and expect a paired checkout of
[MiSTer_PC9821](https://github.com/doublej472/MiSTer_PC9821).
