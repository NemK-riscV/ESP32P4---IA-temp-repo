# main.S
#


.section .text
.global main

main:
    
    addi sp,sp,-32
    sw ra,28(sp)
    
    call func_newline
    la a1,Boot_msg01
    call func_printstring


    ;call func_newline
    ;call func_check_clock_control
    ;call func_newline
    ;call func_check_HP_PMS_permissions
    ;call func_newline
    ;call func_check_cpu_frequency
    ;call func_newline
    ;call func_check_HP_cpu_root_clock
    
    call func_newline                   # newline x2
    call func_newline
    call func_uart_init
    call func_newline
    call func_PSRAM_init
    
                                       # --- TEST MÉMOIRE PSRAM ---
    call func_newline
    la a1, Msg_PSRAM_Test_Start
    call func_printstring
    call func_newline

    # 1. Écriture
    li t0, 0x48000000                  # Adresse de base de la PSRAM
    li t1, 0xDEADBEEF                  # Valeur de test
    sw t1, 0(t0)                       # Écriture

    # 2. Lecture
    lw t2, 0(t0)                       # Relecture

    # 3. Comparaison
    bne t1, t2, .Lpsram_test_fail

    # 4. Succès
    la a1, Msg_PSRAM_Test_Success
    call func_printstring
    j .Lpsram_test_end1

.Lpsram_test_fail:
    la a1, Msg_PSRAM_Test_Fail
    call func_printstring
    mv a0, t2                          # Affiche la valeur lue (qui est fausse)
    call func_printhex
    call func_newline

.Lpsram_test_end1:
                                       # --- FIN TEST ---
                                       
                                       
                                       # --- TEST MÉMOIRE PSRAM (CROISÉ) ---
    call func_newline
    la a1, Msg_PSRAM_Test_Start
    call func_printstring
    call func_newline

    # 1. Écriture à l'adresse A
    li t0, 0x48000000
    li t1, 0xDEADBEEF
    sw t1, 0(t0)

    # 2. Lecture à l'adresse B (1 Mo plus loin)
    li t0, 0x48040000
    lw t2, 0(t0)

    # 3. Vérifier que B ne contient pas la valeur de A
    beq t1, t2, .Lpsram_test_fail_alias

    # 4. Écriture à l'adresse B
    li t3, 0xCAFEBABE
    sw t3, 0(t0)

    # 5. Relecture de A et B
    li t0, 0x48000000
    lw t4, 0(t0)                        # Doit valoir 0xDEADBEEF
    li t0, 0x48040000
    lw t5, 0(t0)                        # Doit valoir 0xCAFEBABE

    # 6. Vérifier l'indépendance
    bne t4, t1, .Lpsram_test_fail_a
    bne t5, t3, .Lpsram_test_fail_b

    # 7. Succès
    la a1, Msg_PSRAM_Test_Success
    call func_printstring
    j .Lpsram_test_end2

.Lpsram_test_fail_alias:
    la a1, Msg_PSRAM_Test_Fail_Alias
    call func_printstring
    mv a0, t2
    call func_printhex
    call func_newline
    j .Lpsram_test_end2

.Lpsram_test_fail_a:
    la a1, Msg_PSRAM_Test_Fail_A
    call func_printstring
    mv a0, t4
    call func_printhex
    call func_newline
    j .Lpsram_test_end2

.Lpsram_test_fail_b:
    la a1, Msg_PSRAM_Test_Fail_B
    call func_printstring
    mv a0, t5
    call func_printhex
    call func_newline

.Lpsram_test_end2:
                                       # --- FIN TEST ---                                       
    

    
    lw ra,28(sp)
    addi sp,sp,32
    

    ret                                # to boot.S infinite ending loop


.section .rodata

.global trap_detected_msg01
.global trap_handler_mcause_msg01
.global trap_handler_mepc_msg01
.global trap_handler_mtval_msg01

.global Boot_msg01
.global Boot_msg02
.global Boot_chk_clock_control_msg01
.global Boot_chk_HP_cpu_PMS_permissions_msg01
.global Boot_chk_HP_cpu_root_clock_msg01

.global Msg_UART_init

.global PSRAM_msg01
.global PSRAM_msg02
.global Msg_Debug_01
.global Msg_Debug_02
.global Msg_Debug_03
.global Msg_debug_04
.global PSRAM_DDR_activated
.global PSRAM_initialisation_passed
.global Marker_0
.global Marker_1
.global W0_write_1
.global W0_read_1
.global Error_main_mpll_read
.global Separator_001

#PSRAM TEST
.global Msg_PSRAM_Test_Start
.global Msg_PSRAM_Test_Success
.global Msg_PSRAM_Test_Fail
.global Msg_PSRAM_Test_Value
.global Msg_PSRAM_Test_Fail_Alias
.global Msg_PSRAM_Test_Fail_A
.global Msg_PSRAM_Test_Fail_B

Boot_msg01:
.asciz  "Démarrage Baremetal \r\n"
PSRAM_msg01:
.asciz  "Entering PSRAM_init"
PSRAM_msg02:
.asciz  "register SRAM_CLK_REG value :"
Boot_chk_clock_control_msg01:
.asciz  "Clock from HP->LP PMS : "
Boot_chk_HP_cpu_PMS_permissions_msg01:
.asciz  "HP cpu PMS permissions : "
Boot_chk_HP_cpu_root_clock_msg01:
.asciz  "HP root clock is : "

trap_detected_msg01:
.asciz  "!!! TRAP DETECTED !!! \r\n"
trap_handler_mcause_msg01:
.asciz  "mcause value is : "
trap_handler_mepc_msg01:
.asciz  "mepc value is : "
trap_handler_mtval_msg01:
.asciz  "mtval value is: "

Msg_UART_init:
.asciz  "UART_Init PASSED \r\n"
Msg_PSRAM_init:
.asciz   "PSRAM init starts \r\n"

Msg_Debug_01:
.asciz   "Before register read \r\n"
Msg_Debug_02:
.asciz   "After register read \r\n"
Msg_Debug_03:
.asciz  "value of SPI_MEM_CACHE_SCTRL_REG at 0x5008E040 (before / after) : "
Msg_debug_04:
.asciz  "value of DDR register (0x5008E0D8) : "
PSRAM_DDR_activated:
.asciz  "DDR activated \r\n"
PSRAM_initialisation_passed:
.asciz   "PSRAM init PASSED \r\n"


Marker_0:
.asciz   "trigger 1 for readings(MR0/MR1) : "
Marker_1:
.asciz   "trigger 1 passed ! \r\n"

W0_write_1:
.asciz  "Written RM8 value is : "
W0_read_1:
.asciz  "RM8 value read is : "

Error_main_mpll_read:
.asciz  "ERROR : mpll_read_error : "
Separator_001:
.asciz  " / "

# PSRAM TEST
Msg_PSRAM_Test_Start:
.asciz "Testing PSRAM memory at 0x48000000...\r\n"
Msg_PSRAM_Test_Success:
.asciz "PSRAM Read/Write TEST PASSED !!!\r\n"
Msg_PSRAM_Test_Fail:
.asciz "PSRAM Read/Write TEST FAILED. Read value: "
Msg_PSRAM_Test_Fail_Alias:
.asciz "FAIL: alias detected! Address B contains value from A: "
Msg_PSRAM_Test_Fail_A:
.asciz "FAIL: address A corrupted. Read: "
Msg_PSRAM_Test_Fail_B:
.asciz "FAIL: address B corrupted. Read: "






