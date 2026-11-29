# Temporary timing-closure target: 100 MHz. Keep the 150+ MHz optimization goal.
create_clock -name clk -period 10.000 [get_ports clk]
derive_clock_uncertainty
# Standalone internal benchmark;physical I/O timing is not closed here.
set_false_path -from [get_ports rst]
set_false_path -from [remove_from_collection [all_inputs] [get_ports {clk rst}]]
set_false_path -to [all_outputs]
