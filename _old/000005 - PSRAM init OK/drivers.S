# drivers.S
# Hardware Initialization File
# Drivers
# code here :
# Will be optimized and cleaned along with learning process


.section .text,"ax"
.global func_uart_init,func_printchar,func_PSRAM_init,func_mpll_calibrate,func_regi2c_read,func_regi2c_write,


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
    
    li a0, 0xE003                        # ! MANQUE MSG d'erreur  !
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
    li t2,0x00000001                     # bit 1=1 bit 1=0
    or t1,t2,t1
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

    li t0,0x5008F01C                     # USER1
    lw t1,0(t0)
    li t2,0x03FFFFFF
    and t1,t2,t1
    li t2,0x7C000000                     # usr_addr_bitlen = 31
    or t1,t2,t1
    sw t1,0(t0)

    li t0,0x5008F004                     # ADDR
    sw x0,0(t0)                          # MR0/MR1

    li t0,0x5008F020                     # USER2 (REGREAD 0x4040)
    lw t1,0(t0)
    li t2,0x0FFF0000                     # mask
    and t1,t2,t1
    li t2,0xF0004040                     # value
    or t1,t2,t1
    sw t1,0(t0)

    li t0,0x5008F028                     # MISO_DLEN 16bits
    lw t1,0(t0)
    li t2, 0xFFFFFC00
    and t1,t2,t1
    li t2, 0x0000000F
    or t1,t2,t1
    sw t1,0(t0)

    li t0,0x5008F01C                     # USER1 dummy cycles
    lw t1,0(t0)
    li t2,0xFFFFFFC0
    and t1,t2,t1
    li t2,0x0000000C                     # 13 dummy cycles
    or t1,t2,t1
    sw t1,0(t0)

    la a1,Marker_0
    call func_printstring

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

                                         # Read 1 content of W0 (MR0/MR1)
    li t0,0x5008F058
    lw t1,0(t0)
    mv s0,t1                             # Stores it in s0

    li t0,0x5008F004                     # ADDR for MR4/MR8
    li t1,0x00000004
    sw t1,0(t0)

                                         # Trigger 2 for readings(MR4/MR8)
    li t0,0x5008F000
    li t1,0x00040000
    sw t1,0(t0)

    .Lwait2:
        lw t1,0(t0)
        li t2,0x00040000
        and t1,t2,t1
        bnez t1,.Lwait2

                                         # Read 2 content of W0 (MR4/MR8)
    li t0,0x5008F058
    lw t1,0(t0)
    mv s1,t1

                                         # Modify MR0/MR1
    li t2,0xFFFFFFC0
    and s0,t2,s0
    ori s0,s0,0x30

                                         # Modify MR4/MR8
    li t2,0xFFFFFF1F
    and s1,t2,s1
    ori s1,s1,0x20

                                         # USER register for WRITE
    li t0,0x5008F018
    lw t1,0(t0)
    li t2,0x7FFFFFF
    and t1,t2,t1
    li t3,0xC8000000
    or t1,t3,t1
    sw t1,0(t0)

    li t0,0X5008F020                     # USER2 (REGWRITE 0xC0C0)
    lw t1,0(t0)
    li t2,0xFFFF0000
    and t1,t2,t1
    li t2,0xC0C0
    or t1,t1,t2
    sw t1,0(t0)

    li t0,0x5008F024                     # MOSI_DLEN 16 bits
    lw t1,0(t0)
    li t2,0xFFFFFC00
    and t1,t2,t1
    ori t1,t1,0x0F
    sw t1,0(t0)

    li t0,0x5008F058                     # W0 = MR0/MR1
    sw s0,0(t0)

    li t0,0x5008F004                     # ADDR = 0
    sw x0,0(t0)

    li t0,0X5008F000                     # Trigger WRITE
    li t1,0x40000
    sw t1,0(t0)

    .LCMD_test_bit18:
        lw t2,0(t0)
        li t1,0x40000
        and t2,t1,t2
        bnez t2,.LCMD_test_bit18

                                         # Write MR4/MR8
    li t0,0x5008F004
    li t1,0x04
    sw t1,0(t0)

    li t0,0x5008F058
    sw s1,0(t0)

    li t0,0x5008F01C                     # USER1 dummy = 0
    lw t1,0(t0)
    li t2,0xFFFFFFC0
    and t1,t2,t1
    sw t1,0(t0)

    li t0,0x5008F000                     # Trigger WRITE
    li t1,0x40000
    sw t1,0(t0)

    .LWait_Loop2:
        lw t2,0(t0)
        li t1,0x40000
        and t2,t2,t1
        bnez t2,.LWait_Loop2

                                         # MR8
    li t0,0x5008F004
    li t2,8
    sw t2,0(t0)

    li t0,0x5008F018                     # USER = READ
    lw t1,0(t0)
    li t2,0x00FFFFFF
    li t3,0xF0000000
    and t1,t2,t1
    or t1,t1,t3
    sw t1,0(t0)

    li t0,0x5008F01C                     # USER1 dummy 12
    lw t1,0(t0)
    li t2,0xFFFFFFC0
    and t1,t2,t1
    li t3,12
    or t1,t1,t3
    sw t1,0(t0)

    li t0,0x5008F020                     # USER2 = READ
    lw t1,0(t0)
    li t2,0xFFFF0000
    and t1,t2,t1
    li t2,0x4040
    or t1,t1,t2
    sw t1,0(t0)

    li t0,0x5008F028                     # MISO 8 bits
    lw t1,0(t0)
    li t2,0xFFFFFC00
    and t1,t2,t1
    li t3,7
    or t1,t3,t1
    sw t1,0(t0)

    li t0,0x5008F000                     # Trigger READ
    li t1,0x40000
    sw t1,0(t0)

    .Lwait_Loop3:
        lw t2,0(t0)
        li t1,0x40000
        and t2,t1,t2
        bnez t2,.Lwait_Loop3

    li t0,0x5008F058                     # Read W0
    lw s2,0(t0)
    li t1,0x000000FF
    and s2,s2,t1

    mv t0,s2                             # Setup MR8
    li t1,0xFFFFFFB0
    and t0,t1,t0
    li t2,0x4B
    or t0,t2,t0
    mv s2,t0

    li t0,0x5008F018                     # USER = WRITE
    lw t1,0(t0)
    li t2,0x00FFFFFF
    li t3,0xC8000000
    and t1,t2,t1
    or t1,t3,t1
    sw t1,0(t0)

    li t0,0x5008F020                     # USER2 = WRITE
    lw t1,0(t0)
    li t2,0xFFFF0000
    and t1,t2,t1
    li t3,0xC0C0
    or t1,t3,t1
    sw t1,0(t0)

    li t0,0x5008F058                     # W0 = MR8
    sw s2,0(t0)

    li t0,0x5008F000                     # Trigger WRITE
    li t1,0x40000
    sw t1,0(t0)

    .Lwait_Loop4:
        lw t1,0(t0)
        li t2,0x40000
        and t1,t2,t1
        bnez t1,.Lwait_Loop4

    la a1,W0_write_1                     # Print MR8 written
    call func_printstring
    li t0,0x5008F058
    lw a0,0(t0)
    li t1,0x000000FF
    and a0,t1,a0
    call func_printhex
    call func_newline

    li t0,0x5008F018                     # USER = READ
    lw t1,0(t0)
    li t2,0x00FFFFFF
    and t1,t2,t1
    li t3,0xF0000000
    or t1,t3,t1
    sw t1,0(t0)

    li t0,0x5008F020                     # USER2 = READ
    lw t1,0(t0)
    li t2,0xFFFF0000
    and t1,t2,t1
    li t3,0x4040
    or t1,t3,t1
    sw t1,0(t0)

    li t0,0x5008F000                     # Trigger READ
    li t2,0x40000
    sw t2,0(t0)

    .Lwait_Loop5:
        lw t1,0(t0)
        and t1,t2,t1
        bnez t1,.Lwait_Loop5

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
    
    
# a0 = registre MPLL, retour: a0 = octet lu, a1 = statut
func_regi2c_read:
    li t0, 0x50124020                 # ANA_CONF2
    sw zero, 0(t0)
    li t0, 0x5012401C                 # ANA_CONF1
    sw zero, 0(t0)
    li t0, 0x50124020
    li t1, 0x200                      # Sélection MSPI (bit 9)
    sw t1, 0(t0)

    li t0, 0x50124000                 # I2C0_CTRL
    li t2, 0x02000000                 # BUSY, bit 25
    li t3, 0x10000
.Lread_idle:
    lw t1, 0(t0)
    and t4, t1, t2
    beqz t4, .Lread_issue
    addi t3, t3, -1
    bnez t3, .Lread_idle
    li a1, 1
    ret
.Lread_issue:
    slli t1, a0, 8
    ori t1, t1, 0x63                  # Slave ID MPLL
    sw t1, 0(t0)                      # bit WRITE=0 : lecture
    li t3, 0x10000
.Lread_wait:
    lw t1, 0(t0)
    and t4, t1, t2
    beqz t4, .Lread_done
    addi t3, t3, -1
    bnez t3, .Lread_wait
    li a1, 1
    ret
.Lread_done:
    srli a0, t1, 16
    andi a0, a0, 0xFF
    li a1, 0
    ret

# a0 = registre MPLL, a1 = octet à écrire; retour: a1 = statut
func_regi2c_write:
    li t0, 0x50124020
    sw zero, 0(t0)
    li t0, 0x5012401C
    sw zero, 0(t0)
    li t0, 0x50124020
    li t1, 0x200
    sw t1, 0(t0)

    li t0, 0x50124000
    li t2, 0x02000000
    li t3, 0x10000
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

# Retour: a0 = 0 succès, 1 timeout REGI2C, 2 timeout calibration
func_mpll_calibrate:
    addi sp, sp, -16
    sw ra, 12(sp)
    sw s0, 8(sp)
    sw s1, 4(sp)
    li s1, 1                          # Erreur REGI2C par défaut

    # Démarre la calibration: REG_MSPI_CAL_STOP (bit 9) = 0
    li t0, 0x500E60BC
    lw t1, 0(t0)
    li t2, 0xFFFFFDFF
    and t1, t1, t2
    sw t1, 0(t0)

    # DHREF (registre 3): bits 5:4 = 11, en préservant les autres bits
    li a0, 3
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




