# @file trocar_programa.tcl
# @brief Troca o programa de um checkpoint roteado sem sintese nem implementacao (prototipo A).
#
# Chamado pelo scripts/trocar_programa.ps1, no diretorio de saida:
#   vivado -mode batch -source trocar_programa.tcl -tclargs <dcp> <program_bytes.mem> <data.mem> <check|bit> <sim|nosim> <dir_base> <palavras_imem> <palavras_dmem>
# (palavras_imem/palavras_dmem = memorias.imem.palavras e memorias.dmem.palavras do processador.json)
#
# 1. Abre o checkpoint roteado (synth.ps1 -SaveDcp ou implementacao do projeto).
# 2. Confere que o checkpoint base tem o programa dos .mem que foram para a sintese (os do
#    <dir_base>: build/synth/<tag>/ ou os .mem instalados, com -Run): prova que o mapeamento abaixo esta certo.
# 3. Monta o INIT de cada celula de memoria a partir dos .mem novos:
#    - IMEM (instr_mem/mem_reg*): macros RAM64M, 64 enderecos x 3 bits. Propriedades da celula
#      (postas pela sintese): ram_addr_begin/ram_addr_end = faixa de palavras, ram_slice_begin/
#      ram_slice_end = faixa de bits. INIT_A/B/C = bits slice_begin, +1, +2; bit k do INIT =
#      palavra ram_addr_begin + k. INIT_D (porta so de escrita) nao e usado na leitura.
#    - DMEM (data_memory_inst/mem_reg*): macros RAM256X1S, INIT de 256 bits, 1 bit por celula.
#    - instr_reg (search): 32 FFs com INIT = bit da palavra 0 (estado da configuracao).
#    Ao mudar o INIT da macro, o Vivado atualiza as folhas (RAMD64E/RAMS64E); as folhas nao
#    aceitam set_property direto.
# 4. Confere a cobertura (todo bit de todo endereco em exatamente uma celula) e le de volta.
# 5. Modo bit: write_bitstream (sem place/route) e grava o checkpoint alterado.
#    Com sim: write_verilog -mode funcsim para simular o netlist com o programa novo.
#
# Mensagens com o prefixo "TROCA:" sao repassadas pelo .ps1. "TROCA: OK" = sucesso.

# Modo preparar (contrato 1.11.0): o checkpoint abre antes do programa existir.
#   vivado ... -tclargs preparar <dcp> <pasta_sinal> <dir_base> <palavras_imem> <palavras_dmem>
# Depois de abrir, escreve pasta_sinal/pronto.txt e espera pasta_sinal/pedido.txt, com 5 linhas:
# program_bytes.mem, data.mem, check|bit, sim|nosim e a pasta de saida (o cwd passa a ser essa pasta).
set preparo [expr {[lindex $argv 0] eq "preparar"}]
if {$preparo} {
    lassign $argv _ dcp dir_sinal dir_base IMEM_WORDS DMEM_WORDS
} else {
    lassign $argv dcp prog_mem data_mem modo sim dir_base IMEM_WORDS DMEM_WORDS
}
foreach n [list $IMEM_WORDS $DMEM_WORDS] {
    if {![string is integer -strict $n] || $n <= 0} { error "tamanho de memoria invalido nos argumentos: '$n' (palavras)" }
}

# Le um .mem do $readmemh: tokens hexadecimais, comentarios //. Sem suporte a @endereco.
proc ler_mem {arq} {
    set f [open $arq r]
    set tokens {}
    foreach linha [split [read $f] "\n"] {
        regsub {//.*$} $linha {} linha
        foreach t [regexp -all -inline {\S+} $linha] {
            if {[string index $t 0] eq "@"} { error "$arq: enderecos @ nao suportados" }
            lappend tokens [scan $t %x]
        }
    }
    close $f
    return $tokens
}

# Palavras de 32 bits da IMEM (program_bytes.mem: uma palavra por token) e da DMEM (data.mem:
# um byte por token em ordem de endereco, palavra w = {byte 4w+3, ..., byte 4w}). Enderecos sem
# valor no arquivo ficam 0, como na sintese.
proc palavras_imem {arq n} {
    set t [ler_mem $arq]
    if {[llength $t] > $n} { error "$arq: [llength $t] palavras, IMEM tem $n" }
    while {[llength $t] < $n} { lappend t 0 }
    return $t
}
proc palavras_dmem {arq n} {
    set b [ler_mem $arq]
    if {[llength $b] > 4 * $n} { error "$arq: [llength $b] bytes, DMEM tem [expr {4 * $n}]" }
    while {[llength $b] < 4 * $n} { lappend b 0 }
    set w {}
    for {set i 0} {$i < $n} {incr i} {
        lappend w [expr {[lindex $b [expr {4*$i}]] | ([lindex $b [expr {4*$i+1}]] << 8) |
                         ([lindex $b [expr {4*$i+2}]] << 16) | ([lindex $b [expr {4*$i+3}]] << 24)}]
    }
    return $w
}

# INIT de nbits (hex, MSB primeiro): bit k = bit `bit` da palavra base + k.
proc init_hex {palavras base bit nbits} {
    set s ""
    for {set nib [expr {$nbits / 4 - 1}]} {$nib >= 0} {incr nib -1} {
        set v 0
        for {set j 3} {$j >= 0} {incr j -1} {
            set w [lindex $palavras [expr {$base + 4*$nib + $j}]]
            set v [expr {($v << 1) | (($w >> $bit) & 1)}]
        }
        append s [format %X $v]
    }
    return "${nbits}'h$s"
}

# Celulas de uma memoria: lista de {celula propriedade base bit nbits}.
# RAM64M: INIT_A/B/C para os bits slice_begin..slice_end. RAM256X1S: INIT, 1 bit.
proc celulas_mem {padrao} {
    set lista {}
    foreach c [get_cells -hier -filter "NAME =~ $padrao && PRIMITIVE_GROUP == DMEM && PRIMITIVE_LEVEL == MACRO"] {
        set ab [get_property ram_addr_begin $c]
        set ae [get_property ram_addr_end $c]
        set sb [get_property ram_slice_begin $c]
        set se [get_property ram_slice_end $c]
        set off [get_property ram_offset $c]
        if {$off ne "" && $off != 0} { error "$c: ram_offset = $off nao suportado" }
        switch [get_property REF_NAME $c] {
            RAM64M {
                if {$ae - $ab != 63 || $se - $sb > 2} { error "$c: faixa inesperada $ab..$ae / $sb..$se" }
                set portas {INIT_A INIT_B INIT_C}
                for {set b $sb} {$b <= $se} {incr b} {
                    lappend lista [list $c [lindex $portas [expr {$b - $sb}]] $ab $b 64]
                }
            }
            RAM256X1S {
                if {$ae - $ab != 255 || $se != $sb} { error "$c: faixa inesperada $ab..$ae / $sb..$se" }
                lappend lista [list $c INIT $ab $sb 256]
            }
            default { error "$c: primitiva [get_property REF_NAME $c] nao suportada" }
        }
    }
    return $lista
}

# Cobertura: cada (endereco, bit) em exatamente uma celula.
proc conferir_cobertura {nome lista nwords} {
    array set cob {}
    foreach e $lista {
        lassign $e c p base bit nbits
        for {set a $base} {$a < $base + $nbits} {incr a} {
            if {[info exists cob($a,$bit)]} { error "$nome: endereco $a bit $bit em duas celulas" }
            set cob($a,$bit) 1
        }
    }
    set faltam 0
    for {set a 0} {$a < $nwords} {incr a} {
        for {set b 0} {$b < 32} {incr b} { if {![info exists cob($a,$b)]} { incr faltam } }
    }
    if {$faltam || [array size cob] != $nwords * 32} {
        error "$nome: cobertura incompleta ($faltam bits sem celula, [array size cob] cobertos)"
    }
    puts "TROCA: $nome: [llength [lsort -unique [lmap e $lista {lindex $e 0}]]] celulas cobrem $nwords x 32 bits"
}

# Compara o INIT atual de cada celula com o esperado; devolve o numero de diferencas.
proc diferencas {lista palavras} {
    set n 0
    foreach e $lista {
        lassign $e c p base bit nbits
        if {[string toupper [get_property $p $c]] ne [string toupper [init_hex $palavras $base $bit $nbits]]} { incr n }
    }
    return $n
}

# FFs do registrador da instrucao: lista de {celula bit}, replicas incluidas.
proc ffs_instr {} {
    set lista {}
    foreach f [get_cells -hier -filter {NAME =~ *search_inst/instr_reg_reg* && REF_NAME =~ FD*}] {
        if {![regexp {instr_reg_reg\[(\d+)\]} $f -> b]} { error "$f: bit nao identificado" }
        lappend lista [list $f $b]
    }
    set bits [lsort -unique -integer [lmap e $lista {lindex $e 1}]]
    if {[llength $bits] != 32} { error "instr_reg: [llength $bits] bits encontrados, esperado 32" }
    puts "TROCA: instr_reg: [llength $lista] FFs (32 bits)"
    return $lista
}
proc ffs_diferencas {ffs w0} {
    set n 0
    foreach e $ffs {
        lassign $e f b
        if {[get_property INIT $f] ne "1'b[expr {($w0 >> $b) & 1}]"} { incr n }
    }
    return $n
}

set t0 [clock milliseconds]
open_checkpoint $dcp
set t_open [expr {[clock milliseconds] - $t0}]

if {$preparo} {
    set f [open [file join $dir_sinal pronto.txt] w]; puts $f ok; close $f
    puts "TROCA: preparada"
    set pedido [file join $dir_sinal pedido.txt]
    while {![file exists $pedido]} { after 300 }
    set f [open $pedido r]; set campos [split [read $f] "\n"]; close $f
    file delete -force $pedido
    file delete -force [file join $dir_sinal pronto.txt]
    lassign [lmap c $campos {string trim $c}] prog_mem data_mem modo sim saida
    # Bitstream e checkpoint saem na pasta do programa (cwd).
    cd $saida
    puts "TROCA: saida $saida $modo"
}

set imem [celulas_mem *search_inst/instr_mem/mem_reg*]
set dmem [celulas_mem *data_memory_inst/mem_reg*]
conferir_cobertura IMEM $imem $IMEM_WORDS
conferir_cobertura DMEM $dmem $DMEM_WORDS
set ffs [ffs_instr]

# Programa da base (os .mem de <dir_base>): o checkpoint tem que bater com ele.
set base_i [palavras_imem [file join $dir_base program_bytes.mem] $IMEM_WORDS]
set base_d [palavras_dmem [file join $dir_base data.mem] $DMEM_WORDS]
set di [diferencas $imem $base_i]
set dd [diferencas $dmem $base_d]
set df [ffs_diferencas $ffs [lindex $base_i 0]]
puts "TROCA: base vs .mem da base: IMEM $di, DMEM $dd, instr_reg $df INITs diferentes"
if {$di || $dd || $df} { error "o checkpoint base nao bate com os .mem da base: mapeamento errado" }

# Programa novo.
set novo_i [palavras_imem $prog_mem $IMEM_WORDS]
set novo_d [palavras_dmem $data_mem $DMEM_WORDS]
set t1 [clock milliseconds]
set mudou 0
foreach {lista pal} [list $imem $novo_i $dmem $novo_d] {
    foreach e $lista {
        lassign $e c p base bit nbits
        set v [init_hex $pal $base $bit $nbits]
        if {[string toupper [get_property $p $c]] ne $v} { set_property $p $v $c; incr mudou }
    }
}
foreach e $ffs {
    lassign $e f b
    set v "1'b[expr {([lindex $novo_i 0] >> $b) & 1}]"
    if {[get_property INIT $f] ne $v} { set_property INIT $v $f; incr mudou }
}
set t_set [expr {[clock milliseconds] - $t1}]

# Leitura de volta: macros, FFs e as folhas (o que vai para o bitstream).
set di [diferencas $imem $novo_i]
set dd [diferencas $dmem $novo_d]
set df [ffs_diferencas $ffs [lindex $novo_i 0]]
set folhas 0
foreach e $imem {
    lassign $e c p base bit nbits
    set folha [get_cells $c/RAM[string index $p end]]
    if {[get_property INIT $folha] ne [get_property $p $c]} { incr folhas }
}
puts "TROCA: $mudou INITs alterados; leitura de volta: IMEM $di, DMEM $dd, instr_reg $df, folhas IMEM $folhas diferentes"
if {$di || $dd || $df || $folhas} { error "leitura de volta nao bate com o programa novo" }

if {$modo eq "bit"} {
    set t2 [clock milliseconds]
    write_bitstream -force top_core.bit
    set t_bit [expr {[clock milliseconds] - $t2}]
    puts "TROCA: tempos: open_checkpoint [expr {$t_open/1000.0}] s, INIT [expr {$t_set/1000.0}] s, write_bitstream [expr {$t_bit/1000.0}] s"
    write_checkpoint -force top_core_trocado.dcp
} else {
    puts "TROCA: tempos: open_checkpoint [expr {$t_open/1000.0}] s, INIT [expr {$t_set/1000.0}] s (modo check, sem bitstream)"
}
if {$sim eq "sim"} {
    write_verilog -force -mode funcsim top_core_funcsim.v
}
puts "TROCA: OK"
