# utilities_uart.S
#

.section .text,"ax"
.global func_printstring,func_printhex,func_printdec

#########################
#   PRINTSTRING
#########################

func_printstring:                        # Print a sequence of characters routine

    addi sp,sp,-16
    sw ra,12(sp)

    lbu t3,0(a1)                         # entry = a1
    bne t3,x0,.Lprintstring_loop

    j .Lprintstring_end                    # a0 equals 0, no more characters or string end

.Lprintstring_loop:

    mv a0,t3                             # we'll pass a0 into printchar
    addi a1,a1,1                         # prepare for next character

    jal func_printchar                   # use printchar

    lbu t3,0(a1)
    bne t3,x0,.Lprintstring_loop

.Lprintstring_end:

    lw ra,12(sp)
    addi sp,sp,16


    ret

#########################
#   PRINT HEXADECIMAL
#########################

func_printhex:                          # prints a decimal character
                                        # expects a 32bit number in a0 (original value)
                                        # t0 is the counter
                                        # t1 current nibble
                                        # t2 compare value

    addi sp,sp,-32
    sw ra,12(sp)

    li t0,8                             # Init counter 8 chars for 32bits

.Lprinthex:

    srli t1,a0,28                       # extract most signif. nibble

    li t2,0xA
    bge t1,t2,.Labove_9                 # test if nibble above 9
    j .Lless_than_10

.Lless_than_10 :

    addi t1,t1,0x30                     # transfort into an ascii character
    addi t0,t0,-1                       # decrease counter
    sw t0,8(sp)
    sw t1,16(sp)
    sw a0,24(sp)
    mv a0,t1                            # need 8spaces x 4bytes = 32 bits
    call func_printchar                 # print nibble value
    lw a0,24(sp)
    lw t1,16(sp)
    lw t0,8(sp)
    li t2,1
    bge t0,t2,.Lleft_shift_4            # if counter still up shift.L a0
    j .Lprinthex_end

.Labove_9:
    addi t1,t1,0x37                     # ANSI 'A" -> 0x41-0xA = 0x37
    addi t0,t0,-1
    sw a0,8(sp)                         # need 8spaces x 4bytes = 32 bits
    sw t0,16(sp)
    sw t1,24(sp)
    mv a0,t1                            # func_printchar use a0 as entry
    call func_printchar                 # print nibble value
    lw t1,24(sp)
    lw t0,16(sp)
    lw a0,8(sp)
    li t2,1
    bge t0,t2,.Lleft_shift_4            # if counter still up shift.L a0
    j .Lprinthex_end                    # else end

.Lleft_shift_4:
    slli a0,a0,4                        # shift a0 4 Left and continue
    j .Lprinthex

.Lprinthex_end:

    lw ra,12(sp)
    addi sp,sp,32

    ret

#########################
#   PRINT DECIMAL
#########################

func_printdec:



    ret



