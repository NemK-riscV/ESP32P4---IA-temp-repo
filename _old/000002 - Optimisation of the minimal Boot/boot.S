# boot.S - Minimal Boot (No UART)

.section .flash_header, "a"
.word    0xaedb041d
.word    0xaedb041d

.section .text.start, "ax"
.global _start
_start:
    # 1. Setup Stack
    li sp, 0x4FFB0000

    # 2. Disable RWDT (LP Watchdog)
    li t0, 0x50116000
    li t1, 0x50D83AA1
    sw t1, 0x18(t0)       # Unlock RWDT
    sw x0, 0x00(t0)       # Write 0 to CONFIG0 (disable)
    sw x0, 0x04(t0)       # Clear timeout 0
    sw x0, 0x08(t0)       # Clear timeout 1
    sw x0, 0x0C(t0)       # Clear timeout 2
    sw x0, 0x10(t0)       # Clear timeout 3
    sw x0, 0x18(t0)       # Re-lock RWDT

    # 3. Configure SWD (Super Watchdog - Auto-feed)
    li t0, 0x50116000
    li t1, 0x50D83AA1
    sw t1, 0x20(t0)       # Unlock SWD
    li t1, 0x80000000     # Bit 31: SWD_FEED
    sw t1, 0x1C(t0)       # Feed SWD
    lw t2, 0x1C(t0)
    li t1, 0x00040000     # Bit 18: AUTO_FEED_EN
    or t2, t2, t1
    sw t2, 0x1C(t0)       # Enable auto-feed
    sw x0, 0x20(t0)       # Re-lock SWD

    # 4. Disable TIMG0 (HP Watchdog 0)
    li t0, 0x500C2000
    li t1, 0x50D83AA1
    sw t1, 0x64(t0)
    sw x0, 0x48(t0)       # Write 0 to CONFIG0
    sw x0, 0x64(t0)

    # 5. Disable TIMG1 (HP Watchdog 1)
    li t0, 0x500C3000
    li t1, 0x50D83AA1
    sw t1, 0x64(t0)
    sw x0, 0x48(t0)       # Write 0 to CONFIG0
    sw x0, 0x64(t0)

    # 6. Disable Bus Timeout
    li t0, 0x500E5000
    sw x0, 0x120(t0)

    # 7. Infinite Loop
1:  j 1b

