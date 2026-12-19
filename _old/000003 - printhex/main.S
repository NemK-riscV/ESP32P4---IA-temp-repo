.section .text
.global main

main:

    call func_uart_init

    la a1,bootmsg
    call func_printstring

    li a0,0xDEADBEEF
    call func_printhex
    li a0,10
    call func_printchar
    li a0,0x0000000A
    call func_printhex
    li a0,13
    call func_printchar
    li a0,0xFFFFFFFF
    call func_printhex
    li a0,10
    call func_printchar
    li a0,0x12345678
    call func_printhex

    ret                          # to boot infinite loop in boot.S



.section .rodata

bootmsg:
.asciz  "First printed boot !\r\n"


