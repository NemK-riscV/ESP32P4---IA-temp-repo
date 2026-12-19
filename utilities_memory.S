# utilities_memory.S
#

.section .text
.global func_PSRAM_simple_test,func_PSRAM_crossed_test



func_PSRAM_simple_test:                # --- TEST Beginning ---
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
                                       # --- TEST end ---



func_PSRAM_crossed_test:
                                       # --- TEST beginning ---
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
                                       # --- TEST end ---


.section .rodata

#PSRAM TEST
.global Msg_PSRAM_Test_Start
.global Msg_PSRAM_Test_Success
.global Msg_PSRAM_Test_Fail
.global Msg_PSRAM_Test_Value
.global Msg_PSRAM_Test_Fail_Alias
.global Msg_PSRAM_Test_Fail_A
.global Msg_PSRAM_Test_Fail_B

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