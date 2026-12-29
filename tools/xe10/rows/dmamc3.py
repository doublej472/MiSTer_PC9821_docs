# M8: Does DMAC Master Clear (port 0x1B) clear latched TC status bits (0x11 bits 3:0) and pending
# software requests (port 0x13, status bits 7:4)?
# Uses BLOCK verify mode (0x80 | ch) so a software request runs the full 4-byte transfer to TC
# (count 0x0003 -> 0xFFFF), and uses Command Register bit 2 (0x11 = 0x44, Controller Disable +
# active-low DREQ) to hold a software request pending without executing it (8237A software
# requests ignore the channel mask register).
# Put back: all channels masked, command=0x00, flip-flop cleared, bank registers as found.
BANK = {0: 0x27, 1: 0x21, 2: 0x23, 3: 0x25}
STEPS = ["title DMAC 0x1B Master Clear with live TC bits (0x11[3:0]) and pending software requests (0x13)"]
for ch, port in BANK.items():
    STEPS.append(f"save bk{ch} 0x{port:X}")


def prog_ch(ch, mode_hi=0x80, cmd=0x40, cnt=3):
    return [
        "outb 0x1F 0x0F",
        f"outb 0x11 0x{cmd:02X}",
        f"outb 0x17 0x{mode_hi | ch:02X}",
        f"outb 0x{BANK[ch]:X} 0x0A",
        "outb 0x19 0x00",
        f"outb 0x{1 + 4 * ch:X} 0x{0x10 + ch:02X}",
        f"outb 0x{1 + 4 * ch:X} 0x{0x90 + ch:02X}",
        f"outb 0x{3 + 4 * ch:X} 0x{cnt & 0xFF:02X}",
        f"outb 0x{3 + 4 * ch:X} 0x{(cnt >> 8) & 0xFF:02X}",
    ]


def rd_cnt(ch):
    return ["outb 0x19 0x00", f"inb 0x{3 + 4 * ch:X}", f"inb 0x{3 + 4 * ch:X}"]


# Drain any stale TC bits and confirm clean baseline under command=0x40.
STEPS += ["echo BASELINE", "outb 0x1F 0x0F", "outb 0x11 0x40", "inb 0x11", "inb 0x11"]

# 1a. Positive control for TC: ch0 block-verify (mode 0x80), count=3, trigger via sw_req (0x13=0x04).
# Check count wrapped to 0xFFFF WITHOUT reading 0x11, then read 0x11 twice (expect 0x01 then 0x00).
STEPS += ["echo TC_CONTROL"] + prog_ch(0, mode_hi=0x80, cmd=0x40, cnt=3) + [
    "outb 0x13 0x04",
] + rd_cnt(0) + ["inb 0x11", "inb 0x11"]

# 1b. Live TC across Master Clear (0x1B): repeat ch0 block-verify, confirm count=0xFFFF WITHOUT
# reading 0x11, then write 0x1B and read 0x11 immediately (0xF0 = TC cleared; 0xF1 = TC survived).
STEPS += ["echo TC_THEN_MC"] + prog_ch(0, mode_hi=0x80, cmd=0x40, cnt=3) + [
    "outb 0x13 0x04",
] + rd_cnt(0) + ["outb 0x1B 0x00", "inb 0x11", "outb 0x11 0x40", "inb 0x11"]

# 2a. Positive control for pending sw_req: disable controller (0x11=0x44), program ch1 block-verify
# (count=3), assert sw_req (0x13=0x05), read 0x11 (expect bit 5 = 0x20) and count (still 0x0003),
# then enable controller (0x11=0x40) and confirm ch1 runs to 0xFFFF and sets TC bit 1 (0x02).
STEPS += ["echo SWREQ_CONTROL"] + prog_ch(1, mode_hi=0x80, cmd=0x44, cnt=3) + [
    "outb 0x13 0x05",
    "inb 0x11",
] + rd_cnt(1) + [
    "outb 0x11 0x40",
    "inb 0x11",
] + rd_cnt(1) + ["inb 0x11"]

# 2b. Pending sw_req across Master Clear (0x1B): disable controller (0x11=0x44), assert sw_req
# (0x13=0x05), confirm 0x11 reads 0x20, write 0x1B, set 0x11=0x40, read 0x11 and ch1 count
# (0x0003 + 0x11=0x00 means 0x1B cleared sw_req; 0xFFFF + 0x11=0x02 means sw_req survived).
STEPS += ["echo SWREQ_THEN_MC"] + prog_ch(1, mode_hi=0x80, cmd=0x44, cnt=3) + [
    "outb 0x13 0x05",
    "inb 0x11",
    "outb 0x1B 0x00",
    "outb 0x11 0x40",
    "inb 0x11",
] + rd_cnt(1) + ["inb 0x11"]

# Restore as found.
STEPS += ["echo RESTORE", "outb 0x1F 0x0F", "outb 0x11 0x00", "outb 0x19 0x00"]
for ch, port in BANK.items():
    for v in range(16):
        STEPS.append(f"ifsave bk{ch} 0x0F 0x{v:02X} outb 0x{port:X} 0x{v:02X}")
STEPS += ["inb 0x11", "inb 0x1F", "inb 0x21", "inb 0x23", "inb 0x25", "inb 0x27"]
