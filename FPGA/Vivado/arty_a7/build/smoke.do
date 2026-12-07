onerror {quit -code 1}
set root D:/GitHub/dilithium-hp-hw
set here $root/sim/dilithium
source $here/setup_cyclonev.tcl
vlib work
set qsf $root/quartus/dilithium/dilithium_full.qsf
set fd [open $qsf r]
while {[gets $fd line] >= 0} {
    if {[regexp {SYSTEMVERILOG_FILE\s+(.+)$} $line -> file]} {
        vlog -sv [file normalize [file join [file dirname $qsf] $file]]
    }
}
close $fd
vlog -sv -timescale 1ns/1ps ../board_uart.sv ../arty_dilithium_top.sv tb_board.sv
vsim -L cyclonev_ver work.tb_board
run -all
quit -code 0
