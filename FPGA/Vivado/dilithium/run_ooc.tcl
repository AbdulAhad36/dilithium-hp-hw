# Synthesize and place-and-route the Dilithium core as an out-of-context block.
# This measures core logic without requiring board pins for its wide stream ports.

set script_dir [file dirname [file normalize [info script]]]
set repo_root [file normalize [file join $script_dir ../../..]]
set run_name timing
if {[llength $argv] > 0} {
    if {[llength $argv] != 1 || ![regexp {^[A-Za-z0-9_-]+$} [lindex $argv 0]]} {
        error "Pass one run name containing only letters, digits, underscores or hyphens."
    }
    set run_name [lindex $argv 0]
}
set build_dir [file join $script_dir build $run_name]
set result_dir [file join $script_dir results $run_name]
set part xc7a200tfbg484-3

file mkdir $build_dir
file mkdir $result_dir
cd $build_dir
set_param general.maxThreads 4
create_project -force -part $part dilithium_vivado $build_dir
set_property source_mgmt_mode None [current_project]

puts "Vivado version: [version -short]"
puts "Target part: $part"
puts "Flow: out-of-context synthesis, placement, routing and timing"

# Reuse the production Quartus file list so both tools see the same RTL.
set qsf_path [file join $repo_root FPGA quartus dilithium dilithium_full.qsf]
if {![file exists $qsf_path]} {
    set qsf_path [file join $repo_root quartus dilithium dilithium_full.qsf]
}
set qsf_dir [file dirname $qsf_path]
set qsf_file [open $qsf_path r]
set prefix {set_global_assignment -name SYSTEMVERILOG_FILE }
set source_files {}
while {[gets $qsf_file line] >= 0} {
    if {[string first $prefix $line] == 0} {
        set relative_path [string trim [string range $line [string length $prefix] end] "\" "]
        lappend source_files [file normalize [file join $qsf_dir $relative_path]]
    }
}
close $qsf_file

if {[llength $source_files] == 0} {
    error "No SystemVerilog sources found in $qsf_path"
}

set source_set [get_filesets sources_1]
add_files -norecurse -fileset $source_set $source_files
set_property file_type SystemVerilog [get_files -of_objects $source_set]
set_property top dilithium $source_set
set_property verilog_define {XILINX} $source_set
update_compile_order -fileset sources_1

# Use the same timing constraints as the Vivado GUI project.
add_files -fileset constrs_1 -norecurse [file join $script_dir core_timing.xdc]

synth_design -top dilithium -part $part -mode out_of_context -flatten_hierarchy rebuilt \
    -constrset constrs_1 -retiming
set active_clock [get_clocks -quiet clk]
if {[llength $active_clock] != 1} {
    error "The synthesized design does not have the clk constraint."
}
set clock_period_ns [get_property PERIOD $active_clock]
puts "Clock target: $clock_period_ns ns"
write_checkpoint -force [file join $build_dir dilithium_post_synth.dcp]
report_utilization -file [file join $result_dir synthesis_utilization.rpt]

# The baseline's critical path was dominated by routing on a high fanout net.
opt_design -directive ExploreWithRemap
place_design -directive ExtraNetDelay_high
phys_opt_design -directive AggressiveExplore
route_design -directive NoTimingRelaxation
phys_opt_design -directive Explore
write_checkpoint -force [file join $build_dir dilithium_post_route.dcp]

report_route_status -file [file join $result_dir route_status.rpt]
report_utilization -file [file join $result_dir post_route_utilization.rpt]
report_timing_summary -delay_type min_max -file [file join $result_dir post_route_timing.rpt]
report_timing -delay_type max -max_paths 30 -sort_by slack -path_type full_clock_expanded \
    -file [file join $result_dir worst_setup_paths.rpt]
report_timing -delay_type min -max_paths 30 -sort_by slack -path_type full_clock_expanded \
    -file [file join $result_dir worst_hold_paths.rpt]
report_clock_utilization -file [file join $result_dir clock_utilization.rpt]

set worst_path [get_timing_paths -delay_type max -max_paths 1]
if {[llength $worst_path] > 0} {
    set worst_slack [get_property SLACK [lindex $worst_path 0]]
    set estimated_period [expr {$clock_period_ns - $worst_slack}]
    set estimated_fmax_mhz [expr {1000.0 / $estimated_period}]
    puts [format "POST_ROUTE_WNS_NS=%.3f" $worst_slack]
    puts [format "POST_ROUTE_ESTIMATED_FMAX_MHZ=%.2f" $estimated_fmax_mhz]
} else {
    puts "POST_ROUTE_WNS_NS=NO_REGISTER_PATHS_FOUND"
}

puts "VIVADO_OOC_FLOW_PASS"
puts "Reports: $result_dir"
