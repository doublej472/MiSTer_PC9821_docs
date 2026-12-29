# closed item dma-bank-ports: Does port 0x0439 bit 2 (1 MiB DMA mask) gate the upper
# nibble of the DMA bank ports 0x21/0x23/0x25/0x27 on read, on write, or both?
# Under DOS (0x0439=B4, bit 2 set), KIT14-XE10-DMABK.TXT read low nibble only (FF -> 0F, 5A -> 0A).
# Under Linux (0x0439=B0, bit 2 clear), DMAC_WRAP read 0x27 <- FF as 0xFF!
# Tests ch 0 (0x27) and ch 2 (0x23) with all channels masked; restores 0x0439, 0x27, 0x23 cleanly.
STEPS = [
    "title Port 0x0439 bit 2 effect on DMA bank ports 0x21/0x23/0x25/0x27 read and write width",
    "save p439 0x0439",
    "save b21 0x21",
    "save b23 0x23",
    "save b25 0x25",
    "save b27 0x27",
    "outb 0x1F 0x0F",
    "echo BASELINE",
    "inb 0x0439",
    "inb 0x21",
    "inb 0x23",
    "inb 0x25",
    "inb 0x27",
    # 1. With 0x0439 bit 2 CLEAR (0xB0): write markers to 0x27 and 0x23 and read back.
    "echo BIT2_CLR_WR",
    "outb 0x0439 0xB0",
    "inb 0x0439",
    "outb 0x27 0x5A",
    "inb 0x27",
    "outb 0x27 0xF0",
    "inb 0x27",
    "outb 0x27 0x10",
    "inb 0x27",
    "outb 0x27 0xFF",
    "inb 0x27",
    "outb 0x23 0x5A",
    "inb 0x23",
    "outb 0x23 0xFF",
    "inb 0x23",
    "outb 0x21 0x5A",
    "inb 0x21",
    "outb 0x25 0x5A",
    "inb 0x25",
    # 2. Now SET 0x0439 bit 2 (0xB4) WITHOUT rewriting banks: read 0x27, 0x23, 0x21, 0x25.
    # If reads drop to 0F/0A, bit 2 masks the READ path (or clears the upper latch).
    "echo BIT2_SET_RD_ONLY",
    "outb 0x0439 0xB4",
    "inb 0x0439",
    "inb 0x27",
    "inb 0x23",
    "inb 0x21",
    "inb 0x25",
    # 3. Clear 0x0439 bit 2 (0xB0) again WITHOUT rewriting banks: did the upper nibble survive?
    "echo BIT2_CLR_SURVIVE",
    "outb 0x0439 0xB0",
    "inb 0x0439",
    "inb 0x27",
    "inb 0x23",
    "inb 0x21",
    "inb 0x25",
    # 4. Set 0x0439 bit 2 (0xB4), write 0xA5 to 0x27 and 0x3C to 0x23, read under B4,
    # then clear bit 2 (0xB0) and read again (tests whether writes under B4 store upper nibble!).
    "echo BIT2_SET_WR_THEN_CLR",
    "outb 0x0439 0xB4",
    "outb 0x27 0xA5",
    "outb 0x23 0x3C",
    "inb 0x27",
    "inb 0x23",
    "outb 0x0439 0xB0",
    "inb 0x27",
    "inb 0x23",
    # 5. Restore all ports as found.
    "echo RESTORE",
    "outb 0x0439 0xB0",
]
for port, name in [(0x21, "b21"), (0x23, "b23"), (0x25, "b25"), (0x27, "b27")]:
    for v in range(16):
        STEPS.append(f"ifsave {name} 0x0F 0x{v:02X} outb 0x{port:X} 0x{v:02X}")
STEPS += ["inb 0x0439", "inb 0x21", "inb 0x23", "inb 0x25", "inb 0x27"]
