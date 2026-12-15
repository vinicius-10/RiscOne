# Testes de laboratório: execução e monitoramento das condições ambientes

## 1. Teste 1

Este teste verifica se o processador na placa executa o mesmo que a simulação, ciclo a ciclo. A ILA grava os
sinais internos do core a 100 MHz e o resultado é comparado com a simulação do xsim.

### 1.1 Condições ambientes

| Item | Valor |
|------|-------|
| Data | 16/12/2026 |
| Hora de início | |
| Ambiente (aberto / fechado) | |
| Ar-condicionado (ligado / desligado; temperatura ajustada) | |
| Temperatura ambiente (°C) | |
| Umidade relativa (%) | |
| Ventilação sobre a placa (nenhuma / ventilador) | |
| Alimentação da placa (USB / fonte externa) |  |

### 1.2 Preparativos

**Placa**

1. Coloque todas as chaves (SW0–SW15) para baixo.
2. Deixe o PMOD JA sem nada conectado.
3. Conecte o cabo USB e ligue a placa.

**Programar a placa**

1. No Vivado: **Flow → Open Hardware Manager**.
2. **Open Target → Auto Connect**.
3. No painel **Hardware**, clique com o botão direito em `xc7a100t_0` → **Program Device**.
4. *Bitstream file*:
   ```
   D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\top_core_ila.bit
   ```
5. *Debug probes file*:
   ```
   D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\top_core_ila.ltx
   ```
6. **Program**. A aba `hw_ila_1` abre e o status do `hw_ila_1` fica **Idle**.

**Configurar a ILA**

Painel **Settings - hw_ila_1**:

| Campo | Valor |
|-------|-------|
| Trigger mode | BASIC_ONLY |
| Capture mode | ALWAYS |
| Data depth | 8192 |
| Trigger position in window | 16 |

Painel **Trigger Setup - hw_ila_1**:

1. Clique em **+** e escolha `espera` → OK.
2. Preencha:

| Name | Operator | Radix | Value |
|------|----------|-------|-------|
| `espera` | `==` | `[B]` | `0` |

**Temperatura do FPGA (XADC)**

Na coluna de opções do dashboard (onde estão *Status*, *Settings*, *Trigger Setup*), marque
**XADC (System Monitor)**. O painel mostra a temperatura do FPGA.

### 1.3 Execução do teste

**Condições no momento da captura**

| Item | Valor |
|------|-------|
| Hora | |
| Temperatura ambiente (°C) | |
| Temperatura do FPGA, XADC (°C) | |


**Captura**

1. No painel **Status - hw_ila_1**, clique em **▶ Run Trigger**. O status vai para *Waiting for Trigger*.
2. Aperte e solte o botão **CPU_RESET**.
3. O status vai para **Full** e a forma de onda aparece em **Waveform - hw_ila_1**.

**Salvar o arquivo**

1. **File → Export → Export ILA Data**.
2. *Format*: **CSV**.
3. *Directory*:
   ```
   D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\capturas
   ```
4. *File name*:
   ```
   teste1_captura1.csv
   ```
5. **OK**.

**Comparar com a simulação**

No terminal (PowerShell):

```powershell
powershell -ExecutionPolicy Bypass -File D:\valuc\tcc\processador_riscV\scripts\teste1_ila.ps1 -Comparar D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\capturas\teste1_captura1.csv
```

Resultado esperado: `divergencias: 0`.

| Item | Valor |
|------|-------|
| Ciclos comparados | |
| Divergências | |
| Valores com x no xsim | |

### 1.4 Captura no PC `0xbb4`

A captura do início cobre os ciclos 0 a 8175. Este gatilho pega o único trecho do programa que ficou de fora:
a leitura do PMOD e dos botões e a 2ª passada do laço principal (1ª vez no xsim: ciclo 99 811).

**Programar a placa de novo**

Repita **Programar a placa** (1.2) com o mesmo `.bit` e o mesmo `.ltx`. Registradores e RAM só voltam ao estado
inicial quando a placa é gravada.

**Configurar a ILA**

Painel **Settings - hw_ila_1**:

| Campo | Valor |
|-------|-------|
| Trigger position in window | 1024 |

Painel **Trigger Setup - hw_ila_1**:

1. Clique em **+** e escolha `pc_orig` → OK.
2. Preencha:

| Name | Operator | Radix | Value |
|------|----------|-------|-------|
| `espera` | `==` | `[B]` | `0` |
| `pc_orig` | `==` | `[H]` | `5DA` |

3. *Trigger Condition* = **AND (Global AND)**.

> **Nota:** o *Trigger Condition* é o símbolo ao lado do botão **−**, na barra da aba **Trigger Setup**.
> A sonda `pc_orig` guarda o PC ÷ 2: `0xbb4` ÷ 2 = `5DA`.

**Condições no momento da captura**

| Item | Valor |
|------|-------|
| Hora | |
| Temperatura ambiente (°C) | |
| Temperatura do FPGA, XADC (°C) | |

**Captura**

1. No painel **Status - hw_ila_1**, clique em **▶ Run Trigger**. O status vai para *Waiting for Trigger*.
2. Aperte e solte o botão **CPU_RESET**.
3. O status vai para **Full** e a forma de onda aparece em **Waveform - hw_ila_1**.

**Salvar o arquivo**

1. **File → Export → Export ILA Data**.
2. *Format*: **CSV**.
3. *Directory*:
   ```
   D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\capturas
   ```
4. *File name*:
   ```
   teste1_pc_bb4.csv
   ```
5. **OK**.

**Comparar com a simulação**

No terminal (PowerShell):

```powershell
powershell -ExecutionPolicy Bypass -File D:\valuc\tcc\processador_riscV\scripts\teste1_ila.ps1 -Comparar D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\capturas\teste1_pc_bb4.csv -Pc 0xbb4
```

Resultado esperado: `divergencias: 0`.

| Item | Valor |
|------|-------|
| Ciclos comparados | |
| Divergências | |
| Valores com x no xsim | |

## 2. Teste 2
