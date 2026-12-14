# Focused KeyGen sampler and regroup suites dispatched by run_uvm.do.
if {$DILITHIUM_RUN ne "verification"} {
  error "Use DILITHIUM_RUN verification for a focused KeyGen sampler suite"
}
set suite [string toupper $DILITHIUM_UVM_SUITE]
set results [file join $here results]
if {[info exists DILITHIUM_UVM_OUT]} {set results [file normalize $DILITHIUM_UVM_OUT]}
set report_dir [file join $results uvm $suite]
set library keygen_sampler_work
set library_dir [file join $results work $library]
file mkdir $report_dir [file dirname $library_dir]
if {![file exists $library_dir]} {vlib $library_dir}
vmap $library $library_dir
set rtl [file join $repo src]
foreach source {sampler_pkg sampler_secret_lane sampler_mask_unpack sampler_input_prepare sampler_ball sampler_compact sampler} {
  vlog -sv -work $library [file join $rtl sampler $source.sv]
}
vlog -sv -work $library [file join $rtl controller helpers dilithium_pkg.sv]
vlog -sv -work $library [file join $rtl controller keygen.sv]
vlog -sv -work $library [file join $rtl controller datapath sampler_writer.sv]
vlog -sv -L mtiUvm +define+KEYGEN_SAMPLER_UVM -work $library \
  [file join $repo tb_uvm tb_uvm_dilithium tb_top.sv]
if {![batch_mode]} {transcript file [file join $report_dir uvm_gui.log]}
# Keep the bench pass flag visible to the launcher in fast and GUI runs.
vsim -coverage -voptargs=+acc $library.tb_keygen_sampler \
  +KG_SAMPLER_SUITE=$suite "+KG_SAMPLER_CSV=[file join $report_dir uvm_checked.csv]" \
  "+KG_REGROUP_CAPTURE=[file join $report_dir regroup_words.txt]"
onfinish stop
run -all
if {[examine -radix unsigned /tb_keygen_sampler/test_passed] != 1} {
  error "$suite failed; inspect the transcript"
}
coverage save -testname $suite [file join $report_dir uvm.ucdb]
coverage report -cvg -details -output [file join $report_dir uvm_functional.rpt]
echo "KeyGen sampler results: $report_dir"
