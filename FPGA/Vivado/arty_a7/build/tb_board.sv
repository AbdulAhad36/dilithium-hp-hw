module tb_board;
  logic clk = 0, rst = 1, host_tx, board_tx;
  always #5 clk = ~clk;
  arty_dilithium_top #(.UART_BIT_CLOCKS(8)) dut (
    .clk(clk), .reset_button(rst), .uart_rx(host_tx), .uart_tx(board_tx),
    .active_led(), .fault_led()
  );
  logic [7:0] received, send;
  logic rx_valid, rx_error, tx_ready, tx_valid = 0;
  board_uart #(.BIT_CLOCKS(8)) host (
    .clk(clk), .rst(rst), .rx(board_tx), .tx(host_tx),
    .rx_data(received), .rx_valid(rx_valid), .rx_error(rx_error),
    .tx_data(send), .tx_valid(tx_valid), .tx_ready(tx_ready)
  );
  integer fd, rc, n, count, b, test_id;
  logic [7:0] response [0:15];
  logic [31:0] cycles;
  string label;
  task automatic read_byte(output logic [7:0] data);
    do @(negedge clk); while (!rx_valid);
    data = received;
  endtask
  logic [7:0] data;
  initial begin
    fd = $fopen("D:/GitHub/dilithium-hp-hw/FPGA/Vivado/arty_a7/build/board_vectors.txt", "r");
    if (!fd) $fatal(1, "Missing vectors");
    repeat (20) @(negedge clk);
    rst = 0;
    repeat (10) @(negedge clk);
    rc = $fscanf(fd, "%s %d %d %d", label, n, count, test_id);
    while (rc == 4) begin
      repeat (n) begin
        rc = $fscanf(fd, "%h", b);
        while (!tx_ready) @(negedge clk);
        send = b[7:0];
        tx_valid = 1;
        @(negedge clk);
        tx_valid = 0;
      end
      for (int i = 0; i < 16; i++) read_byte(response[i]);
      if ({response[0],response[1]} !== 16'h5aa5 ||
          {response[2],response[3],response[4],response[5]} !== 32'b0 ||
          response[7] !== 8'd1 || {response[9],response[8]} !== 16'(test_id) ||
          {response[11],response[10]} !== 16'(count / 8))
        $fatal(1, "%s malformed response", label);
      rc = $fscanf(fd, "%h", b);
      if (response[6] !== 8'(b)) $fatal(1, "%s wrong verdict", label);
      cycles = {response[15],response[14],response[13],response[12]};
      if ((cycles == 0) != (label == "ping")) $fatal(1, "%s invalid cycle count", label);
      for (int i = 0; i < count; i++) begin
        rc = $fscanf(fd, "%h", b);
        read_byte(data);
        if (b != 256 && data !== 8'(b))
          $fatal(1, "%s mismatch at byte %0d got %h expected %h", label, i, data, b);
      end
      $display("BOARD_SIM_PASS %s cycles=%0d", label, cycles);
      repeat (100) @(negedge clk);
      rc = $fscanf(fd, "%s %d %d %d", label, n, count, test_id);
    end
    $finish;
  end
  initial begin
    repeat (10_000_000) @(posedge clk);
    $fatal(1, "Board simulation timed out");
  end
endmodule
