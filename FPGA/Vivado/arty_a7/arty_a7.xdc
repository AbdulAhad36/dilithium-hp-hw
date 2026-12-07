# Digilent Arty A7-100T master XDC, with direction named at the FPGA.
set_property -dict {PACKAGE_PIN E3 IOSTANDARD LVCMOS33} [get_ports clk]
create_clock -name clk -period 10.000 [get_ports clk]
set_property -dict {PACKAGE_PIN D9 IOSTANDARD LVCMOS33} [get_ports reset_button]
set_property -dict {PACKAGE_PIN A9 IOSTANDARD LVCMOS33} [get_ports uart_rx]
set_property -dict {PACKAGE_PIN D10 IOSTANDARD LVCMOS33} [get_ports uart_tx]
set_property -dict {PACKAGE_PIN H5 IOSTANDARD LVCMOS33} [get_ports active_led]
set_property -dict {PACKAGE_PIN J5 IOSTANDARD LVCMOS33} [get_ports fault_led]

# UART RX and BTN0 enter synchronizers. UART TX and LEDs have no external
# synchronous capture clock. All internal core and board logic remains timed.
set_false_path -from [get_ports {uart_rx reset_button}]
set_false_path -to [get_ports {uart_tx active_led fault_led}]
