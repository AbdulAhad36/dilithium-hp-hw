# Import only the RTL list. The core-only clock and virtual pins are separate.
set board_dir [file dirname [file normalize [info script]]]
set core_qsf [file normalize [file join $board_dir ../dilithium/dilithium_full.qsf]]
set manifest [open $core_qsf r]
set core_sources 0
while {[gets $manifest line] >= 0} {
    if {[regexp {^set_global_assignment -name SYSTEMVERILOG_FILE\s+(.+)$} $line -> path]} {
        set path [file normalize [file join [file dirname $core_qsf] [string trim $path "\" "]]]
        set_global_assignment -name SYSTEMVERILOG_FILE $path
        incr core_sources
    }
}
close $manifest
if {$core_sources == 0} { error "No RTL sources found in $core_qsf" }

