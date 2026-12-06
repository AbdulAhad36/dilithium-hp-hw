# Internal clock for the out-of-context Dilithium core benchmark.
#create_clock -name clk -period 6.667 [get_ports clk]
create_clock -name clk -period 5.88 [get_ports clk]
#create_clock -name clk -period 5.55 [get_ports clk]

# The benchmark has no external launch or capture device.
set_false_path -from [all_inputs]   
set_false_path -to [all_outputs]
