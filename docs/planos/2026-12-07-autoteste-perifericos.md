# Autoteste com periféricos e estresse do caminho crítico
Data: 2026-12-07 · Status: concluído

## Objetivo e critério de pronto

Criar um segundo autoteste para a placa, `software/apps/autoteste_perifericos`, com três partes:

- os 11 grupos do `autoteste_placa` (as 37 instruções);
- testes em assembly que exercitam as famílias do caminho crítico;
- uso de todos os periféricos da placa: LEDs, display de 7 segmentos, chaves, botões e PMOD.

Ele roda sozinho ao ligar a placa ou dar reset, mostra o resultado nos LEDs e no display, e fica num
laço atendendo os botões (repetir, modo contínuo, páginas do display).

**Pronto quando:**

- o `tb_autoteste` (novo) passa no `run_tb.ps1`, junto com a suíte inteira;
- o programa cabe na IMEM (≤ 1024 instruções) e deixa ≥ 256 B de pilha na DMEM (`build_sw.ps1` não falha);
- na placa, com as chaves todas em 0 e sem nada no PMOD, aparece `PASS`, e cada botão e página funciona
  (conferência manual).

## Decisões (dúvida → escolha → motivo)

| Dúvida | Escolha | Motivo |
| :-- | :-- | :-- |
| Chaves como semente de operações aleatórias | **Adiado.** Por ora as chaves só são lidas; o teste espera `SWITCHES == 0` | Decisão do usuário; sem oráculo na placa, o teste aleatório fica para depois |
| Programa instalado / referência de timing | **App separado**; o `autoteste_placa` continua instalado e como referência do `synth.ps1 -App placa` | Mantém o histórico do `TIMING.md` comparável |
| PMOD sem nada conectado | Varredura de teclado 4x4 (como um PmodKYPD) + **PULLUP** nas linhas `JA[7:10]` no XDC | Sem pull-up as linhas flutuam; com ele, "sem teclado" lê `1111` = nenhuma tecla, valor estável que dá para conferir. Se uma tecla for lida, ela aparece no display |
| `io_in3` / `io_out3` | **Ignorados.** "4 entradas e saídas" = os tipos de periférico da placa | Decisão do usuário; nenhum RTL muda |
| Botões | Roda sozinho no reset. **BTNC** = repetir. **BTNU** = modo contínuo (repete e conta rodadas/erros). **BTND** = parar. **BTNL/BTNR** = página do display | O modo contínuo serve de detector no teste de overclock (`docs/analise_teste.md`, teste 2), onde as falhas são intermitentes |
| Simulação | Testbench novo `tb_autoteste` | O programa não termina, então o `tb_program` daria timeout |
| Display | Resultado ao terminar e páginas extras, tudo em hex/letras, sem divisão | Economiza IMEM e evita a libgcc no laço do display |

## Arquitetura

Não se aplica ao RTL: nenhum módulo muda. A estrutura do programa:

```text
software/apps/autoteste_perifericos/
├── main.c      início: roda uma rodada, depois laço de display + botões + PMOD
├── grupos.c    run_tests(): cópia dos grupos 1–11 do autoteste_placa
└── critico.S   stress_critico(): grupos 12–15 em assembly (retorna 0 ou o número do grupo)
```

### Rodada de teste (`rodada()`)

1. `run_tests()`: grupos 1–11 (iguais aos do `autoteste_placa`).
2. `stress_critico()`: grupos 12–15 (abaixo).
3. Grupo 16, periféricos verificáveis:
   - `SWITCHES == 0` (todas as chaves para baixo; chaves ligadas = falha 16, de propósito);
   - bits altos sempre zero: `SWITCHES[31:16]`, `BUTTONS[31:5]`, `PMOD_ROW[31:4]`;
   - saídas MMIO leem 0 (são só de escrita);
   - PMOD: para cada uma das 4 colunas ativa, as linhas leem `1111` (nenhuma tecla, com o pull-up).
4. Resultado:
   - LEDs = `0xA5A5` (passou) ou `0xE000 | grupo` (falhou);
   - display = tela final (ver "Display").

### Estresse do caminho crítico (`critico.S`)

O ponto de partida são as famílias do `docs/TIMING.md` (estado `cmp_funct3_jalr`, +0,09 / +0,14 ns). Em
assembly, para controlar a instrução exata e a anterior. A instrução anterior deixa os operandos com os
bits **opostos**, de modo que toda a cadeia de carry e o mux comutem.

| Grupo | Família | Vetores |
| :-- | :-- | :-- |
| 12 | flag de região → load → RF | Endereços que cruzam as fronteiras pelo carry do bit 11, nos três casos da `execution` (`imm ≥ 0` com carry, `imm < 0` sem carry, meio): `0xFFFFF900 + 0x7FC → 0x0FC` (RAM, carry pelos 32 bits); `0x3FFFF820 + 0x7F0 → 0x4000_0010` (MMIO, chaves = 0); `0x40000000 − 4 → 0x3FFF_FFFC` (fora de tudo, lê 0); `0x00001000 − 0x800 → 0x800` (página 0, fora da RAM, lê 0). Cada um com LB/LBU/LH/LHU/LW |
| 13 | load pela RAM (somador → LUTRAM → faixa/sinal → RF) | Palavra com `0x80` e `0x7F` em lanes alternadas, lida por LB/LBU/LH/LHU em cada lane e com base negativa + imediato positivo (carry longo); load seguido de uso imediato do registrador |
| 14 | próximo PC (comparador de desvio → mux do PC → ROM) | Os 6 desvios, tomados e não tomados, com operandos que diferem só no bit 0 (a cadeia inteira decide) e no par `0x7FFFFFFF` × `0x80000000` (com e sem sinal se invertem); alvos para trás e para frente; JALR com alvo calculado |
| 15 | escrita no RF sem RAM (ALU / deslocador) | `0xFFFFFFFF + 1`, `0 − 1`, SLT/SLTU no par `0x7FFFFFFF` × `0x80000000`, SLL/SRL/SRA por 31 e por registrador (`rs2[4:0]` com bits altos ligados), AUIPC/LUI |

A 100 MHz com timing fechado, esses grupos devem passar. O valor deles aparece quando o clock sobe (teste
de overclock): são os primeiros candidatos a falhar, e o número do grupo diz qual família falhou.

### Laço principal (`main`)

```text
reset → rodada() → loop {
    varre 1 dígito do display (≈ 0,5 ms) ; varre 1 coluna do PMOD
    lê botões (detecção de borda, uma vez por dígito):
        BTNC → rodada()
        BTNU → contínuo = 1    BTND → contínuo = 0
        BTNL/BTNR → página −/+
    se contínuo: rodada() por iteração, rodadas++ e, se falhou, erros++
}
```

### Display (8 dígitos, hex e letras; o "M" não existe em 7 segmentos)

| Página | Conteúdo |
| :-- | :-- |
| 0 (final) | `End PASS` ou `End Er 0C` (grupo em hex) |
| 1 | chaves lidas em hex (`SW 0000`) |
| 2 | último botão e tecla do PMOD (`bt 1F  -`, ou a tecla `0`–`F`) |
| 3 | modo contínuo: rodadas e erros em hex (`rrrr EEEE`, 16 bits cada) |

## Interfaces

Não se aplica: nenhuma porta muda. O mapa MMIO é o atual (`software/common/mmio.h`).

## Controle

Não se aplica (nenhum encoding ou sinal de controle novo).

## Temporização

- O RTL não muda. O PULLUP no XDC só configura o pad de E/S; não entra no STA interno.
- O `autoteste_placa` continua sendo o programa instalado e medido. Uma medição com este app (`synth.ps1
  -App autoteste_perifericos`) é opcional e só informativa, porque a ROM em LUTs muda com o programa.

## Verificação (testbench primeiro)

`tb_autoteste.sv` (novo, em `sim_1/new/`, no `$Tests` e no `$Programs` do `run_tb.ps1` →
`autoteste_perifericos`):

1. Chaves = 0, botões = 0. O PMOD é modelado como pull-up (`1111`) e, num caso, como uma tecla pressionada
   (o tb olha a coluna ativa em `io_out2` e puxa a linha correspondente para 0).
2. Espera LEDs = `0xA5A5`, com limite de ciclos; `0xE000 | g` = FAIL com o grupo.
3. Confere que o display varre os 8 ânodos e mostra o padrão de `End PASS` (cátodos de cada ânodo).
4. BTNC → confere que a rodada repetiu (LEDs saem e voltam a `0xA5A5`, ou um contador na DMEM via hierarquia).
5. BTNU → modo contínuo: o contador de rodadas sobe e o de erros fica em 0; BTND para.
6. Tecla no PMOD → a página 2 mostra a tecla.
7. Chaves ≠ 0 → o resultado é `0xE010` (grupo 16). Confere que o teste **falha** quando deve.

Antes da implementação, o tb deve falhar por não achar o app (BUILD) ou por timeout, não por erro de
compilação do testbench.

## Arquivos

| Arquivo | Mudança |
| :-- | :-- |
| `software/apps/autoteste_perifericos/main.c` | novo: rodada, laço, display, botões, PMOD |
| `software/apps/autoteste_perifericos/grupos.c` | novo: cópia de `run_tests()` do `autoteste_placa` (grupos 1–11) |
| `software/apps/autoteste_perifericos/critico.S` | novo: grupos 12–15 |
| `vivado/processador_riscV.srcs/sim_1/new/tb_autoteste.sv` | novo testbench |
| `scripts/run_tb.ps1` | `tb_autoteste` em `$Tests` (mesmos módulos do `tb_program`) e em `$Programs` |
| `vivado/processador_riscV.srcs/constrs_1/imports/constraints/Nexys-A7-100T-Master.xdc` | `PULLUP true` em `JA[7]`–`JA[10]` |

## Passos de execução (ordem)

1. `tb_autoteste.sv` + linha no `run_tb.ps1`; rodar e confirmar que falha pelo motivo esperado.
2. `grupos.c` (cópia) + `main.c` mínimo (rodada + LEDs): o tb chega até o passo 2.
3. `critico.S` (grupos 12–15), conferindo no `.lst` que as sequências saíram como escritas.
4. Display, botões, PMOD e modo contínuo no `main.c`: o tb passa inteiro.
5. Conferir o tamanho (IMEM/DMEM). Se estourar 1024 instruções, tirar primeiro os grupos em C que
   repetem instruções já cobertas em `critico.S`.
6. XDC: PULLUP.
7. Suíte completa (`run_tb.ps1`) e documentação.

## Ações do usuário no Vivado

- Adicionar `sim_1/new/tb_autoteste.sv` como **simulation source**, sem "Copy sources into project".
- Para gravar este teste na placa: `build_sw.ps1 autoteste_perifericos -Install` (quando quiser; troca os
  `.mem` instalados) e gerar o bitstream. O XDC com PULLUP vale para qualquer programa. Para voltar:
  `build_sw.ps1 autoteste_placa -Install`.

## Documentação a atualizar

- `CLAUDE.md` (lista de apps em "Software") e skill `rv32i-programas` (apps e uso do PMOD com pull-up).
- `docs/DOCUMENTACAO_PROJETO.md` (lista de apps; PMOD com pull-up em §2.4).
- `docs/analise_teste.md`: o teste 2 passa a usar este app no modo contínuo.
- `README.md`, se listar os apps.

## Riscos e fora do escopo

- **Tamanho da IMEM:** o `autoteste_placa` tem 389 instruções; a estimativa total fica entre ~750 e 900.
  Plano B no passo 5.
- **Tempo de simulação:** a varredura do display com espera de ~0,5 ms por dígito deixa o tb longo
  (centenas de milhares de ciclos por página). Se ficar lento demais, o tempo de espera vem de uma global
  `volatile` que o tb reduz pela hierarquia (como o `tb_core` faz na IMEM).
- **Entradas assíncronas (achado, sem correção):** chaves, botões e linhas do PMOD entram no core sem
  sincronizador (dois FFs) e vão combinacionalmente até o banco de registradores. Uma leitura no instante
  em que o botão muda pode dar valor inconsistente ou metaestabilidade. Para um teste de laboratório o
  risco é baixo, mas é o tipo de coisa que pode aparecer como falha esporádica no overclock. Correção
  possível (fora deste plano, muda RTL): sincronizador de 2 FFs no `top_core`.
- **Fora do escopo:** semente pelas chaves e operações aleatórias (adiado); `io_in3`/`io_out3`; trocar o
  programa instalado; mudanças de RTL.

## Resultado (2026-12-07)

- `run_tb.ps1`: 11/11 passando, incluindo o `tb_autoteste` (~15 s de simulação).
- Tamanho: 3560 B de código (890 de 1024 instruções), 116 B de dados; as 37 instruções aparecem no `.lst`.
  Uma rodada leva ~3400 ciclos (~34 µs a 100 MHz).
- Desvios do plano, encontrados pelo testbench:
  - **`g_zero` volta a zero no fim do grupo 10** (`grupos.c`). Só o `crt0` zera a `.bss`, então a
    segunda rodada (BTNC ou modo contínuo) falhava no grupo 7. O reset já era seguro.
  - **A tela é montada no começo de cada volta do laço**, não no fim. Antes, a primeira varredura
    mostrava o dígito 0 apagado.
  - No `tb_autoteste`, o modo contínuo confere que o contador **mudou**, não que **aumentou**: ele avança
    durante a varredura, então os dígitos de uma captura vêm de voltas diferentes.
- O linker colocou `crit_dados` no endereço 0, e o `la` virou `li`. Os vetores continuam valendo, porque
  base 0 − 0x7F0 = 0xFFFFF810 também propaga o carry pelos 32 bits.
