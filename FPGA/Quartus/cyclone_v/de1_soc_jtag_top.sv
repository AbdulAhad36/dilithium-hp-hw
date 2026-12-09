`default_nettype none
module de1_soc_jtag_top (
    input  wire logic clk, reset_button,
    output wire logic active_led, fault_led
);
  wire logic core_clk, pll_locked, rst;
  altera_pll #(
      .fractional_vco_multiplier("false"),
      .reference_clock_frequency("50.0 MHz"),
      .operation_mode("direct"),
      .number_of_clocks(1),
      .output_clock_frequency0("85.0 MHz"),
      .phase_shift0("0 ps"),
      .duty_cycle0(50),
      .pll_type("General"),
      .pll_subtype("General")
  ) core_pll (
      .refclk(clk), .rst(1'b0), .outclk(core_clk), .locked(pll_locked),
      .fboutclk(), .fbclk(1'b0)
  );

  (* ASYNC_REG = "TRUE" *) logic [2:0] reset_sync = '1;
  always_ff @(posedge core_clk)
    reset_sync <= {reset_sync[1:0], !reset_button || !pll_locked};
  assign rst = reset_sync[2];

  wire logic [7:0] rx_data, tx_data;
  wire logic rx_valid, rx_ready, tx_valid, tx_ready;
  rev_g_stream usb_blaster (
      .clk_clk(core_clk), .reset_reset_n(!rst),
      .rx_data(rx_data), .rx_valid(rx_valid), .rx_ready(rx_ready),
      .tx_data(tx_data), .tx_valid(tx_valid), .tx_ready(tx_ready)
  );

  dilithium_board_protocol protocol (
      .clk(core_clk), .rst(rst), .rx_data(rx_data),
      .rx_valid(rx_valid && rx_ready), .rx_ready(rx_ready), .rx_error(1'b0),
      .tx_data(tx_data), .tx_valid(tx_valid), .tx_ready(tx_ready),
      .active_led(active_led), .fault_led(fault_led)
  );
endmodule
`default_nettype wire
