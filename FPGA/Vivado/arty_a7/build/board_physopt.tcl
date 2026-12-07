open_checkpoint board_routed.dcp
phys_opt_design -directive Explore
report_timing_summary -delay_type min_max -file board_timing_physopt.rpt
foreach kind {max min} {
    set p [get_timing_paths -delay_type $kind -max_paths 1]
    if {![llength $p] || [get_property SLACK [lindex $p 0]] < 0} {
        error "Board timing did not pass after physical optimization ($kind)."
    }
}
write_checkpoint -force board_routed_physopt.dcp
report_utilization -file board_utilization_physopt.rpt
write_bitstream -force arty_dilithium_top.bit
puts BOARD_BUILD_PASS
