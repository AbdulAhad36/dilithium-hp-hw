package require qsys

create_system rev_g_stream
set_project_property DEVICE_FAMILY "Cyclone V"
set_project_property DEVICE 5CSEMA5F31C6

add_instance jtag altera_jtag_dc_streaming
set_instance_parameter_value jtag PURPOSE 0
set_instance_parameter_value jtag UPSTREAM_FIFO_SIZE 512
set_instance_parameter_value jtag DOWNSTREAM_FIFO_SIZE 512
set_instance_parameter_value jtag USE_DOWNSTREAM_READY 1

foreach {name interface} {clk clock reset clock_reset rx src tx sink} {
    set_interface_property $name EXPORT_OF jtag.$interface
}
save_system rev_g_stream.qsys
