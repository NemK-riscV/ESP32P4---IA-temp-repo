# boot.S - Super Minimal Boot

.section .flash_header, "a"
.word    0xaedb041d
.word    0xaedb041d

.section .text.start, "ax"
.global _start
.global func_trap_handler
.global func_check_cpu_frequency
.global func_check_clock_control
.global func_check_HP_PMS_permissions
.global func_check_HP_cpu_root_clock

_start:
                          # 1. Setup Stack
    li sp, 0x4FFB0000     # Sets the stack pointer near the top of L2MEM.
                          # Stack grows downward: It writes
                          # from 0x4FFB0000 toward 0x4FF00000.
                          # Our minimal boot never actually used the stack
                          # (no `jal`, no interrupt). We need to add UART and
                          # functions, the `sp` will be exercised
                          # and 0x4FFB0000 gives us maximum safe headroom.

                          # 2. Setting traps

    la t0,func_trap_handler
    ori t0,t0,3
    csrw mtvec,t0

                          # 3. Unlock RWDT (CONFIG0 = 0 fully disables it)
    li t0, 0x50116000     # Base address
    li t1, 0x50D83AA1     # Unlock code
    sw t1, 0x18(t0)       # Unlock RWDT at offset 0x18
    sw x0, 0x00(t0)       # Write 0 to CONFIG0 (disable)
    sw x0, 0x18(t0)       # Re-lock RWDT
   
                          # 4. Configure SWD (Auto-feed)
    li t0, 0x50116000     # SWD Base address
    li t1, 0x50D83AA1     # Unlock code
    sw t1, 0x20(t0)       # Unlock SWD at offset 0x20
    lw t2, 0x1C(t0)       # Read SWD_CONFIG at offset 0x1C
    li t1, 0x00040000     # Bit 18: AUTO_FEED_EN
    or t2, t2, t1         # set bit 18 to 1
    sw t2, 0x1C(t0)       # Write back at offset 0x1C
    sw x0, 0x20(t0)       # Re-lock SWD at offset 0x20

                          # 5. Disable TIMG0
    li t0, 0x500C2000     # TIMG0 Base address (TIMG_WDTCONFIG0_REG)
    li t1, 0x50D83AA1     # Unlock code
    sw t1, 0x64(t0)       # Unlock at offset 0x64 (TIMG_WDTWPROTECT_REG)
    sw x0, 0x48(t0)       # Write 0 to offset 0x48 (TIMG_WDTCONFIGO_REG)
    sw x0, 0x64(t0)       # Re-lock at offset 0x64 (TIMG_WDTWPROTECT_REG)

                          # 6. Disable TIMG1
    li t0, 0x500C3000     # TIMG1 Base address (TIMG_WDTCONFIG0_REG)
                          # TIMG_WDTCONFIG0_REG is shared between TIMG0 and
                          # TIMG1

    li t1, 0x50D83AA1     # Unlock code
    sw t1, 0x64(t0)       # Unlock at offset 0x64 (TIMG_WDTWPROTECT_REG)
    sw x0, 0x48(t0)       # Write 0 to offset 0x48 (TIMG_WDTCONFIG1_REG)
    sw x0, 0x64(t0)       # Re-lock at offset 0x64 (TIMG_WDTWPROTECT_REG)

                          # 7. Enable HP Core AHB Timeout (DEBUG)
    li t0, 0x500E5000     # Base address (HP_SYSTEM_BASE)
    li t1, 0x0001FFFF     # Bit 0 enables timeout; bits 16:1 set threshold to 65535
    sw t1, 0x120(t0)      # Write 0x0001FFFF to HP_SYSTEM_CORE_AHB_TIMEOUT_REG
                          # (HP core0/1 AHB timeout control)

                          # 8. Call main
    call main

                          # 9. Infinite safety Loop
    1:  j 1b




func_check_cpu_frequency:
    
    addi sp,sp,-16
    sw ra,12(sp)
    
    la a1,Boot_chk_HP_cpu_root_clock_msg01
    call func_printstring
    
    li t0,0x4FC00560                 # 0x4FC00560 returns in a0 its bits value
    jalr ra,0(t0)
    call func_printhex
    
    lw ra,12(sp)
    addi sp,sp,16
    
    ret

func_check_clock_control:
    addi sp,sp,-16
    sw ra,12(sp)
    
    li t0,0x5012E804                 #clock control for bloc HP->LP PMS
    lw a0,0(t0)
    call func_printhex
    
    lw ra,12(sp)
    addi sp,sp,16
    
    ret
    

func_check_HP_PMS_permissions:
    addi sp,sp,-16
    sw ra,12(sp)    

    la a1,Boot_chk_HP_cpu_PMS_permissions_msg01
    call func_printstring
    
    li t0,0x5012E808
    lw a0,0(t0)
    call func_printhex
    
    lw ra,12(sp)
    addi sp,sp,16
    
    ret
 
func_check_HP_cpu_root_clock:
    addi sp,sp,-16
    sw ra,12(sp)

    la a1,Boot_chk_HP_cpu_root_clock_msg01
    call func_printstring
        
    li t0,0x50111040
    lw a0,0(t0)
    call func_printhex
    
    lw ra,12(sp)
    addi sp,sp,16
    
    ret

.section .vector_table,"ax"
.balign 64

func_trap_handler:
    
    csrr s0,mcause
    csrr s1,mepc
    csrr s2,mtval
    
    call func_newline
    la a1,trap_detected_msg01
    call func_printstring
    call func_newline

    la a1,trap_handler_mcause_msg01
    call func_printstring
    mv a0,s0
    call func_printhex
    call func_newline

    la a1,trap_handler_mepc_msg01
    call func_printstring
    mv a0,s1
    call func_printhex
    call func_newline

    la a1,trap_handler_mtval_msg01
    call func_printstring
    mv a0,s2
    call func_printhex
    call func_newline

.Ltrap_hang:
    j .Ltrap_hang



