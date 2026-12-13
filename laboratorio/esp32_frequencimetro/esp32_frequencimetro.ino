/*
 * @file esp32_frequencimetro.ino
 * @brief Frequencimetro com ESP32-S3 para medir o clock do core pela onda do toggle_clock.
 *
 * O programa software/apps/toggle_clock gera em JA1 uma onda quadrada de f_clk / 1000
 * (meio periodo de exatamente 500 ciclos, conferido pelo tb_toggle_clock). Este sketch
 * conta as bordas de subida no GPIO 4 com o contador de pulsos (PCNT) e, a cada ~1 s,
 * divide pela janela medida com o esp_timer (cristal de 40 MHz do ESP32):
 *
 *     f_pino = bordas / janela          f_clk = 1000 * f_pino
 *
 * Imprime a janela atual e a media desde o inicio (ou desde o ultimo 'r' enviado no
 * Serial Monitor), mais o desvio em ppm do MHz inteiro mais proximo. A exatidao e a do
 * cristal do ESP32 (dezenas de ppm): sobra para separar 10/20/100 MHz e dar a ordem de
 * grandeza do erro do oscilador da placa, mas nao substitui o osciloscopio.
 *
 * Ligacao (os dois lados sao 3,3 V):
 *   Nexys PMOD JA pino 1 (JA1) --[330 ohm, recomendado]--> ESP32-S3 GPIO 4
 *   Nexys PMOD JA pino 5 ou 11 (GND) -------------------> ESP32-S3 GND
 *   Nao ligar o VCC do PMOD (pinos 6/12) no ESP32.
 *
 * Arduino IDE com o core esp32 3.x (ESP-IDF 5, driver pulse_cnt). Serial a 115200.
 * Plano: docs/planos/2026-12-13-clock-mmcm-laboratorio.md.
 */
#include "driver/pulse_cnt.h"
#include "driver/gpio.h"
#include "esp_timer.h"

static const int    PINO          = 4;       // GPIO do ESP32-S3 ligado em JA1
static const double CICLOS_PERIODO = 1000.0; // ciclos de clock por periodo de JA1 (toggle_clock)
static const int    LIMITE        = 30000;   // limite do contador de 16 bits (acumulado em software)
static const uint32_t JANELA_MS   = 1000;

static pcnt_unit_handle_t unidade = nullptr;

static int64_t t_ini, t_ant;   // us
static int     n_ini, n_ant;   // bordas

static void erro(const char *onde, esp_err_t e) {
  if (e != ESP_OK) {
    Serial.printf("ERRO em %s: %s\n", onde, esp_err_to_name(e));
    while (true) delay(1000);
  }
}

static void ler(int64_t &t, int &n) {
  t = esp_timer_get_time();
  erro("pcnt_unit_get_count", pcnt_unit_get_count(unidade, &n));
}

static void zerar_media() {
  ler(t_ini, n_ini);
  t_ant = t_ini;
  n_ant = n_ini;
}

void setup() {
  Serial.begin(115200);
  delay(1500);

  pcnt_unit_config_t ucfg = {};
  ucfg.low_limit  = -LIMITE;
  ucfg.high_limit = LIMITE;
  ucfg.flags.accum_count = 1;   // acumula ao passar do limite (com o watch point abaixo)
  erro("pcnt_new_unit", pcnt_new_unit(&ucfg, &unidade));

  // Ignora pulsos menores que 100 ns (ruido nos jumpers); a onda tem meio periodo >= 4 us.
  pcnt_glitch_filter_config_t fcfg = {};
  fcfg.max_glitch_ns = 100;
  erro("pcnt_unit_set_glitch_filter", pcnt_unit_set_glitch_filter(unidade, &fcfg));

  pcnt_chan_config_t ccfg = {};
  ccfg.edge_gpio_num  = PINO;
  ccfg.level_gpio_num = -1;
  pcnt_channel_handle_t canal = nullptr;
  erro("pcnt_new_channel", pcnt_new_channel(unidade, &ccfg, &canal));
  erro("set_edge_action", pcnt_channel_set_edge_action(canal, PCNT_CHANNEL_EDGE_ACTION_INCREASE,
                                                        PCNT_CHANNEL_EDGE_ACTION_HOLD));
  erro("add_watch_point", pcnt_unit_add_watch_point(unidade, LIMITE));

  gpio_pulldown_en((gpio_num_t)PINO);   // pino solto le 0 (sem bordas falsas)

  erro("pcnt_unit_enable", pcnt_unit_enable(unidade));
  erro("pcnt_unit_clear_count", pcnt_unit_clear_count(unidade));
  erro("pcnt_unit_start", pcnt_unit_start(unidade));

  Serial.println();
  Serial.println("Frequencimetro ESP32-S3: JA1 -> GPIO 4, f_clk = 1000 * f_pino. 'r' zera a media.");
  zerar_media();
}

void loop() {
  delay(JANELA_MS);
  if (Serial.available()) {
    while (Serial.available()) Serial.read();
    zerar_media();
    Serial.println("-- media zerada --");
    return;
  }

  int64_t t; int n;
  ler(t, n);
  double janela = (t - t_ant) * 1e-6;
  double f_pino = (n - n_ant) / janela;
  double f_media = (t > t_ini) ? (n - n_ini) / ((t - t_ini) * 1e-6) : 0.0;
  double clk_mhz = f_pino * CICLOS_PERIODO / 1e6;
  double med_mhz = f_media * CICLOS_PERIODO / 1e6;
  double nominal = round(med_mhz);
  double ppm = (nominal > 0) ? (med_mhz - nominal) / nominal * 1e6 : 0.0;
  t_ant = t; n_ant = n;

  if (n == n_ini) {
    Serial.println("sem bordas: confira JA1 -> GPIO 4, GND comum e se o toggle_clock esta rodando");
    return;
  }
  Serial.printf("janela %.3f s: f_pino = %10.3f Hz -> f_clk = %9.5f MHz | media (%5.0f s): %9.5f MHz (%+.0f ppm de %.0f MHz)\n",
                janela, f_pino, clk_mhz, (t - t_ini) * 1e-6, med_mhz, ppm, nominal);
}
