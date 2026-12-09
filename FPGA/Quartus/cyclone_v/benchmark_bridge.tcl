# System Console subprocess. Python owns the loopback listener and the timeout.
proc read_bytes {service count} {
    set bytes {}
    set deadline [expr {[clock milliseconds] + 5000}]
    while {[llength $bytes] < $count} {
        set chunk [bytestream_receive $service [expr {min(256, $count - [llength $bytes])}]]
        if {[llength $chunk]} {
            lappend bytes {*}$chunk
        } elseif {[clock milliseconds] >= $deadline} {
            error "FPGA JTAG reply timed out. Check the loaded Rev G bitstream and press KEY0 before retrying."
        } else {
            after 2
        }
    }
    binary scan [binary format c* $bytes] H* hex
    return $hex
}

set channel [socket 127.0.0.1 $::env(DILITHIUM_JTAG_BRIDGE_PORT)]
fconfigure $channel -buffering line -translation lf -encoding ascii
if {[catch {
    set services [get_service_paths bytestream]
    if {[llength $services] != 1} {
        error "Expected one FPGA JTAG byte stream, found [llength $services]. Connect one USB-Blaster and program dilithium_jtag.sof."
    }
    set service [lindex $services 0]
    open_service bytestream $service
    puts $channel READY
    while {[gets $channel line] >= 0} {
        lassign $line command value
        switch -- $command {
            write {
                if {[string length $value] > 512 || ![regexp {^([0-9a-f]{2})+$} $value]} {
                    error "Invalid write chunk"
                }
                binary scan [binary format H* $value] c* signed
                set bytes {}
                foreach byte $signed { lappend bytes [expr {$byte & 255}] }
                bytestream_send $service $bytes
                puts $channel OK
            }
            read {
                if {![string is integer -strict $value] || $value < 1 || $value > 8192} {
                    error "Invalid read size"
                }
                puts $channel "DATA [read_bytes $service $value]"
            }
            default { error "Unknown benchmark bridge command" }
        }
    }
} message]} {
    catch { puts $channel "ERROR [string map [list \n { } \r { }] $message]" }
}
if {[info exists service]} { catch { close_service bytestream $service } }
close $channel
exit
