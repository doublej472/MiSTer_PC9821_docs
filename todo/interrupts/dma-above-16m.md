# DMA above 16 MiB: the hardware check and the address a bank write leaves.

- Status: **WORK**
- Theme: interrupts

Writes to 0x0E05, 0x0E07, 0x0E09 and 0x0E0B set address bits 30:24 of DMA channels 0-3, as NP2kai (`io/dmac.c`
`dmac_oe05`); a bank write (0x21-0x27) clears them. Benches: `tb_pc9821_dma_regs`, `tb_pc9821_dmac_autoinit`,
`tb_pc9821_dma_route`, `tb_pc9821_dma_vram`. The likely users are 32-bit drivers (Windows 95's floppy path, a DOS
extender).

- **Read-back: settled.** Each port reads the byte written with bits 6:4 set, bit 7 kept, and a bank write leaves
  it (`docs/probes/LNX-XE10-DMAHI.TXT`: 0x0E09 <- 01 reads 71 before and after 0x23 <- 00, 81 reads F1, 0x0E05 <-
  FF reads FF, 00 reads 70 again). The core follows (`tb_pc9821_dma_regs` rows 30-37). Twice bit 4 read 0 (0x0E05
  as found, and 0x0E07 after 0x0E05 <- FF, both `60`); nothing here explains it.
- **Open: the address and 16 MiB / 0 boundaries.** The core's uPD71071 address register is 31 bits and still
  follows NP2kai: a bank write clears bits 30:24 (`io/dmac.c`), in bound mode 3 a step past 0xFFFFFF carries
  into bits 30:24 (`tb_pc9821_dma_vram` B1), and a decrement from 0 borrows to 0x7FFFFFFF (so the contract proof
  `tools/formal/check_counters_contracts.py` can only state `mem_addr_nx[31] == 0`). `docs/probes/XAUTO2-XE10-DMAK.TXT`
  (DMAK WRAP rows) covers only the 64 KiB and 1 MiB edges. The machine's register keeps its byte across a bank
  write, so a transfer probably uses it, but no capture runs one above 16 MiB, nor shows whether bits 6:4 and 7
  reach the address, whether a carry past 0xFFFFFF changes the byte, or what a decrement below 0 does.

**Xe10 test:** (1) a floppy read into a buffer above 16 MiB, with 0x0E09 written before and after the bank write
(the fitted RAM permitting), and the buffer and 0x0E09 read afterwards; (2) a DMAK probe row (same binary on
the core first) programming a transfer across 0xFFFFFF (bound mode 3, address 0xFFFFFF with count >= 2) and a
decrement channel at address 0.

**Done when:** Windows 95 at RAM Size 64M copies a file to and from a floppy image intact, and the address
above 16 MiB (including bound mode 3 carry past 0xFFFFFF and decrement below 0) follows the captures with
fail-first rows in `tb_pc9821_dma_vram` and the DMAC bench.
