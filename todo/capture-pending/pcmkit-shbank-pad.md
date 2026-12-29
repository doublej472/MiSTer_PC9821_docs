# The PCMKIT capture run on the Xe10: OPNAX `/J` (pad on OPNA register 0x0E).

- Status: **CAPTURE-PENDING**
- Theme: capture-pending

Step 6 of the kit (`tools/hwprobe/pcm86ovf/mkpcmkit.py`, `OPNAX /J`) remains open (needs a physical pad).
Step 5 (`SHBANK`) is settled (`docs/probes/SHBANK-XE10.TXT`, 33 rows): `0x043D` and `0x043F` are two
independent latches (`rom_bank_43f` always latches `0x043F` bits 3:1 even under `043D=02`; `0x043D` bit 1
selects BIOS-top `02`/`12` vs `rom_bank_43f` `00`/`10`/`18`), and `pc9821_iobus.sv` / `tb_pc9821_iobus` match
all 33 rows (`AFT`, `RE0`, `UND`, `ALT`, `ALU`, `ALX`).

**OPNAX `/J`: the pad on OPNA register 0x0E.** The core shows the pad while 0x0F bit 6 is clear (80 and
00) and FF for C0 and 40, after NP2kai (`sound/fmboard.c:55-71`). MAME shows it only for 80
(`pc9801_86.cpp:90`). The Xe10 has been read only without a pad (FF). Affected: games that read the pad
through the OPNA; none known to use 00.

Run `OPNAX /J > OPNAXJ.TXT` with a pad in port 1, first released, then with button A held. With it held,
NP2kai and the core read EF for 80 and 00. FF for 00 means MAME's rule. FF for 80 means the pad is not wired
to this register.

**Done when:** `OPNAX /J` is captured on the core and the Xe10 with a physical pad, and the rows are in
`tb_pc9821_opna_insl`, failing first where the core differs.
