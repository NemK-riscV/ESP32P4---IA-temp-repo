# boot.S - Super Minimal Boot

.section .flash_header, "a"
.word    0xaedb041d
.word    0xaedb041d

.section .text.start, "ax"
.global _start
_start:
                          # 1. Setup Stack
    li sp, 0x4FFB0000     # Sets the stack pointer near the top of L2MEM.
                          # Stack grows downward: It writes
                          # from 0x4FFB0000 toward 0x4FF00000.
                          # Our minimal boot never actually used the stack
                          # (no `jal`, no interrupt). We need to add UART and
                          # functions, the `sp` will be exercised
                          # and `0x4FFB0000` gives us maximum safe headroom.

                          # 2. Disable RWDT (CONFIG0 = 0 fully disables it)
    li t0, 0x50116000     # Base address
    li t1, 0x50D83AA1     # Unlock code
    sw t1, 0x18(t0)       # Unlock RWDT at offset 0x18
    sw x0, 0x00(t0)       # Write 0 to CONFIG0 (disable)
    sw x0, 0x18(t0)       # Re-lock RWDT

                          # 3. Configure SWD (Auto-feed)
    li t0, 0x50116000     # SWD Base address
    li t1, 0x50D83AA1     # Unlock code
    sw t1, 0x20(t0)       # Unlock SWD at offset 0x20
    lw t2, 0x1C(t0)       # Read SWD_CONFIG at offset 0x1C
    li t1, 0x00040000     # Bit 18: AUTO_FEED_EN
    or t2, t2, t1         # set bit 18 to 1
    sw t2, 0x1C(t0)       # Write back at offset 0x1C
    sw x0, 0x20(t0)       # Re-lock SWD at offset 0x20

                          # 4. Disable TIMG0
    li t0, 0x500C2000     # TIMG0 Base address (TIMG_WDTCONFIG0_REG)
    li t1, 0x50D83AA1     # Unlock code
    sw t1, 0x64(t0)       # Unlock at offset 0x64 (TIMG_WDTWPROTECT_REG)
    sw x0, 0x48(t0)       # Write 0 to offset 0x48 (TIMG_WDTCONFIGO_REG)
    sw x0, 0x64(t0)       # Re-lock at offset 0x64 (TIMG_WDTWPROTECT_REG)

                          # 5. Disable TIMG1
    li t0, 0x500C3000     # TIMG1 Base address (TIMG_WDTCONFIG0_REG)
                          # TIMG_WDTCONFIG0_REG is shared between TIMG0 and
                          # TIMG1

    li t1, 0x50D83AA1     # Unlock code
    sw t1, 0x64(t0)       # Unlock at offset 0x64 (TIMG_WDTWPROTECT_REG)
    sw x0, 0x48(t0)       # Write 0 to offset 0x48 (TIMG_WDTCONFIG1_REG)
    sw x0, 0x64(t0)       # Re-lock at offset 0x64 (TIMG_WDTWPROTECT_REG)

                          # 6. Disable Bus Timeout
    li t0, 0x500E5000     # Base address (HP_SYSTEM_BASE)
    sw x0, 0x120(t0)      # write 0 to offset 0x120
                          # (HP_SYSTEM_HP_CORE_AHB_TIMEOUT_REG)

    # 7. Call main
    call main

    # 8. Infinite safety Loop
1:  j 1b

