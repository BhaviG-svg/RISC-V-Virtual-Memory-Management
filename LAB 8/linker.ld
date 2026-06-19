ENTRY(main)

SECTIONS
{
    . = 0x8C000000;

    .text : {
        *(.text*)
    }

    . = ALIGN(4096);

    .data : {
        *(.data*)
        *(.sdata*)
        *(.rodata*)
        *(.bss*)
        *(COMMON)
    }
}
