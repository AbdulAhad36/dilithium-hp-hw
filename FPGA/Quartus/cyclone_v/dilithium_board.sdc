# The 50 MHz board clock is the PLL reference. TimeQuest derives the core clock.
create_clock -name board_clk -period 20.000 [get_ports clk]
derive_pll_clocks
derive_clock_uncertainty

# RX and reset enter synchronizers. The UART receiver and LEDs are asynchronous
# to this clock. The internal paths through the UART and core remain timed.
set_false_path -from [get_ports {uart_rx reset_button}]
set_false_path -to [get_ports {uart_tx active_led fault_led}]
