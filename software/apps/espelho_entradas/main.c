/**
 * @file main.c
 * @brief Demo para a placa: mostra cada entrada MMIO nos LEDs e no display,
 *        uma por vez, trocando a cada ~2 s.
 *
 * Ciclo de estados (o display da esquerda mostra o número da entrada, n de IO_IN(n)):
 * - 0: chaves (SW[15:0])   -> LEDs = chaves; 4 displays da direita = valor em hexadecimal.
 * - 1: botões              -> um LED e um display (0/1) por botão:
 *                             bit/display 0 = BTNC, 1 = BTNU, 2 = BTNL, 3 = BTNR, 4 = BTND.
 * - 2: linhas do PMOD      -> um LED e um display (0/1) por linha (JA7..JA10).
 *                             As colunas ficam em 0, então uma tecla do teclado puxa a
 *                             linha dela para 0; sem módulo as linhas leem 1111 (PULLUP).
 * - 3: entrada livre (in3) -> como as chaves (hexadecimal); no top_core lê sempre 0.
 *
 * A entrada é relida a cada varredura do display, então o valor acompanha a placa
 * durante os 2 s do estado.
 *
 * O programa nunca retorna: no tb_program dá timeout (esperado), valide na placa.
 */
#include <stdint.h>
#include "mmio.h"

/* Segmentos ativos em 1, bit 0 = a ... bit 6 = g (a placa usa nível 0: inverte na escrita). */
static const uint8_t HEX[16] = {
    0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07,
    0x7F, 0x6F, 0x77, 0x7C, 0x39, 0x5E, 0x79, 0x71
};
#define SEG_APAGADO 0x00

/* Bits usados de cada entrada IO_IN(n): até 7 bits vão em binário (um display por bit),
 * acima disso em hexadecimal nos 4 displays da direita. */
static const uint8_t LARGURA[4] = { 16, 5, 4, 16 };

/* Iterações da espera por dígito (~0,5 ms a 100 MHz): 8 dígitos ~ 250 Hz de varredura. */
#define ESPERA_DIGITO 8000u
/* Varreduras por estado: 500 x 8 dígitos x ~0,5 ms ~ 2 s. */
#define VARREDURAS_POR_ESTADO 500u

static uint8_t tela[8];   /**< tela[0] = display da direita (an[0]), tela[7] = da esquerda */

/** @brief Espera ocupada (contador volatile para o GCC não remover o laço). */
static void espera(uint32_t n)
{
    for (volatile uint32_t i = 0; i < n; i++)
        ;
}

int main(void)
{
    PMOD_COL = 0;   /* todas as colunas em 0: qualquer tecla aparece na linha dela */

    for (;;) {
        for (uint32_t n = 0; n < 4; n++) {
            uint32_t largura = LARGURA[n];
            uint32_t mascara = (1u << largura) - 1u;

            for (uint32_t v = 0; v < VARREDURAS_POR_ESTADO; v++) {
                uint32_t x = IO_IN(n) & mascara;

                LEDS = x;
                tela[7] = HEX[n];
                for (uint32_t i = 0; i < 7; i++) {
                    if (largura <= 7)
                        tela[i] = (i < largura) ? HEX[(x >> i) & 1u] : SEG_APAGADO;
                    else
                        tela[i] = (i < 4) ? HEX[(x >> (4u * i)) & 0xFu] : SEG_APAGADO;
                }

                /* Varredura: um display aceso por vez (ânodos e cátodos ativos em 0). */
                for (uint32_t d = 0; d < 8; d++) {
                    SEG7 = ((~(1u << d) & 0xFFu) << 8) | (~(uint32_t)tela[d] & 0xFFu);
                    espera(ESPERA_DIGITO);
                }
            }
        }
    }
}
