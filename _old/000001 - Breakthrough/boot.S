# boot.S - RWDT Timeout Cleared + SWD Auto-Feed

.section .flash_header, "a"
.word    0xaedb041d
.word    0xaedb041d

.section .text.start, "ax"
.global _start
_start:
    # 1. Setup Stack
    li sp, 0x4FFB0000

    # 2. Disable RWDT
    li t0, 0x50116000
    li t1, 0x50D83AA1
    sw t1, 0x18(t0)       # Unlock RWDT

    lw t2, 0x00(t0)       # Read CONFIG0
    li t1, 0x7FFFFFFF     # Mask to clear bit 31 (EN)
    and t2, t2, t1
    sw t2, 0x00(t0)       # Write back (clear bit 31)

    sw x0, 0x04(t0)       # Clear Stage 0 Timeout (CONFIG1)
    sw x0, 0x08(t0)       # Clear Stage 1 Timeout (CONFIG2)
    sw x0, 0x0C(t0)       # Clear Stage 2 Timeout (CONFIG3)
    sw x0, 0x10(t0)       # Clear Stage 3 Timeout (CONFIG4)

    sw x0, 0x18(t0)       # Re-lock RWDT

    # 3. Configure SWD (Auto-feed)
    li t0, 0x50116000
    li t1, 0x50D83AA1
    sw t1, 0x20(t0)       # Unlock SWD

    li t1, 0x80000000     # Bit 31: SWD_FEED
    sw t1, 0x1C(t0)       # Feed SWD first

    lw t2, 0x1C(t0)       # Read SWD_CONFIG
    li t1, 0x00040000     # Mask to set bit 18 (AUTO_FEED_EN)
    or t2, t2, t1
    sw t2, 0x1C(t0)       # Write back

    sw x0, 0x20(t0)       # Re-lock SWD

    # 4. Disable TIMG0
    li t0, 0x500C2000
    li t1, 0x50D83AA1
    sw t1, 0x64(t0)
    lw t2, 0x48(t0)
    li t1, 0x7FFFFFFF
    and t2, t2, t1
    sw t2, 0x48(t0)
    sw x0, 0x64(t0)

    # 5. Disable TIMG1
    li t0, 0x500C3000
    li t1, 0x50D83AA1
    sw t1, 0x64(t0)
    lw t2, 0x48(t0)
    li t1, 0x7FFFFFFF
    and t2, t2, t1
    sw t2, 0x48(t0)
    sw x0, 0x64(t0)

    # 6. Disable Bus Timeout
    li t0, 0x500E5000
    li t1, 0
    sw t1, 0x120(t0)

    # 7. Enable UART0 Clocks
    li t0, 0x500E6000
    lw t1, 0x1C(t0)
    li t2, (1 << 7)
    or t1, t1, t2
    sw t1, 0x1C(t0)
    lw t1, 0x18(t0)
    li t2, (1 << 18)
    or t1, t1, t2
    sw t1, 0x18(t0)

    # 8. Configure IO_MUX for GPIO38
    li t0, 0x500E1000
    addi t0, t0, 0x9C
    li t1, 0x1200
    sw t1, 0(t0)

    # 9. Enable GPIO38 Output
    li t0, 0x500E0000
    li t1, 0x40
    sw t1, 0x28(t0)

    # 10. UART0 Init
    li t0, 0x500CA000
    li t1, 347
    sw t1, 0x14(t0)
    li t1, 0x16
    sw t1, 0x20(t0)
    li t1, 1
    sw t1, 0x98(t0)

    # 11. Print 'A' forever
    li t2, 'A'
print_loop:
    sw t2, 0x00(t0)
    j print_loop


