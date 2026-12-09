`default_nettype none
module cyclone_v_dilithium_top #(
    parameter integer UART_BIT_CLOCKS = 100,
    parameter bit RESET_ACTIVE_LOW = 1'b0
) (
    input  wire logic clk,
    input  wire logic reset_button,
    input  wire logic uart_rx,
    output logic uart_tx,
    output logic active_led, fault_led
);
  typedef enum logic [3:0] {
    SYNC_FIRST, SYNC_SECOND, HEADER, CHECK_HEADER, LOAD, LAUNCH, RUN,
    REPLY, SEND_WORDS, LOCKED
  } state_t;
  state_t state;

  (* ASYNC_REG = "TRUE" *) logic [2:0] reset_sync = '1;
  logic rst;
  always_ff @(posedge clk)
    reset_sync <= {reset_sync[1:0], reset_button ^ RESET_ACTIVE_LOW};
  assign rst = reset_sync[2];

  logic [7:0] rx_data, tx_data;
  logic rx_valid, rx_error, tx_ready, tx_valid;
  board_uart #(.BIT_CLOCKS(UART_BIT_CLOCKS)) serial_port (
      .clk(clk), .rst(rst), .rx(uart_rx), .tx(uart_tx),
      .rx_data(rx_data), .rx_valid(rx_valid), .rx_error(rx_error),
      .tx_data(tx_data), .tx_valid(tx_valid), .tx_ready(tx_ready)
  );

  logic [143:0] header;
  logic [255:0] seed, randomness;
  logic [6:0] header_byte;
  wire [7:0] op = header[7:0], level = header[15:8];
  wire internal_message = header[16];
  wire [15:0] job_id = header[47:32], context_len = header[63:48];
  wire [15:0] message_len = header[79:64], signature_len = header[95:80];
  wire [15:0] frame0 = header[111:96], frame1 = header[127:112], frame2 = header[143:128];

  function automatic logic [13:0] words_for(input logic [15:0] length);
    words_for = {1'b0, length[15:3]} + 14'(|length[2:0]);
  endfunction

  wire [14:0] request_words = 15'(words_for(frame0)) +
                              15'(words_for(frame1)) + 15'(words_for(frame2));
  logic [11:0] load_left, load_addr;
  logic [63:0] load_shift;
  wire [63:0] assembled_word = {rx_data, load_shift[63:8]};
  logic [2:0] load_byte, send_byte;
  logic [10:0] input_addr;
  logic [1:0] frame;
  logic [15:0] input_index, frame_left;
  logic input_fire, input_valid, input_last;
  logic [3:0] input_bytes;
  wire [10:0] next_input_addr = input_addr + 11'(input_fire);
  logic [63:0] input_word, output_word;
  (* ram_style = "block" *) logic [63:0] input_ram [0:2047];
  (* ram_style = "block" *) logic [63:0] output_ram [0:1023];

  logic start_ready, done_valid, verify_accept, core_fault;
  logic [15:0] done_id;
  logic key_valid, sig_valid, sign_ready, verify_ready;
  logic [63:0] key_data, sig_data;
  logic [2:0] done_code, done_stage, done_detail;
  logic [11:0] output_count;
  logic [9:0] send_word;
  logic capture_ready, capture_word, transport_fault;
  logic [31:0] elapsed;

  assign input_valid = state == RUN && frame_left != 0 && !done_valid;
  assign input_fire = input_valid && (op == 1 ? sign_ready : verify_ready);
  assign input_last = frame_left <= 8;
  assign input_bytes = input_last ? frame_left[3:0] : 4'd8;
  assign capture_ready = state == RUN && output_count < 1024;
  assign capture_word = capture_ready && (key_valid || sig_valid);

  always_ff @(posedge clk) begin
    if (state == LOAD && rx_valid && load_byte == 7)
      input_ram[load_addr[10:0]] <= assembled_word;
    input_word <= input_ram[next_input_addr];
    if (capture_word)
      output_ram[output_count[9:0]] <= key_valid ? key_data : sig_data;
    output_word <= output_ram[send_word];
  end

  dilithium core (
      .clk(clk), .rst(rst),
      .start_valid_i(state == LAUNCH), .start_ready_o(start_ready), .busy_o(),
      .start_op_i(op[1:0]), .start_param_i(level[1:0]), .start_id_i(job_id),
      .start_seed_i(seed), .start_rnd_i(randomness),
      .start_message_len_i(message_len), .start_context_len_i(context_len[8:0]),
      .start_internal_message_i(internal_message), .start_signature_len_i(signature_len),
      .key_valid_o(key_valid), .key_ready_i(capture_ready), .key_data_o(key_data),
      .key_bytes_o(), .key_type_o(), .key_last_o(), .key_index_o(), .key_id_o(),
      .sign_input_valid_i(input_valid && op == 1), .sign_input_ready_o(sign_ready),
      .sign_input_data_i(input_word), .sign_input_bytes_i(input_bytes),
      .sign_input_index_i(input_index), .sign_input_last_i(input_last),
      .signature_valid_o(sig_valid), .signature_ready_i(capture_ready),
      .signature_data_o(sig_data), .signature_bytes_o(), .signature_index_o(),
      .signature_last_o(), .signature_id_o(), .sign_attempts_o(),
      .sign_rejections_o(), .sign_next_nonce_o(),
      .verify_input_valid_i(input_valid && op == 2), .verify_input_ready_o(verify_ready),
      .verify_input_data_i(input_word), .verify_input_bytes_i(input_bytes),
      .verify_input_index_i(input_index), .verify_input_last_i(input_last),
      .verify_accept_o(verify_accept),
      .done_valid_o(done_valid), .done_ready_i(state == RUN), .done_id_o(done_id),
      .done_code_o(done_code), .done_stage_o(done_stage), .done_detail_o(done_detail),
      .fault_o(core_fault)
  );

  logic [3:0] reply_byte;
  logic [7:0] status;
  logic [2:0] result_code, result_stage, result_detail;
  logic accepted;
  logic [15:0] result_id;
  assign transport_fault = core_fault || (elapsed == 32'd67_108_863) ||
                           (!capture_ready && (key_valid || sig_valid));
  assign active_led = state == LAUNCH || state == RUN;
  assign fault_led = state == LOCKED || core_fault;

  always_comb begin
    tx_valid = state == REPLY || state == SEND_WORDS;
    tx_data = output_word[8*send_byte +: 8];
    if (state == REPLY) begin
      case (reply_byte)
        0: tx_data = 8'h5a;
        1: tx_data = 8'ha5;
        2: tx_data = status;
        3: tx_data = 8'(result_code);
        4: tx_data = 8'(result_stage);
        5: tx_data = 8'(result_detail);
        6: tx_data = 8'(accepted);
        7: tx_data = 8'd1;  // Protocol version
        8: tx_data = result_id[7:0];
        9: tx_data = result_id[15:8];
        10: tx_data = output_count[7:0];
        11: tx_data = 8'(output_count[11:8]);
        12: tx_data = elapsed[7:0];
        13: tx_data = elapsed[15:8];
        14: tx_data = elapsed[23:16];
        15: tx_data = elapsed[31:24];
      endcase
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      state <= SYNC_FIRST;
    end else begin
      case (state)
        SYNC_FIRST: if (rx_valid && rx_data == 8'ha5) state <= SYNC_SECOND;
        SYNC_SECOND: begin
          if (rx_valid) begin
            if (rx_data == 8'h5a) begin
              header_byte <= 0;
              state <= HEADER;
            end else if (rx_data != 8'ha5) state <= SYNC_FIRST;
          end
        end
        HEADER: begin
          if (rx_valid) begin
            if (header_byte < 18) header <= {rx_data, header[143:8]};
            else if (header_byte < 50) seed <= {rx_data, seed[255:8]};
            else randomness <= {rx_data, randomness[255:8]};
            header_byte <= header_byte + 1'b1;
            if (header_byte == 81) state <= CHECK_HEADER;
          end
        end
        CHECK_HEADER: begin
          result_id <= job_id;
          result_code <= 0;
          result_stage <= 0;
          result_detail <= 0;
          accepted <= 0;
          status <= 0;
          elapsed <= 0;
          output_count <= 0;
          reply_byte <= 0;
          send_word <= 0;
          send_byte <= 0;
          input_addr <= 0;
          input_index <= 0;
          frame <= 0;
          frame_left <= frame0;
          load_addr <= 0;
          load_byte <= 0;
          load_left <= request_words[11:0];
          if (op > 3 || level > 2 || header[31:17] != 0 || context_len > 255 ||
              request_words > 2048 ||
              ((op == 0 || op == 3) && request_words != 0) ||
              (op == 1 && frame2 != 0)) begin
            status <= 1;
            state <= REPLY;
          end else if (op == 3) state <= REPLY;
          else if (request_words == 0) state <= LAUNCH;
          else state <= LOAD;
        end
        LOAD: begin
          if (rx_valid) begin
            load_shift <= assembled_word;
            load_byte <= load_byte + 1'b1;
            if (load_byte == 7) begin
              load_addr <= load_addr + 1'b1;
              load_left <= load_left - 1'b1;
              if (load_left == 1) state <= LAUNCH;
            end
          end
        end
        LAUNCH: begin
          if (start_ready) state <= RUN;
        end
        RUN: begin
          elapsed <= elapsed + 1'b1;
          if (capture_word) output_count <= output_count + 1'b1;
          if (input_fire) begin
            input_addr <= next_input_addr;
            input_index <= input_index + 1'b1;
            frame_left <= input_last ? 16'd0 : frame_left - 16'd8;
          end
          if ((frame_left == 0 || (input_fire && input_last)) && frame < op[1:0]) begin
            frame <= frame + 1'b1;
            frame_left <= frame == 0 ? frame1 : frame2;
            input_index <= 0;
          end
          if (transport_fault) begin
            status <= 2;
            output_count <= 0;
            state <= REPLY;
          end else if (done_valid) begin
            result_id <= done_id;
            result_code <= done_code;
            result_stage <= done_stage;
            result_detail <= done_detail;
            accepted <= verify_accept;
            state <= REPLY;
          end
        end
        REPLY: begin
          if (tx_ready) begin
            reply_byte <= reply_byte + 1'b1;
            if (reply_byte == 15) begin
              if (status == 2) state <= LOCKED;
              else if (output_count == 0) state <= SYNC_FIRST;
              else state <= SEND_WORDS;
            end
          end
        end
        SEND_WORDS: begin
          if (tx_ready) begin
            send_byte <= send_byte + 1'b1;
            if (send_byte == 7) begin
              send_word <= send_word + 1'b1;
              if (12'(send_word) + 12'd1 == output_count) state <= SYNC_FIRST;
            end
          end
        end
        LOCKED: begin
        end
        default: state <= SYNC_FIRST;
      endcase
      if (rx_error && (state == HEADER || state == LOAD || state == SYNC_SECOND))
        state <= SYNC_FIRST;
    end
  end
endmodule
`default_nettype wire
