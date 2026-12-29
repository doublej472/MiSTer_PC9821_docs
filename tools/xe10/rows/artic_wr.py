# M14: Do byte or word writes to ARTIC ports 0x5C-0x5F reset, modify, freeze, or get ignored by
# the free-running 307.2 kHz counter?
# Reads 0x5C (word, bits 15:0) and 0x5E (word, bits 23:16 + high byte) before and twice after each
# byte/word write to 0x5C, 0x5D, 0x5E, and 0x5F.
STEPS = ["title ARTIC 0x5C-0x5F byte and word writes: effect on the 307.2 kHz counter"]
STEPS += ["echo BASELINE", "inw 0x5C", "inw 0x5E", "inw 0x5C", "inw 0x5E",
          "inb 0x5C", "inb 0x5D", "inb 0x5E", "inb 0x5F"]

WRITES = [
    ("OUTB_5C_00", "outb 0x5C 0x00"),
    ("OUTB_5D_00", "outb 0x5D 0x00"),
    ("OUTB_5E_00", "outb 0x5E 0x00"),
    ("OUTB_5F_00", "outb 0x5F 0x00"),
    ("OUTB_5C_FF", "outb 0x5C 0xFF"),
    ("OUTW_5C_0000", "outw 0x5C 0x0000"),
    ("OUTW_5E_0000", "outw 0x5E 0x0000"),
    ("OUTW_5C_A55A", "outw 0x5C 0xA55A"),
    ("OUTW_5E_5AA5", "outw 0x5E 0x5AA5"),
]

for label, cmd in WRITES:
    STEPS += [
        f"echo {label}",
        "inw 0x5C",
        "inw 0x5E",
        cmd,
        "inw 0x5C",
        "inw 0x5E",
        "inw 0x5C",
        "inw 0x5E",
    ]
