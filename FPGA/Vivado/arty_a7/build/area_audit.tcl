set out [file dirname [file normalize [info script]]]
set root [file normalize [file join $out ../../../..]]
set_param general.maxThreads 4
foreach {name dcp} [list arty [file join $out board_routed_physopt.dcp] core [file join $root FPGA Vivado dilithium dilithium_vivado.runs impl_1 dilithium_postroute_physopt.dcp]] {
    puts "OPEN $name $dcp"
    open_checkpoint $dcp
    report_utilization -hierarchical -hierarchical_depth 9 -file [file join $out audit_${name}_hier.rpt]
    report_utilization -file [file join $out audit_${name}_total.rpt]
    if {[llength [info commands report_ram_utilization]]} {
        catch {report_ram_utilization -file [file join $out audit_${name}_ram.rpt]} reason
        puts "RAM report: $reason"
    }
    set f [open [file join $out audit_${name}_primitives.tsv] w]
    puts $f "ref\tcell\treadA\treadB\twriteA\twriteB"
    foreach c [get_cells -hierarchical -filter {REF_NAME =~ RAMB* || REF_NAME =~ RAMD* || REF_NAME =~ RAMS* || REF_NAME =~ RAM32* || REF_NAME =~ RAM64* || REF_NAME =~ RAM128* || REF_NAME =~ DSP48* || REF_NAME =~ SRL*}] {
        set fields [list [get_property REF_NAME $c] $c]
        foreach prop {READ_WIDTH_A READ_WIDTH_B WRITE_WIDTH_A WRITE_WIDTH_B} { lappend fields [get_property -quiet $prop $c] }
        puts $f [join $fields "\t"]
    }
    close $f
    close_design
    puts "AUDIT_DONE $name"
}
