# drivers.S
# Hardware Initialization File
# Drivers
# code here :
# Will be optimized and cleaned along with learning process


.section .text,"ax"
.global func_uart_init,func_printchar,func_PSRAM_init,func_mpll_calibrate,func_regi2c_read,func_regi2c_write
.global func_DSI_Init,func_DSI_PHY_poke


#################
#   UART Init
#################

func_uart_init:                          # UART Init

    addi sp,sp,-16
    sw ra,12(sp)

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

    la a1,Msg_UART_init
    call func_printstring

    lw ra,12(sp)
    addi sp,sp,16

    ret


#####################
#   UART printchar
#####################


func_printchar:                          # Print a character routine
                                         # a0 = entry

    li t0,0x500CA000                     # t0 = UART_FIFO_REG

.Lprintchar_buffer_check:

    lw t1,0x1C(t0)                       # t1 = UART_STATUS_REG
    srli t1,t1,16                        # bits 23:16 -> 7:0
    andi t1,t1,0xFF                      # Mask to extract 1 byte
    li t2,128                            # UART buffer max
    bgeu t1,t2,.Lprintchar_buffer_check

    sb a0,0(t0)

    ret


#####################
#   PSRAM Init
#####################

func_PSRAM_init:                         # Inits PSRAM

    addi sp,sp,-32                       # PSRAM_init uses s0,s1,s2 and calls print functions
    sw ra,28(sp)
    sw s0,24(sp)
    sw s1,20(sp)
    sw s2,16(sp)

    la a1,PSRAM_msg01                    # PSRAM init msg
    call func_printstring
    
                                         # 1.Enable Power (PMU)
                                         # 1bis. Set Delay to wait the regulator to stabilize
    

    li t0, 0x501151D4					 # Address (PMU_EXT_LDO_P1_0P1A_ANA_REG)
    li t1, 0x76800000					 # IDF settings: DREF=7, MUL=6, VDET=1, current limit=0
    sw t1, 0(t0)						 # Write analog LDO configuration

    li t0, 0x501151D0					 # Address (PMU_EXT_LDO_P1_0P1A_REG)
    li t1, 0x40200180					 # IDF settings: TARGET0=0x80, TARGET1=0x40, XPD=1, FORCE_TIEH_SEL=1
    sw t1, 0(t0)						 # Write control settings and enable the LDO

                                         # Delay for regulator
    li a0, 200                           # delay value : 200µs
    li t0, 0x4FC0003C                    # ROM function address (ets_delay_us), not a register
    jalr ra, 0(t0)                       # Call delay function; execution resumes here after 200 us
     
                                         # *************************************
    li t0, 0x5011515C                    # PMU_RF_PWC_REG
    lw t1, 0(t0)
    li t2, 0x01000000                    # PMU_MSPI_PHY_XPD, bit 24
    or t1, t1, t2
    sw t1, 0(t0)                         # Power up MSPI PHY / MPLL

                                         # *************************************
    li t0, 0x50124034                    # LP_I2C_ANA_MST_CLK160M_REG
    lw t1, 0(t0)
    ori t1, t1, 1                        # Sélectionne l'horloge 160 MHz
    sw t1, 0(t0)

                                         # *************************************    
    call func_mpll_calibrate
    beqz a0, .Lpsram_mpll_ok
    call func_printhex                   # affiche 1 ou 2 si échec
    j .Lpsram_init_exit

    .Lpsram_mpll_ok:                     # lecture DIV et suite de l'initialisation
  
                                         # *************************************
    li a0, 2                             # Registre MPLL DIV
    call func_regi2c_read
    bnez a1, .Lmain_mpll_read_error
                                         # awaited value : 00000099
    j .Lmain_mpll_read_done

    .Lmain_mpll_read_error:
    la a1,Error_main_mpll_read
    call func_printstring
    
    li a0, 0xE003                        #
    call func_printhex
    j .Lpsram_init_exit

    .Lmain_mpll_read_done:

                                         # *************************************
                                         # Impulsion reset dual-MSPI: bits 23 et 25
    li t0, 0x500E60C0                    # HP_RST_EN0
    lw t1, 0(t0)
    li t2, 0x02800000
    or t1, t1, t2
    sw t1, 0(t0)                         # assert reset

    lw t1, 0(t0)
    li t2, 0xFD7FFFFF
    and t1, t1, t2
    sw t1, 0(t0)                         # release reset

                                         # *************************************
                                         # Sélectionner MPLL: source bits 13:12 = 01
    li t0, 0x500E6030                    # PERI_CLK_CTRL00
    lw t1, 0(t0)
    li t2, 0xFFFFCFFF
    and t1, t1, t2
    li t2, 0x00001000
    or t1, t1, t2
    sw t1, 0(t0)
    
                                         # *************************************
                                         # Activate PSRAM clock in PERI_CLK_CTRL00
    li t0, 0x500E6030
    lw t1, 0(t0)
    li t2, 0x0000C000                    # bits 14 (PLL_CLK_EN) et 15 (CORE_CLK_EN)
    or t1, t1, t2
    sw t1, 0(t0)
                                             
                                         # *************************************
                                         # Configurer PSRAM_CORE_CLK_DIV_NUM (bits 23:16)
                                         # Pour un diviseur de 2, la valeur est 2 - 1 = 1
    li t0, 0x500E6030
    lw t1, 0(t0)
    li t2, 0xFF00FFFF                    # masque pour effacer bits 23:16
    and t1, t1, t2
    li t2, 0x00010000                    # valeur 1 sur bits 23:16
    or t1, t1, t2
    sw t1, 0(t0)
    
                                         # *************************************
                                         # Activer PSRAM_SYS_CLK_EN dans SOC_CLK_CTRL0
                                         # Bit 14 (probable) : horloge système du PSRAM
    li t0, 0x500E6014
    lw t1, 0(t0)
    li t2, 0x00004000                    # bit 14
    or t1, t1, t2
    sw t1, 0(t0)        


                                         # *************************************
                                         # Configure PSRAM MSPI clocks (ID2 / ID3)
    li t0, 0x5008E050                    # MSPI ID 2: SRAM_CLK_REG
    li t1, 0x00010001                    # diviseur 2
    sw t1, 0(t0)
    call func_newline
    la a1,PSRAM_msg02
    call func_printstring
    lw a0, 0(t0)
    call func_printhex                   # attendu: 00010001
    call func_newline

    li t0, 0x5008F014                    # MSPI ID 3: CLOCK_REG
    li t1, 0x00010001
    sw t1, 0(t0)
    la a1,PSRAM_msg02
    call func_printstring
    lw a0, 0(t0)
    call func_printhex                   # attendu: 00010001 
    call func_newline
                                         
                                         # *************************************
                                         # DQS and Pin Drive Strength Configuration
    li t0, 0x500E123C                    # DQS0, XPD bit 0
    lw t1, 0(t0)
    ori t1, t1, 1
    sw t1, 0(t0)

    li t0, 0x500E1268                    # DQS1, XPD bit 0
    lw t1, 0(t0)
    ori t1, t1, 1
    sw t1, 0(t0)    
    
                                         # *************************************
func_psram_pin_drv_set_2:
    li t0, 0x500E121C                    # D, Q, WP, HOLD, DQ4-DQ7
    li t2, 0xFFFFCFFF                    # efface les bits 13:12
    li t3, 0x00002000                    # drive = 2
    li t4, 8
    
.Ldrv_low:
    lw t1, 0(t0)
    and t1, t1, t2
    or t1, t1, t3
    sw t1, 0(t0)
    addi t0, t0, 4
    addi t4, t4, -1
    bnez t4, .Ldrv_low

    li t0, 0x500E1248                    # DQ8-DQ15
    li t4, 8
    
.Ldrv_high:
    lw t1, 0(t0)
    and t1, t1, t2
    or t1, t1, t3
    sw t1, 0(t0)
    addi t0, t0, 4
    addi t4, t4, -1
    bnez t4, .Ldrv_high

                                         # *************************************
                                         # DLL Calibration and Timing (MUST be before sync commands)
                                         # MSPI_2 (Cache side)
    li t0, 0x5008E190                    # SMEM_TIMING_CALI
    lw t1, 0(t0)
    li t2, 0x00000023                    # bits 0 (CLK_ENA), 1 (CALI), 5 (DLL_TIMING_CALI)
    or t1, t1, t2
    sw t1, 0(t0)

    li t0, 0x5008E190
    lw t1, 0(t0)
    li t2, 0x00000040                    # bit 6 : TIMING_CALI_UPDATE trigger
    or t1, t1, t2
    sw t1, 0(t0)

                                         # MSPI_3 (Config side)
    li t0, 0x5008F180                    # MEM_TIMING_CALI
    lw t1, 0(t0)
    li t2, 0x00000023                    # bits 0, 1, 5
    or t1, t1, t2
    sw t1, 0(t0)

    li t0, 0x5008F180
    lw t1, 0(t0)
    li t2, 0x00000040                    # bit 6 : trigger
    or t1, t1, t2
    sw t1, 0(t0)                                         

                                         # *************************************
                                         # Octal mode and Hex Data mode activation
    li t0, 0x5008E040                    # CACHE_SCTRL
    lw t1,0(t0)
    li t2,0xFFDFFFFF                     # mask for bit 21
    and t1,t2,t1                         # clear bit
    li t2,0x00200000                     # value 1 for bit 21 (Octal)
    or t1,t2,t1
    sw t1,0(t0)

    li t0,0x5008E044                     # SRAM_CMD
    lw t1,0(t0)
    li t2,0xFFC3FFFF                     # mask for bit 18,19,20,21
    and t1,t2,t1                         # reset bits to 0
    li t2,0x003C0000                     # value to set bits 18:21 to 1
    or t1,t2,t1
    sw t1,0(t0)

    li t0,0x5008E044                     # Data Mode Hex
    lw t1,0(t0)
    li t2,0xF3FFFFFF                     # mask for bits 26 and 27
    and t1,t2,t1
    li t2,0x0C000000                     # bits 26 and 27
    or t1,t2,t1
    sw t1,0(t0)

                                         # *************************************
                                         # Configure the PSRAM MSPI Timing ChipSelect on cache side
    li t0,0x5008E1A0                     # Base address + offset 0x01A0
    lw t1,0(t0)
    li t2,0x81FFF000                     # load mask
    and t1,t1,t2                         # clear bits with mask

    li t2,0x0400018F                     # Bits values to set
                                         # SPI_SMEM_CS_SETUP -> Bit 0 -> 1
                                         # SPI_SMEM_CS_HOLD -> Bit 1 -> 1
                                         # SPI_SMEM_CS_SETUP_TIME -> Bits 2:6 -> 3
                                         # SPI_SMEM_CS_HOLD_TIME -> Bits 7:11 -> 3
                                         # SPI_SMEM_CS_HOLD_DELAY -> Bits 25:30 -> 2
    or t1,t1,t2                          # set bit values
    sw t1,0(t0)                          # write register

                                         # Split transactions activé
    li t0, 0x5008E1A0
    lw t1, 0(t0)
    li t2, 0x80000000
    or t1, t1, t2
    sw t1, 0(t0)

                                         # Page 2048 octets; ECC désactivé
    li t0, 0x5008E174                    # SMEM_ECC_CTRL
    lw t1, 0(t0)
    li t2, 0xFFE2FFFF                    # efface page size et bits ECC
    and t1, t1, t2
    li t2, 0x000C0000                    # page size = 3 (2048)
    or t1, t1, t2
    sw t1, 0(t0)

                                         # *************************************
                                         # CS selection for MSPI transactions (MISC)
    li t0,0x5008F034                     # base : 0x5008F000, offset 0x34
    lw t1,0(t0)
    li t2,0xFFFFFFFC                     # mask for bits 0 and 1
    and t1,t2,t1                         # bits clear
    li t2,0x00000001                     # CS01 chanel selected
    or t1,t2,t1                          # bit 1=1(PSRAM) bit 0=0(CS0->FLASH)
    sw t1,0(t0)                          # write register


                                         # *************************************
                                         # Preparation for AP memory readings (controller side) (USER)
    li t0,0x5008F018                     # base address : 0x5008F000  offset 0x18
    lw t1,0(t0)
    li t2,0x07FFFFFF                     # Mask
    and t1,t2,t1                         # clear bits
    li t2,0xF0000000                     # bits 31,30,29,28
    or t1,t2,t1                          # set bit values
    sw t1,0(t0)                          # write register


                                         # *************************************
    li t0,0x5008F01C                     # USER1
    lw t1,0(t0)
    li t2,0x03FFFFFF
    and t1,t2,t1
    li t2,0x7C000000                     # usr_addr_bitlen = 31
    or t1,t2,t1
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F004                     # ADDR
    sw x0,0(t0)                          # MR0/MR1

                                         # *************************************
    li t0,0x5008F020                     # USER2 (REGREAD 0x4040)
    lw t1,0(t0)
    li t2,0x0FFF0000                     # mask
    and t1,t2,t1
    li t2,0xF0004040                     # value
    or t1,t2,t1
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F028                     # MISO_DLEN 16bits
    lw t1,0(t0)
    li t2, 0xFFFFFC00
    and t1,t2,t1
    li t2, 0x0000000F
    or t1,t2,t1
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F01C                     # USER1 dummy cycles
    lw t1,0(t0)
    li t2,0xFFFFFFC0
    and t1,t2,t1
    li t2,0x0000000C                     # 13 dummy cycles
    or t1,t2,t1
    sw t1,0(t0)

    la a1,Marker_0
    call func_printstring

                                         # *************************************
                                         # Trigger 1 for readings(MR0/MR1)
    li t0,0x5008F000
    li t1,0x00040000
    sw t1,0(t0)

    .Lwait1:
        lw t1,0(t0)
        li t2,0x00040000
        and t1,t2,t1
        bnez t1,.Lwait1

    la a1,Marker_1
    call func_printstring

                                         # *************************************
                                         # Read 1 content of W0 (MR0/MR1)
    li t0,0x5008F058
    lw t1,0(t0)
    mv s0,t1                             # Stores it in s0

    li t0,0x5008F004                     # ADDR for MR4/MR8
    li t1,0x00000004
    sw t1,0(t0)

                                         # *************************************
                                         # Trigger 2 for readings(MR4/MR8)
    li t0,0x5008F000
    li t1,0x00040000
    sw t1,0(t0)

    .Lwait2:
        lw t1,0(t0)
        li t2,0x00040000
        and t1,t2,t1
        bnez t1,.Lwait2


                                         # *************************************
                                         # Read 2 content of W0 (MR4/MR8)
    li t0,0x5008F058
    lw t1,0(t0)
    mv s1,t1


                                         # *************************************
                                         # Modify MR0/MR1
    li t2,0xFFFFFFC0
    and s0,t2,s0
    ori s0,s0,0x30


                                         # *************************************
                                         # Modify MR4/MR8
    li t2,0xFFFFFF1F
    and s1,t2,s1
    ori s1,s1,0x20


                                         # *************************************
                                         # USER register for WRITE
    li t0,0x5008F018
    lw t1,0(t0)
    li t2,0x7FFFFFF
    and t1,t2,t1
    li t3,0xC8000000
    or t1,t3,t1
    sw t1,0(t0)


                                         # *************************************
    li t0,0X5008F020                     # USER2 (REGWRITE 0xC0C0)
    lw t1,0(t0)
    li t2,0xFFFF0000
    and t1,t2,t1
    li t2,0xC0C0
    or t1,t1,t2
    sw t1,0(t0)


                                         # *************************************
    li t0,0x5008F024                     # MOSI_DLEN 16 bits
    lw t1,0(t0)
    li t2,0xFFFFFC00
    and t1,t2,t1
    ori t1,t1,0x0F
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F058                     # W0 = MR0/MR1
    sw s0,0(t0)

                                         # *************************************
    li t0,0x5008F004                     # ADDR = 0
    sw x0,0(t0)

                                         # *************************************
    li t0,0X5008F000                     # Trigger WRITE
    li t1,0x40000
    sw t1,0(t0)

    .LCMD_test_bit18:
        lw t2,0(t0)
        li t1,0x40000
        and t2,t1,t2
        bnez t2,.LCMD_test_bit18

                                         # *************************************
                                         # Write MR4/MR8
    li t0,0x5008F004
    li t1,0x04
    sw t1,0(t0)

    li t0,0x5008F058
    sw s1,0(t0)

                                         # *************************************
    li t0,0x5008F01C                     # USER1 dummy = 0
    lw t1,0(t0)
    li t2,0xFFFFFFC0
    and t1,t2,t1
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F000                     # Trigger WRITE
    li t1,0x40000
    sw t1,0(t0)

    .LWait_Loop2:
        lw t2,0(t0)
        li t1,0x40000
        and t2,t2,t1
        bnez t2,.LWait_Loop2

                                         # *************************************
                                         # MR8
    li t0,0x5008F004
    li t2,8
    sw t2,0(t0)

                                         # *************************************
    li t0,0x5008F018                     # USER = READ
    lw t1,0(t0)
    li t2,0x00FFFFFF
    li t3,0xF0000000
    and t1,t2,t1
    or t1,t1,t3
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F01C                     # USER1 dummy 12
    lw t1,0(t0)
    li t2,0xFFFFFFC0
    and t1,t2,t1
    li t3,12
    or t1,t1,t3
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F020                     # USER2 = READ
    lw t1,0(t0)
    li t2,0xFFFF0000
    and t1,t2,t1
    li t2,0x4040
    or t1,t1,t2
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F028                     # MISO 8 bits
    lw t1,0(t0)
    li t2,0xFFFFFC00
    and t1,t2,t1
    li t3,7
    or t1,t3,t1
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F000                     # Trigger READ
    li t1,0x40000
    sw t1,0(t0)

    .Lwait_Loop3:
        lw t2,0(t0)
        li t1,0x40000
        and t2,t1,t2
        bnez t2,.Lwait_Loop3

                                         # *************************************
    li t0,0x5008F058                     # Read W0
    lw s2,0(t0)
    li t1,0x000000FF
    and s2,s2,t1

                                         # *************************************
    mv t0,s2                             # Setup MR8
    li t1,0xFFFFFFB0
    and t0,t1,t0
    li t2,0x4B
    or t0,t2,t0
    mv s2,t0

                                         # *************************************
    li t0,0x5008F018                     # USER = WRITE
    lw t1,0(t0)
    li t2,0x00FFFFFF
    li t3,0xC8000000
    and t1,t2,t1
    or t1,t3,t1
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F020                     # USER2 = WRITE
    lw t1,0(t0)
    li t2,0xFFFF0000
    and t1,t2,t1
    li t3,0xC0C0
    or t1,t3,t1
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F058                     # W0 = MR8
    sw s2,0(t0)

                                         # *************************************
    li t0,0x5008F000                     # Trigger WRITE
    li t1,0x40000
    sw t1,0(t0)

    .Lwait_Loop4:
        lw t1,0(t0)
        li t2,0x40000
        and t1,t2,t1
        bnez t1,.Lwait_Loop4

                                         # *************************************
    la a1,W0_write_1                     # Print MR8 written
    call func_printstring
    li t0,0x5008F058
    lw a0,0(t0)
    li t1,0x000000FF
    and a0,t1,a0
    call func_printhex
    call func_newline

                                         # *************************************
    li t0,0x5008F018                     # USER = READ
    lw t1,0(t0)
    li t2,0x00FFFFFF
    and t1,t2,t1
    li t3,0xF0000000
    or t1,t3,t1
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F020                     # USER2 = READ
    lw t1,0(t0)
    li t2,0xFFFF0000
    and t1,t2,t1
    li t3,0x4040
    or t1,t3,t1
    sw t1,0(t0)

                                         # *************************************
    li t0,0x5008F000                     # Trigger READ
    li t2,0x40000
    sw t2,0(t0)

    .Lwait_Loop5:
        lw t1,0(t0)
        and t1,t2,t1
        bnez t1,.Lwait_Loop5

                                         # *************************************
    la a1,W0_read_1                      # Print MR8 read
    call func_printstring
    li t0,0x5008F058
    lw a0,0(t0)
    li t1,0x000000FF
    and a0,t1,a0
    call func_printhex
    call func_newline

                                         # *************************************
                                         # Configure sync_read / sync_write procedures
    li t0,0x5008E048                     # SPI_MEM_SRAM_DRD_CMD_REG
    li t1, 0xF0000000
    sw t1,0(t0)

    li t0,0x5008E04C                     # SPI_MEM_SRAM_DWR_CMD_REG
    li t1,0xF0008080
    sw t1,0(t0)

                                         # *************************************
                                         # Activate sync_read & sync_write commands by cpu cache
    li t0,0x5008E040                     # CACHE_SCTRL
    lw t1,0(t0)
    li t2,0x00100030
    or t1,t2,t1 
    sw t1,0(t0)

                                         # SRAM_ADDR_BITLEN = 31
    li t0,0x5008E040 
    lw t1,0(t0)
    li t2,0xFFF03FFF
    and t1,t2,t1
    li t3,0x7C000
    or t1,t3,t1
    sw t1,0(t0)

                                         # *************************************
                                         # Dummy cycles
    li t0,0x5008E040
    lw t1,0(t0)
    li t2,0x1C00448
    li t3,0xF03FF037
    and t1,t3,t1
    or t1,t2,t1
    sw t1,0(t0)

                                         # *************************************
                                         # Configure MSPI controller to allow access from AXI bus
    li t0,0x5008E03C                     # CACHE_FCTRL
    lw t1,0(t0)
    li t2,0x7FFFFFFE
    and t1,t2,t1
    li t2,0x00000001
    or t1,t2,t1
    sw t1,0(t0)

                                         # *************************************
                                         # DEBUG: Check if DDR is enabled
    call func_newline
    la a1,Msg_debug_04
    call func_printstring
    li t0,0x5008E0D8
    lw a0,0(t0)
    call func_printhex
    call func_newline

   .Lpsram_init_exit:

   la a1,PSRAM_initialisation_passed
   call func_newline
   call func_printstring 
   
    lw s2,16(sp)
    lw s1,20(sp)
    lw s0,24(sp)
    lw ra,28(sp)
    addi sp,sp,32

    ret
    
                                         # *************************************
                                         # a0 = registre MPLL
                                         # retour: a0 = octet lu
                                         # a1 = statut
func_regi2c_read:
    li t0, 0x50124020                    # ANA_CONF2
    sw zero, 0(t0)
    li t0, 0x5012401C                    # ANA_CONF1
    sw zero, 0(t0)
    li t0, 0x50124020
    li t1, 0x200                         # Sélection MSPI (bit 9)
    sw t1, 0(t0)

    li t0, 0x50124000                    # I2C0_CTRL
    li t2, 0x02000000                    # BUSY, bit 25
    li t3, 0x10000                       # counter
.Lread_idle:
    lw t1, 0(t0)
    and t4, t1, t2
    beqz t4, .Lread_issue
    addi t3, t3, -1
    bnez t3, .Lread_idle
    li a1, 1
    ret
.Lread_issue:
    slli t1, a0,8
    ori t1, t1, 0x63                     # Slave ID MPLL
    sw t1, 0(t0)                         # bit WRITE=0 : lecture
    li t3, 0x10000                       # counter
.Lread_wait:
    lw t1, 0(t0)
    and t4,t1,t2
    beqz t4,.Lread_done
    addi t3,t3,-1
    bnez t3,.Lread_wait
    li a1,1
    ret
.Lread_done:
    srli a0,t1,16
    andi a0,a0,0xFF
    li a1,0
    ret

                                         # *************************************
                                         # a0 = registre MPLL
                                         # a1 = octet à écrire
                                         # retour: a1 = statut
func_regi2c_write:
    li t0,0x50124020
    sw zero,0(t0)
    li t0,0x5012401C
    sw zero,0(t0)
    li t0,0x50124020
    li t1,0x200
    sw t1,0(t0)

    li t0,0x50124000
    li t2,0x02000000
    li t3,0x10000
.Lwrite_idle:
    lw t1, 0(t0)
    and t4, t1, t2
    beqz t4, .Lwrite_issue
    addi t3, t3, -1
    bnez t3, .Lwrite_idle
    li a1, 1
    ret
.Lwrite_issue:
    slli t1, a0, 8
    slli t4, a1, 16
    or t1, t1, t4
    li t4, 0x01000063
    or t1, t1, t4
    sw t1, 0(t0)
    li t3, 0x10000
.Lwrite_wait:
    lw t1, 0(t0)
    and t4, t1, t2
    beqz t4, .Lwrite_done
    addi t3, t3, -1
    bnez t3, .Lwrite_wait
    li a1, 1
    ret
.Lwrite_done:
    li a0, 0
    li a1, 0
    ret

                                         # *************************************
                                         # Retour: a0 = 0 succès
                                         # 1 timeout REGI2C
                                         # 2 timeout calibration
func_mpll_calibrate:
    addi sp, sp, -16
    sw ra, 12(sp)
    sw s0, 8(sp)
    sw s1, 4(sp)
    li s1, 1                             # Erreur REGI2C par défaut



                                         # Démarre la calibration: REG_MSPI_CAL_STOP (bit 9) = 0
    li t0, 0x500E60BC
    lw t1, 0(t0)
    li t2, 0xFFFFFDFF
    and t1, t1, t2
    sw t1, 0(t0)


                                         # DHREF (registre 3): bits 5:4 = 11
                                         # en préservant les autres bits
    li a0,3
    call func_regi2c_read
    bnez a1, .Lmpll_stop
    ori a1, a0, 0x30
    li a0, 3
    call func_regi2c_write
    bnez a1, .Lmpll_stop

                                         # IR_CAL_RSTB (registre 1): bit 5 bas, puis haut
    li a0, 1
    call func_regi2c_read
    bnez a1, .Lmpll_stop
    andi s0, a0, 0xFF
    andi a1, a0, 0xDF
    li a0, 1
    call func_regi2c_write
    bnez a1, .Lmpll_stop
    li a0, 1
    ori a1, s0, 0x20
    call func_regi2c_write
    bnez a1, .Lmpll_stop

                                         # XTAL 40 MHz -> MPLL 400 MHz : DIV register 2 = 0x99
    li a0, 2
    li a1, 0x99
    call func_regi2c_write
    bnez a1, .Lmpll_stop

                                         # Attend REG_MSPI_CAL_END (bit 8)
    li t0, 0x500E60BC
    li t2, 0x100
    li t3, 0x100000
.Lmpll_wait:
    lw t1, 0(t0)
    and t4, t1, t2
    bnez t4, .Lmpll_ok
    addi t3, t3, -1
    bnez t3, .Lmpll_wait
    li s1, 2
    j .Lmpll_stop

.Lmpll_ok:
    li s1, 0
.Lmpll_stop:
                                         # Arrête la calibration: REG_MSPI_CAL_STOP (bit 9) = 1
    li t0, 0x500E60BC
    lw t1, 0(t0)
    ori t1, t1, 0x200
    sw t1, 0(t0)

    mv a0, s1
    lw s1, 4(sp)
    lw s0, 8(sp)
    lw ra, 12(sp)
    addi sp, sp, 16
    ret


#################
#    DSI Init                            # this DSI initialization is
#################                        # especially related to JD9365 screen 10.1"
                                         # list of 4 octets inline
                                         # byte 1= command type
                                         # byte 2= nb of commands
                                         # byte 3= command sent
                                         # byte 4= padding filling byte
func_DSI_Init:
                                         # which is bundled with guition
    addi sp,sp,-16                       # JC8012P4A1
    sw ra,12(sp)                         # a0 = DSI_init_table
    sw s0,8(sp)

    call func_DSI_power
    call func_power_up_PHY
    call func_conf_PHY_CFG
    call func_DSI_enable_20Mhz_clock
    call func_DSI_clocks_config
    call func_DSI_config_PLL
    call func_DSI_send_cmd_table
    call func_DSI_check_PLL_locked
    #call func_DSI_start_video
      
    lw s0,8(sp)
    lw ra,12(sp)
    addi sp,sp,16
    
    ret

                                         # *************************************        
func_DSI_send_cmd_table:                 # CHECK & SEND DSI COMMAND DATA
    
    addi sp,sp,-16
    sw ra,12(sp)
    sw s0,8(sp)
    
    la a0,DSI_init_table                    # compare byte to 0 because

.LDSI_test_cmd:

    lb t1,0(a0)                             # 0 is ending sequence entry
    beqz t1,.LDSI_send_cmd_table_end
    li t2,0xFF
    beq t1,t2,.LDSI_send_cmd_table_delay  # if byte value is 0xFF
                                            # it is a delay
.Lfill_DSI:

    lb a1,0(a0)                             # load byte 1 command type
    lb a2,2(a0)                             # 4 bytes forward

    call func_send2DSI

    addi a0,a0,4

    j .LDSI_test_cmd

.LDSI_send_cmd_table_end:
    
    lw s0,8(sp)
    lw ra,12(sp)
    addi sp,sp,16
    
    
    ret

.LDSI_send_cmd_table_delay:

    lb t2,1(a0)
    
    mv s0,a0

    li t3,1000                           # multiplier to change millisecs into microsecs
    mul a0,t3,t2

    li t4,0x4FC0003C                     # set counter value in ets_delay_us
                                         # at 0x4FC0003C
                                         # it awaits microseconds not miliseconds

    jalr ra,0(t4)                        # delay loop - a0 is modified

    mv a0,s0                             # restore a0
    addi a0,a0,4                         # next byte line in dsi_init.S


    j .LDSI_test_cmd                     # go read next byte line


func_send2DSI:                           # *************************************
                                         # Base address : 0x500A0000 
                                         # a1 = dsi command
                                         # a2 = dsi data 
.L_check_DSI_empty_fifo:
    li t0,0x500A0000                     # DSI address
    lw t1,0x74(t0)
    and t2,t1,1
    beqz t2,.L_check_DSI_empty_fifo      # if bit 0 is 1 fifo ready
    
    li t2,0x15                           # option on 5:0 to write DCS commands not video data
    li t3,0xFFFFFFE0
    and t1,t3,t1                         # mask for 5:0
    or t1,t2,t1
    
    li t2,0xFFFF00FF                     # put a1 (dsi command value) into register 
    and t1,t2,t1                         # bits 15:8
    slli t3,a1,8
    or t1,t3,t1
    
    li t2,0xFF00FFFF                     # put a2 (dsi data value) into register 
    and t1,t2,t1                         # bits 23:16
    slli t3,a2,16
    or t1,t3,t1
    
    sw t1,0x6C(t0)                       # DSI_HOST_GEN_HDR_REG
    
    ret


                                         # *************************************
                                         # DSI clock initilization
func_DSI_enable_20Mhz_clock:             # by default this clock is not initialized.
    li t0,0x500E6028                     # base address : 0x500E6000 -> HP reset & clock
    lw t1,0(t0)                          # REF_CLK_CTRL1 offset : 0x28 (for freq. divider)
    li t2,0xFF00FFFF         # mask      # bits 23:16
    li t3,0x17               # 23        # we want the frequecy of clock at 20Mhz
    slli t3,t3,16                        # SPLL freq -> (480Mhz / 20Mhz) - 1 = 23
    and t1,t2,t1                         # and 480 / 23 + 1 = 20 Mhz
    or t1,t3,t1                          # (SPLL = system phase locked-loop)
                                         # value of the divider :23
    
    sw t1,0(t0)                                     
                                         
    
                                         
    li t0,0x500E602C                     # REF_CLK_CTRL2 offset : 0x2C (to activate)
    lw t1,0(t0)                          # bit 8
                                         # we need to set it to 1 
    li t2,0x100 
    or t1,t2,t1
    sw t1,0(t0)                          # enable clock
    
    
    ret
    
    
func_DSI_clocks_config:                  # *************************************
                                         #
    addi sp,sp,-16                       # This configures 
    sw ra,12(sp)                         # PERI_CLK_CTRL02 (offset 0x38 address 0x500E6038)
    sw a0,8(sp)                          # bits 31:30 -> sel clock source
    sw a1,4(sp)                                     # value = 0 PLL_F20M_CLK
                                         # bit 31:30
    li t0,0x500E6038                     #
    lw t1,0(t0)                          # 
    li t2,0x3FFFFFFF                     
    and t1,t2,t1                         # reset bits
    sw t1,0(t0)                               
    
    
                                         # Now, in 
    li t0,0x500E603C                     # PERI_CLK_CTRL03 (offset 0x3C, adresse 0x500E603C)
    lw t1,0(t0)                          # we activate PHY configuration clock
                                         # bit 0 = 1
                                         # and bit 1 = 1 for PPL reference clock activation too
    li t2,0xFFFFFFFC                     # bits 1:0
    and t1,t2,t1                         # clear
    li t3,3
    or t1,t3,t1
    sw t1,0(t0)
    
                                         # we read again the registers to be sure
    la a1,Msg_DSI_clock_verification_01  # the PLL for PHY could ever lock with our values
    call func_printstring                # due to  a bug mentionned in rlvgl project.
    li t0,0x500A00B0                     # if value is : 0x00000001 -> passed
    lw t1,0(t0)                          # if value is : 0x00000028 -> rlvgl bug
    mv a0,t1
    call func_printhex
    call func_newline 
    la a1,Msg_DSI_clock_verification_02
    call func_printstring

    lw a1,4(sp)
    lw a0,8(sp)
    lw ra,12(sp)
    addi sp,sp,16

    ret



                                         # *************************************
                                         # Now we power the DSI
                                         # We configure analogue MIPI PHY 
                                         # canal D of ESP32-P4
                                         # vRef : 1V
func_DSI_power:                          # Vout : 2.5V
                                         # 

    li t0,0x501151C4                     # PMU_EXT_LDO_P0_0P2A_ANA_REG
    lw t1,0(t0)
    
    li t3,0x007FFFFF                     # mask
    and t1,t3,t1
    li t2,0xF1800000                     # Vout = bits 25:23 = 6 (2.5V)
                                         # LDO Vref is 31:28 = 9 (1V)
    or t1,t2,t1                          # 
    sw t1,0(t0)


                                         # Now we activate the LDO (Low drop-out regulator)
    li t0,0x501151C0                     # PMU_EXT_LDO_P0_0P2A_REG
    lw t1,0(t0)                          # We need to be sure it is register controlled
                                         # bits 8 = 1 enable LDO
                                         # + bit 11:9 = 0 reg. controlled
    li t2,0x100                          # + bit 14 = 0 reg. controlled
    li t3,0xFFFFB0FF                     # mask
    and t1,t3,t1                         # reset bits
    or t1,t2,t1                          # set bit 8 = 1
    sw t1,0(t0)

    ret


func_power_up_PHY:                       # *************************************
                                         # Power Up PHY (offset 0xA0)
    li t0,0x500A00A0                     # DSI_HOST_PHY_RSTZ = 0x500A00A0
    lw t1,0(t0)                          #                             
    li t2,0xFFFFFFFC                     # mask 4 bits
    and t1,t2,t1                         # reset 4 bits
    li t2,1                              # ERREUR POSSIBLE : 1 pas 2 ? bit 1 = lane 0 & 1 dans le TRM 1.0 page 2706
    or t1,t2,t1                                 
    sw t1,0(t0)
    
    li t2,0x0E                           # then we will write 1 to engage PHY 
    or t1,t2,t1                          # bits 1,2,3 = 1
    sw t1,0(t0)               

    ret


func_conf_PHY_CFG:                       # *************************************
    li t0,0x500A00A4                     # configure DSI_HOST_PHY_IF_CFG_REG (offset 0x44)
    lw t1,0(t0)                          # address : 0x500A00A4
    li t2,0xFFFFFFFC                     # bit 1:0 -> nb of lanes -1 = 1
    and t1,t2,t1
    li t3,1
    or t1,t3,t1
                                         
    li t3,0x3F                           # bits 15:8 = 0x3F recommended project rlvgl
    slli t3,t3,8
    or t1,t3,t1
    sw t1,0(t0)
    
    ret


                                         # *************************************
func_DSI_PHY_poke:                       

.LDSI_PHY_poke_init:
                                         
                                                                             
                                         # a0 = address // a1 = data
                                         # t2 = address // t3 = data
                                         # in DSI_HOST (0x500A0000)
                                         # So a0 must contain the offset
                                         # a1 the bit value @ this offset

    li t0,0x500A00B4                     # PHY_TST_CTRL0 : offset 0xB4
    lw t1,0(t0)
 
    li t2,0x500A00B8                     # PHY_TST_CTRL1 : offset 0xB8
    lw t3,0(t2)
    
        
.LDSI_PHY_poke_sequence:
    
    sb a0,0(t2)                          # TESTDIN = addr in PHY_TST_CTRL1
    li t5,0xFFFEFFFF                     # TESTEN bit 16
    lw t6,0(t2)                          #
    and t3,t5,t6                         # TESTEN = 0
    sw t3,0(t2)                          # send
    
    li t5,0xFFFFFFFD
    and t1,t5,t1                         # TESTCLK = 0 (bit 1) in PHY_TST_CTRL0 
    sw t1,0(t0)                          # (downrising front)
    
    li t5,2
    or t1,t5,t1
    sw t1,0(t0)
                                         
    sb a1,0(t2)                          # TESTDIN = data
    
    lw t3,0(t2)
    li t5,0x10000                        # TESTEN = 1 bit:16 dans PHY_TST_CTRL1
    or t3,t5,t3                        
    sw t3,0(t2)                          # in PHY_TST_CTRL1
    
    li t5,0x02                           # TESTCLK = 1 bit:1 (uprising front)
    or t1,t5,t1                          # in PHY_TST_CTRL0
    sw t1,0(t0)
    
    li t5,0xFFFFFFFD                     # bit 1 mask
    and t1,t5,t1                         # value 0
    sw t1,0(t0)                          # in PHY_TST_CTRL0
    
    lw t3,0(t2)                          # PHY_TST_CTRL1
    li t5,0xFFFEFFFF                     # bit 16
    and t3,t5,t3                         # value 0
    sw t3,0(t2)                          # 
    
    
.LDSI_PHY_poke_end_sequence:    

    ret
                                         


func_DSI_config_PLL:                     # *************************************
                                         # 5 pokes to test-bus
.LDSI_config_PLL_init:                   # 
    
    addi sp,sp,-16
    sw ra,12(sp) 

    li a0,0x44
    li t0,0x2A                           # hs_freq_sel << 1
    slli a1,t0,1                         # 0x2A << 1 = 0x54
    call func_DSI_PHY_poke
    
    li a0,0x19                           # 0x30
    li a1,0x30                           # 
    call func_DSI_PHY_poke
    
    li a0,0x17                           # N - 1
    li a1,3                              # 3
    call func_DSI_PHY_poke
    
    li a0,0x18                           # (M - 1) & 0x1F
    li a1,7                              # 199 & 0x1F = 7
    call func_DSI_PHY_poke
    
    li a0,0x18
    li a1,0x86                           # 0x80 | ((M - 1) >> 5) & 0x0F
                                         # 0x80 | 6 = 0x86
    call func_DSI_PHY_poke

 
                                         # *************************************
                                         # Configuring PHY timers
    li t0,0x500A009C                     # offset : 0X9C PHY_TMR_CFG
    lw t1,0(t0)                          #
    li t2,50                             # recommended value by rlvgl :
    slli t2,t2,8                         # 50 on bits 15:8 (phy_hs2lp_time)
    li t3,104                            # 104 on bits 7:0 (phy_lp2hs_time)
    or t2,t3,t2                          # everything in t2
    or t1,t2,t1                          # t2 in final register
    sw t1,0(t0)                          # store
    
    
    li t0,0x500A00F4                     # second part of the timer is
                                         # PHY_TMR_RD_CFG (RD for read)
    li t1,6000                           # recommended value by rlvgl :
                                         # 6000 on bits 14:0 (max_rd_time)
    sw t1,0(t0)                          # so 6000 clock cycles
                                         # mesured in : lane byte clock cycles
                                         # bits 31:15 reserved
                                         
    lw ra,12(sp)
    addi sp,sp,16                                         
    
    ret   
    

                                         # *************************************
func_DSI_check_PLL_locked:

    addi sp,sp,-16
    sw ra,12(sp)    
    
    call func_newline
    la a1,Msg_DSI_PLL_locked_01
    call func_printstring
    li t0,0x500A00B0
    lw a0,0(t0)
    call func_printhex
    call func_newline
    
    lw ra,12(sp)
    addi sp,sp,16
    
    ret

                                         
                                         # *************************************
                                         
.section .rodata
.align 4


Msg_DSI_clock_verification_01:
.asciz  "Verification for DSI clock configuration : "
Msg_DSI_clock_verification_02:
.asciz  "(0x00000001 = passed / 0x00000028 or 0x00001528 = DSI clock not locked -> l) \r\n"
Msg_DSI_PLL_locked_01:
.asciz  "Valeur du registre 0x500A00B0 : "

DSI_init_table:
.include  "DSI_init_table.S"


