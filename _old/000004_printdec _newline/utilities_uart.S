# utilities_uart.S
#

.section .text,"ax"
.global func_printstring,func_printhex,func_printdec,func_newline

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

func_printdec:                         # a0 is decimal number to print (input)
                                       # s0 holds the iterations counter 8
                                       # t1 holds the divisor for divu & remu 10
                                       # t2 holds the quotient and will replace a0 along with the number ASCII conversion
                                       # t3 holds the remainder to be converted in ASCII (+0x30)
                                       # numbers extracted are stored on the stack
                                       # so their read will be inverted to match the number representation


.Lprintdec_start :

    addi sp,sp,-16
    sw ra,12(sp)

    sw s0,8(sp)

    mv t2,a0                           # copy a0 in quotient reg
    mv s0,x0                           # Initialize counter
    li t1,10


.Lprintdec_loop:

    addi s0,s0,1                       # add 1 to counter t0
    remu t3,a0,t1
    divu t2,a0,t1
    addi sp,sp,-1                      # reserve 1 byte on stack to write quotient
    addi t3,t3,0x30
    sb t3,0(sp)                        # store byte on stack
    mv a0,t2                           # update a0
    bnez a0,.Lprintdec_loop            # if a0 still higher

.Lprintdec_reorder_num:

    lbu a0,0(sp)                       # last digit stored in the stack is the
                                       # first left decimal digit of the number

    call func_printchar                # sends a0 content to UART

    addi s0,s0,-1                      # decrease counter t0 by 1
    addi sp,sp,1                       # switch to next digit
    bnez s0,.Lprintdec_reorder_num

    
    lw s0,8(sp)                        # restore s0

    lw ra,12(sp)                       # function return address pointer
    addi sp,sp,16


    ret



#########################
#   UART NEW LINE
#########################

func_newline:

    addi sp,sp,-16
    sw ra,12(sp)

    li a0,13
    call func_printchar               # column 0
    li a0,10                          # Down 1 line
    call func_printchar


    lw ra,12(sp)
    addi sp,sp,16

    ret



