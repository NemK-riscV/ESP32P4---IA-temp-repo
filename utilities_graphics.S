# utilities_graphics.S
#
# 3 buffers :
# video ram zone 1 : 0x48C00000 – 0x48FFFFFF -> DSI output
# video ram zone 2 : 0x49000000 – 0x493FFFFF -> ready to display
# video ram zone 3 : 0x49400000 – 0x497FFFFF -> working space for cpu
# resolution : 1280 x 800 = 940000 pixels
#

.section .text
.global func_fill_framebuffer



.section .rodata

                                           # Fills entire screen with a 32bits
                                           # color in RGBA8888 format
                                           # 4 bytes per pixel (words)
func_fill_framebuffer:                     # a0 = buffer address entry
                                           # a1 = color
    addi sp,sp,-16                         # a2 = number of words to write
    sw ra,12(sp)

    beqz a2,.Lfill_framebuffer_end         # a check for a2 empty or not

    .Lfill_screen_init:
    mv t0,a0                               # t0 address to write
    mv t1,a1                               # t1 color
    mv t2,a2                               # 1 word = 1 pixel (counter)

    .Lfill_screen_loop:

    sw t1,0(t0)                            # store 4 pixels
    addi t0,t0,4                           # offset address to next 4 pixels
    addi t2,t2,-1                          # decrease counter

    bnez t2,.Lfill_screen_loop             # check if space is left

.Lfill_framebuffer_end:

    lw ra,12(sp)
    addi sp,sp,16

    ret





