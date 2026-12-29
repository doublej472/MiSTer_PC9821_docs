# CPUSUITE triage packs: same-binary runs on the core and the Xe10.

- Status: **CAPTURE-PENDING**
- Theme: capture-pending

The triage2 pack (`tools/hwprobe/cpusuite/triage2`, built by `gen_cpusuite.py --dir`) is now captured on the
Xe10 (`docs/probes/CPUSUITE-XE10-triage2.TXT`, `PACK=126B55D6`, `bda486=0432`, 13 programs). Neither triage
pack has a core run yet; the original triage pack's z486 side comes from the fork's bench. Rows 1, 4 and 6 of
`todo/cpu/cpusuite-silicon.md` wait on the core-side runs.

**Done when:** triage2 and the original triage pack have run on the core with the same binaries, and the core
captures are committed with the pack's identity in their BEGIN rows.
