// Shared Process hint codec with registered index writes and a decode scan word.
// Registered decoded masks separate suffix lookups from physical RAM writes.
// Encoding and decoding commands are mutually exclusive;both FIPS formats
// retain their original framing,canonicality,reset and backpressure checks.
`default_nettype none
module hint_codec #(
    parameter bit PIPELINE_APPEND = 0,
    parameter bit PREDECODE_HINT  = 0,
    parameter bit PIPELINE_DECODE = 0
) (
    input wire logic clk,
    rst,
    output logic idle_o,
    input wire logic e_cancel_i,
    input wire logic e_command_valid_i,
    output logic e_command_ready_o,
    input wire logic [1:0] e_command_param_i,
    input wire logic [15:0] e_command_id_i,
    input wire logic e_input_valid_i,
    output logic e_input_ready_o,
    input wire logic [3:0] e_input_hints_i,
    input wire logic [2:0] e_input_row_i,
    input wire logic [5:0] e_input_word_i,
    input wire logic e_input_last_i,
    output logic e_result_valid_o,
    output logic e_result_reject_o,
    output logic e_output_valid_o,
    input wire logic e_output_ready_i,
    output logic [63:0] e_output_data_o,
    output logic [3:0] e_output_bytes_o,
    output logic [3:0] e_output_index_o,
    output logic e_output_last_o,
    output logic [15:0] e_output_id_o,
    output logic e_done_valid_o,
    input wire logic e_done_ready_i,
    output logic [1:0] e_done_code_o,
    input wire logic d_command_valid_i,
    output logic d_command_ready_o,
    input wire logic [1:0] d_command_param_i,
    input wire logic [15:0] d_command_id_i,
    input wire logic d_input_valid_i,
    output logic d_input_ready_o,
    input wire logic [63:0] d_input_data_i,
    input wire logic [3:0] d_input_index_i,
    input wire logic [3:0] d_input_bytes_i,
    input wire logic d_input_last_i,
    output logic d_output_valid_o,
    input wire logic d_output_ready_i,
    output logic [3:0] d_output_hints_o,
    output logic [2:0] d_output_row_o,
    output logic [5:0] d_output_word_o,
    output logic d_output_last_o,
    output logic [15:0] d_output_id_o,
    output logic d_done_valid_o,
    input wire logic d_done_ready_i,
    output logic [2:0] d_done_code_o,
    output logic [15:0] d_done_id_o
);
  logic [9:0][63:0] indices_r;
  // Validate the canonical suffix once,then emit direct four-bit masks.
  // Local row clear reuses d_COUNT;index insertion reuses d_ORDER. No bulk
  // reset or extra cycles. This avoids lookup/match/popcount/pointer feedback.
  logic [7:0][3:0] decoded_row_masks;
  logic [7:0] decoded_insert_r, decoded_clear_r;
  logic [7:0][7:0] counts_r;
  logic [3:0] shared_read_index, shared_read_next;
  logic [3:0] read_index_r;
  logic [63:0] shared_read_first, shared_read_second;
  logic [31:0] decoded_window;
  // One append-metadata stage. It accepts one four-coefficient group per
  // clock;byte writes never read/modify a whole suffix word. The final group
  // drains before any encoded output is published. Standalone default is old.
  logic append_valid_r;
  logic [3:0] append_mask_r;
  logic [3:0][6:0] append_target_r;
  logic [5:0] append_word_r;
  logic e_publish_ready;

  assign e_publish_ready = !PIPELINE_APPEND || !append_valid_r;
  logic d_output_pending_r, d_stage_ready;
  logic [3:0] d_generated_hints, d_registered_hints;
  logic [2:0] d_registered_row;
  logic [5:0] d_registered_word;
  logic d_registered_last;
  typedef enum logic [2:0] {
    d_IDLE,
    d_FEED,
    d_COUNT,
    d_ORDER,
    d_PADDING,
    d_SETUP,
    d_EMIT,
    d_REPORT
  } d_state_e;
  d_state_e d_state;

  typedef enum logic [1:0] {
    e_IDLE,
    e_FEED,
    e_OUTPUT,
    e_REPORT
  } e_state_e;
  e_state_e e_state;
  assign idle_o = e_state == e_IDLE && d_state == d_IDLE;
  logic [63:0] e_first_word, e_second_word;

  logic [6:0] e_total_r, e_omega_r, e_new_total;
  logic [3:0] e_row_r, e_k_r, e_word_out_r;
  logic [5:0] e_word_r;
  logic [3:0] e_first_index, e_second_index;
  logic e_first_write, e_second_write, e_push, e_bad_frame, e_overflow;
  logic [4:0][2:0] e_prefix;
  logic [3:0][6:0] e_target;

  assign e_command_ready_o = !rst && e_state == e_IDLE && d_state == d_IDLE;
  assign e_input_ready_o = !rst && !e_cancel_i && e_state == e_FEED;
  assign e_push = e_input_valid_i && e_input_ready_o;
  assign e_result_valid_o=!rst && !e_cancel_i && ((e_state==e_OUTPUT && e_publish_ready) || e_state==e_REPORT);
  assign e_output_valid_o = !rst && !e_cancel_i && e_state == e_OUTPUT && e_publish_ready;
  assign e_output_index_o = e_word_out_r;
  assign e_output_last_o = 8'(e_word_out_r) * 8'd8 + 8'd8 >= {1'b0, e_omega_r} + 8'(e_k_r);
  assign e_output_bytes_o=e_output_last_o?4'({1'b0,e_omega_r}+8'(e_k_r)-8'(e_word_out_r)*8'd8):4'd8;
  assign e_done_valid_o = !rst && !e_cancel_i && e_state == e_REPORT;

  always_comb begin
    // Narrow parallel prefix counts:one7-bit base addition per lane,not
    // four serial7-bit increments controlled by the incoming hint mask.
    e_prefix[0] = 0;
    e_prefix[1] = 3'(e_input_hints_i[0]);
    e_prefix[2] = 3'(e_input_hints_i[0]) + 3'(e_input_hints_i[1]);
    e_prefix[3] = e_prefix[2] + 3'(e_input_hints_i[2]);
    e_prefix[4] = e_prefix[2] + (3'(e_input_hints_i[2]) + 3'(e_input_hints_i[3]));
    for (int lane = 0; lane < 4; lane++) e_target[lane] = e_total_r + 7'(e_prefix[lane]);
    e_new_total = e_total_r + 7'(e_prefix[4]);
    e_first_index = e_total_r[6:3];
    e_second_index = e_first_index + 1'b1;
    e_first_word = shared_read_first;
    e_second_word = shared_read_second;
    e_first_write = 0;
    e_second_write = 0;
    for (int e_lane = 0; e_lane < 4; e_lane++)
    if (e_input_hints_i[e_lane]) begin
      if (e_target[e_lane] < e_omega_r && !e_result_reject_o) begin
        if (e_target[e_lane][6:3] == e_first_index) begin
          e_first_word[8*e_target[e_lane][2:0]+:8] = {e_word_r, 2'(e_lane)};
          e_first_write = 1;
        end else begin
          e_second_word[8*e_target[e_lane][2:0]+:8] = {e_word_r, 2'(e_lane)};
          e_second_write = 1;
        end
      end
    end
    e_overflow = e_new_total > e_omega_r;
    e_bad_frame={1'b0,e_input_row_i}!=e_row_r || e_input_word_i!=e_word_r || e_input_last_i!=(e_word_r==63);
    e_output_data_o = 0;
    for (int e_lane = 0; e_lane < 8; e_lane++) begin
      logic [7:0] e_position;
      e_position = {e_word_out_r, 3'd0} + 8'(e_lane);
      if (e_position < {1'b0, e_total_r} && e_word_out_r < 10)
        e_output_data_o[8*e_lane+:8] = shared_read_first[8*e_lane+:8];
      else if (e_position >= {1'b0, e_omega_r} && e_position < {1'b0, e_omega_r} + 8'(e_k_r))
        e_output_data_o[8*e_lane+:8] = counts_r[3'(e_position-{1'b0, e_omega_r})];
    end
  end
  // Payload registers are never reset. Invalid bytes are masked above.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      e_state <= e_IDLE;
      e_total_r <= 0;
      e_omega_r <= 0;
      e_row_r <= 0;
      e_k_r <= 0;
      e_word_r <= 0;
      e_word_out_r <= 0;
      e_result_reject_o <= 0;
      e_output_id_o <= 0;
      e_done_code_o <= 0;

    end else if (e_cancel_i) begin
      e_state <= e_IDLE;
      e_total_r <= 0;
      e_result_reject_o <= 0;
      e_done_code_o <= 0;
    end else
      case (e_state)
        e_IDLE:
        if (e_command_valid_i && e_command_ready_o) begin
          e_total_r <= 0;
          e_row_r <= 0;
          e_word_r <= 0;
          e_word_out_r <= 0;
          e_result_reject_o <= 0;
          e_output_id_o <= e_command_id_i;
          e_k_r <= e_command_param_i == 0 ? 4 : e_command_param_i == 1 ? 6 : 8;
          e_omega_r <= e_command_param_i == 0 ? 80 : e_command_param_i == 1 ? 55 : 75;
          e_done_code_o <= e_command_param_i == 3 ? 1 : 0;
          e_state <= e_command_param_i == 3 ? e_REPORT : e_FEED;
        end
        e_FEED:
        if (e_push) begin
          if (e_bad_frame) begin
            e_done_code_o <= 2;
            e_state <= e_REPORT;
          end else begin
            if (e_overflow) e_result_reject_o <= 1;
            if (!e_result_reject_o && !e_overflow) e_total_r <= e_new_total;
            if (e_word_r == 63) begin

              if (e_row_r + 1'b1 == e_k_r)
                e_state <= e_result_reject_o || e_overflow ? e_REPORT : e_OUTPUT;
              else begin
                e_row_r  <= e_row_r + 1'b1;
                e_word_r <= 0;
              end
            end else e_word_r <= e_word_r + 1'b1;
          end
        end
        e_OUTPUT:
        if (e_output_ready_i && e_publish_ready) begin
          if (e_output_last_o) e_state <= e_REPORT;
          else e_word_out_r <= e_word_out_r + 1'b1;
        end
        e_REPORT: if (e_done_ready_i) e_state <= e_IDLE;
        default:  e_state <= e_IDLE;
      endcase
  end


  logic [6:0] d_omega_r, d_position_r, d_start_r, d_end_r, d_next_position;
  logic [7:0] d_total_r, d_previous_r, d_count_byte, d_position_byte;
  logic [3:0] d_k_r, d_input_word_r, d_words_r, d_expected_bytes;
  logic [ 2:0] d_row_r;
  logic [ 5:0] d_word_r;
  logic [63:0] d_masked_input;
  logic d_push, d_bad_frame;
  logic [2:0] d_matched_positions;
  logic [3:0] d_matches;
  logic [1:0] d_matches_low, d_matches_high;
  genvar cache_row;
  generate
    if (PREDECODE_HINT) begin : predecoded_masks
      logic [5:0] previous_word;
      logic [3:0] previous_mask, inserted_mask;
      logic accumulating;

      // Indices arrive in ascending order. Consecutive indices in the same
      // group build on the previous mask, so the RAM needs no read on insert.
      assign inserted_mask = (4'b0001 << d_previous_r[1:0]) |
                             ((accumulating && previous_word == d_previous_r[7:2]) ?
                               previous_mask : 4'b0);
      always_ff @(posedge clk) begin
        if (rst || |decoded_clear_r) accumulating <= 0;
        else if (|decoded_insert_r) accumulating <= 1;
        if (|decoded_insert_r) begin
          previous_word <= d_previous_r[7:2];
          previous_mask <= inserted_mask;
        end
      end
      // d_previous_r already captures the validated index. Use it on the next
      // clock instead of routing a suffix lookup straight into2048 write enables.
      // The ORDER end marker drains the last insert before the next COUNT clear.
      // Registered one-hot row credits keep the binary row selector away
      // from the wide row clears and per-bit write enables.
      always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
          decoded_insert_r <= 0;
          decoded_clear_r  <= 0;
        end else
          for (int row = 0; row < 8; row++) begin
            decoded_insert_r[row]<=d_state==d_ORDER && d_position_r!=d_end_r && d_row_r==row;
            decoded_clear_r[row] <= d_state == d_COUNT && d_row_r == row;
          end
      end
      for (cache_row = 0; cache_row < 8; cache_row = cache_row + 1) begin : row_cache
        (* ram_style = "distributed", ramstyle = "MLAB" *) logic [3:0] masks [0:63];
        logic [63:0] present;

        // Clear presence in one clock. Stale payload can never reach emission.
        assign decoded_row_masks[cache_row] = present[d_word_r] ? masks[d_word_r] : 4'b0;
        always_ff @(posedge clk)
          if (!rst) begin
            if (decoded_clear_r[cache_row]) present <= 0;
            else if (decoded_insert_r[cache_row])
              present[d_previous_r[7:2]] <= 1'b1;
          end
        always_ff @(posedge clk)
          if (!rst && decoded_insert_r[cache_row])
            masks[d_previous_r[7:2]] <= inserted_mask;
      end
    end else begin : compact_masks
      assign decoded_row_masks = 0;
      assign decoded_insert_r = 0;
      assign decoded_clear_r  = 0;
    end
  endgenerate

  // Both directions use the SAME two consecutive index-word read ports.
  // Decode scans/emission only consume positions below omega;row counts
  // come directly from the separate eight-byte count bank.
  assign shared_read_index = read_index_r;
  assign shared_read_next = shared_read_index + 4'd1;
  assign shared_read_first = shared_read_index < 10 ? indices_r[shared_read_index] : 64'd0;
  assign shared_read_second = shared_read_next < 10 ? indices_r[shared_read_next] : 64'd0;
  assign decoded_window = 32'({shared_read_second, shared_read_first} >> {d_position_r[2:0], 3'b0});
  assign d_command_ready_o = !rst && d_state == d_IDLE && e_state == e_IDLE && !e_command_valid_i;
  assign d_input_ready_o = !rst && d_state == d_FEED;
  assign d_expected_bytes=d_total_r-8'(d_input_word_r)*8'd8>=8?4'd8:4'(d_total_r-8'(d_input_word_r)*8'd8);
  assign d_bad_frame=d_input_index_i!=d_input_word_r || d_input_bytes_i!=d_expected_bytes || d_input_last_i!=(d_input_word_r+1'b1==d_words_r);
  assign d_output_valid_o = !rst && d_output_pending_r;
  assign d_stage_ready = !d_output_pending_r || d_output_ready_i;
  assign d_output_hints_o = d_registered_hints;
  assign d_output_row_o = d_registered_row;
  assign d_output_word_o = d_registered_word;
  assign d_output_last_o = d_registered_last;
  assign d_output_id_o = d_done_id_o;
  assign d_done_valid_o = !rst && d_state == d_REPORT && !d_output_pending_r;
  assign d_push = !rst && d_state == d_EMIT && d_stage_ready;
  assign d_count_byte = counts_r[d_row_r];
  generate
    if (PIPELINE_DECODE && PREDECODE_HINT) begin : decode_scan
      logic [63:0] word_r;
      logic advance;

      assign advance = (d_state == d_ORDER && d_position_r != d_end_r) ||
                       (d_state == d_PADDING && d_position_r != d_omega_r);
      assign d_position_byte = word_r[7:0];

      // COUNT primes the first word. A wrap fetches the next word while
      // validation still uses the current last byte.
      always_ff @(posedge clk)
        if (d_state == d_COUNT && d_row_r == 0)
          word_r <= indices_r[0];
        else if (advance) begin
          if (d_position_r[2:0] == 7) word_r <= shared_read_second;
          else word_r <= {8'd0, word_r[63:8]};
        end

      // synthesis translate_off
      always @(posedge clk)
        if (!rst && advance && (d_position_byte !== decoded_window[7:0]))
          $fatal(1, "Hint scan word differs from the suffix at the current byte");
      // synthesis translate_on
    end else begin : direct_decode_scan
      assign d_position_byte = decoded_window[7:0];
    end
  endgenerate

  always_comb begin
    d_masked_input = 0;
    for (int d_lane = 0; d_lane < 8; d_lane++)
    if (d_lane < int'(d_expected_bytes)) d_masked_input[8*d_lane+:8] = d_input_data_i[8*d_lane+:8];
    d_generated_hints = 0;
    d_matches = 0;
    // Canonical validation has already proved strictly increasing row indices.
    // At most four indices can belong to this word. Read the four consecutive
    // positions in PARALLEL;none of the RAM/mux addresses depends on a match.
    for (int d_offset = 0; d_offset < 4; d_offset++) begin
      logic [6:0] d_position;
      logic [7:0] d_index_byte;
      d_position   = d_position_r + 7'(d_offset);
      d_index_byte = decoded_window[8*d_offset+:8];
      if (d_position < d_end_r && d_index_byte[7:2] == d_word_r) begin
        d_generated_hints[d_index_byte[1:0]] = 1;
        d_matches[d_offset] = 1;
      end
    end
    if (PREDECODE_HINT) d_generated_hints = decoded_row_masks[d_row_r];
  end
  // Count two pairs in parallel. Precompute each possible advance so the
  // index lookup does not feed a second,seven-bit carry chain in this cycle.
  assign d_matches_low = {1'b0, d_matches[0]} + {1'b0, d_matches[1]};
  assign d_matches_high = {1'b0, d_matches[2]} + {1'b0, d_matches[3]};
  assign d_matched_positions = {1'b0, d_matches_low} + {1'b0, d_matches_high};

  always_comb
    case (d_matched_positions)
      0: d_next_position = d_position_r;
      1: d_next_position = d_position_r + 7'd1;
      2: d_next_position = d_position_r + 7'd2;
      3: d_next_position = d_position_r + 7'd3;
      4: d_next_position = d_position_r + 7'd4;
      default: d_next_position = d_position_r;
    endcase
  // Avoid lookup -> popcount -> position mux -> read-index feedback.
  // At most four accepted positions can cross one eight-byte boundary.
  logic d_crosses_word;
  logic [3:0] d_next_read_index;
  always_comb begin
    d_crosses_word = 0;
    case (d_position_r[2:0])
      4: d_crosses_word = &d_matches;
      5:
      d_crosses_word=(d_matches[0] && d_matches[1] && (d_matches[2] || d_matches[3])) ||
                       (d_matches[2] && d_matches[3] && (d_matches[0] || d_matches[1]));
      6:
      d_crosses_word=(d_matches[0] && d_matches[1]) || (d_matches[2] && d_matches[3]) ||
                       ((d_matches[0] || d_matches[1]) && (d_matches[2] || d_matches[3]));
      7: d_crosses_word = |d_matches;
      default: begin
      end
    endcase
    d_next_read_index = d_crosses_word ? d_position_r[6:3] + 4'd1 : d_position_r[6:3];
  end
  // Payload is overwritten by the complete suffix before validation;no reset.

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      d_state <= d_IDLE;
      d_omega_r <= 0;
      d_position_r <= 0;
      d_start_r <= 0;
      d_end_r <= 0;
      d_previous_r <= 0;
      d_total_r <= 0;
      d_k_r <= 0;
      d_input_word_r <= 0;
      d_words_r <= 0;
      d_row_r <= 0;
      d_word_r <= 0;
      d_done_code_o <= 0;
      d_done_id_o <= 0;
    end else
      case (d_state)
        d_IDLE:
        if (d_command_valid_i && d_command_ready_o) begin
          logic [7:0] d_total;
          d_total = d_command_param_i == 0 ? 84 : d_command_param_i == 1 ? 61 : 83;
          d_omega_r <= d_command_param_i == 0 ? 80 : d_command_param_i == 1 ? 55 : 75;
          d_k_r <= d_command_param_i == 0 ? 4 : d_command_param_i == 1 ? 6 : 8;
          d_total_r <= d_total;
          d_words_r <= 4'((d_total + 7) >> 3);
          d_input_word_r <= 0;
          d_row_r <= 0;
          d_word_r <= 0;
          d_position_r <= 0;
          d_start_r <= 0;
          d_end_r <= 0;
          d_previous_r <= 0;
          d_done_id_o <= d_command_id_i;
          d_done_code_o <= d_command_param_i == 3 ? 1 : 0;
          d_state <= d_command_param_i == 3 ? d_REPORT : d_FEED;
        end
        d_FEED:
        if (d_input_valid_i) begin
          if (d_bad_frame) begin
            d_done_code_o <= 3;
            d_state <= d_REPORT;
          end else if (d_input_word_r + 1'b1 == d_words_r) d_state <= d_COUNT;
          else d_input_word_r <= d_input_word_r + 1'b1;
        end
        d_COUNT: begin
          if (d_count_byte < {1'b0, d_position_r} || d_count_byte > {1'b0, d_omega_r}) begin
            d_done_code_o <= 2;
            d_state <= d_REPORT;
          end else begin
            d_start_r <= d_position_r;
            d_end_r <= d_count_byte[6:0];
            d_previous_r <= 0;
            d_state <= d_ORDER;
          end
        end
        d_ORDER: begin
          if (d_position_r == d_end_r) begin
            if ({1'b0, d_row_r} + 4'd1 == d_k_r) d_state <= d_PADDING;
            else begin
              d_row_r <= d_row_r + 1'b1;
              d_state <= d_COUNT;
            end
          end else begin
            if (PREDECODE_HINT) begin
              d_previous_r <= d_position_byte;
              d_position_r <= d_position_r + 1'b1;
            end
            if (d_position_r > d_start_r && d_position_byte <= d_previous_r) begin
              d_done_code_o <= 2;
              d_state <= d_REPORT;
            end else if (!PREDECODE_HINT) begin
              d_previous_r <= d_position_byte;
              d_position_r <= d_position_r + 1'b1;
            end
          end
        end
        d_PADDING: begin
          if (d_position_r == d_omega_r) d_state <= d_SETUP;
          else begin
            if (PREDECODE_HINT) d_position_r <= d_position_r + 1'b1;
            if (d_position_byte != 0) begin
              d_done_code_o <= 2;
              d_state <= d_REPORT;
            end else if (!PREDECODE_HINT) d_position_r <= d_position_r + 1'b1;
          end
        end
        d_SETUP: begin
          d_row_r <= 0;
          d_word_r <= 0;
          d_position_r <= 0;
          d_end_r <= 7'(counts_r[0]);
          d_state <= d_EMIT;
        end
        d_EMIT:
        if (d_push) begin
          if (!PREDECODE_HINT) d_position_r <= d_next_position;
          if (d_word_r == 63) begin
            if ({1'b0, d_row_r} + 4'd1 == d_k_r) d_state <= d_REPORT;
            else begin
              d_row_r  <= d_row_r + 1'b1;
              d_word_r <= 0;
              d_end_r  <= 7'(counts_r[3'(d_row_r+3'd1)]);
            end
          end else d_word_r <= d_word_r + 1'b1;
        end
        d_REPORT: if (d_done_ready_i && !d_output_pending_r) d_state <= d_IDLE;
        default: begin
          d_done_code_o <= 4;
          d_state <= d_REPORT;
        end
      endcase
  end

  // Anticipate the existing counters' next address at the same clock edge.
  // This keeps owner/state selection in front of a small register,not in
  // series with both suffix lookups and decoder matching. No extra cycle.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) read_index_r <= 0;
    else if (d_command_valid_i && d_command_ready_o) read_index_r <= 0;
    else if (d_state != d_IDLE) begin
      case (d_state)
        d_ORDER:
        if(d_position_r!=d_end_r &&
          (PREDECODE_HINT || !(d_position_r>d_start_r && d_position_byte<=d_previous_r)))
          read_index_r <= 4'(7'(d_position_r + 7'd1) >> 3);
        d_PADDING:
        if (d_position_r != d_omega_r && (PREDECODE_HINT || d_position_byte == 0))
          read_index_r <= 4'(7'(d_position_r + 7'd1) >> 3);
        d_SETUP: read_index_r <= 0;
        d_EMIT:
        if (d_push && !PREDECODE_HINT)
          read_index_r <= PIPELINE_APPEND ? d_next_read_index : d_next_position[6:3];
        default: begin
        end
      endcase
    end else if (e_command_valid_i && e_command_ready_o) read_index_r <= 0;
    else if (e_cancel_i) read_index_r <= 0;
    else
      case (e_state)
        e_FEED:
        if (e_push && !e_bad_frame && !e_result_reject_o && !e_overflow) begin
          if (e_word_r == 63 && e_row_r + 1'b1 == e_k_r) read_index_r <= 0;
          else read_index_r <= e_new_total[6:3];
        end
        e_OUTPUT: if (e_output_ready_i && e_publish_ready) read_index_r <= e_word_out_r + 4'd1;
        default: begin
        end
      endcase
  end

  logic decode_write;
  logic [9:0] index_write_mask, index_write_slot;
  logic [63:0] index_write_data;
  // Store tentatively using the internal expected word address. Frame errors
  // still enter REPORT immediately;no masks are published from rejected data.
  // New decode commands refill all required bytes before count/order checking.
  assign decode_write = d_input_valid_i && d_input_ready_o;
  assign index_write_slot = 10'b1 << d_input_word_r;

  genvar index_word;
  generate
    if (PIPELINE_DECODE) begin : registered_index_write
      // Top-level valid stops new admissions immediately on a fault.
      // Only beats already accepted here can reach the suffix registers.
      always_ff @(posedge clk or posedge rst) begin
        if (rst) index_write_mask <= 0;
        else index_write_mask <= index_write_slot & {10{decode_write}};
      end
      always_ff @(posedge clk)
        if (decode_write) index_write_data <= d_masked_input;
    end else begin : direct_index_write
      assign index_write_mask = index_write_slot & {10{decode_write}};
      assign index_write_data = d_masked_input;
    end

    if (PIPELINE_APPEND) begin : registered_append
      always_ff @(posedge clk or posedge rst) begin
        if (rst) append_valid_r <= 0;
        else if (e_cancel_i) append_valid_r <= 0;
        else append_valid_r <= e_push && !e_bad_frame && !e_result_reject_o && !e_overflow;
      end
      always_ff @(posedge clk)
        if (e_push) begin
          append_mask_r   <= e_input_hints_i;
          append_target_r <= e_target;
          append_word_r   <= e_word_r;
        end
      for (index_word = 0; index_word < 10; index_word = index_word + 1) begin : suffix_word
        always_ff @(posedge clk)
          if (!rst) begin
            if (index_write_mask[index_word]) indices_r[index_word] <= index_write_data;
            else if (append_valid_r && !e_cancel_i) begin
              for (int lane = 0; lane < 4; lane++)
                if (append_mask_r[lane] && append_target_r[lane][6:3] == 4'(index_word))
                  indices_r[index_word][8*append_target_r[lane][2:0]+:8] <= {append_word_r, 2'(lane)};
            end
          end
      end
    end else begin : original_append
      assign append_valid_r  = 0;
      assign append_mask_r   = 0;
      assign append_target_r = 0;
      assign append_word_r   = 0;
      // Original standalone handshake,word writes and operation clocks.
      always_ff @(posedge clk)
        if (!rst) begin
          if (|index_write_mask) begin
            for (int word_index = 0; word_index < 10; word_index++)
              if (index_write_mask[word_index]) indices_r[word_index] <= index_write_data;
          end
          else if(!e_cancel_i && e_push && !e_bad_frame && !e_result_reject_o && !e_overflow && e_first_write)
            indices_r[e_first_index] <= e_first_word;
          if(!e_cancel_i && e_push && !e_bad_frame && !e_result_reject_o && !e_overflow && e_second_write)
            indices_r[e_second_index] <= e_second_word;
        end
    end
  endgenerate
  always_ff @(posedge clk or posedge rst) begin
    if (rst) for (int i = 0; i < 8; i++) counts_r[i] <= 0;
    else begin
      if (!e_cancel_i && e_state == e_FEED && e_push && !e_bad_frame && e_word_r == 63)
        counts_r[e_row_r[2:0]] <= 8'(e_new_total);
      if (decode_write)
        for (int lane = 0; lane < 8; lane++) begin
          logic [7:0] position;
          position = {1'b0, d_input_word_r, 3'b0} + 8'(lane);
          if (position >= 8'(d_omega_r) && position < 8'(d_omega_r) + 8'(d_k_r))
            counts_r[3'(position-8'(d_omega_r))] <= d_masked_input[8*lane+:8];
        end
    end
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) d_output_pending_r <= 0;
    else if (d_stage_ready) d_output_pending_r <= d_state == d_EMIT;
  end
  always_ff @(posedge clk)
    if (d_push) begin
      d_registered_hints <= d_generated_hints;
      d_registered_row   <= d_row_r;
      d_registered_word  <= d_word_r;
      d_registered_last  <= d_word_r == 63;
    end
`ifndef SYNTHESIS
  // synthesis translate_off
  always @(posedge clk)
    if (!rst) begin
      if(PREDECODE_HINT && ((decoded_insert_r & decoded_clear_r)!=0 || (|decoded_insert_r) && d_state==d_COUNT))
        $fatal(1, "Hint row clear crossed pending index insertion");
      if((d_state==d_ORDER || d_state==d_PADDING || d_state==d_EMIT) &&
      read_index_r!==d_position_r[6:3])
        $fatal(1, "Hint decoder cached read address mismatch");
      if(!e_cancel_i && (e_state==e_FEED || e_state==e_OUTPUT) &&
      read_index_r!==(e_state==e_OUTPUT?e_word_out_r:e_total_r[6:3]))
        $fatal(1, "Hint encoder cached read address mismatch");
    end
  always @(posedge clk)
    if (!rst && e_state != e_IDLE && d_state != d_IDLE)
      $fatal(1, "Both hint directions active in one shared suffix buffer");
  // synthesis translate_on
`endif
endmodule

`default_nettype wire

// FIPS sparse hint suffix. Four MHint bits per word,ascending coefficient
// order. Only two adjacent64-bit index words can change per input beat.
// Counts are separate8-bit registers;unwritten padding is generated as zero,
// so the640-bit index payload needs neither reset nor whole-array clearing.
`default_nettype none
module hintpkg (
    input wire logic clk,
    rst,
    cancel_i,
    command_valid_i,
    output logic command_ready_o,
    input wire logic [1:0] command_param_i,
    input wire logic [15:0] command_id_i,
    input wire logic input_valid_i,
    output logic input_ready_o,
    input wire logic [3:0] input_hints_i,
    input wire logic [2:0] input_row_i,
    input wire logic [5:0] input_word_i,
    input wire logic input_last_i,
    output logic result_valid_o,
    result_reject_o,
    output logic output_valid_o,
    input wire logic output_ready_i,
    output logic [63:0] output_data_o,
    output logic [3:0] output_bytes_o,
    output_index_o,
    output logic output_last_o,
    output logic [15:0] output_id_o,
    output logic done_valid_o,
    input wire logic done_ready_i,
    output logic [1:0] done_code_o
);
  typedef enum logic [1:0] {
    IDLE,
    FEED,
    OUTPUT,
    REPORT
  } state_e;
  state_e state;
  logic [63:0] indices_r[10], first_word, second_word;
  logic [7:0] counts_r[8];
  logic [6:0] total_r, omega_r, new_total;
  logic [3:0] row_r, k_r, word_out_r;
  logic [5:0] word_r;
  logic [3:0] first_index, second_index;
  logic first_write, second_write, push, bad_frame, overflow;

  assign command_ready_o = !rst && state == IDLE;
  assign input_ready_o = !rst && !cancel_i && state == FEED;
  assign push = input_valid_i && input_ready_o;
  assign result_valid_o = !rst && !cancel_i && (state == OUTPUT || state == REPORT);
  assign output_valid_o = !rst && !cancel_i && state == OUTPUT;
  assign output_index_o = word_out_r;
  assign output_last_o = 8'(word_out_r) * 8'd8 + 8'd8 >= {1'b0, omega_r} + 8'(k_r);
  assign output_bytes_o=output_last_o?4'({1'b0,omega_r}+8'(k_r)-8'(word_out_r)*8'd8):4'd8;
  assign done_valid_o = !rst && !cancel_i && state == REPORT;

  always_comb begin
    new_total = total_r;
    first_index = total_r[6:3];
    second_index = first_index + 1'b1;
    first_word = first_index < 10 ? indices_r[first_index] : 64'd0;
    second_word = second_index < 10 ? indices_r[second_index] : 64'd0;
    first_write = 0;
    second_write = 0;
    for (int lane = 0; lane < 4; lane++)
    if (input_hints_i[lane]) begin
      if (new_total < omega_r && !result_reject_o) begin
        if (new_total[6:3] == first_index) begin
          first_word[8*new_total[2:0]+:8] = {word_r, 2'(lane)};
          first_write = 1;
        end else begin
          second_word[8*new_total[2:0]+:8] = {word_r, 2'(lane)};
          second_write = 1;
        end
      end
      new_total = new_total + 1'b1;
    end
    overflow = new_total > omega_r;
    bad_frame={1'b0,input_row_i}!=row_r || input_word_i!=word_r || input_last_i!=(word_r==63);
    output_data_o = 0;
    for (int lane = 0; lane < 8; lane++) begin
      logic [7:0] position;
      position = {word_out_r, 3'd0} + 8'(lane);
      if (position < {1'b0, total_r} && word_out_r < 10)
        output_data_o[8*lane+:8] = indices_r[word_out_r][8*lane+:8];
      else if (position >= {1'b0, omega_r} && position < {1'b0, omega_r} + 8'(k_r))
        output_data_o[8*lane+:8] = counts_r[3'(position-{1'b0, omega_r})];
    end
  end
  // Payload registers are never reset. Invalid bytes are masked above.
  always_ff @(posedge clk)
    if (!rst && !cancel_i && push && !bad_frame && !result_reject_o && !overflow) begin
      if (first_write) indices_r[first_index] <= first_word;
      if (second_write) indices_r[second_index] <= second_word;
    end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE;
      total_r <= 0;
      omega_r <= 0;
      row_r <= 0;
      k_r <= 0;
      word_r <= 0;
      word_out_r <= 0;
      result_reject_o <= 0;
      output_id_o <= 0;
      done_code_o <= 0;
      for (int i = 0; i < 8; i++) counts_r[i] <= 0;
    end else if (cancel_i) begin
      state <= IDLE;
      total_r <= 0;
      result_reject_o <= 0;
      done_code_o <= 0;
    end else
      case (state)
        IDLE:
        if (command_valid_i) begin
          total_r <= 0;
          row_r <= 0;
          word_r <= 0;
          word_out_r <= 0;
          result_reject_o <= 0;
          output_id_o <= command_id_i;
          k_r <= command_param_i == 0 ? 4 : command_param_i == 1 ? 6 : 8;
          omega_r <= command_param_i == 0 ? 80 : command_param_i == 1 ? 55 : 75;
          done_code_o <= command_param_i == 3 ? 1 : 0;
          state <= command_param_i == 3 ? REPORT : FEED;
        end
        FEED:
        if (push) begin
          if (bad_frame) begin
            done_code_o <= 2;
            state <= REPORT;
          end else begin
            if (overflow) result_reject_o <= 1;
            if (!result_reject_o && !overflow) total_r <= new_total;
            if (word_r == 63) begin
              counts_r[row_r[2:0]] <= 8'(new_total);
              if (row_r + 1'b1 == k_r) state <= result_reject_o || overflow ? REPORT : OUTPUT;
              else begin
                row_r  <= row_r + 1'b1;
                word_r <= 0;
              end
            end else word_r <= word_r + 1'b1;
          end
        end
        OUTPUT:
        if (output_ready_i) begin
          if (output_last_o) state <= REPORT;
          else word_out_r <= word_out_r + 1'b1;
        end
        REPORT:  if (done_ready_i) state <= IDLE;
        default: state <= IDLE;
      endcase
  end
endmodule
`default_nettype wire

// Final FIPS sparse hint suffix -> four canonical hint bits per bank word.
// Validate counts, ordered indices and zero padding BEFORE any output credit.
// Only the bounded suffix (at most84 bytes) is retained, never a signature RAM.
`default_nettype none
module hintunpkg (
    input wire logic clk,
    rst,
    command_valid_i,
    output logic command_ready_o,
    input wire logic [1:0] command_param_i,
    input wire logic [15:0] command_id_i,
    input wire logic input_valid_i,
    output logic input_ready_o,
    input wire logic [63:0] input_data_i,
    input wire logic [3:0] input_index_i,
    input_bytes_i,
    input wire logic input_last_i,
    output logic output_valid_o,
    input wire logic output_ready_i,
    output logic [3:0] output_hints_o,
    output logic [2:0] output_row_o,
    output logic [5:0] output_word_o,
    output logic output_last_o,
    output logic [15:0] output_id_o,
    output logic done_valid_o,
    input wire logic done_ready_i,
    output logic [2:0] done_code_o,
    output logic [15:0] done_id_o
);
  typedef enum logic [2:0] {
    IDLE,
    FEED,
    COUNT,
    ORDER,
    PADDING,
    SETUP,
    EMIT,
    REPORT
  } state_e;
  state_e state;
  logic [10:0][63:0] suffix_r;
  logic [6:0] omega_r, position_r, start_r, end_r, next_position;
  logic [7:0] total_r, previous_r, count_byte, position_byte;
  logic [3:0] k_r, input_word_r, words_r, expected_bytes;
  logic [ 2:0] row_r;
  logic [ 5:0] word_r;
  logic [63:0] masked_input;
  logic push, bad_frame;
  logic [2:0] matched_positions;
  function automatic logic [7:0] byte_at(input logic [10:0][63:0] data, input logic [6:0] position);
    return position < 88 ? data[position[6:3]][8*position[2:0]+:8] : 8'd0;
  endfunction
  assign command_ready_o = !rst && state == IDLE;
  assign input_ready_o = !rst && state == FEED;
  assign expected_bytes=total_r-8'(input_word_r)*8'd8>=8?4'd8:4'(total_r-8'(input_word_r)*8'd8);
  assign bad_frame=input_index_i!=input_word_r || input_bytes_i!=expected_bytes || input_last_i!=(input_word_r+1'b1==words_r);
  assign output_valid_o = !rst && state == EMIT;
  assign output_row_o = row_r;
  assign output_word_o = word_r;
  assign output_last_o = word_r == 63;
  assign output_id_o = done_id_o;
  assign done_valid_o = !rst && state == REPORT;
  assign push = output_valid_o && output_ready_i;
  assign count_byte = byte_at(suffix_r, omega_r + 7'(row_r));
  assign position_byte = byte_at(suffix_r, position_r);

  always_comb begin
    masked_input = 0;
    for (int lane = 0; lane < 8; lane++)
    if (lane < int'(expected_bytes)) masked_input[8*lane+:8] = input_data_i[8*lane+:8];
    output_hints_o = 0;
    matched_positions = 0;
    // Canonical validation has already proved strictly increasing row indices.
    // At most four indices can belong to this word. Read the four consecutive
    // positions in PARALLEL;none of the RAM/mux addresses depends on a match.
    for (int offset = 0; offset < 4; offset++) begin
      logic [6:0] position;
      logic [7:0] index_byte;
      position   = position_r + 7'(offset);
      index_byte = byte_at(suffix_r, position);
      if (position < end_r && index_byte[7:2] == word_r) begin
        output_hints_o[index_byte[1:0]] = 1;
        matched_positions = matched_positions + 1'b1;
      end
    end
    next_position = position_r + 7'(matched_positions);
  end
  // Payload is overwritten by the complete suffix before validation;no reset.
  always_ff @(posedge clk)
    if (!rst && input_valid_i && input_ready_o && !bad_frame)
      suffix_r[input_word_r] <= masked_input;
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE;
      omega_r <= 0;
      position_r <= 0;
      start_r <= 0;
      end_r <= 0;
      previous_r <= 0;
      total_r <= 0;
      k_r <= 0;
      input_word_r <= 0;
      words_r <= 0;
      row_r <= 0;
      word_r <= 0;
      done_code_o <= 0;
      done_id_o <= 0;
    end else
      case (state)
        IDLE:
        if (command_valid_i) begin
          logic [7:0] total;
          total = command_param_i == 0 ? 84 : command_param_i == 1 ? 61 : 83;
          omega_r <= command_param_i == 0 ? 80 : command_param_i == 1 ? 55 : 75;
          k_r <= command_param_i == 0 ? 4 : command_param_i == 1 ? 6 : 8;
          total_r <= total;
          words_r <= 4'((total + 7) >> 3);
          input_word_r <= 0;
          row_r <= 0;
          word_r <= 0;
          position_r <= 0;
          start_r <= 0;
          end_r <= 0;
          previous_r <= 0;
          done_id_o <= command_id_i;
          done_code_o <= command_param_i == 3 ? 1 : 0;
          state <= command_param_i == 3 ? REPORT : FEED;
        end
        FEED:
        if (input_valid_i) begin
          if (bad_frame) begin
            done_code_o <= 3;
            state <= REPORT;
          end else if (input_word_r + 1'b1 == words_r) state <= COUNT;
          else input_word_r <= input_word_r + 1'b1;
        end
        COUNT: begin
          if (count_byte < {1'b0, position_r} || count_byte > {1'b0, omega_r}) begin
            done_code_o <= 2;
            state <= REPORT;
          end else begin
            start_r <= position_r;
            end_r <= count_byte[6:0];
            previous_r <= 0;
            state <= ORDER;
          end
        end
        ORDER: begin
          if (position_r == end_r) begin
            if ({1'b0, row_r} + 4'd1 == k_r) state <= PADDING;
            else begin
              row_r <= row_r + 1'b1;
              state <= COUNT;
            end
          end else if (position_r > start_r && position_byte <= previous_r) begin
            done_code_o <= 2;
            state <= REPORT;
          end else begin
            previous_r <= position_byte;
            position_r <= position_r + 1'b1;
          end
        end
        PADDING: begin
          if (position_r == omega_r) state <= SETUP;
          else if (position_byte != 0) begin
            done_code_o <= 2;
            state <= REPORT;
          end else position_r <= position_r + 1'b1;
        end
        SETUP: begin
          row_r <= 0;
          word_r <= 0;
          position_r <= 0;
          end_r <= 7'(byte_at(suffix_r, omega_r));
          state <= EMIT;
        end
        EMIT:
        if (push) begin
          position_r <= next_position;
          if (word_r == 63) begin
            if ({1'b0, row_r} + 4'd1 == k_r) state <= REPORT;
            else begin
              row_r  <= row_r + 1'b1;
              word_r <= 0;
              end_r  <= 7'(byte_at(suffix_r, omega_r + 7'(row_r) + 7'd1));
            end
          end else word_r <= word_r + 1'b1;
        end
        REPORT: if (done_ready_i) state <= IDLE;
        default: begin
          done_code_o <= 4;
          state <= REPORT;
        end
      endcase
  end
endmodule
`default_nettype wire
