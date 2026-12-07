`default_nettype none
module board_uart #(
    parameter integer BIT_CLOCKS = 100  // 100 MHz / 1 Mbaud
) (
    input  wire logic clk, rst, rx,
    output logic [7:0] rx_data,
    output logic rx_valid, rx_error,
    input  wire logic [7:0] tx_data,
    input  wire logic tx_valid,
    output logic tx_ready, tx
);
  localparam integer COUNT_WIDTH = $clog2(BIT_CLOCKS);
  (* ASYNC_REG = "TRUE" *) logic rx_meta = 1'b1, rx_sync = 1'b1;
  logic [COUNT_WIDTH-1:0] rx_count, tx_count;
  logic [3:0] rx_bit, tx_left;
  logic rx_busy;
  logic [7:0] rx_shift;
  logic [9:0] tx_shift;

  assign tx_ready = tx_left == 0;
  assign tx = tx_shift[0];

  always_ff @(posedge clk) begin
    rx_meta <= rx;
    rx_sync <= rx_meta;

    rx_valid <= 0;
    rx_error <= 0;
    if (rst) begin
      rx_busy <= 0;
      rx_count <= 0;
      rx_bit <= 0;
    end else if (!rx_busy) begin
      if (!rx_sync) begin
        rx_busy <= 1;
        rx_bit <= 0;
        rx_count <= COUNT_WIDTH'(BIT_CLOCKS / 2 - 1);
      end
    end else if (rx_count != 0) begin
      rx_count <= rx_count - 1'b1;
    end else begin
      rx_count <= COUNT_WIDTH'(BIT_CLOCKS - 1);
      rx_bit <= rx_bit + 1'b1;
      if (rx_bit == 0) begin
        if (rx_sync) rx_busy <= 0;
      end else if (rx_bit == 9) begin
        rx_busy <= 0;
        rx_data <= rx_shift;
        rx_valid <= rx_sync;
        rx_error <= !rx_sync;
      end else begin
        rx_shift <= {rx_sync, rx_shift[7:1]};
      end
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      tx_shift <= '1;
      tx_left <= 0;
      tx_count <= 0;
    end else if (tx_ready) begin
      if (tx_valid) begin
        tx_shift <= {1'b1, tx_data, 1'b0};
        tx_left <= 10;
        tx_count <= COUNT_WIDTH'(BIT_CLOCKS - 1);
      end
    end else if (tx_count != 0) begin
      tx_count <= tx_count - 1'b1;
    end else begin
      tx_shift <= {1'b1, tx_shift[9:1]};
      tx_left <= tx_left - 1'b1;
      tx_count <= COUNT_WIDTH'(BIT_CLOCKS - 1);
    end
  end
endmodule
`default_nettype wire
