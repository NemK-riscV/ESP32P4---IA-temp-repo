OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    FLASH (rx)  : ORIGIN = 0x40000000, LENGTH = 16M
    RAM   (rwx) : ORIGIN = 0x4FF00000, LENGTH = 0x4FF3AFC0 - 0x4FF00000
    TCM   (rwx) : ORIGIN = 0x30100000, LENGTH = 8K
}

SECTIONS
{
    .flash_header : ALIGN(4) {
        KEEP(*(.flash_header))
    } > FLASH

    .text.start : ALIGN(8) {
        KEEP(*(.text.start))
        *(.text*)

    } > FLASH

    .rodata.start : ALIGN(8) {
        KEEP(*(.rodata.start))
        *(.rodata*)

    } > FLASH


    .vector_table : ALIGN(64) {
        KEEP(*(.vector_table))
    } > FLASH

    .tcm : ALIGN(8) {
        __tcm_start = .;
        KEEP(*(.exception_handler))
        . = ALIGN(64);
        KEEP(*(.vector_table))
        . = ALIGN(8);
        __tcm_end = .;
    } > TCM AT> FLASH
    __tcm_load = LOADADDR(.tcm);

    .data : ALIGN(4) {
        __data_start = .;
        *(.data*)
        __data_end = .;
    } > RAM AT> FLASH
    __data_load = LOADADDR(.data);

    .bss : ALIGN(4) {
        __bss_start = .;
        *(.bss*)
        *(COMMON)
        __bss_end = .;
    } > RAM

    .stack (NOLOAD) : AT (ADDR(.stack)) {
        . = ALIGN(16);
        _stack_bottom = .;
        . += 0x4000;
        _stack_top = .;
    } > RAM

}

