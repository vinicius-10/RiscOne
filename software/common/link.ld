/*
 * @file link.ld
 * @brief Script de linker para o RV32I monociclo (arquitetura Harvard).
 *
 * O processador tem duas memorias separadas, ambas comecando no endereco 0:
 *   IMEM: instruction_memory, so busca de instrucoes (loads NAO enxergam ela).
 *   DMEM: data_memory, RAM de dados (loads/stores, pilha).
 * Por isso .rodata (constantes, tabelas de switch, strings) vai para a DMEM,
 * nao para junto do codigo. Como as duas regioes se sobrepoem em endereco,
 * o link usa --no-check-sections (ver software/build_sw.ps1).
 *
 * Tamanhos: vem do processador.json (memorias.imem.palavras e
 * memorias.dmem.palavras); o software/build_sw.ps1 os passa em bytes com
 * --defsym=__imem_bytes=N e --defsym=__dmem_bytes=N. Sem eles o link falha
 * ("invalid length for memory region").
 */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = __imem_bytes
    DMEM (rw)  : ORIGIN = 0x00000000, LENGTH = __dmem_bytes
}

SECTIONS
{
    /* _start precisa ficar no endereco 0 (valor do PC apos o reset). */
    .text : {
        KEEP(*(.text.start))
        *(.text .text.*)
    } > IMEM

    /* Tudo que tem valor inicial vai para data.mem. */
    .rodata : {
        *(.srodata .srodata.*)
        *(.rodata .rodata.*)
    } > DMEM

    .data : {
        *(.sdata .sdata.*)
        *(.data .data.*)
    } > DMEM

    /* .bss nao entra no data.mem; o crt0 zera esta faixa. */
    .bss (NOLOAD) : {
        . = ALIGN(4);
        __bss_start = .;
        *(.sbss .sbss.*)
        *(.bss .bss.*)
        *(COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > DMEM

    /* Pilha cresce para baixo a partir do fim da DMEM. */
    __stack_top = ORIGIN(DMEM) + LENGTH(DMEM);

    /DISCARD/ : { *(.comment) *(.note .note.*) *(.eh_frame*) }
}
