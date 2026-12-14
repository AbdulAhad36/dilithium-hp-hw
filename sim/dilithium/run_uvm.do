# Full-operation main UVM. Questa Transcript, repository root or sim/:
# do sim/dilithium/run_uvm.do   (root); do dilithium/run_uvm.do   (sim/)
if {[batch_mode]} {onerror {quit -code 1 -f}} else {onerror {abort}}
set launch [file normalize [pwd]]
if {[file exists [file join $launch sim dilithium run_uvm.do]]} {
  set here [file join $launch sim dilithium]
} elseif {[file exists [file join $launch dilithium run_uvm.do]]} {
  set here [file join $launch dilithium]
} else {set here $launch}
set repo [file normalize [file join $here .. ..]]

# verification runs the selected UVM suites; nist runs NIST_full alone.
# all includes NIST_full and all available UVM suites unless one is selected.
if {![info exists DILITHIUM_RUN]} {set DILITHIUM_RUN verification}
if {$DILITHIUM_RUN ni {verification nist all}} {
  error "DILITHIUM_RUN must be verification, nist or all"
}
if {![info exists DILITHIUM_FAST]} {set DILITHIUM_FAST 1}
if {$DILITHIUM_FAST ni {0 1}} {error "DILITHIUM_FAST must be 0 or 1"}
set access {}
if {!$DILITHIUM_FAST} {lappend access -voptargs=+acc}
set show_waves [expr {![batch_mode] && !$DILITHIUM_FAST}]
if {![info exists DILITHIUM_NIST_CASES]} {set DILITHIUM_NIST_CASES full}
if {$DILITHIUM_NIST_CASES ni {full diagnostic protocol}} {
  error "DILITHIUM_NIST_CASES must be full, diagnostic or protocol"
}
if {![info exists DILITHIUM_OPERATION]} {set DILITHIUM_OPERATION all}
if {$DILITHIUM_OPERATION ni {all keygen sign verify}} {error "DILITHIUM_OPERATION must be all, keygen, sign or verify"}
set sampler_suites {KG-A04 KG-A05 KG-A06 KG-A10 KG-A18}
set unit_suites {KG-A07 KG-A11 KG-A16 KG-A17 KG-M04 KG-M05 KG-M06 KG-M08}
set focused_suites {}
set all_uvm 0
set default_suites {keygen seed-patterns same-seed-levels invalid-command seed-input seed-expansion key-switch completion-stall command-latch ntt-terms unused-inputs public-key-hash job-ids key-fields t1-memory inverse-add early-ready reset-start repeat-keygen key-word-stalls memory-reuse matrix-ring busy-start key-bit-boundaries pre-ntt pk-host-stall pk-hash-stall pk-both-stall memory-roles matrix-coefficients rounding-boundaries}
if {![info exists DILITHIUM_UVM_SUITE]} {
  if {$DILITHIUM_RUN eq "all"} {
    set all_uvm 1
  } elseif {[info exists DILITHIUM_UVM_SEED_PATTERNS] && $DILITHIUM_UVM_SEED_PATTERNS} {
    set suites {seed-patterns}
  } elseif {[info exists DILITHIUM_UVM_KEYGEN] && $DILITHIUM_UVM_KEYGEN} {
    set suites {keygen}
  } else {
    set suites $default_suites
  }
} else {
  switch -nocase -- $DILITHIUM_UVM_SUITE {
    KG-C01 -
    KGC01 -
    KGCO1 -
    keygen {set suites {keygen}}
    KG-C02 -
    KGC02 -
    KGCO2 -
    seed-patterns {set suites {seed-patterns}}
    KG-C05 -
    KGC05 -
    KGCO5 {set suites {same-seed-levels}}
    KG-C09 -
    KGC09 -
    KGCO9 {set suites {invalid-command}}
    KG-A01 -
    KGA01 {set suites {seed-input}}
    KG-A02 -
    KGA02 {set suites {seed-expansion}}
    KG-P02 {set suites {key-switch}}
    KG-P09 {set suites {completion-stall}}
    KG-C08 {set suites {command-latch}}
    KG-A12 {set suites {ntt-terms}}
    KG-C10 {set suites {unused-inputs}}
    KG-P07 {set suites {public-key-hash}}
    KG-C06 {set suites {job-ids}}
    KG-P03 {set suites {key-fields}}
    KG-M03 {set suites {t1-memory}}
    KG-A14 {set suites {inverse-add}}
    KG-P10 {set suites {early-ready}}
    KG-C11 {set suites {reset-start}}
    KG-C04 {set suites {repeat-keygen}}
    KG-P08 {set suites {key-word-stalls}}
    KG-M07 {set suites {memory-reuse}}
    KG-M02 {set suites {matrix-ring}}
    KG-C07 {set suites {busy-start}}
    KG-P01 {set suites {key-bit-boundaries}}
    KG-A09 {set suites {pre-ntt}}
    KG-P04 {set suites {pk-host-stall}}
    KG-P05 {set suites {pk-hash-stall}}
    KG-P06 {set suites {pk-both-stall}}
    KG-M01 {set suites {memory-roles}}
    KG-A03 {set suites {matrix-coefficients}}
    KG-A15 {set suites {rounding-boundaries}}
    SG-R02 {set suites {SG-R02}}
    SG-R03 {set suites {SG-R03}}
    KG-R03 - KG-R04 {set suites [list [string toupper $DILITHIUM_UVM_SUITE]]}
    VF-C02 - VF-C09 - VF-C12 {set suites [list [string toupper $DILITHIUM_UVM_SUITE]]}
    KG-C12 - SG-C03 - SG-C04 - SG-C06 - SG-C10 - SG-C11 - SG-C14 - SG-I04 - SG-I05 - SG-I06 - SG-I07 - SG-I08 - SG-I09 - SG-P01 - SG-P04 - SG-P06 - SG-P07 - SG-Z03 - SG-C15 - SG-C12 - SG-C01 - VF-C01 - SG-R01 - SG-A05 - SG-A06 - SG-A09 - VF-A02 {
      set suites [list [string toupper $DILITHIUM_UVM_SUITE]]
    }
    all {set all_uvm 1}
    default {
      set selected [string toupper $DILITHIUM_UVM_SUITE]
      if {$selected ni [concat $sampler_suites $unit_suites]} {
        error "Unknown DILITHIUM_UVM_SUITE. Select a verification-plan test ID or all."
      }
      set focused_suites [list $selected]
      set suites {}
    }
  }
}

set results [file join $here results]
set workdir [file join $here work]
if {[info exists DILITHIUM_UVM_OUT]} {
  set results [file normalize $DILITHIUM_UVM_OUT]
  set workdir [file join $results work]
}
set prepare [file join $here prepare_nist.py]
set compare [file join $here compare_nist_outputs.py]
set golden [file join $repo dilithium-sw-model golden golden.py]
set run_nist [expr {$DILITHIUM_RUN ne "verification"}]
set suite_dir [dict create keygen KG-C01 seed-patterns KG-C02 same-seed-levels KG-C05 \
                         invalid-command KG-C09 seed-input KG-A01 seed-expansion KG-A02 \
                         key-switch KG-P02 completion-stall KG-P09 command-latch KG-C08 \
                         ntt-terms KG-A12 unused-inputs KG-C10 public-key-hash KG-P07 job-ids KG-C06 \
                         key-fields KG-P03 t1-memory KG-M03 inverse-add KG-A14 early-ready KG-P10 \
                         reset-start KG-C11 repeat-keygen KG-C04 key-word-stalls KG-P08 \
                         memory-reuse KG-M07 matrix-ring KG-M02 busy-start KG-C07 \
                         key-bit-boundaries KG-P01 pre-ntt KG-A09 pk-host-stall KG-P04 \
                         pk-hash-stall KG-P05 pk-both-stall KG-P06 memory-roles KG-M01 \
                         matrix-coefficients KG-A03 rounding-boundaries KG-A15 \
                         SG-R02 SG-R02 SG-R03 SG-R03 SG-R01 SG-R01 KG-R03 KG-R03 KG-R04 KG-R04 \
                         SG-A05 SG-A05 SG-A06 SG-A06 SG-A09 SG-A09 VF-A02 VF-A02 \
                         VF-C02 VF-C02 VF-C09 VF-C09 VF-C12 VF-C12 \
                         KG-C12 KG-C12 SG-C03 SG-C03 SG-C04 SG-C04 SG-C06 SG-C06 SG-C10 SG-C10 SG-C11 SG-C11 \
                         SG-I04 SG-I04 SG-I05 SG-I05 SG-I06 SG-I06 SG-I07 SG-I07 SG-I08 SG-I08 \
                         SG-C14 SG-C14 SG-I09 SG-I09 SG-P01 SG-P01 SG-P04 SG-P04 SG-P06 SG-P06 SG-P07 SG-P07 \
                         SG-Z03 SG-Z03 SG-C15 SG-C15 SG-C12 SG-C12 SG-C01 SG-C01 VF-C01 VF-C01]
if {$all_uvm} {
  set suites [dict keys $suite_dir]
  set focused_suites [concat $sampler_suites $unit_suites]
}
if {$DILITHIUM_RUN eq "nist"} {
  set suites {}
  set focused_suites {}
}
proc run_focused_uvm {here repo focused_suites sampler_suites unit_suites} {
  global DILITHIUM_RUN DILITHIUM_UVM_SUITE DILITHIUM_UVM_OUT
  set saved_mode $DILITHIUM_RUN
  set saved_selector_exists [info exists DILITHIUM_UVM_SUITE]
  if {$saved_selector_exists} {set saved_selector $DILITHIUM_UVM_SUITE}
  try {
    set DILITHIUM_RUN verification
    foreach focused_suite $focused_suites {
      set DILITHIUM_UVM_SUITE $focused_suite
      if {$focused_suite in $sampler_suites} {
        source [file join $here run_keygen_sampler.tcl]
        if {$focused_suite eq "KG-A10" || [llength $focused_suites] > 1} {quit -sim}
      }
      if {$focused_suite in $unit_suites || $focused_suite eq "KG-A10"} {
        source [file join $here run_keygen_units.tcl]
      }
    }
  } finally {
    set DILITHIUM_RUN $saved_mode
    if {$saved_selector_exists} {
      set DILITHIUM_UVM_SUITE $saved_selector
    } else {unset -nocomplain DILITHIUM_UVM_SUITE}
  }
}
if {!$run_nist && ![llength $suites]} {
  run_focused_uvm $here $repo $focused_suites $sampler_suites $unit_suites
  return
}
set nist_dir [file join $results NIST_board_match]
if {$DILITHIUM_NIST_CASES eq "protocol"} {set nist_dir [file join $results NIST_full]}
set nist_code_coverage [expr {$run_nist && $DILITHIUM_NIST_CASES eq "diagnostic"}]
if {$run_nist} {
  echo [exec python $prepare --suite $DILITHIUM_NIST_CASES --operation $DILITHIUM_OPERATION --out $nist_dir]
}
if {"keygen" in $suites} {
  echo [exec python $prepare --suite keygen-uvm --out [file join $results uvm [dict get $suite_dir keygen]]]
}
foreach suite $suites {
  # SG-C01 / VF-C01: Build fixtures from the published NIST corpus.
  if {$suite in {SG-C01 VF-C01}} {
    echo [exec python $prepare --suite $suite --out [file join $results uvm $suite]]
  } elseif {$suite ne "keygen"} {
    echo [exec python $golden uvm --suite $suite --out [file join $results uvm [dict get $suite_dir $suite]]]
  }
}

source [file join $here setup_cyclonev.tcl]
set work_alias dilithium_uvm_work
file mkdir [file dirname $workdir]
if {![file exists $workdir]} {vlib $workdir}
vmap $work_alias $workdir
set quartus_project_dir [file join $repo FPGA Quartus dilithium]
set fd [open [file join $quartus_project_dir dilithium_full.qsf] r]
set qsf [read $fd];close $fd
foreach line [split $qsf "\n"] {
  if {[regexp {SYSTEMVERILOG_FILE\s+(.+)$} [string trim $line] -> source]} {
    set source [file normalize [file join $quartus_project_dir [string trim $source "\" "]]]
    if {(![llength $suites] && !$nist_code_coverage) ||
        [file tail $source] in {keccak_pkg.sv sampler_pkg.sv ntt_pkg.sv}} {
      vlog -sv -work $work_alias $source
    } else {vlog -sv +cover=sbceft -work $work_alias $source}
  }
}
if {[llength $suites]} {
  set tb [file join $repo tb_uvm tb_uvm_dilithium]
  vlog -sv -work $work_alias [file join $tb dilithium_if.sv]
  vlog -sv -L mtiUvm +incdir+$tb -work $work_alias [file join $tb dilithium_uvm_pkg.sv] [file join $tb tb_top.sv]
}
if {$run_nist} {
  vlog -sv -work $work_alias [file join $repo tb tb_dilithium tb_main.sv]
  # tb_main defaults to diagnostic when launched directly. Always specify
  # both modes so preparation, simulation and comparison select the same files.
  set diagnostic [expr {$DILITHIUM_NIST_CASES eq "diagnostic"}]
  set protocol [expr {$DILITHIUM_NIST_CASES eq "protocol"}]
  set generics [list -gDIAGNOSTIC=$diagnostic -gPROTOCOL=$protocol]
  set nist_coverage_options {}
  if {$nist_code_coverage} {lappend nist_coverage_options -coverage}
  echo "Running [file tail $nist_dir] ($DILITHIUM_NIST_CASES, $DILITHIUM_OPERATION)"
  vsim -L cyclonev_ver {*}$access {*}$generics {*}$nist_coverage_options -wlf [file join $nist_dir nist_${DILITHIUM_NIST_CASES}.wlf] $work_alias.tb_main +DILITHIUM_DATA_DIR=$nist_dir
  onfinish stop
  if {$show_waves} {
    view transcript;view wave
    add wave /tb_main/clk /tb_main/rst /tb_main/start_* /tb_main/done_* /tb_main/fault_o
    add wave /tb_main/key_* /tb_main/signature_* /tb_main/sign_input_* /tb_main/verify_input_*
    log /tb_main/*
  }
  run -all
  set compare_args [list --capture-dir $nist_dir --suite $DILITHIUM_NIST_CASES]
  if {!$protocol} {
    lappend compare_args --board-cycles [file join $repo FPGA Quartus cyclone_v output_files board_cycles_full.csv]
  }
  echo [exec python $compare {*}$compare_args]
  if {$nist_code_coverage} {
    set prefix [file join $nist_dir nist_diagnostic]
    coverage save ${prefix}.ucdb
    set coverage_dut /tb_main/dut
    source [file join $here report_uvm_coverage.tcl]
    unset coverage_dut
  }
  echo "NIST results: $nist_dir"
  if {[llength $suites]} {quit -sim}
}

if {[llength $suites]} {
  set extra [list +DILITHIUM_SUITE_COUNT=[llength $suites]]
  set names {}
  foreach suite $suites {
    set index [llength $names]
    set name [dict get $suite_dir $suite]
    set fixture_dir [file join $results uvm $name]
    lappend names $name
    lappend extra +DILITHIUM_SUITE_${index}_NAME=$name +DILITHIUM_SUITE_${index}_DIR=$fixture_dir
    if {$suite eq "seed-patterns"} {lappend extra +DILITHIUM_UVM_SEED_PATTERNS}
    if {$suite eq "same-seed-levels"} {lappend extra +DILITHIUM_UVM_SAME_SEED_LEVELS}
    if {$suite ni {keygen seed-patterns same-seed-levels}} {
      lappend extra +DILITHIUM_CHECK_[string map {- _} $name]
    }
  }
  set report_name [lindex $names 0]
  if {$all_uvm} {
    set report_name all_integrated
  } elseif {[llength $names] > 1} {
    set report_name default_integrated
  }
  set report_dir [file join $results uvm $report_name]
  file mkdir $report_dir
  set basename uvm
  if {[info exists DILITHIUM_INJECT_BAD_KEY] && $DILITHIUM_INJECT_BAD_KEY} {
    set basename uvm_negative
    lappend extra +DILITHIUM_INJECT_BAD_KEY
  }
  set prefix [file join $report_dir $basename]
  echo "Running UVM tests: [join $names {, }]"
  if {![batch_mode]} {transcript file ${prefix}_gui.log}
  vsim -L cyclonev_ver -coverage {*}$access -sv_seed 20261024 -wlf ${prefix}.wlf $work_alias.tb_top +UVM_TESTNAME=dilithium_regression_test +DILITHIUM_BASENAME=$basename {*}$extra
  onfinish stop
  if {![batch_mode]} {
    view transcript;view covergroups;view instance;view canalysis
  }
  if {$show_waves} {
    view wave
    delete wave *
    add wave -divider {Main clock and accepted commands}
    add wave /tb_top/clk /tb_top/vif/rst /tb_top/vif/start_* /tb_top/vif/busy_o /tb_top/vif/main_state /tb_top/vif/owners
    add wave -divider {Sign and Verify frames}
    add wave -radix hexadecimal /tb_top/vif/sign_input_* /tb_top/vif/verify_input_*
    add wave -divider {Encoded keys and signatures}
    add wave -radix hexadecimal /tb_top/vif/key_* /tb_top/vif/signature_*
    add wave -divider {Completion and retries}
    add wave /tb_top/vif/done_* /tb_top/vif/verify_accept_o /tb_top/vif/sign_attempts_o /tb_top/vif/sign_rejections_o /tb_top/vif/sign_next_nonce_o
    add wave -divider {Shared engines and memory}
    add wave /tb_top/vif/hash_active /tb_top/vif/ntt_busy /tb_top/vif/process_busy /tb_top/vif/bank_ports /tb_top/vif/bank_owners /tb_top/vif/datapath_idle /tb_top/vif/bank_collision /tb_top/vif/fault_o
    log /tb_top/vif/*
    configure wave -signalnamewidth 1
  }
  run -all
  if {[examine -radix unsigned /tb_top/vif/test_passed] != 1} {error "Dilithium UVM failed; inspect SCOREBOARD/PROTOCOL messages"}
  # KG-P07: The scoreboard closed the capture at retirement. Check the
  # digest of the bytes observed on the public interface before saving results.
  if {"public-key-hash" in $suites} {
    echo [exec python $compare --uvm-dir [file join $results uvm KG-P07] --uvm-basename $basename]
  }
  # SG-C04: Independently verify the signatures transferred by the DUT.
  # SG-P01: Decode the captured signature fields before saving results.
  foreach signature_suite {SG-C04 SG-P01} {
    if {$signature_suite in $suites} {
      echo [exec python $compare --uvm-dir [file join $results uvm $signature_suite] --uvm-basename $basename]
    }
  }
  # Give independent suites distinct test records for vcover merge.
  coverage save -testname $report_name ${prefix}.ucdb
  source [file join $here report_uvm_coverage.tcl]
  if {$show_waves} {wave zoom range 0ns 4000ns;view wave}
  echo "UVM coverage and waveforms: $report_dir"
  echo "Per-test checked cases and latency: [file join $results uvm]"
}
if {[llength $focused_suites]} {
  quit -sim
  run_focused_uvm $here $repo $focused_suites $sampler_suites $unit_suites
}
