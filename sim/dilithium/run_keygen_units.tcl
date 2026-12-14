# Focused UVM KeyGen tests dispatched by run_uvm.do.
if {$DILITHIUM_RUN ne "verification"} {error "Use DILITHIUM_RUN verification"}
set suite [string toupper $DILITHIUM_UVM_SUITE]
set results [file join $here results]
if {[info exists DILITHIUM_UVM_OUT]} {set results [file normalize $DILITHIUM_UVM_OUT]}
set report_dir [file join $results uvm $suite]
set library keygen_units_work
set library_dir [file join $results work $library]
file mkdir $report_dir [file dirname $library_dir]
if {![file exists $library_dir]} {vlib $library_dir}
vmap $library $library_dir
source [file join $here setup_cyclonev.tcl]
set project [file join $repo FPGA Quartus dilithium]
set source_list [open [file join $project dilithium_full.qsf] r]
foreach line [split [read $source_list] "\n"] {
  if {[regexp {SYSTEMVERILOG_FILE\s+(.+)$} [string trim $line] -> source]} {
    vlog -sv -work $library [file normalize [file join $project [string trim $source "\" "]]]
  }
}
close $source_list
set tb [file join $repo tb_uvm tb_uvm_dilithium]
set fixture_tool [file join $here check_keygen_units.py]
set fixtures [expr {$suite in {KG-A07 KG-A10 KG-A11 KG-A17 KG-M06}}]
if {$fixtures} {exec python $fixture_tool prepare $suite $report_dir}
set options {}
set run_prefixes {uvm}
set runs {{}}
set plan_bins [dict create KG-A10 14 KG-A11 30 KG-A16 240 KG-A17 3 KG-M04 2 KG-M05 6 KG-M06 3 KG-M08 25]
switch $suite {
  KG-A07 {
    set top kg_uvm_sampler_writer
    set options {-gMIXED_ORDER=1 -gSTRESS_QUEUE=1 -gINPUT_BYTES=8}
    set run_prefixes {uvm_same_bank uvm_different_banks}
    set runs {{-gDIFFERENT_BANKS=0} {-gDIFFERENT_BANKS=1}}
  }
  KG-A10 - KG-A11 - KG-A17 - KG-M06 {
    set top kg_uvm_ntt_dma
    set options {-gTIMING_PIPELINE=1 -gREGISTER_RETIREMENT=1}
    if {$suite eq "KG-A10"} {
      set run_prefixes {uvm_expansion}
      lappend options +KG_A10
    }
    if {$suite eq "KG-A11"} {lappend options +KG_A11}
    if {$suite eq "KG-A17"} {lappend options +KG_A17}
  }
  KG-A16 {
    set top kg_uvm_process
    set options {-gEXHAUSTIVE=0}
  }
  KG-M04 - KG-M08 {
    set top kg_uvm_memory
    set options {-gCOHERENT_ADMISSION=1 -gLOCAL_DESCRIPTOR=1}
    if {$suite eq "KG-M08"} {lappend options +KG_M08}
  }
  KG-M05 {set top kg_uvm_bank_pipe}
}
vlog -sv -L mtiUvm +define+KEYGEN_FOCUSED_UVM \
  +incdir+$tb -work $library [file join $tb tb_top.sv]
if {![batch_mode]} {transcript file [file join $report_dir uvm_gui.log]}
foreach extra $runs prefix $run_prefixes {
  set instance_name $suite
  if {$suite eq "KG-A07"} {
    set bins [expr {$prefix eq "uvm_same_bank" ? 2 : 3}]
    set instance_name ${suite}_${prefix}
  } else {set bins [dict get $plan_bins $suite]}
  set compare_args {}
  if {$fixtures} {
    if {$suite eq "KG-A07"} {
      set expected_file writer_mixed_expected.txt
      set variant [expr {"-gDIFFERENT_BANKS=1" in $extra ? "different" : "same"}]
      set capture_file writer_mixed_${variant}_outputs.txt
    } else {
      set expected_file ntt_expected.txt
      set capture_file ntt_dma_outputs.txt
    }
    lappend compare_args "+KG_EXPECTED=[file join $report_dir $expected_file]"
    lappend compare_args "+KG_CAPTURE=[file join $report_dir $capture_file]"
  }
  vsim -L cyclonev_ver -coverage -voptargs=+acc {*}$options {*}$extra $library.$top \
    "+KG_UNIT_DIR=$report_dir" "+KG_FOCUSED_SUITE=$suite" \
    +KG_FOCUSED_BINS=$bins +KG_FOCUSED_NAME=$instance_name {*}$compare_args
  onfinish stop
  run -all
  if {[examine -radix unsigned /$top/uvm_test_passed] != 1} {
    error "$suite failed; inspect the transcript"
  }
  coverage save -testname $instance_name [file join $report_dir $prefix.ucdb]
  coverage report -cvg -details -output [file join $report_dir ${prefix}_functional.rpt]
  quit -sim
}
if {$fixtures} {echo [exec python $fixture_tool compare $suite $report_dir]}
if {$suite eq "KG-A07"} {
  set vcover [file join [file dirname [info nameofexecutable]] vcover]
  if {$::tcl_platform(platform) eq "windows"} {append vcover .exe}
  set combined [file join $report_dir uvm.ucdb]
  echo [exec $vcover merge -totals $combined \
    [file join $report_dir uvm_same_bank.ucdb] [file join $report_dir uvm_different_banks.ucdb]]
  echo [exec $vcover report -cvg -details -output [file join $report_dir uvm_functional.rpt] $combined]
}
echo "KeyGen focused UVM results: $report_dir"
