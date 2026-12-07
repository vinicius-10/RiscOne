/**
 * @file main.c
 * @brief Autoteste de perifericos: instrucoes, caminho critico e todos os
 *        perifericos da placa (LEDs, display, chaves, botoes, PMOD).
 *
 * Uma rodada de teste executa:
 * - grupos 1-11 (grupos.c): as 37 instrucoes do RV32I, copia do autoteste_placa;
 * - grupos 12-15 (critico.S): vetores que exercitam as familias do caminho
 *   critico (flag de regiao -> load, load pela RAM, proximo PC, ALU/deslocador);
 * - grupo 16 (perifericos()): chaves = 0, bits sem pino leem 0, saidas MMIO
 *   leem 0 e o PMOD sem teclado le 1111 em todas as colunas (pull-up no XDC).
 *
 * Resultado: LEDs = 0xA5A5 (passou) ou 0xE000 | grupo (primeiro que falhou), e
 * no display "End PASS" ou "End Er" + grupo em hex.
 *
 * A rodada roda sozinha no reset. Depois o programa fica num laco que varre o
 * display (um digito por volta), o teclado do PMOD (uma coluna por volta) e
 * os botoes (acao na borda de subida):
 * - BTNC = repete a rodada (e volta para a pagina 0);
 * - BTNU = modo continuo: uma rodada por volta, conta rodadas e erros; o
 *   resultado guarda o primeiro grupo que falhou (vai para a pagina 3);
 * - BTND = para o modo continuo;
 * - BTNL / BTNR = pagina anterior / seguinte do display:
 *   0 = resultado, 1 = chaves ("Ch" + hex), 2 = botoes e tecla do PMOD
 *   ("bt" + hex, tecla 0-F ou "-"), 3 = rodadas e erros do modo continuo
 *   (hex, 16 bits cada; ponto no ultimo digito com o modo continuo ligado).
 *
 * Chaves ligadas fazem a rodada falhar no grupo 16, de proposito: o teste
 * espera todas em 0. Uma tecla do PMOD apertada durante a rodada tambem.
 *
 * O programa nunca retorna: no tb_program daria timeout. E validado pelo
 * tb_autoteste e na placa.
 */
#include <stdint.h>
#include "mmio.h"

int run_tests(void);       /* grupos.c: grupos 1-11 */
int stress_critico(void);  /* critico.S: grupos 12-15 */

/* Iteracoes da espera por digito (~1 ms a 100 MHz: ~125 Hz de varredura).
 * g_espera[0] e um marcador ("ESPE") para o tb_autoteste achar a variavel na
 * DMEM e reduzir a espera na simulacao. */
volatile uint32_t g_espera[2] = { 0x45535045u, 16000u };

/* Iteracoes com o display apagado antes de trocar de digito (~3 us). Os anodos
 * sao chaveados por transistores que demoram alguns us para desligar: sem essa
 * pausa, o digito anterior acende um pouco com os segmentos do seguinte. */
#define ESPERA_APAGADO 50u

/* Segmentos ativos em 1: bit 0 = a ... bit 6 = g, bit 7 = ponto (a placa usa
 * nivel 0, a inversao e feita na escrita). */
static const uint8_t HEX[16] = {
    0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07,
    0x7F, 0x6F, 0x77, 0x7C, 0x39, 0x5E, 0x79, 0x71
};
#define S_NADA  0x00
#define S_MENOS 0x40
#define S_PONTO 0x80
#define S_A     0x77
#define S_B     0x7C
#define S_C     0x39
#define S_D     0x5E
#define S_E     0x79
#define S_H     0x74
#define S_N     0x54
#define S_P     0x73
#define S_R     0x50
#define S_S     0x6D
#define S_T     0x78

/* Teclas do PmodKYPD por [coluna][linha]: coluna c = JA(c+1) = io_out2[c] em 0,
 * linha r = JA(r+7) = io_in2[r] em 0 quando a tecla esta apertada. */
static const uint8_t TECLAS[4][4] = {
    { 0x1, 0x4, 0x7, 0x0 },
    { 0x2, 0x5, 0x8, 0xF },
    { 0x3, 0x6, 0x9, 0xE },
    { 0xA, 0xB, 0xC, 0xD }
};
#define SEM_TECLA 0xFFu

static uint8_t tela[8];   /**< tela[0] = display da direita (an[0]), tela[7] = da esquerda */

/** @brief Espera ocupada (contador volatile para o GCC nao remover o laco). */
static void espera(uint32_t n)
{
    for (volatile uint32_t i = 0; i < n; i++)
        ;
}

/**
 * @brief Escreve os n digitos hex menos significativos de v em tela[pos .. pos+n-1].
 * @param v   valor
 * @param pos display do digito menos significativo
 * @param n   quantidade de digitos
 */
static void escreve_hex(uint32_t v, int pos, int n)
{
    for (int i = 0; i < n; i++) {
        tela[pos + i] = HEX[v & 0xFu];
        v >>= 4;
    }
}

/** @brief Grupo 16: perifericos que tem valor conhecido sem nada ligado na placa. */
static int perifericos(void)
{
    if (SWITCHES != 0)                                return 16;   /* chaves todas em 0 */
    if ((BUTTONS >> 5) != 0 || (PMOD_ROW >> 4) != 0)  return 16;   /* bits sem pino */
    if (IO_OUT(0) != 0 || IO_OUT(1) != 0 || IO_OUT(2) != 0)
        return 16;                                                 /* saidas sao so de escrita */
    for (uint32_t c = 0; c < 4; c++) {
        PMOD_COL = ~(1u << c) & 0xFu;
        espera(4);                                                 /* linhas assentam */
        if (PMOD_ROW != 0xFu)                         return 16;   /* nenhuma tecla (pull-up) */
    }
    return 0;
}

/** @brief Uma rodada: grupos 1-16. @return 0 ou o primeiro grupo que falhou. */
static int rodada(void)
{
    int r = run_tests();
    if (!r) r = stress_critico();
    if (!r) r = perifericos();
    return r;
}

/**
 * @brief Monta a tela da pagina escolhida.
 * @param pagina    0 a 3 (ver o cabecalho)
 * @param resultado 0 ou grupo que falhou
 * @param btn       botoes lidos
 * @param tecla     tecla do PMOD (0-F) ou SEM_TECLA
 * @param rodadas   rodadas do modo continuo
 * @param erros     rodadas com falha no modo continuo
 * @param continuo  modo continuo ligado
 */
static void monta_tela(uint32_t pagina, int resultado, uint32_t btn, uint32_t tecla,
                       uint32_t rodadas, uint32_t erros, uint32_t continuo)
{
    for (int i = 0; i < 8; i++)
        tela[i] = S_NADA;

    if (pagina == 0) {
        tela[7] = S_E; tela[6] = S_N; tela[5] = S_D;
        if (resultado == 0) {
            tela[3] = S_P; tela[2] = S_A; tela[1] = S_S; tela[0] = S_S;
        } else {
            tela[3] = S_E; tela[2] = S_R;
            escreve_hex((uint32_t)resultado, 0, 2);
        }
    } else if (pagina == 1) {
        tela[7] = S_C; tela[6] = S_H;
        escreve_hex(SWITCHES, 0, 4);
    } else if (pagina == 2) {
        tela[7] = S_B; tela[6] = S_T;
        escreve_hex(btn, 3, 2);
        tela[0] = (tecla == SEM_TECLA) ? S_MENOS : HEX[tecla];
    } else {
        escreve_hex(rodadas, 4, 4);
        escreve_hex(erros, 0, 4);
        if (continuo)
            tela[0] |= S_PONTO;
    }
}

int main(void)
{
    uint32_t pagina = 0, continuo = 0, rodadas = 0, erros = 0;
    uint32_t btn_ant = 0, col = 0, d = 0;
    uint32_t tecla = SEM_TECLA, tecla_varredura = SEM_TECLA;
    int resultado;

    LEDS = 0;
    resultado = rodada();

    for (;;) {
        if (continuo) {
            int r = rodada();
            rodadas++;
            if (r) {
                erros++;
                if (!resultado) resultado = r;   /* guarda a primeira falha */
            }
        }
        LEDS = resultado ? (0xE000u | (uint32_t)resultado) : 0xA5A5u;
        monta_tela(pagina, resultado, btn_ant, tecla, rodadas, erros, continuo);

        /* Um digito do display e uma coluna do teclado por volta. As linhas so
         * sao lidas depois da espera, com a coluna ja estavel. */
        PMOD_COL = ~(1u << col) & 0xFu;
        SEG7 = 0xFFFFu;                       /* anodos e catodos desligados */
        espera(ESPERA_APAGADO);
        SEG7 = ((~(1u << d) & 0xFFu) << 8) | (~(uint32_t)tela[d] & 0xFFu);
        espera(g_espera[1]);

        uint32_t linhas = PMOD_ROW & 0xFu;
        for (uint32_t r = 0; r < 4; r++)
            if (!(linhas & (1u << r)))
                tecla_varredura = TECLAS[col][r];
        col = (col + 1) & 3u;
        if (col == 0) {                       /* fim da varredura das 4 colunas */
            tecla = tecla_varredura;
            tecla_varredura = SEM_TECLA;
        }
        d = (d + 1) & 7u;

        /* Botoes: acao na borda de subida. */
        uint32_t btn  = BUTTONS & 0x1Fu;
        uint32_t novo = btn & ~btn_ant;
        btn_ant = btn;
        if (novo & BTN_C) {
            continuo = 0;
            pagina = 0;
            LEDS = 0;                         /* rodada em andamento */
            resultado = rodada();
        }
        if (novo & BTN_U) {
            continuo = 1;
            rodadas = 0;
            erros = 0;
            resultado = 0;
            pagina = 3;
        }
        if (novo & BTN_D) continuo = 0;
        if (novo & BTN_L) pagina = (pagina - 1) & 3u;
        if (novo & BTN_R) pagina = (pagina + 1) & 3u;
    }
}
