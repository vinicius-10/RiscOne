/*
 * @file critico.S
 * @brief Grupos 12-15 do autoteste de perifericos: vetores que exercitam as
 *        familias do caminho critico (docs/TIMING.md, estado cmp_funct3_jalr).
 *
 * int stress_critico(void): retorna 0 se tudo passou, senao o numero do grupo
 * que falhou. Funcao folha: usa so t0-t6 e a0-a1, nao mexe em sp, ra ou s*.
 *
 * - 12: flag de regiao -> load -> RF. Enderecos que cruzam as fronteiras pelo
 *       carry do bit 11 nos tres casos da execution (imm >= 0 com carry,
 *       imm < 0 sem carry, meio): RAM, MMIO, pagina 0 fora da RAM e fora de tudo.
 * - 13: load pela RAM: todas as faixas de byte/halfword com e sem sinal e uso
 *       do valor carregado logo na instrucao seguinte.
 * - 14: proximo PC: os 6 desvios tomados e nao tomados com operandos que
 *       diferem so no bit 0 (a cadeia de comparacao inteira decide) e no par
 *       0x7FFFFFFF x 0x80000000; laco para tras; JALR com alvo calculado.
 * - 15: escrita no RF sem a RAM: carry de 32 bits, SLT/SLTU no par de bordas,
 *       deslocamentos de 31 (shamt por registrador com bits altos ligados), LUI, AUIPC.
 *
 * Em CHK_LD a instrucao anterior ao load escreve no RF o complemento do valor
 * esperado: o dado de escrita no banco troca todos os bits de um ciclo para o outro.
 *
 * O MMIO e escolhido por addr[31:28] == 4 e o registrador por addr[5:2], entao
 * 0x4000_0818 e um espelho de 0x4000_0018 (linhas do PMOD). Sem teclado, com o
 * pull-up do XDC, as linhas leem 0xF.
 */

    .section .rodata
    .balign 4
crit_dados:
    .byte 0x80, 0x7F, 0xFF, 0x01        /* palavra 0 = 0x01FF7F80 */
    .byte 0x00, 0x80, 0xFF, 0x7F        /* palavra 1 = 0x7FFF8000 */

    /* t2 = esperado; t1 = ~esperado; load em t1; compara */
    .macro CHK_LD op, off, base, esp
    li      t2, \esp
    xori    t1, t2, -1
    \op     t1, \off(\base)
    bne     t1, t2, falha
    .endm

    /* t2 = esperado; compara com o registrador r */
    .macro CHK_EQ r, esp
    li      t2, \esp
    bne     \r, t2, falha
    .endm

    .section .text
    .globl stress_critico
stress_critico:
    /* ---------------- 12: flag de regiao -> load -> RF */
    li      a0, 12
    la      a1, crit_dados              /* base na RAM (< 0x400) */

    /* RAM, caso "imm >= 0 com carry": rs1 = base - 0x7F0 = 0xFFFFFxxx e o
     * somador propaga o carry pelos 32 bits ate voltar a base */
    addi    t0, a1, -0x7F0
    CHK_LD  lw,  0x7F0, t0, 0x01FF7F80
    CHK_LD  lb,  0x7F0, t0, 0xFFFFFF80
    CHK_LD  lbu, 0x7F0, t0, 0x00000080
    CHK_LD  lb,  0x7F1, t0, 0x0000007F
    CHK_LD  lb,  0x7F2, t0, 0xFFFFFFFF
    CHK_LD  lbu, 0x7F2, t0, 0x000000FF
    CHK_LD  lhu, 0x7F2, t0, 0x000001FF
    CHK_LD  lh,  0x7F4, t0, 0xFFFF8000
    CHK_LD  lhu, 0x7F4, t0, 0x00008000
    CHK_LD  lh,  0x7F6, t0, 0x00007FFF

    /* MMIO, caso "imm >= 0 com carry": 0x3FFFF828 + 0x7F0 = 0x4000_0018 */
    li      t0, 0x3FFFF828
    CHK_LD  lw,  0x7F0, t0, 0x0000000F
    CHK_LD  lbu, 0x7F0, t0, 0x0000000F
    CHK_LD  lh,  0x7F0, t0, 0x0000000F

    /* MMIO, caso "imm < 0 sem carry": 0x40001010 - 0x7F8 = 0x4000_0818 (espelho) */
    li      t0, 0x40001010
    CHK_LD  lw,  -0x7F8, t0, 0x0000000F

    /* MMIO, caso do meio: 0x4000_0000 + 0x18 */
    li      t0, 0x40000000
    CHK_LD  lw,  0x18, t0, 0x0000000F

    /* fora de tudo, caso "imm < 0 sem carry": 0x4000_0000 - 4 = 0x3FFF_FFFC le 0 */
    CHK_LD  lw,  -4, t0, 0x00000000

    /* pagina 0 fora da RAM, caso "imm < 0 sem carry": (base + 0x1000) - 0x800 =
     * base + 0x800 le 0 (se a flag errasse, leria o espelho de crit_dados) */
    lui     t3, 1
    add     t0, a1, t3
    CHK_LD  lw,  -0x800, t0, 0x00000000

    /* fora da pagina 0, caso "imm >= 0 com carry": (base + 0xC00) + 0x400 =
     * base + 0x1000 le 0 (idem) */
    addi    t0, a1, 0x600
    addi    t0, t0, 0x600
    CHK_LD  lw,  0x400, t0, 0x00000000

    /* ---------------- 13: load pela RAM */
    li      a0, 13
    addi    t0, a1, 0
    CHK_LD  lb,  0, t0, 0xFFFFFF80
    CHK_LD  lbu, 0, t0, 0x00000080
    CHK_LD  lb,  1, t0, 0x0000007F
    CHK_LD  lbu, 1, t0, 0x0000007F
    CHK_LD  lb,  2, t0, 0xFFFFFFFF
    CHK_LD  lbu, 2, t0, 0x000000FF
    CHK_LD  lb,  3, t0, 0x00000001
    CHK_LD  lbu, 3, t0, 0x00000001
    CHK_LD  lh,  0, t0, 0x00007F80
    CHK_LD  lhu, 2, t0, 0x000001FF
    CHK_LD  lh,  4, t0, 0xFFFF8000
    CHK_LD  lhu, 4, t0, 0x00008000
    CHK_LD  lh,  6, t0, 0x00007FFF
    CHK_LD  lw,  4, t0, 0x7FFF8000

    /* uso imediato do valor carregado */
    lw      t3, 4(a1)
    add     t4, t3, t3
    CHK_EQ  t4, 0xFFFF0000

    /* ---------------- 14: proximo PC */
    li      a0, 14
    li      t3, -1                      /* 0xFFFFFFFF */
    li      t4, -2                      /* 0xFFFFFFFE: difere so no bit 0 */
    beq     t3, t4, falha
    bne     t3, t4, 1f
    j       falha
1:  blt     t3, t4, falha               /* -1 < -2: falso */
    bge     t3, t4, 1f
    j       falha
1:  bltu    t3, t4, falha
    bgeu    t3, t4, 1f
    j       falha
1:  blt     t4, t3, 1f                  /* trocados */
    j       falha
1:  bge     t4, t3, falha
    bltu    t4, t3, 1f
    j       falha
1:  bgeu    t4, t3, falha
    beq     t3, t3, 1f                  /* iguais */
    j       falha
1:  bne     t3, t3, falha
    blt     t3, t3, falha
    bltu    t3, t3, falha
    bge     t3, t3, 1f
    j       falha
1:  bgeu    t3, t3, 1f
    j       falha

    /* difere so no bit 31: com e sem sinal dao respostas opostas */
1:  li      t5, 0x7FFFFFFF
    li      t6, 0x80000000
    blt     t6, t5, 1f
    j       falha
1:  bltu    t6, t5, falha
    bltu    t5, t6, 1f
    j       falha
1:  bge     t6, t5, falha
    bgeu    t6, t5, 1f
    j       falha
1:  bgeu    t5, t6, falha

    /* laco para tras */
    li      t0, 5
2:  addi    t0, t0, -1
    bnez    t0, 2b
    bnez    t0, falha

    /* JALR com alvo calculado e bit 0 ligado (o hardware limpa o bit 0) */
    la      t0, 3f
    addi    t0, t0, 9
    jalr    t1, -8(t0)                  /* vai para 3f; t1 = endereco do "j falha" */
    j       falha
3:  la      t2, 3b
    addi    t2, t2, -4
    bne     t1, t2, falha

    /* ---------------- 15: escrita no RF sem a RAM (ALU / deslocador) */
    li      a0, 15
    li      t3, -1
    li      t2, 1
    add     t4, t3, t2                  /* 0xFFFFFFFF + 1: carry pelos 32 bits */
    bnez    t4, falha
    sub     t4, zero, t2                /* 0 - 1 */
    bne     t4, t3, falha

    slt     t4, t6, t5                  /* t5 = 0x7FFFFFFF, t6 = 0x80000000 */
    CHK_EQ  t4, 1
    slt     t4, t5, t6
    bnez    t4, falha
    sltu    t4, t6, t5
    bnez    t4, falha
    sltu    t4, t5, t6
    CHK_EQ  t4, 1
    slti    t4, t6, 0
    CHK_EQ  t4, 1
    sltiu   t4, t5, -1                  /* 0x7FFFFFFF < 0xFFFFFFFF sem sinal */
    CHK_EQ  t4, 1

    /* deslocamentos de 31: rs2 = 0xFFFFFFFF (so rs2[4:0] = 31 conta) */
    li      t2, 1
    sll     t4, t2, t3
    bne     t4, t6, falha
    srl     t4, t6, t3
    CHK_EQ  t4, 1
    sra     t4, t6, t3
    bne     t4, t3, falha
    sra     t4, t5, t3
    bnez    t4, falha
    slli    t4, t2, 31
    bne     t4, t6, falha
    srli    t4, t6, 31
    CHK_EQ  t4, 1
    srai    t4, t6, 31
    bne     t4, t3, falha

    lui     t4, 0xFFFFF
    CHK_EQ  t4, 0xFFFFF000
4:  auipc   t4, 0
    la      t2, 4b
    bne     t4, t2, falha

    li      a0, 0
falha:
    ret
