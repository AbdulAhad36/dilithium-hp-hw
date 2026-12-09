create_clock -name board_clk -period 20.000 [get_ports clk]
derive_pll_clocks
derive_clock_uncertainty

# KEY0 enters a synchronizer. The LEDs have no synchronous receiver.
set_false_path -from [get_ports reset_button]
set_false_path -to [get_ports {active_led fault_led}]
