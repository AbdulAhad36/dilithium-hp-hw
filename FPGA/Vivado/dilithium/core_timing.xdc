# Internal clock for the out-of-context Dilithium core benchmark.
#create_clock -name clk -period 6.667 [get_ports clk]
create_clock -name clk -period 5.89 [get_ports clk]
#create_clock -name clk -period 4.6 [get_ports clk]

# The benchmark has no external launch or capture device.
set_false_path -from [all_inputs]   
set_false_path -to [all_outputs]
