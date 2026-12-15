# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Single-cycle RISC-V RV32I processor in SystemVerilog, built as a Vivado 2025.2 project (`vivado/processador_riscV.xpr`) for the Digilent Nexys A7-100T (`xc7a100tcsg324-1`). Synthesis top: `top_core`. Comments, headers and docs are in Portuguese (identifiers in English) — keep new comments in Portuguese and follow the existing header/Doxygen-style block (`@brief`, `@param`) used in every `.sv` file.

`README.md` (summary) and `docs/DOCUMENTACAO_PROJETO.md` (requirements, decisions, validation, open questions) describe the design. `docs/ESPEC_RV32I.md` is the RV32I spec aligned to the RTL (encodings, immediates, control signals, module interfaces, `core` wiring, MMIO) — keep it in sync when changing the RTL. `docs/intruçoes.xlsx` is the user's own working sheet (instruction fields, opcode map, funct3/funct7); everything relevant is already in ESPEC, so use ESPEC instead of parsing the xlsx. If asked to edit it: never save it with openpyxl (it drops the sheet's x14 data-validation dropdowns); edit `xl/worksheets/sheet1.xml` inside the zip directly, and only when Excel has it closed (a `~$` lock file means it is open). The RTL is the source of truth; those docs explicitly flag where comments and code disagree.

## Change discipline

- **Simplicity:** write the minimum that solves the request. No speculative logic, ports, parameters or "configurability" in the RTL (extra logic costs area and critical path), and no abstractions for single-use code.
- **Surgical changes:** touch only what the request needs and match the existing style. For things noticed along the way:
  - **Fix directly** (and mention it in the reply): cosmetic slips — typos and lost accents in comments/strings, misspelled or misleading identifier names (rename every use and rerun the affected testbenches).
  - **Report, don't fix:** anything that changes behavior — logic errors, wrong encodings, timing or reset issues, comments that disagree with the logic in a way that hides a real question, dead code. Explain the problem and suggest the fix; change it only if the user says so.

## Complex tasks: plan first

For complex work (new module, interface/port changes, new instructions/extensions, timing or memory-map changes, or anything touching 3+ RTL files) load the project skill `planejar-tarefa` before editing: resolve open questions with the user, write the plan to `docs/planos/`, get explicit approval, then execute testbench-first. Small, clear requests stay direct — no planning ceremony.

## Commits

Commit only when the user asks. When they do, load the project skill `fazer-commit`: Conventional Commits with the summary in Portuguese, one commit per logical change, `run_tb.ps1` must pass before committing RTL/testbench changes, and never stage the `.xpr`, Vivado outputs or installed `.mem` files without asking.

## Do not edit `vivado/processador_riscV.xpr`

Never modify the Vivado project file (`vivado/processador_riscV.xpr`) — not to add/remove sources, change the `sim_1` top, fix paths or anything else. The user manages it through the Vivado GUI. If a change needs the `.xpr` updated (new source file, new testbench, moved file), tell the user what to add/change in Vivado instead of doing it.

## Source layout that matters

- `vivado/processador_riscV.srcs/sources_1/new/` — all RTL and packages. Everything else under `vivado/processador_riscV.*/` (`.runs`, `.sim`, `.cache`, `.hw`, `.ip_user_files`) is Vivado-generated output; don't edit it.
- `vivado/processador_riscV.srcs/sim_1/new/` — all testbenches. When the user adds files in Vivado, remind them to uncheck "Copy sources into project" (otherwise Vivado makes stale copies under `*/imports/new/`) and to add testbenches as *simulation* sources.
- Memory images `program_bytes.mem` / `data.mem` (loaded via `$readmemh`) live only in `sources_1/imports/new/` (the copy the `.xpr` uses for synthesis and simulation). `data.mem` is one byte per hex token in address order (byte at address 0 first), so the word 10 is `0A 00 00 00`. `$readmemh` resolves paths relative to the simulator's run directory, so copy the `.mem` files there when simulating outside the Vivado GUI.

## Simulation (xsim)

Vivado is installed at `D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin` (not on PATH). Testbenches are self-checking: they print `[PASS]`/`[FAIL]` lines and a final summary with an error count, then `$finish`.

Run testbenches with the script (from PowerShell; under Git Bash `xsim -R` hangs and never prints output):

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run_tb.ps1            # all testbenches
powershell -ExecutionPolicy Bypass -File .\scripts\run_tb.ps1 tb_alu     # one (or several)
powershell -ExecutionPolicy Bypass -File .\scripts\run_tb.ps1 -List      # names; -ShowLog prints full sim output
```

It compiles all packages + the DUT files for each testbench, copies the `.mem` images into `build/sim/<tb>/` (git-ignored; logs `compile.txt`, `elaborate.txt`, `simulate.txt` stay there), and reports PASS/FAIL by parsing the testbench summary line. Exit code is 0 only if all pass. **When adding a testbench or changing a module's submodules, update the `$Tests` table in `scripts/run_tb.ps1`.** Override the Vivado path with `-VivadoBin` or `$env:VIVADO_BIN`.

In the GUI, set the `sim_1` top module (currently `tb_register_file`) and Run Behavioral Simulation. Manual equivalent of what the script does (packages must be compiled before modules that import them):

```powershell
$V = "D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin"
$S = "D:\valuc\tcc\processador_riscV\vivado\processador_riscV.srcs"
& "$V\xvlog.bat" --sv --relax "$S\sources_1\new\register_file.sv" "$S\sim_1\new\tb_register_file.sv"
& "$V\xelab.bat" --relax tb_register_file -s rf_sim
& "$V\xsim.bat" rf_sim -R
```

`tb_instruction_fetch.sv` uses the real `instruction_memory` and, right after the initial `$readmemh`, overwrites every word with `~addr` through the hierarchy (`DUT.instr_mem.mem`, like `tb_core`), so it checks the instruction register in `search`: `instr_o == ~pc_o`. Never define a module with an RTL module's name inside a testbench: the Vivado GUI compiles all `sim_1` sources together and keeps only one of the two, which breaks the other testbenches (until 2026-12-01 this tb had its own `instruction_memory` model and `tb_core` failed to elaborate in the GUI). The Vivado-generated scripts in `vivado/processador_riscV.sim/sim_1/behav/xsim/` (`compile.bat`, `elaborate.bat`, `simulate.bat`, `*_vlog.prj`) show the exact flags the GUI uses for the last-run testbench.

Synthesis/implementation for **measurement** (timing/area) use `scripts/synth.ps1` (non-project batch flow reading `sources_1/new` + the XDC; never touches the `.xpr`; output `build/synth/<tag>/resumo.txt`, which also lists the worst slack per path family from `scripts/familias.tcl` (detail in `familias_det.txt`), history in `build/synth/historico.csv`; full run takes minutes, so run it in the background). **For timing closure, Fmax or area work, load the project skill `otimizar-timing`** and log results in `docs/TIMING.md`. The bitstream for the board is still generated by the user in the Vivado GUI.

Bitstream without the GUI: `scripts/trocar_programa.ps1 <app> -Base <tag>` (base from `synth.ps1 -SaveDcp`) or `-Run impl_N` writes `build/programa/<app>/top_core.bit`; `scripts/programar_placa.ps1 <app>` (or `-Run`, `-Bit`, `-Detect`) programs the board over JTAG (exit 3 = no board). These scripts are driven by the VS Code extension in `D:\valuc\tcc\riscv-vscode`, which parses their output: **when changing any script's parameters, console lines, output files or exit codes, update `D:\valuc\tcc\riscv-vscode\docs\FLUXO_PROCESSADOR.md`** (the contract) and tell the user the extension's parser may need the same change. Lab-only (not in the contract nor the `.xpr`): `scripts/bit_clock.ps1 -MHz <f> [-App <app>]` builds `laboratorio/rtl/top_core_mmcm.sv` (top_core behind an `MMCME2_BASE`, M/D/O chosen by the script) into `build/lab/<tag>/top_core_mmcm.bit` + `resumo.txt` + routed `top_core_mmcm_routed.dcp`; overclock sweep `bit_clock.ps1 -Base <tag> -MHz 110,120,...` reopens that DCP and only changes the MMCM attributes (same placement/routing in every step, ~20 s each) into `build/lab/<tag>/<f>mhz/` + `varredura.txt` (sweep bases `base_autoteste_perifericos`/`base_toggle_clock`, paths in `docs/DADOS_LABORATORIO.md` §4.2); both lab scripts take `-Fluxo maior_esforco|extra_timing|padrao` (default `maior_esforco`), the XDC's `pb_core` names both `core_inst` and `top_inst/core_inst` and the scripts stop if it ends up empty; manual/GUI walkthrough of both tests in `laboratorio/GUIA_MANUAL.md`; `software/apps/toggle_clock` puts f_clk/1000 on JA1 (checked by `tb_toggle_clock`) and `laboratorio/esp32_frequencimetro/` measures it (plan `docs/planos/2026-12-13-clock-mmcm-laboratorio.md`, data in `docs/DADOS_LABORATORIO.md` §4.4). Lab test 1 (ILA × xsim, plan `docs/planos/2026-12-13-teste1-ila.md`, roteiro in `DADOS_LABORATORIO.md` §3): `scripts/teste1_ila.ps1 -Bit` (top `laboratorio/rtl/top_core_ila.sv` = top_core held at PC 0 until CPU_RESET is pressed and released; ILA = IP `ila_teste1` instantiated in that top (probes = core-internal signals by hierarchical reference under `` `ifdef SYNTHESIS ``; `-Bit` generates the IP into `build/lab/teste1_ila/ip/`), outside `pb_core`, 11 probes listed in `$SondasIla`/`sondas.txt`, same order as the probe ports), `-Sim` (`laboratorio/sim/tb_ila_ref.sv` → `xsim_ref.csv`; this tb stays out of `run_tb.ps1` and the `.xpr`), `-Capturar [-Pc <hex>]` (program + arm + capture + compare) and `-Comparar <csv>` (CSV exported from the GUI), all in `build/lab/teste1_ila/`. `processador.json` (root) carries the contract version (`contrato`, SemVer): bump it and add a line to the history in `docs/CONTRATO_SCRIPTS.md` with every contract change.

## Software (riscv-gcc)

Toolchain: xPack `riscv-none-elf-gcc` 15.2.0 at `D:\ProgramFiles\xpack-riscv-none-elf-gcc-15.2.0-1\bin` (not on PATH; override with `-GccBin` or `$env:RISCV_GCC_BIN`). Programs live in `software/apps/<name>/` (`selftest` = C self-check for simulation, `autoteste_placa` = selftest copy that uses all 37 RV32I instructions — installed as the board program since 2026-11-03, so `synth.ps1 -App placa` measures the full core, `autoteste_perifericos` = autoteste_placa groups + critical-path vectors in `critico.S` + all board peripherals (never returns; checked by `tb_autoteste`, plan `docs/planos/2026-12-07-autoteste-perifericos.md`), `asm_exemplo` = pure-assembly template, `leds` = board demo); shared startup/linker/MMIO in `software/common/`. **When writing or reviewing programs for the core, load the project skill `rv32i-programas`** (`.claude/skills/rv32i-programas/SKILL.md`): what executes vs. silently NOPs, memory map, Harvard/.rodata rule, build/test flow. Run any app on the core with `run_tb.ps1 tb_program -App <name>` (default `selftest`). The PMOD rows `JA7`–`JA10` have `PULLUP` in the XDC (read `1111` with nothing connected).

```powershell
powershell -ExecutionPolicy Bypass -File .\software\build_sw.ps1 selftest           # -> software/build/selftest/{program_bytes,data}.mem, .elf, .lst, .map
powershell -ExecutionPolicy Bypass -File .\software\build_sw.ps1 leds -Install      # also copies the .mem files to sources_1/imports/new (backs up the old ones)
```

- Harvard: IMEM and DMEM both start at 0. `.rodata` (constants, switch tables, function-pointer tables) must live in DMEM because loads can't read IMEM — `link.ld` does this and links with `--no-check-sections`. IMEM 4 KiB (`INSTR_MEM_DEPTH` = 1024), DMEM **1 KiB** (`DATA_MEM_DEPTH` = 256, `0x000`–`0x3FF`, reduced on 2026-11-04 for timing); stack at the top of DMEM (`0x400`), and `build_sw.ps1` fails if data+bss leave less than 256 B for it.
- Memory sizes are written in one place, `processador.json` (`memorias.imem.palavras`, `memorias.dmem.palavras`, `memorias.dmem.pilhaMinima` in bytes; no defaults, scripts stop if missing): `build_sw.ps1` passes them to `link.ld` (`--defsym=__imem_bytes`/`__dmem_bytes`) and `trocar_programa` to its `.tcl`; `run_tb.ps1` and `synth.ps1` stop if `INSTR_MEM_DEPTH`/`DATA_MEM_DEPTH` in `core.sv` or `tb_core.sv` differ (`build_sw` does not check the RTL). To change a size, edit all three; DMEM max 4 KiB, and `tb_core`'s `0x400` boundary tests assume 1 KiB.
- Flags: `-march=rv32i -mabi=ilp32 -msmall-data-limit=0 -ffreestanding -nostdlib` + `-lgcc` (mul/div come from libgcc). `software/common/libc_min.c` supplies memcpy/memset/memmove/memcmp.
- `crt0.S` sets sp, zeroes `.bss`, calls `main`, leaves its return in `a0` and halts in `_halt` with `ecall` (`0x00000073`: the core freezes until reset, `halt_o`, LED16 green on the board). `.data` is only loaded with the FPGA bitstream — a CPU reset does not restore it.
- `data.mem` = bytes in address order (byte at address 0 first), assembled by `data_memory`'s `initial` into the little-endian word `mem[w] = {byte 4w+3, …, byte 4w}` (`mem` is a 1-D array of 32-bit words so Vivado infers LUTRAM).
- `tb_program` (in `run_tb.ps1`) rebuilds `selftest`, runs it on `core` until `halt_o` (the `_halt` ECALL), and passes if `main` returned 0 (else `a0` = failing test group, LEDs = `0xE000|group`). Add C checks to `software/apps/selftest/main.c`; keep inputs `volatile` or GCC folds them at compile time.

## TCC (LaTeX)

The user's thesis lives in `tcc/` (UTFPR/abnTeX2 template, `tcc/main.tex`, chapters in `tcc/capitulos/`), written in Portuguese. **Only edit files in `tcc/capitulos/`**; `tcc/main.tex` only in the chapter `\include` lines and only after asking; everything else (`main.bib`, `PreTexto/`, `variaveis.tex`, figures, preamble) is suggest-only. **When writing, reviewing or compiling it, load the project skill `escrever-tcc`**: the author's style and chapter structure, what to fix directly vs. only suggest, and the RTL/`docs/` as source of truth for every technical claim. Compile with `scripts/build_tcc.ps1` (pdfLaTeX from TeX Live 2021 at `D:\ProgramFiles\texlive\2021`, not on PATH; builds in `build/tcc/`, output `build/tcc/main.pdf`). Since 2026-12-01 it uses the user's updated template, which compiles on both TeX Live 2021 (local) and the latest TeX Live (Overleaf), so only use packages and features that work on both. Acronyms use the `acronym` package (`\acs`/`\acl`, see the skill).

## Architecture

```text
top_core          board pins -> core; inverts active-low CPU_RESETN into core.reset_i (active high)
└── core          wires the datapath; params XLEN, INSTR_MEM_DEPTH (1024), DATA_MEM_DEPTH (256), *_MEM_FILE
    ├── search ── instruction_memory   PC register + next-PC mux (reset / PC+4 / branch target); the next PC also
    │                                  addresses instruction_memory (combinational ROM) and search registers the
    │                                  fetched word on the same edge as the PC (still single-cycle, no stages)
    ├── decoder   register_file (x0 stored in the array, never written) + imm_gen + control_unit
    ├── execution ── alu               operand muxes, branch target + dedicated branch comparator (rs1 x rs2,
    │                                  one carry chain, comparison chosen by funct3 = instruction[14:12]),
    │                                  dedicated rs1+imm adder -> data_memory address,
    │                                  region flags (MMIO / first 4 KiB) computed without waiting for the adder carry
    ├── data_memory                    byte-addressable RAM + MMIO peripherals
    └── write_back                     ALU result vs memory data
```

- Only the PC and the registered instruction (both in `search`), register-file writes, RAM writes and MMIO output registers are clocked (`posedge clk`); everything else is combinational. Reset is synchronous active-high and forces the next PC to 0, so the PC and the registered instruction restart at address 0 — registers and RAM are not reset. On FPGA configuration the PC starts at 0 and the registered instruction at word 0 (`initial` from the `.mem`), so the board runs without pressing reset.
- Control encodings are enums in the packages (`opcode_pkg`, `func3_pkg`, `func7_pkg`, `alu_pkg` → `alu_op_t`, `branch_pkg` → `branch_op_t`, `mem_pkg` → `mem_width_t`/`mem_signed_t`). `control_unit` maps opcode/funct3/funct7 to these; unsupported opcodes get safe defaults (no reg/mem write, PC keeps advancing) with no trap.
- MMIO lives inside `data_memory`: selected when `addr[31:28] == 4'h4`, register chosen by `addr[5:2]`. `core`/`data_memory` expose 4 generic 32-bit outputs `io_out0_o..io_out3_o` (write-only, reads return 0 so synthesis can trim unused bits) at `0x4000_0000 + 4k` and 4 generic 32-bit inputs `io_in0_i..io_in3_i` (R) at `0x4000_0010 + 4k`; `top_core` maps them to the board (out0 LEDs, out1 7-seg, out2 PMOD cols, in0 switches, in1 buttons, in2 PMOD rows; in3/out3 free). When the core is halted (`halt_o`), `top_core` muxes the 7-seg to `display_hex` showing `halt_pc_o` and lights LED16 (green = ECALL, red = EBREAK). RAM occupies `0 .. DATA_MEM_DEPTH*4-1` = `0x000`–`0x3FF` (1 KiB).
- **Branch convention:** branches are decided by a dedicated comparator in `execution` that compares `rs1` with `rs2` directly (not through the operand muxes or the ALU). Since 2026-11-21 the comparison is chosen by the instruction's `funct3` (`execution.funct3_i`, wired from `instruction[14:12]` in `core`): `funct3[2]` = 0 equality (BEQ/BNE), 1 less-than; `funct3[1]` = 1 unsigned (BLTU/BGEU), else signed (BLT/BGE). It is a single carry chain (2-bit digits; signed = bit 31 of both operands flipped), because taking the mode from the decoded `alu_op_t` put 3 LUT levels in series with it. `OP_BCT` takes the branch when the comparison is true, `OP_BCF` when false. The `alu_op_t` the `control_unit` still emits for a branch (`OP_CMP`/`OP_SLT`/`OP_SLTU`) is unused by the datapath (kept by the user's decision); the ALU does not compute `OP_CMP` (returns 0) and has no flag output. Preserve this if you change the encodings.

Naming: ports use `_i`/`_o` suffixes; signals are prefixed with the owning block (e.g. `execution_alu_control_o`).

## Out of scope by decision (see `docs/DOCUMENTACAO_PROJETO.md` §8)

The user decided (2026-10-31) **not to implement traps or misaligned-access handling for now** (maybe later). Treat the items below as intended behavior, not bugs — don't "fix" them or propose them unprompted:

- `execution` clears only bit 0 of jump/branch targets (as the ISA requires for JALR); misaligned targets don't trap.
- Misaligned halfword/word data accesses aren't supported and don't trap.
- `FENCE` is a NOP; there are no CSRs, traps or interrupts. Decoding is strict: invalid funct3/funct7 encodings become NOPs.
- `ECALL`/`EBREAK` (whole `OPCODE_SYSTEM`, decoded by opcode only, so CSR/`MRET`/`WFI` too) halt the core until reset: `control_unit` drops `pc_write`, the PC and registered instruction stay frozen, `core` outputs `halt_o`/`halt_ebreak_o`/`halt_pc_o` (since 2026-12-11, plan `docs/planos/2026-12-11-ecall-ebreak-parada.md`).
- `SLTU` = `~carry` of `a + ~b + 1` (correct; covered by `tb_alu`/`tb_core`). MMIO byte/halfword accesses use the same byte lanes and sign extension as RAM.

`tb_core` (system test) assembles its own program with `enc_*` functions and writes it into `dut.search_inst.instr_mem.mem` by hierarchy; add new instruction checks there.
