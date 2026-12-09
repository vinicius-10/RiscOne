# @file programar_placa.tcl
# @brief Grava um bitstream na Nexys A7 pelo Hardware Manager do Vivado, em modo batch.
#
# Chamado pelo scripts/programar_placa.ps1, no diretorio build/placa/:
#   vivado -mode batch -source programar_placa.tcl -tclargs <detect|program> [<arquivo.bit>]
#
# detect:  so conecta no hw_server local e lista o alvo JTAG e o FPGA encontrados.
# program: alem disso, grava o .bit no FPGA (configuracao volatil, perde ao desligar a placa).
#
# Mensagens com o prefixo "PLACA:" sao repassadas pelo .ps1.
# "PLACA: OK" = sucesso; "PLACA: SEM_PLACA" = nenhum alvo JTAG ou FPGA xc7a100t encontrado.

lassign $argv modo bit

open_hw_manager
connect_hw_server -allow_non_jtag

set alvos [get_hw_targets -quiet]
if {![llength $alvos]} {
    puts "PLACA: SEM_PLACA nenhum alvo JTAG encontrado (cabo USB ligado e placa ligada?)"
    disconnect_hw_server
    exit 0
}
foreach t $alvos { puts "PLACA: alvo $t" }
open_hw_target [lindex $alvos 0]

set devs [get_hw_devices -quiet xc7a100t*]
if {![llength $devs]} {
    puts "PLACA: SEM_PLACA FPGA xc7a100t nao encontrado (dispositivos: [get_hw_devices -quiet])"
    close_hw_target
    disconnect_hw_server
    exit 0
}
set dev [lindex $devs 0]
current_hw_device $dev
refresh_hw_device -update_hw_probes false $dev
puts "PLACA: dispositivo $dev"

if {$modo eq "program"} {
    set t0 [clock milliseconds]
    set_property PROGRAM.FILE $bit $dev
    set_property PROBES.FILE {} $dev
    program_hw_devices $dev
    puts "PLACA: gravado em [expr {([clock milliseconds] - $t0) / 1000.0}] s"
}

close_hw_target
disconnect_hw_server
close_hw_manager
puts "PLACA: OK"
