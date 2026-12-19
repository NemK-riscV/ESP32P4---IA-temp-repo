# drivers.S
# Hardware Initialization File
# Drivers
# code here :
# Will be optimized and cleaned along with learning process


.section .text,"ax"
.global func_uart_init,func_printchar


#################
#   UART Init
#################

func_uart_init:                               # UART Init
                                         # 1.Enable HP_SYS_CLKRST_SOC_CLK_CTRL1_REG
    li t0,0X500E6018                     # offset 0x18 at HP_SYS_CLKRST base Address
    lw t1,0(t0)                          # t1 holds UART Clock status

    li t2, 0X40000                       # bit 18 enables HP_SYS_CLKRST
                                         # HP_SYS_CLKRST_UART0_APB_CLK_EN UART0 APB clock

    or t1,t2,t1                          # bit enabled
    sw t1, 0(t0)                         # write back bit 7 set to 1

                                         # 2.Enable HP_SYS_CLKRST_SOC_CLK_CTRL2_REG
    li t0,0x500E601C                     # load HP_SYS_CLKRST_SOC_CLK_CTRL2_REG address
    lw t1,0(t0)                          # t1 holds 32bits

    li t2,0x80
    or t1,t2,t1
    sw t1,0(t0)

                                         # 3.Route UART through GPIO38
    li t0,0x500E109C                     # offset 0x9C at IO_MUX_BASE
    lw t1,0(t0)                          # 32bits are now in t1

                                         # 3 bits ranges to satisfy here
    li t2,0x1A00                         # bits 14:12 -> Function.Sel: value 1 (GPIO/IOMUX)
                                         # bits 10:11 -> Drive strength must be 2
                                         # bit 9 -> Enable UART -> GPIO38
    or t1,t2,t1                          # set bits

    sw t1,0(t0)                          # write new config to base address

                                         # Now GPIO_FUNC38_OUT_SEL_CFG_REG
    li t0,0x500E05F0                     # Base address + offset 0x558
                                         # read only REG no need to store it
    li t1,128                            # bit 0:9 -> must be 128 (only bit 8 is set 0x80 = 128)
    mv t2,x0                             # clear t2
    or t1,t2,t1                          # store it directly set bits

    li t2,0xFFFFFBFF                     # Masked bit 10 -> Output enable select (0 = peripheral controls OE)
    and t1,t2,t1                         # clears bit 10

    sw t1,0(t0)                          # this initialization part needs high optimisations
                                         # for learning purpose only


    li t0,0x500E0028                     # GPIO_ENABLE1_W1TS_REG Base Address

    li t2,0X40                           # bit 6 must be set to 1 to enable GPIO
    sw t2,0(t0)                          # store and finish GPIO setup

                                         # Baud Rate Init
    li t0,0x500CA000                     # UART_CLKDIV_REG base address
    li t1,347
    sw t1,0x14(t0)

                                         # Configure 8N1 on UART0
                                         # UART_CONF0_REG (offset 0X20)
    li t0,0x500CA020                     # base address + offset 0X20
    li t1,0X1C                           # 8N1 bits sets
    sw t1,0(t0)

#####################
#   UART printchar
#####################


func_printchar:                          # Print a character routine
                                         # a0 = entry

    li t0,0x500CA000                     # t0 = UART_FIFO_REG

.Lprintchar_buffer_check:

    lw t1,0x1C(t0)                        # t1 = UART_STATUS_REG
    srli t1,t1,16                        # bits 23:16 -> 7:0
    andi t1,t1,0xFF                      # Mask to extract 1 byte
    li t2,128                            # UART buffer max
    bgeu t1,t2,.Lprintchar_buffer_check

    sb a0,0(t0)
    ret






