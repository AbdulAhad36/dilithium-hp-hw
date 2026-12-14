onerror {quit -f -code 1}
set repo [file normalize {D:/GitHub/dilithium-hp-hw}]
set here [file join $repo sim dilithium]
source [file join $here setup_cyclonev.tcl]
proc build {repo lib use_baseline} {
  if {![file exists $lib]} {vlib $lib}
  vmap $lib [file normalize $lib]
  set qsf [file join $repo FPGA Quartus dilithium dilithium_full.qsf]
  set fd [open $qsf r]
  while {[gets $fd line] >= 0} {
    if {[regexp {SYSTEMVERILOG_FILE\s+(.+)$} $line -> src]} {
      set src [file normalize [file join [file dirname $qsf] $src]]
      set frozen [file normalize baseline_[file tail $src]]
      if {$use_baseline && [file exists $frozen]} {set src $frozen}
      vlog -sv -work $lib $src
    }
  }
  close $fd
  vlog -sv -work $lib tb_main_profile.sv
}
build $repo candidate 0
set py C:/Python314/python.exe
set new [file normalize diagnostic]
set old [file normalize base_capture]
puts [exec $py [file join $here prepare_nist.py] --suite diagnostic --operation all --out $new]
foreach {lib dir} [list candidate $new] {
  vsim -L cyclonev_ver -gDIAGNOSTIC=1 $lib.tb_main +SCHEDULE_AUDIT +SIGN_SCHEDULE_AUDIT +DILITHIUM_DATA_DIR=$dir
  onfinish stop
  run -all
  if {[runStatus] ne "ready" && [runStatus] ne "break"} {puts [runStatus]}
  quit -sim
  puts [exec $py [file join $here compare_nist_outputs.py] --capture-dir $dir --suite diagnostic]
}
quit -f -code 0





