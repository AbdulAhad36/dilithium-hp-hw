// Shared x4 Process bit packer:four canonical coefficients per memory word.
// op0:t1,1:t0,2:eta secret,3:w1,4:z. Low output byte is first on the wire.
// One144-bit reservoir;no full polynomial/key buffer. Four coefficients need
// at most80 bits,so output bandwidth can apply backpressure for z packing.
`default_nettype none
module bitpkg #(
    parameter bit PIPELINE_FORMAT = 0
) (
    input wire logic clk,
    rst,
    command_valid_i,
    output logic command_ready_o,
    input wire logic [2:0] command_op_i,
    input wire logic [1:0] command_param_i,
    input wire logic [15:0] command_id_i,
    input wire logic input_valid_i,
    output logic input_ready_o,
    input wire logic [3:0][22:0] input_data_i,
    input wire logic [5:0] input_index_i,
    input wire logic input_last_i,
    output logic output_valid_o,
    input wire logic output_ready_i,
    output logic [63:0] output_data_o,
    output logic [3:0] output_bytes_o,
    output logic [6:0] output_index_o,
    output logic output_last_o,
    output logic [15:0] output_id_o,
    output logic done_valid_o,
    input wire logic done_ready_i,
    output logic [2:0] done_code_o,
    output logic [15:0] done_id_o
);
  typedef enum logic [1:0] {
    IDLE,
    FEED,
    REPORT
  } state_e;
  state_e state;
  logic [143:0] bits_r, bits_next;
  logic [7:0] count_r, count_after_pop, count_next;
  logic [6:0] group_r;
  logic [2:0] op_r;
  logic [4:0] width_r;
  logic [2:0] eta_r;
  logic ended_r, pop, push, bad_value, bad_frame;
  logic [3:0][23:0] encoded;
  logic [79:0] group_bits;
  logic [6:0] group_width;
  logic reservoir_ready, input_accept, group_room, group_pending;
  logic [6:0] append_offset;
  logic [79:0] accepted_bits;
  logic accepted_bad, accepted_last;
  (* ramstyle="logic" *) logic [79:0] format_bits_r[2];
  logic [1:0] format_bad_r, format_frame_r, format_last_r;
  logic format_read_r, format_write_r;
  logic [1:0] format_count_r;
  logic [6:0] admitted_r;
  logic input_closed_r, input_bad_frame;
  // One formatting boundary with two entries:166 payload/control bits plus
  // pointers/count/admission/closed state=178bits. Registered occupancy cuts
  // reservoir/output-ready feedback. Default0 retains standalone timing.
  generate
    if (PIPELINE_FORMAT) begin : g_format_stage
      assign input_ready_o = !rst && state == FEED && !input_closed_r && format_count_r < 2;
      assign input_accept = input_valid_i && input_ready_o;
      assign push = (format_count_r != 0) && reservoir_ready;
      assign accepted_bits = format_bits_r[format_read_r];
      assign accepted_bad = format_bad_r[format_read_r];
      assign accepted_last = format_last_r[format_read_r];
      assign bad_frame = format_frame_r[format_read_r];
      assign input_bad_frame=admitted_r>63 || input_index_i!=admitted_r[5:0] || input_last_i!=(admitted_r==63);

      always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
          format_count_r <= 0;
          format_read_r <= 0;  format_write_r <= 0;
          admitted_r <= 0;
          input_closed_r <= 0;
        end else if (state != FEED) begin
          format_count_r <= 0;
          format_read_r <= 0;  format_write_r <= 0;
          admitted_r <= 0;
          input_closed_r <= 0;
        end else begin
          case ({
            input_accept, push
          })
            2'b10: format_count_r <= format_count_r + 1'b1;
            2'b01: format_count_r <= format_count_r - 1'b1;
            default: begin
            end
          endcase
          if (input_accept) begin
            format_write_r <= !format_write_r;
            admitted_r <= admitted_r + 1'b1;
            if (input_last_i || bad_value || input_bad_frame) input_closed_r <= 1;
          end
          if (push) format_read_r <= !format_read_r;
          if (push && (accepted_bad || bad_frame)) begin
            format_count_r <= 0;
            input_closed_r <= 1;
          end
        end
      end
      always_ff @(posedge clk)
        if (input_accept) begin
          format_bits_r[format_write_r]  <= group_bits;
          format_bad_r[format_write_r]   <= bad_value;
          format_frame_r[format_write_r] <= input_bad_frame;
          format_last_r[format_write_r]  <= input_last_i;
        end
      // synthesis translate_off
      always @(posedge clk)
        if (!rst && format_count_r > 2)
          $fatal(1, "Packer formatting queue overflow");
      // synthesis translate_on
    end else begin : g_direct_format
      assign input_ready_o = reservoir_ready;
      assign input_accept = input_valid_i && input_ready_o;
      assign push = input_accept;
      assign accepted_bits = group_bits;
      assign accepted_bad = bad_value;
      assign accepted_last = input_last_i;
      assign bad_frame=group_r>63 || input_index_i!=group_r[5:0] || input_last_i!=(group_r==63);
    end
  endgenerate
  // Valid centered coefficients lie near zero or q;bit22 selects the
  // negative interval. One shared20-bit subtraction supplies all low-field
  // encodings. Invalid operands still take the unchanged rejection path.
  function automatic logic [19:0] encode_centered(input logic [22:0] value, input logic [2:0] op,
                                                  input logic [4:0] width, input logic [2:0] eta);
    logic [19:0] bias;
    case (op)
      1: bias = value[22] ? 20'd4097 : 20'd4096;
      2: bias = 20'(eta) + 20'(value[22]);
      default:
      bias=width==18?(value[22]?20'h1e001:20'd131072):
        (value[22]?20'h7e001:20'd524288);
    endcase
    return bias - value[19:0];
  endfunction
  assign command_ready_o = !rst && state == IDLE;
  assign output_valid_o = !rst && state == FEED && count_r >= 64;
  assign output_data_o = bits_r[63:0];
  assign output_bytes_o = 8;
  assign output_last_o = ended_r && count_r == 64;
  assign output_id_o = done_id_o;
  assign done_valid_o = !rst && state == REPORT;
  assign pop = output_valid_o && output_ready_i;
  // A write to the reservoir either consumes its available output or takes
  // place with fewer than 64 bits. Prepare that result without output_ready.
  assign count_after_pop = output_valid_o ? count_r - 8'd64 : count_r;
  assign append_offset = {count_r[7], count_r[5:2], 2'b00};
  assign group_width = {width_r, 2'b0};
  // With an output beat available,the admission gate requires its pop,so
  // count-64+group_width<=144 is count+group_width<=208. Without a beat,
  // count<64 and every supported group is <=80 bits,so both tests pass.
  // Keep the capacity arithmetic independent of downstream output_ready.
  assign group_room = !rst && state == FEED && !ended_r &&
                      ({1'b0,count_r} + {2'b0,group_width}) <= 9'd208;
  assign reservoir_ready = group_room && (!output_valid_o || output_ready_i);
  assign group_pending = group_room && (PIPELINE_FORMAT ? format_count_r != 0 : input_valid_i);

  always_comb begin
    logic [3:0] outside_q, outside_t1, outside_t0, outside_eta2, outside_eta4;
    logic [3:0] outside_w1_6, outside_w1_4, outside_z18, outside_z20;
    logic outside_format;
    encoded = 0;
    for (int i = 0; i < 4; i++) begin
      outside_q[i] = input_data_i[i] >= 23'd8380417;
      outside_t1[i] = input_data_i[i] > 1023;
      outside_t0[i] = input_data_i[i] > 4096 && input_data_i[i] < 23'd8376322;
      outside_eta2[i] = input_data_i[i] > 2 && input_data_i[i] < 23'd8380415;
      outside_eta4[i] = input_data_i[i] > 4 && input_data_i[i] < 23'd8380413;
      outside_w1_6[i] = input_data_i[i] > 43;
      outside_w1_4[i] = input_data_i[i] > 15;
      outside_z18[i] = input_data_i[i] > 131072 && input_data_i[i] < 23'd8249346;
      outside_z20[i] = input_data_i[i] > 524288 && input_data_i[i] < 23'd7856130;
      case (op_r)
        0, 3: encoded[i] = {1'b0, input_data_i[i]};
        1, 2, 4: encoded[i] = 24'(encode_centered(input_data_i[i], op_r, width_r, eta_r));
        default: begin
        end
      endcase
    end
    // Reduce each format's four independent comparisons before selecting
    // the active format. Avoid a shared error accumulator across lanes.
    case (op_r)
      0: outside_format = |outside_t1;
      1: outside_format = |outside_t0;
      2: outside_format = eta_r == 4 ? (|outside_eta4) : (|outside_eta2);
      3: outside_format = width_r == 6 ? (|outside_w1_6) : (|outside_w1_4);
      4: outside_format = width_r == 18 ? (|outside_z18) : (|outside_z20);
      default: outside_format = 1;
    endcase
    bad_value = (|outside_q) || outside_format;
    // Fixed slices select encodings;no lane-index times variable-width mux.
    case (op_r)
      0: group_bits = 80'({encoded[3][9:0], encoded[2][9:0], encoded[1][9:0], encoded[0][9:0]});
      1: group_bits = 80'({encoded[3][12:0], encoded[2][12:0], encoded[1][12:0], encoded[0][12:0]});
      2:
      group_bits=eta_r==4?80'({encoded[3][3:0],encoded[2][3:0],encoded[1][3:0],encoded[0][3:0]}):
        80'({encoded[3][2:0],encoded[2][2:0],encoded[1][2:0],encoded[0][2:0]});
      3:
      group_bits=width_r==6?80'({encoded[3][5:0],encoded[2][5:0],encoded[1][5:0],encoded[0][5:0]}):
        80'({encoded[3][3:0],encoded[2][3:0],encoded[1][3:0],encoded[0][3:0]});
      4:
      group_bits=width_r==18?80'({encoded[3][17:0],encoded[2][17:0],encoded[1][17:0],encoded[0][17:0]}):
        {encoded[3][19:0],encoded[2][19:0],encoded[1][19:0],encoded[0][19:0]};
      default: group_bits = 0;
    endcase
    bits_next  = output_valid_o ? (bits_r >> 64) : bits_r;
    count_next = count_after_pop;
    if (group_pending && !accepted_bad && !bad_frame) begin
      bits_next  = bits_next | (144'(accepted_bits) << append_offset);
      count_next = count_after_pop + {1'b0, group_width};
    end
    if (group_pending && (accepted_bad || bad_frame)) begin
      bits_next = 0;
      count_next = 0;
    end
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE;
      bits_r <= 0;
      count_r <= 0;
      group_r <= 0;
      op_r <= 0;
      width_r <= 0;
      eta_r <= 0;
      ended_r <= 0;
      output_index_o <= 0;
      done_code_o <= 0;
      done_id_o <= 0;
    end else
      case (state)
        IDLE:
        if (command_valid_i) begin
          op_r <= command_op_i;
          done_id_o <= command_id_i;
          done_code_o <= 0;
          bits_r <= 0;
          count_r <= 0;
          group_r <= 0;
          ended_r <= 0;
          output_index_o <= 0;
          eta_r <= command_param_i == 1 ? 4 : 2;
          width_r<=command_op_i==0?10:command_op_i==1?13:command_op_i==2?
          (command_param_i==1?4:3):command_op_i==3?(command_param_i==0?6:4):
          (command_param_i==0?18:20);
          if (command_param_i == 3 || command_op_i > 4) begin
            done_code_o <= 1;
            state <= REPORT;
          end else state <= FEED;
        end
        FEED: begin
          if (pop || push) begin
            bits_r  <= bits_next;
            count_r <= count_next;
          end
          if (pop) begin
            output_index_o <= output_index_o + 1'b1;
            if (output_last_o) state <= REPORT;
          end
          if (push) begin
            if (accepted_bad || bad_frame) begin
              done_code_o <= bad_frame ? 3'd3 : 3'd2;
              state <= REPORT;
            end else begin
              group_r <= group_r + 1'b1;
              if (accepted_last) ended_r <= 1;
            end
          end
        end
        REPORT:  if (done_ready_i) state <= IDLE;
        default: state <= IDLE;
      endcase
  end
  // synthesis translate_off
  always @(posedge clk)
    if (!rst && push && {1'b0, append_offset} != count_after_pop)
      $fatal(1, "Packer append offset differs from the accepted bit count");
  // synthesis translate_on
endmodule
`default_nettype wire

// Shared inverse of the packed Process formats. Secret output is16 signed
// nibbles for Figure5 regrouping;other formats are four canonical coefficients.
// Three aligned64-bit words remove variable shift/merge feedback.
// A registered selected window splits alignment from field validation.
// Ring consumption still occurs only at accepted decoded output. Intake
// pauses while a window is captured,so framing cannot overtake validation.
// A packet may take additional clocks;no speculative decoded credit is given.
// No whole encoded key/signature buffer. Operation5 is t1 shifted by13 for
// Verify;operation0 retains unshifted t1. Format validation precedes credit.
`default_nettype none
module bitunpkg #(
    parameter bit CHECK_Z_NORM = 0,
    parameter bit NEGATE_T1 = 0,
    parameter bit PIPELINE_VERIFY_WINDOW = 0
) (
    input wire logic clk,
    rst,
    command_valid_i,
    output logic command_ready_o,
    input wire logic [2:0] command_op_i,
    input wire logic [1:0] command_param_i,
    input wire logic [15:0] command_id_i,
    input wire logic input_valid_i,
    output logic input_ready_o,
    input wire logic [63:0] input_data_i,
    input wire logic [6:0] input_index_i,
    input wire logic [3:0] input_bytes_i,
    input wire logic input_last_i,
    output logic output_valid_o,
    input wire logic output_ready_i,
    output logic [91:0] output_data_o,
    output logic [4:0] output_count_o,
    output logic [7:0] output_index_o,
    output logic output_last_o,
    output logic [15:0] output_id_o,
    output logic done_valid_o,
    input wire logic done_ready_i,
    output logic [2:0] done_code_o,
    output logic [15:0] done_id_o
);
  typedef enum logic [1:0] {
    IDLE,
    FEED,
    REPORT
  } state_e;
  state_e state;
  logic [79:0] bits_r, selected_bits;
  logic window_valid_r, window_capture;
  logic verify_window_r, advance_read;
  logic [2:0][63:0] words_r;
  logic [1:0] read_slot_r, write_slot_r;
  logic [  5:0] bit_offset_r;
  logic [  7:0] head_advance;
  logic [191:0] ordered_words;
  logic [7:0] count_r, count_next, group_bits, refill_limit_r;
  logic [4:0] width_r;
  logic [2:0] op_r, eta_r;
  logic [6:0] penultimate_word_r, word_r;
  logic expect_last_r;
  logic [8:0] coefficients_r;
  logic ended_r, pop, push, enough, bad_value, bad_frame, count_consume;
  logic check_eta2_r, check_eta4_r, check_w1_r;
  logic [15:0] invalid_eta2, invalid_eta4;
  logic [3:0] invalid_w1;
  logic [3:0] invalid_z;
  logic [7:0] z_beta_r;
  logic z_narrow_r;
  logic z_reject_r, z_group_reject;
  logic [7:0] count_after_group, count_with_word, count_group_with_word;
  logic [7:0] terminal_refill_count_r;
  logic terminal_empty;
  logic [15:0][19:0] field;
  logic [ 3:0][22:0] decoded;
  logic [15:0][ 3:0] small_value;
  // All signed packed fields have bound2^p. The encoded high bit chooses
  // positive bound-x versus canonical q-x. A zero negative magnitude is0,
  // not q. Use one selected-bias subtraction;no variable gamma comparator.
  function automatic logic [22:0] decode_centered(input logic [19:0] encoded,
                                                  input logic [4:0] width);
    logic negative;
    logic [18:0] magnitude;
    logic [22:0] power, bias;
    case (width)
      13: begin
        negative = encoded[12];
        magnitude = {7'd0, encoded[11:0]};
        power = 23'd4096;
      end
      18: begin
        negative = encoded[17];
        magnitude = {2'd0, encoded[16:0]};
        power = 23'd131072;
      end
      default: begin
        negative = encoded[19];
        magnitude = encoded[18:0];
        power = 23'd524288;
      end
    endcase
    bias = negative ? 23'd8380417 : power;
    return (negative && magnitude == 0) ? 23'd0 : bias - {4'd0, magnitude};
  endfunction
  always_comb begin
    case (read_slot_r)
      0: ordered_words = {words_r[2], words_r[1], words_r[0]};
      1: ordered_words = {words_r[0], words_r[2], words_r[1]};
      default: ordered_words = {words_r[1], words_r[0], words_r[2]};
    endcase
    selected_bits = 80'(ordered_words >> bit_offset_r);
    head_advance  = {2'd0, bit_offset_r} + group_bits;
  end
  // Verify removes the bits from the word ring when it captures a group.
  // The registered window can then emit that group while capturing the next.
  assign window_capture = !rst && state == FEED && enough &&
                          (!window_valid_r || (verify_window_r && output_ready_i));
  // Payload need not reset:window_valid_r owns it and invalidates it on reset.
  always_ff @(posedge clk) if (window_capture) bits_r <= selected_bits;
  always_ff @(posedge clk) if (push && !bad_frame) words_r[write_slot_r] <= input_data_i;
  assign command_ready_o = !rst && state == IDLE;
  assign done_valid_o = !rst && state == REPORT;
  assign output_id_o = done_id_o;
  assign output_count_o = op_r == 2 ? 16 : 4;
  assign enough = count_r >= group_bits;
  assign output_valid_o = !rst && state == FEED && window_valid_r &&
                          (verify_window_r || enough) && !bad_value;
  assign output_data_o = op_r == 2 ? {28'd0, small_value} : 92'(decoded);
  assign output_index_o = coefficients_r[7:0];
  assign output_last_o = coefficients_r + 9'(output_count_o) == 256;
  assign pop = output_valid_o && output_ready_i;
  // Admission depends on occupancy/readiness, not coefficient validity.
  // Packet contents and error priority remain exact. On a rejected-field edge the
  // transport ready can differ; error2 wins and that polynomial is discarded.
  // count +64 - (pop?group_bits:0) <=144,with the command's refill
  // threshold cached once. Preserve same-cycle pop/push without putting two
  // carry chains after downstream ready on the public input-ready path.
  assign input_ready_o = !rst && state == FEED && !ended_r &&
      (verify_window_r
       ? (count_r <= 8'd80 || (window_capture && count_r <= refill_limit_r))
       : ((!enough || (window_valid_r && output_ready_i)) &&
          (count_r <= 8'd80 || (enough && window_valid_r && output_ready_i &&
                                count_r <= refill_limit_r))));
  assign push = input_valid_i && input_ready_o;
  // Counter bookkeeping ignores canonicality until the existing error
  // override. Invalid fields always clear count and enter REPORT below.
  // The published output/pop still require successful field validation.
  assign count_consume = verify_window_r ? window_capture :
                         (!rst && state == FEED && enough && window_valid_r && output_ready_i);
  assign advance_read = verify_window_r ? window_capture : pop;
  assign count_after_group = count_r - group_bits;
  // Modulo256 addition of64 uses only the upper two bits,no carry chain
  // after the late consume/refill selection.
  assign count_with_word = {count_r[7] ^ count_r[6], ~count_r[6], count_r[5:0]};
  assign count_group_with_word = {
    count_after_group[7] ^ count_after_group[6], ~count_after_group[6], count_after_group[5:0]
  };
  // Check where the count must start to finish at zero. This keeps the
  // subtract and refill selector out of the terminal error check.
  assign terminal_empty = count_consume
      ? (push ? count_r == terminal_refill_count_r : count_r == group_bits)
      : (push ? count_r == 8'd192 : count_r == 0);

  // Check the fixed lane layouts in parallel. The command chooses the
  // relevant check once, so the fault path bypasses the coefficient muxes.
  genvar small_lane, wide_lane, lane;
  generate
    for (small_lane = 0; small_lane < 16; small_lane++) begin : g_eta_validity
      assign invalid_eta2[small_lane] = bits_r[3*small_lane+2] && (|bits_r[3*small_lane+:2]);
      assign invalid_eta4[small_lane] = bits_r[4*small_lane+3] && (|bits_r[4*small_lane+:3]);
    end
    for (wide_lane = 0; wide_lane < 4; wide_lane++) begin : g_w1_validity
      assign invalid_w1[wide_lane] = bits_r[6*wide_lane+5] &&
          (bits_r[6*wide_lane+4] || (bits_r[6*wide_lane+3] && bits_r[6*wide_lane+2]));
    end
    if (CHECK_Z_NORM) begin : g_z_norm
      for (lane = 0; lane < 4; lane++) begin : g_lane
        wire [7:0] low = z_narrow_r ? bits_r[18*lane+:8] : bits_r[20*lane+:8];
        wire high_zero = z_narrow_r ? !(|bits_r[18*lane+8+:10]) : !(|bits_r[20*lane+8+:12]);
        wire high_ones = z_narrow_r ? &bits_r[18*lane+8+:10] : &bits_r[20*lane+8+:12];
        // z = gamma1 - encoded. Reject encoded <= beta or
        // encoded >= 2*gamma1 - beta, including both equality cases.
        assign invalid_z[lane] = (high_zero && low <= z_beta_r) ||
                                 (high_ones && (~low) < z_beta_r);
      end
    end else begin : g_no_z_norm
      assign invalid_z = 0;
    end
  endgenerate
  assign z_group_reject = CHECK_Z_NORM && op_r == 4 && |invalid_z;
  assign bad_value = (check_eta2_r && |invalid_eta2) ||
                     (check_eta4_r && |invalid_eta4) ||
                     (check_w1_r && |invalid_w1);

  always_comb begin
    field = 0;
    decoded = 0;
    small_value = 0;
    for (int lane = 0; lane < 16; lane++) begin
      if (op_r == 2) field[lane] = width_r == 3 ? 20'(bits_r[3*lane+:3]) : 20'(bits_r[4*lane+:4]);
      else if (lane < 4)
        case (width_r)
          4: field[lane] = 20'(bits_r[4*lane+:4]);
          6: field[lane] = 20'(bits_r[6*lane+:6]);
          10: field[lane] = 20'(bits_r[10*lane+:10]);
          13: field[lane] = 20'(bits_r[13*lane+:13]);
          18: field[lane] = 20'(bits_r[18*lane+:18]);
          20: field[lane] = bits_r[20*lane+:20];
          default: field[lane] = 0;
        endcase
      if (op_r == 2) begin
        small_value[lane] = 4'(eta_r) - field[lane][3:0];
      end
    end
    for (int lane = 0; lane < 4; lane++)
    case (op_r)
      0: decoded[lane] = 23'(field[lane]);
      5: begin
        // q = (1023 << 13) + 1. For nonzero t1 this gives
        // q - (t1 << 13) by complementing the ten-bit field.
        if (NEGATE_T1)
          decoded[lane] = field[lane][9:0] == 0 ? 23'd0 : {~field[lane][9:0], 13'd1};
        else
          decoded[lane] = {field[lane][9:0], 13'd0};
      end
      3: decoded[lane] = 23'(field[lane]);
      1, 4: decoded[lane] = decode_centered(field[lane], width_r);
      default: decoded[lane] = 0;
    endcase
    bad_frame = input_bytes_i != 8 || input_index_i != word_r || input_last_i != expect_last_r;
    // The bad-frame override clears count and sets the result code at
    // this same edge. Keep that check off the ordinary count selector.
    case ({
      count_consume, push
    })
      2'b01:   count_next = count_with_word;
      2'b10:   count_next = count_after_group;
      2'b11:   count_next = count_group_with_word;
      default: count_next = count_r;
    endcase
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE;
      count_r <= 0;
      read_slot_r <= 0;  write_slot_r <= 0;
      bit_offset_r <= 0;
      op_r <= 0;
      width_r <= 0;
      check_eta2_r <= 0;
      check_eta4_r <= 0;
      check_w1_r <= 0;
      z_beta_r <= 0;
      z_narrow_r <= 0;
      z_reject_r <= 0;
      eta_r <= 0;
      penultimate_word_r <= 0;
      word_r <= 0;
      expect_last_r <= 0;
      coefficients_r <= 0;
      ended_r <= 0;
      done_code_o <= 0;
      done_id_o <= 0;
      group_bits <= 0;
      refill_limit_r <= 0;
      terminal_refill_count_r <= 0;
      window_valid_r <= 0;
      verify_window_r <= 0;
    end else
      case (state)
        IDLE:
        if (command_valid_i) begin
          logic [4:0] width;
          logic [7:0] group_size;
          width=command_op_i==0 || command_op_i==5?10:command_op_i==1?13:command_op_i==2?
          (command_param_i==1?4:3):command_op_i==3?(command_param_i==0?6:4):(command_param_i==0?18:20);
          group_size = command_op_i == 2 ? (8'(width) << 4) : (8'(width) << 2);
          window_valid_r <= 0;
          verify_window_r <= PIPELINE_VERIFY_WINDOW && (command_op_i == 4 || command_op_i == 5);
          op_r <= command_op_i;
          width_r <= width;
          check_eta2_r <= command_op_i == 2 && command_param_i != 1;
          check_eta4_r <= command_op_i == 2 && command_param_i == 1;
          check_w1_r <= command_op_i == 3 && command_param_i == 0;
          z_beta_r <= command_param_i == 0 ? 8'd78 :
                      command_param_i == 1 ? 8'd196 : 8'd120;
          z_narrow_r <= command_param_i == 0;
          z_reject_r <= 0;
          penultimate_word_r <= {width, 2'b0} - 7'd2;
          group_bits <= group_size;
          refill_limit_r <= 8'd80 + group_size;
          terminal_refill_count_r <= group_size - 8'd64;
          eta_r <= command_param_i == 1 ? 4 : 2;
          count_r <= 0;
          read_slot_r <= 0;  write_slot_r <= 0;
          bit_offset_r <= 0;
          word_r <= 0;
          expect_last_r <= 0;
          coefficients_r <= 0;
          ended_r <= 0;
          done_id_o <= command_id_i;
          done_code_o <= command_op_i > 5 || command_param_i == 3 ? 1 : 0;
          state <= command_op_i > 5 || command_param_i == 3 ? REPORT : FEED;
        end
        FEED: begin
          if (window_capture) window_valid_r <= 1;
          else if (pop) window_valid_r <= 0;
          if (count_consume || push) count_r <= count_next;
          if (push && !bad_frame) write_slot_r <= write_slot_r == 2 ? 2'd0 : write_slot_r + 2'd1;
          if (advance_read) begin
            bit_offset_r <= head_advance[5:0];
            case (head_advance[7:6])
              1: read_slot_r <= read_slot_r == 2 ? 2'd0 : read_slot_r + 2'd1;
              2: read_slot_r <= read_slot_r == 0 ? 2'd2 : read_slot_r - 2'd1;
              default: begin
              end
            endcase
          end
          if (pop) begin
            if (z_group_reject) z_reject_r <= 1;
            coefficients_r <= coefficients_r + 9'(output_count_o);
            if (output_last_o) begin
              if (!ended_r || !terminal_empty) done_code_o <= 3;
              // Report the norm only after accepting the entire polynomial.
              else if (z_reject_r || z_group_reject) done_code_o <= 4;
              state <= REPORT;
            end
          end
          if (push) begin
            if (bad_frame) begin
              done_code_o <= 3;
              state <= REPORT;
              count_r <= 0;
            end else begin
              word_r <= word_r + 1'b1;
              expect_last_r <= word_r == penultimate_word_r;
              if (input_last_i) ended_r <= 1;
            end
          end
          if (window_valid_r && enough && bad_value) begin
            done_code_o <= 2;
            state <= REPORT;
            count_r <= 0;
          end
        end
        REPORT:  if (done_ready_i) state <= IDLE;
        default: state <= IDLE;
      endcase
  end
`ifndef SYNTHESIS
  always @(posedge clk)
    if (!rst && state == FEED) begin
      if (op_r == 4 && z_narrow_r !== (width_r == 18))
        $fatal(1, "Cached signature coefficient width differs from the active command");
      if (terminal_empty !== (count_next == 0))
        $fatal(1, "Unpacker terminal count check differs from next occupancy");
      if(read_slot_r>2 || write_slot_r>2 || ({2'b0,bit_offset_r}+{2'b0,count_r})>192 ||
       (({2'b0,bit_offset_r}+{2'b0,count_r})&63)!=0)
        $fatal(1, "Unpacker word-ring occupancy invariant");
    end
`endif
endmodule
`default_nettype wire
