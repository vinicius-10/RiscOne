"""
@brief Busca de Pblock para fechar o timing: testa retângulos em várias configurações de
implementação e grava cada run numa planilha CSV, podendo parar e continuar.

Uso (na raiz do repositório):
    python scripts/busca_pblock.py                 # começa ou continua a busca
    python scripts/busca_pblock.py --horas 8       # não abre runs novos depois de 8 h
    python scripts/busca_pblock.py --paralelo 5    # runs do Vivado ao mesmo tempo (padrão 4)
    python scripts/busca_pblock.py --max 3         # no máximo 3 runs (para testar)
    python scripts/busca_pblock.py --listar        # só mostra o andamento e os melhores
    python scripts/busca_pblock.py --nome outra    # outra busca (outra planilha)

Parte da síntese da GUI (synth_1/top_core.dcp) e do XDC do projeto sem as linhas de
Pblock, copiados para build/busca_pblock/<nome>/base na primeira execução: todos os runs
da mesma planilha usam a mesma entrada. Depois de mudar o RTL ou o programa instalado,
sintetize na GUI e comece outra busca com --nome.

Planilha: build/busca_pblock/<nome>/resultados.csv (abre no Excel). Cada linha é gravada
com status "rodando" antes de o Vivado começar e completada quando ele termina. Ctrl+C,
queda de energia ou janela fechada: na próxima execução as linhas "rodando" sem resultado
rodam de novo e a busca segue de onde parou.

@param --nome     Nome da busca (pasta e planilha). Padrão: principal.
@param --paralelo Número de runs ao mesmo tempo (cada um usa ~2 a 3 GB de RAM).
@param --horas    Tempo depois do qual nenhum run novo é aberto.
@param --max      Número máximo de runs nesta execução.
@param --listar   Só mostra o andamento, sem rodar nada.
"""

import argparse
import csv
import ctypes
import datetime as dt
import msvcrt
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
VIVADO = Path(os.environ.get('VIVADO_BIN', r'D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin')) / 'vivado.bat'
PROJETO = RAIZ / 'vivado'
DCP_GUI = PROJETO / 'processador_riscV.runs' / 'synth_1' / 'top_core.dcp'
XDC = PROJETO / 'processador_riscV.srcs' / 'constrs_1' / 'imports' / 'constraints' / 'Nexys-A7-100T-Master.xdc'
PARTE = 'xc7a100tcsg324-1'
TIMEOUT_MIN = 90

# --------------------------------------------------------------------------------------
# Espaço de busca (pode editar: a planilha identifica cada run pelo retângulo e pela
# configuração, então o que já foi testado não roda de novo).
X0S = range(0, 13, 2)          # coluna inicial (SLICE_X)
Y0S = range(90, 116, 5)        # linha inicial (SLICE_Y)
LARGURAS = (32, 36, 40, 44)    # colunas
ALTURAS = (40, 45, 50)         # linhas
SLICEM_MIN = 306               # 20% acima dos ~255 SLICEM que o core usa
SLICEM_MAX = 520
REFERENCIA = (4, 100, 36, 50)  # (x0, y0, largura, altura) do melhor conhecido: é testado primeiro

# Configurações de implementação (as mesmas dos runs da GUI).
CONFIGS = {
    'maior_esforco': ['opt_design -directive Explore',
                      'place_design -directive Explore',
                      'phys_opt_design -directive Explore',
                      'route_design -directive Explore -tns_cleanup',
                      'phys_opt_design -directive Explore'],
    'impl_1': ['opt_design', 'place_design', 'phys_opt_design', 'route_design'],
    'impl_1_sem_phys': ['opt_design', 'place_design', 'route_design'],
}
FAMILIAS = ('proximo_pc', 'rf_via_ram_dados', 'rf_sem_ram_dados', 'store_ram_dados', 'mmio_saidas')
COLUNAS = ['retangulo', 'configuracao', 'status', 'WNS', 'fecha_100MHz', 'TNS', 'falhas', 'WHS', 'niveis',
           'x0', 'y0', 'largura', 'altura', 'slices_retangulo', 'slicem_retangulo',
           *FAMILIAS, 'LUTs', 'LUTRAM', 'FFs', 'slices_usados', 'slicem_usados', 'celulas_fora',
           'inicio', 'fim', 'duracao_min', 'erros', 'pasta', 'mensagem']
SEM = 'sem_pblock'


def agora():
    return dt.datetime.now().strftime('%Y-%m-%d %H:%M:%S')


def num(texto):
    """Número da planilha (vírgula decimal); None se vazio."""
    try:
        return float(str(texto).replace(',', '.'))
    except ValueError:
        return None


def br(valor):
    return str(valor).replace('.', ',')


def caminho_tcl(p):
    return '{' + str(p).replace('\\', '/') + '}'


class Planilha:
    """CSV com separador ';'. Se estiver aberto no Excel (bloqueado), grava numa cópia."""

    def __init__(self, pasta):
        self.arq = pasta / 'resultados.csv'
        self.copia = pasta / 'resultados_copia.csv'
        self.linhas = {}
        existentes = [a for a in (self.arq, self.copia) if a.exists()]
        if existentes:
            recente = max(existentes, key=lambda a: a.stat().st_mtime)
            with open(recente, newline='', encoding='utf-8-sig') as f:
                for linha in csv.DictReader(f, delimiter=';'):
                    self.linhas[(linha['retangulo'], linha['configuracao'])] = linha
        self.avisou = False

    def linha(self, ret, cfg):
        return self.linhas.setdefault((ret, cfg), dict.fromkeys(COLUNAS, '') | {'retangulo': ret, 'configuracao': cfg})

    def salvar(self):
        tmp = self.arq.with_suffix('.tmp')
        with open(tmp, 'w', newline='', encoding='utf-8-sig') as f:
            w = csv.DictWriter(f, COLUNAS, delimiter=';', extrasaction='ignore')
            w.writeheader()
            w.writerows(self.linhas.values())
        try:
            os.replace(tmp, self.arq)
            self.avisou = False
        except PermissionError:
            os.replace(tmp, self.copia)
            if not self.avisou:
                print(f'AVISO: {self.arq.name} está aberto em outro programa; gravando em {self.copia.name}.')
                self.avisou = True


def vivado(tcl, pasta, **kw):
    """Inicia o Vivado em batch na pasta dada."""
    with open(pasta / 'stdout.txt', 'w') as saida:
        return subprocess.Popen([str(VIVADO), '-mode', 'batch', '-nojournal', '-log', 'vivado.log', '-source', str(tcl)],
                                cwd=pasta, stdout=saida, stderr=subprocess.STDOUT, **kw)


def matar(proc):
    """Encerra o Vivado e os processos filhos dele."""
    subprocess.run(['taskkill', '/T', '/F', '/PID', str(proc.pid)], capture_output=True)


def preparar_base(base):
    """Copia a síntese e o XDC (sem Pblock) e lista os SLICEs do chip, uma vez por busca."""
    base.mkdir(parents=True, exist_ok=True)
    dcp, xdc, sitios = base / 'top_core.dcp', base / 'base.xdc', base / 'sitios.csv'
    if not dcp.exists():
        if not DCP_GUI.exists():
            sys.exit(f'Falta a síntese da GUI: {DCP_GUI}\nRode a síntese (synth_1) no Vivado e tente de novo.')
        shutil.copy2(DCP_GUI, dcp)
    elif DCP_GUI.exists() and DCP_GUI.stat().st_mtime > dcp.stat().st_mtime + 2:
        print('AVISO: a síntese da GUI mudou depois do início desta busca. Ela continua com a antiga;\n'
              '       para testar a nova, use --nome <outro>.')
    if not xdc.exists():
        linhas = XDC.read_text(encoding='utf-8', errors='replace').splitlines()
        xdc.write_text('\n'.join(l for l in linhas if 'pblock' not in l.lower()) + '\n', encoding='utf-8')
    if not sitios.exists():
        print('Listando os SLICEs do chip (uma vez)...')
        tcl = base / 'sitios.tcl'
        tcl.write_text('open_checkpoint top_core.dcp\nset f [open sitios.tmp w]\n'
                       'foreach s [get_sites -filter {SITE_TYPE =~ SLICE*}] { puts $f "$s;[get_property SITE_TYPE $s]" }\n'
                       'close $f\nfile rename -force sitios.tmp sitios.csv\n', encoding='utf-8')
        vivado(tcl, base).wait()
        if not sitios.exists():
            sys.exit(f'O Vivado falhou ao listar os SLICEs (ver {base / "vivado.log"}).')
    tipos = {}
    for l in sitios.read_text().splitlines():
        nome, tipo = l.split(';')
        x, y = map(int, re.match(r'SLICE_X(\d+)Y(\d+)', nome).groups())
        tipos[(x, y)] = tipo
    return dcp, xdc, tipos


def candidatos(tipos):
    """Retângulos válidos, dos mais próximos do melhor conhecido para os mais distantes."""
    lista = []
    for x0 in X0S:
        for y0 in Y0S:
            for larg in LARGURAS:
                for alt in ALTURAS:
                    celas = [tipos[(x, y)] for x in range(x0, x0 + larg) for y in range(y0, y0 + alt) if (x, y) in tipos]
                    slicem = celas.count('SLICEM')
                    if SLICEM_MIN <= slicem <= SLICEM_MAX:
                        lista.append({'ret': f'SLICE_X{x0}Y{y0}:SLICE_X{x0 + larg - 1}Y{y0 + alt - 1}',
                                      'x0': x0, 'y0': y0, 'largura': larg, 'altura': alt,
                                      'slices_retangulo': len(celas), 'slicem_retangulo': slicem})
    rx, ry, rl, ra = REFERENCIA
    lista.sort(key=lambda c: (abs(c['x0'] - rx) / 2 + abs(c['y0'] - ry) / 5 + abs(c['largura'] - rl) / 4
                              + abs(c['altura'] - ra) / 5, c['y0'], c['x0'], c['largura'], c['altura']))
    # O segundo é sempre o run sem Pblock, para comparar.
    lista.insert(1, {'ret': SEM, 'x0': '', 'y0': '', 'largura': '', 'altura': '',
                     'slices_retangulo': '', 'slicem_retangulo': ''})
    return lista


def script_run(dcp, xdc, ret, cfg, threads):
    """Tcl de um run: monta o projeto, cria o Pblock, implementa e grava resultado.txt no fim."""
    pblock = '' if ret == SEM else f'''create_pblock pb_core
add_cells_to_pblock [get_pblocks pb_core] [get_cells core_inst]
resize_pblock [get_pblocks pb_core] -add {{{ret}}}
set_property IS_SOFT FALSE [get_pblocks pb_core]'''
    passos = '\n'.join(CONFIGS[cfg])
    return f'''set_param general.maxThreads {threads}
create_project -in_memory -part {PARTE}
set_property design_mode GateLvl [current_fileset]
add_files -quiet {caminho_tcl(dcp)}
read_xdc {caminho_tcl(xdc)}
link_design -top top_core -part {PARTE}
if {{[llength [get_pblocks -quiet]]}} {{ delete_pblocks [get_pblocks] }}
{pblock}
{passos}
source {caminho_tcl(RAIZ / 'scripts' / 'familias.tcl')}
report_utilization -file util.rpt
report_timing_summary -max_paths 10 -file timing.rpt
set ws [report_timing_summary -no_detailed_paths -return_string]
regexp {{\\n\\s+(-?[\\d.]+)\\s+(-?[\\d.]+)\\s+(\\d+)\\s+\\d+\\s+(-?[\\d.]+)}} $ws -> wns tns falhas whs
set dentro(x) 0
if {{[llength [get_pblocks -quiet pb_core]]}} {{ foreach s [get_sites -of_objects [get_pblocks pb_core]] {{ set dentro($s) 1 }} }}
set fora 0
foreach c [get_cells -hier -filter {{IS_PRIMITIVE && NAME =~ core_inst/*}}] {{
    set l [get_property LOC $c]
    if {{![string match SLICE* $l]}} continue
    set usados($l) 1
    if {{[get_property SITE_TYPE [get_sites $l]] eq "SLICEM"}} {{ set usadosm($l) 1 }}
    if {{[llength [get_pblocks -quiet pb_core]] && ![info exists dentro($l)]}} {{ incr fora }}
}}
if {{$wns >= 0}} {{ write_checkpoint -force routed.dcp }}
set f [open resultado.tmp w]
puts $f "WNS=$wns"
puts $f "TNS=$tns"
puts $f "falhas=$falhas"
puts $f "WHS=$whs"
puts $f "niveis=[get_property LOGIC_LEVELS [get_timing_paths -max_paths 1 -setup]]"
puts $f "slices_usados=[array size usados]"
puts $f "slicem_usados=[array size usadosm]"
puts $f "celulas_fora=$fora"
close $f
file rename -force resultado.tmp resultado.txt
'''


def ler_resultado(pasta, linha):
    """Completa a linha com os arquivos do run; False se o run não terminou."""
    arq = pasta / 'resultado.txt'
    if not arq.exists():
        return False
    for l in arq.read_text().splitlines():
        chave, valor = l.split('=', 1)
        linha[chave] = br(valor)
    for l in (pasta / 'familias.txt').read_text(errors='replace').splitlines():
        c = l.split()
        if len(c) > 1 and c[0] in FAMILIAS:
            linha[c[0]] = br(c[1])
    util = (pasta / 'util.rpt').read_text(errors='replace')
    for coluna, nome in (('LUTs', 'Slice LUTs'), ('LUTRAM', 'LUT as Memory'), ('FFs', 'Slice Registers')):
        m = re.search(rf'^\|\s*{nome}\*?\s*\|\s*(\d+)', util, re.M)
        linha[coluna] = m.group(1) if m else ''
    linha['fecha_100MHz'] = 'SIM' if num(linha['WNS']) >= 0 else 'nao'
    linha['status'], linha['mensagem'] = 'ok', ''
    linha['fim'] = dt.datetime.fromtimestamp(arq.stat().st_mtime).strftime('%Y-%m-%d %H:%M:%S')
    inicio = dt.datetime.strptime(linha['inicio'], '%Y-%m-%d %H:%M:%S')
    linha['duracao_min'] = br(round((arq.stat().st_mtime - inicio.timestamp()) / 60, 1))
    return True


def concluido(planilha, ret, cfg):
    linha = planilha.linhas.get((ret, cfg))
    return bool(linha) and (linha['status'] == 'ok' or (linha['status'] == 'erro' and (num(linha['erros']) or 0) >= 2))


def mostrar_melhores(planilha, quantos=10):
    feitos = sorted((l for l in planilha.linhas.values() if l['status'] == 'ok'), key=lambda l: -num(l['WNS']))
    if not feitos:
        return
    fecham = sum(num(l['WNS']) >= 0 for l in feitos)
    print(f'\n{fecham} run(s) fecham 100 MHz. Melhores:')
    for l in feitos[:quantos]:
        print(f"  WNS {l['WNS']:>7} ns  {l['configuracao']:<16} {l['retangulo']}")
    print(f'Planilha: {planilha.arq}')


def main():
    ap = argparse.ArgumentParser(description='Busca de Pblock com planilha e retomada.')
    ap.add_argument('--nome', default='principal')
    ap.add_argument('--paralelo', type=int, default=4)
    ap.add_argument('--horas', type=float)
    ap.add_argument('--max', type=int)
    ap.add_argument('--listar', action='store_true')
    args = ap.parse_args()

    pasta = RAIZ / 'build' / 'busca_pblock' / args.nome
    pasta.mkdir(parents=True, exist_ok=True)
    trava = open(pasta / 'trava', 'a+')   # solta sozinha quando o processo termina
    trava.seek(0)
    if not args.listar:
        try:
            msvcrt.locking(trava.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError:
            sys.exit(f'Já existe uma busca "{args.nome}" rodando.')

    dcp, xdc, tipos = preparar_base(pasta / 'base')
    planilha = Planilha(pasta)
    cands = candidatos(tipos)
    todos = [(c, cfg) for c in cands for cfg in CONFIGS]

    if not args.listar:
        # Linhas "rodando" são de uma execução interrompida: aproveita o que terminou.
        for linha in planilha.linhas.values():
            if linha['status'] == 'rodando' and not ler_resultado(pasta / linha['pasta'], linha):
                linha['status'], linha['mensagem'] = 'interrompido', 'será rodado de novo'
        if planilha.linhas:
            planilha.salvar()

    fila = [(c, cfg) for c, cfg in todos if not concluido(planilha, c['ret'], cfg)]
    print(f'Busca "{args.nome}": {len(cands)} posições x {len(CONFIGS)} configurações = {len(todos)} runs; '
          f'feitos {len(todos) - len(fila)}, faltam {len(fila)}.')
    if not fila:
        print('ACABOU: todas as possibilidades já foram testadas.')
        mostrar_melhores(planilha)
        return
    if args.listar:
        mostrar_melhores(planilha)
        return

    ctypes.windll.kernel32.SetThreadExecutionState(0x80000001)   # não deixa o PC suspender
    threads = max(2, min(8, (os.cpu_count() or 8) // args.paralelo))
    comeco, abertos, ativos = time.time(), 0, []
    try:
        while True:
            while (fila and len(ativos) < args.paralelo
                   and (args.max is None or abertos < args.max)
                   and (args.horas is None or time.time() - comeco < args.horas * 3600)):
                c, cfg = fila.pop(0)
                linha = planilha.linha(c['ret'], cfg)
                nome = 'sem' if c['ret'] == SEM else c['ret'].replace('SLICE_', '').replace(':', '_')
                rel = f"runs/{nome}__{cfg}__{dt.datetime.now():%Y%m%d-%H%M%S}"
                destino = pasta / rel
                destino.mkdir(parents=True, exist_ok=True)
                linha.update({k: c[k] for k in ('x0', 'y0', 'largura', 'altura', 'slices_retangulo', 'slicem_retangulo')})
                linha.update(status='rodando', inicio=agora(), fim='', pasta=rel, mensagem='')
                planilha.salvar()              # grava antes de rodar
                (destino / 'run.tcl').write_text(script_run(dcp, xdc, c['ret'], cfg, threads), encoding='utf-8')
                proc = vivado(destino / 'run.tcl', destino, creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
                ativos.append((proc, linha, destino, time.time()))
                abertos += 1
                print(f'[{agora()}] início  {cfg:<16} {c["ret"]}')
            if not ativos:
                break
            time.sleep(5)
            for item in list(ativos):
                proc, linha, destino, t0 = item
                estourou = time.time() - t0 > TIMEOUT_MIN * 60
                if proc.poll() is None and not estourou:
                    continue
                if estourou:
                    matar(proc)
                ativos.remove(item)
                if not ler_resultado(destino, linha):
                    log = destino / 'vivado.log'
                    erros = [l for l in log.read_text(errors='replace').splitlines() if l.startswith('ERROR')] if log.exists() else []
                    linha.update(status='erro', fim=agora(), erros=int(num(linha['erros']) or 0) + 1,
                                 mensagem='tempo esgotado' if estourou else (erros[0][:200] if erros else 'sem resultado'))
                planilha.salvar()
                restam = len(fila) + len(ativos)
                print(f"[{agora()}] fim     {linha['configuracao']:<16} {linha['retangulo']}  "
                      f"WNS {linha['WNS'] or linha['mensagem']}  (faltam {restam})")
    except KeyboardInterrupt:
        print('\nInterrompido. Encerrando os runs abertos; eles rodam de novo na próxima execução.')
        for proc, *_ in ativos:
            matar(proc)
        mostrar_melhores(planilha)
        sys.exit(130)

    faltam = sum(not concluido(planilha, c['ret'], cfg) for c, cfg in todos)
    if faltam:
        print(f'\nParou pelo limite pedido; faltam {faltam} runs. Rode de novo para continuar.')
    else:
        print('\nACABOU: todas as possibilidades foram testadas.')
    mostrar_melhores(planilha)


if __name__ == '__main__':
    main()
