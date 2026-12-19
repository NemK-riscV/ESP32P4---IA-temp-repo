.section .text
.global main

main:

    call func_uart_init

    la a1,bootmsg
    call func_printstring
    mv a0,x0
    call func_newline
    li a0,0x0000000A
    call func_printhex
    mv a0,x0
    call func_newline
    li a0,0xFFFFFFFF
    call func_printhex
    mv a0,x0
    call func_newline
    li a0,0x12345678
    call func_printhex
    call func_newline
    call func_newline

    ret                          # to boot infinite loop in boot.S


.section .rodata

bootmsg:
.asciz  "First printed boot !\r\n"


