`default_nettype none
module de1_soc_dilithium_top #(
    parameter bit USE_85_MHZ = 1'b0
) (
    input  wire logic clk,
    input  wire logic reset_button,
    input  wire logic uart_rx,
    output wire logic uart_tx,
    output wire logic active_led, fault_led
);
  localparam integer CORE_CLOCK_MHZ = USE_85_MHZ ? 85 : 110;
  localparam integer UART_BAUD = 460_800;
  localparam integer UART_BIT_CLOCKS = (CORE_CLOCK_MHZ * 1_000_000 + UART_BAUD / 2) / UART_BAUD;
  localparam PLL_OUTPUT_FREQUENCY = USE_85_MHZ ? "85.00 MHz" : "110.0 MHz";

  wire logic core_clk, pll_locked;
  altera_pll #(
      .fractional_vco_multiplier("false"),
      .reference_clock_frequency("50.0 MHz"),
      .operation_mode("direct"),
      .number_of_clocks(1),
      .output_clock_frequency0(PLL_OUTPUT_FREQUENCY),
      .phase_shift0("0 ps"),
      .duty_cycle0(50),
      .pll_type("General"),
      .pll_subtype("General")
  ) core_pll (
      .refclk(clk), .rst(1'b0), .outclk(core_clk), .locked(pll_locked),
      .fboutclk(), .fbclk(1'b0)
  );

  // The transport synchronizes this reset to the PLL output clock.
  cyclone_v_dilithium_top #(.UART_BIT_CLOCKS(UART_BIT_CLOCKS)) transport (
      .clk(core_clk), .reset_button(!reset_button || !pll_locked),
      .uart_rx(uart_rx), .uart_tx(uart_tx),
      .active_led(active_led), .fault_led(fault_led)
  );
endmodule
`default_nettype wire
