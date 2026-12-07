set root D:/GitHub/dilithium-hp-hw
set out $root/FPGA/Vivado/arty_a7/build
cd $out
open_project $out/arty_dilithium.xpr
add_files -fileset sim_1 -norecurse $out/tb_board.sv
set_property top tb_board [get_filesets sim_1]
set_property xsim.simulate.runtime 0ns [get_filesets sim_1]
launch_simulation
run all
close_sim
