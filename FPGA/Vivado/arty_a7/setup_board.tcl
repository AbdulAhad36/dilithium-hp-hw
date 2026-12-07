# Run from Vivado batch mode. 'build' also implements and writes a bitstream.
set here [file dirname [file normalize [info script]]]
set root [file normalize [file join $here ../../..]]
set build_dir [file join $here build]
set part xc7a100tcsg324-1
if {$argc > 1 || ($argc == 1 && [lindex $argv 0] ne "build")} {
    error "Usage: setup_board.tcl [build]"
}

set qsf [file join $root quartus dilithium dilithium_full.qsf]
if {![file exists $qsf]} {
    set qsf [file join $root FPGA quartus dilithium dilithium_full.qsf]
}
set list_file [open $qsf r]
set sources {}
while {[gets $list_file line] >= 0} {
    if {[regexp {^set_global_assignment -name SYSTEMVERILOG_FILE\s+(.+)$} $line -> relative]} {
        lappend sources [file normalize [file join [file dirname $qsf] [string trim $relative "\" "]]]
    }
}
close $list_file
if {[llength $sources] == 0} { error "No RTL sources found in $qsf" }
lappend sources [file join $here board_uart.sv] [file join $here arty_dilithium_top.sv]

file mkdir $build_dir
create_project -force -part $part arty_dilithium $build_dir
add_files -norecurse $sources
set_property top arty_dilithium_top [get_filesets sources_1]
set_property verilog_define {XILINX} [get_filesets sources_1]
add_files -norecurse -fileset constrs_1 [file join $here arty_a7.xdc]
update_compile_order -fileset sources_1
puts "Arty project: [file join $build_dir arty_dilithium.xpr]"

if {$argc == 1} {
    # Keep batch implementation in this Vivado process. GUI runs use impl_1.
    set_param general.maxThreads 4
    synth_design -top arty_dilithium_top -part $part -constrset constrs_1
    opt_design
    place_design
    route_design
    write_checkpoint -force [file join $build_dir board_routed.dcp]
    set timing_report [file join $build_dir board_timing.rpt]
    report_timing_summary -delay_type min_max -file $timing_report
    report_utilization -file [file join $build_dir board_utilization.rpt]
    foreach kind {max min} {
        set paths [get_timing_paths -delay_type $kind -max_paths 1]
        if {![llength $paths] || [get_property SLACK [lindex $paths 0]] < 0} {
            error "Board timing did not pass ($kind). See $timing_report."
        }
    }
    set bitstream [file join $build_dir arty_dilithium_top.bit]
    write_bitstream -force $bitstream
    puts "BOARD_BUILD_PASS: $bitstream"
}
