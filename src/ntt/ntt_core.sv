// Four-butterfly, three-FIFO schedule based on Ni et al. (2026).
// The published paper specifies the structure and dimensions, but does not
// release its RTL or decoder truth tables. FIFO control here is independently
// derived and checked by sim/ntt/fifo_schedule.py.
import ntt_pkg::*;

module ntt_core #(
    parameter bit BANK_IO = 0
) (
    input logic clk,
    rst,
    input logic start_i,
    input ntt_op_e op_i,
    output logic busy_o,
    done_o,
    input logic wr_en_i,
    wr_b_sel_i,
    input logic [LOGN-1:0] wr_addr_i,
    input logic [COEFF_W-1:0] wr_data_i,
    input logic rd_en_i,
    input logic [LOGN-1:0] rd_addr_i,
    output logic [COEFF_W-1:0] rd_data_o,
    // First-stage bank stream:32 pairs of92-bit words DURING computation.
    // Forward pairs word i/i+32;inverse pairs2i/2i+1. Pre uses Figure5's
    // regrouped16-nibble words at (issue[3:1],issue[3:1]+8),feeding stage1.
    // Scalar behavior remains unchanged at the default BANK_IO=0.
    input logic bank_load_valid_i,
    input logic [4:0] bank_load_index_i,
    input logic [4*COEFF_W-1:0] bank_load_a_i,
    bank_load_b_i,
    output logic bank_load_ready_o,
    output logic [4:0] bank_load_index_o,
    // PWM consumes64 continuous four-coefficient pairs from reserved RAM ports.
    input logic bank_pwm_valid_i,
    input logic [4*COEFF_W-1:0] bank_pwm_a_i,
    bank_pwm_b_i,
    bank_pwm_c_i,
    input logic bank_pwm_accumulate_i,
    input tri0 bank_pwm_row_i,
    input tri0 bank_pwm_continue_i,
    output logic bank_pwm_ready_o,
    output logic [5:0] bank_pwm_index_o,
    input tri0 bank_result_block_i,
    // Final-stage results go directly to reserved ports. PWM emits one word;
    // transforms emit two. No post-compute scalar drain/copy is required.
    output logic bank_result_valid_o,
    bank_result_two_o,
    output logic [5:0] bank_result_a_index_o,
    bank_result_b_index_o,
    output logic [4*COEFF_W-1:0] bank_result_a_o,
    bank_result_b_o
);
  localparam int W    = 4 * COEFF_W;  // 92 bits per FIFO word
  localparam int PIPE = 10;           // 1 FIFO + 1 input + 7 BF + 1 result
  typedef enum logic [2:0] {
    IDLE,
    PRE_DRAIN,
    RUN,
    DRAIN,
    DONE
  } state_e;
  state_e state;
  ntt_op_e op_r;
  logic [7:0] tick;
  logic [3:0] drain;
  logic [W-1:0] fifo1[32], fifo2[32], fifo3[16];
  logic [W-1:0] b_words[64];  // second PWM operand supplied by the wrapper
  logic [4:0] head1, tail1, head2, tail2;
  logic [3:0] head3, tail3;
  logic [5:0] count1, count2;
  logic [  4:0] count3;
  logic [W-1:0] load_pack;

  logic pop1, pop2, pop3, push1, push2, push3;
  logic [W-1:0] push_word1, push_word2, push_word3;
  logic [W-1:0] fifo_q1, fifo_q2, fifo_q3;
  logic read_sel_q;
  logic [1:0] read_lane_q;
  logic [W-1:0] read_word;
  // De_BU: each input has at most five legal FIFO/coefficient sources.
  // Encode them before the FIFO read register, using three control bits.
  // Code zero supplies zero (PWM A); bank-first/PWM overrides stay below.
  logic [3:0][11:0] operand_a_sel, operand_b_sel;
  logic [3:0][2:0] operand_a_sel_q, operand_b_sel_q;
  logic [1:0] source_a, source_b;
  logic [1:0] dest_a, dest_b;
  logic [4:0] issue;
  logic [2:0] stage, p;
  logic run_issue, pwm_issue, hold_final_stage;
  logic route_middle, route_swap, dest_to3;
  logic [W-1:0] b_q;
  logic [W-1:0] bank_pwm_a_q, bank_pwm_c_q, bank_first_a_q, bank_first_b_q;
  logic bank_accumulate_r, bank_pwm_add_q;
  logic bank_final, bank_first;

  typedef struct packed {
    logic valid;
    logic pwm;
    logic inverse;
    logic [2:0] p;
    logic [1:0] dest_a, dest_b;
    logic [5:0] word_index;
    logic bank_first;
  } tag_t;
  tag_t tag[PIPE];
  logic [COEFF_W-1:0] bf_ai[4], bf_bi[4], bf_zi[4];
  logic [COEFF_W-1:0] bf_ai_q[4], bf_bi_q[4], bf_zi_q[4];
  logic [COEFF_W-1:0] bf_ao[4], bf_bo[4];
  logic [COEFF_W-1:0] tw[4];
  logic [7:0] tw_addr[4];
  bf_mode_e bf_mode[4];
  bf_mode_e bf_mode_q[4];
  logic [W-1:0] result_a, result_b;
  logic [2:0] return_use_b_q;

  function automatic logic [COEFF_W-1:0] half_mod(input logic [COEFF_W-1:0] x);
    logic [COEFF_W:0] adjusted;
    adjusted = {1'b0, x} + (x[0] ? (COEFF_W + 1)'(Q) : '0);
    return adjusted[COEFF_W:1];
  endfunction

  function automatic logic [COEFF_W-1:0] pre_mul(input logic [COEFF_W-1:0] x);
    // First forward-stage twiddle is twiddle[1] = 4808194. The only legal
    // inputs for this shortcut are sampled secret coefficients in [-4,4].
    // For the contracted domain, {sign-bit, low-three-bits} identifies
    // all nine residues uniquely. q mod 8 = 1, so q-k uses low bits 1-k.
    // Decode four bits rather than comparing nine full 23-bit words on
    // the measured load_pack -> pre_product_q path. The full input
    // eligibility guard below remains unchanged; callers must ensure it
    // in hardware too. Invalid residues can alias a valid key.
    case ({
      x[COEFF_W-1], x[2:0]
    })
      4'b0000: return 23'd0;
      4'b0001: return 23'd4808194;
      4'b0010: return 23'd1235971;
      4'b0011: return 23'd6044165;
      4'b0100: return 23'd2471942;
      4'b1000: return 23'd3572223;  // q-1
      4'b1111: return 23'd7144446;  // q-2
      4'b1110: return 23'd2336252;  // q-3
      4'b1101: return 23'd5908475;  // q-4
      default: return '0;
    endcase
  endfunction

  function automatic logic [COEFF_W-1:0] pre_add(input logic [COEFF_W-1:0] a,
                                                 input logic [COEFF_W-1:0] b);
    logic [COEFF_W:0] raw_sum, biased_sum, save_bits, majority;
    logic [COEFF_W:0] a_ext, b_ext, bias;
    a_ext = {1'b0, a};
    b_ext = {1'b0, b};
    bias = (COEFF_W + 1)'((1 << COEFF_W) - Q);
    raw_sum = a_ext + b_ext;
    // Same canonical-input identity as butterfly madd: sum + 8191 has
    // carry bit 23 iff sum >= q; its low bits already equal sum-q.
    save_bits = a_ext ^ b_ext ^ bias;
    majority = (a_ext & b_ext) | (a_ext & bias) | (b_ext & bias);
    biased_sum = save_bits + {majority[COEFF_W-1:0], 1'b0};
    return biased_sum[COEFF_W] ? biased_sum[COEFF_W-1:0] : raw_sum[COEFF_W-1:0];
  endfunction

  function automatic logic [COEFF_W-1:0] pre_sub(input logic [COEFF_W-1:0] a,
                                                 input logic [COEFF_W-1:0] b);
    logic [COEFF_W:0] raw_diff, corrected_diff, save_bits, majority;
    logic [COEFF_W:0] x_ext, neg_y, modulus;
    x_ext = {1'b0, a};
    neg_y = ~{1'b0, b};
    modulus = (COEFF_W + 1)'(Q);
    raw_diff = x_ext - {1'b0, b};
    // For canonical a/b, the 24-bit wrapped difference has bit 23 set
    // exactly when a<b. Compute a-b+q independently as a+~b+q+1;
    // compress the three operands and put +1 in the zero carry bit.
    // Both candidate carry chains run in parallel, then borrow selects.
    save_bits = x_ext ^ neg_y ^ modulus;
    majority = (x_ext & neg_y) | (x_ext & modulus) | (neg_y & modulus);
    corrected_diff = save_bits + {majority[COEFF_W-1:0], 1'b1};
    return raw_diff[COEFF_W] ? corrected_diff[COEFF_W-1:0] : raw_diff[COEFF_W-1:0];
  endfunction

  function automatic logic [COEFF_W-1:0] small_value(input logic [3:0] nibble);
    return nibble[3] ? COEFF_W'(Q - 16) + COEFF_W'(nibble) : COEFF_W'(nibble);
  endfunction
  function automatic logic [COEFF_W-1:0] small_product(input logic [3:0] nibble);
    case (nibble)
      0: return 23'd0;
      1: return 23'd4808194;
      2: return 23'd1235971;
      3: return 23'd6044165;
      4: return 23'd2471942;
      15: return 23'd3572223;
      14: return 23'd7144446;
      13: return 23'd2336252;
      12: return 23'd5908475;
      default: return '0;
    endcase
  endfunction

  // The stream supplies a whole polynomial before start_i. For INTT the
  // 4-coefficient words must alternate between FIFO1 and FIFO2, whereas NTT
  // loads the first 128 coefficients into FIFO1 and the next 128 into FIFO2.
  // The top wrapper holds op_i stable throughout loading.
  logic load_word, load_b, load_a, pre_pop, pre_write;
  logic [  1:0] load_dest;
  logic [W-1:0] completed_word;
  logic [W-1:0] pre_a_q, pre_product_q, pre_sum_q, pre_diff_q;
  logic pre_v0, pre_v1, pre_upper_q0, pre_upper_q1;
  always_comb begin
    load_word = !BANK_IO && state == IDLE && wr_en_i && wr_addr_i[1:0] == 2'd3;
    load_b = !BANK_IO && load_word && wr_b_sel_i;
    load_a = load_word && !wr_b_sel_i;
    pre_pop = !BANK_IO && state == IDLE && wr_en_i && !wr_b_sel_i &&
              op_i == OP_PRE_NTT && wr_addr_i[7] && wr_addr_i[1:0] == 0;
    pre_write = load_a && op_i == OP_PRE_NTT && (BANK_IO || wr_addr_i[7]);
    load_dest = (op_i == OP_INTT) ? (wr_addr_i[2] ? 2'd1 : 2'd0) : (wr_addr_i[7] ? 2'd1 : 2'd0);
    completed_word = load_pack;
    completed_word[3*COEFF_W+:COEFF_W] = wr_data_i;
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) load_pack <= '0;
    else if (!BANK_IO && state == IDLE && wr_en_i) begin
      // Fixed slices avoid synthesizing a variable bit offset (index * 23)
      // on the measured rx_idx -> load_pack critical path. One beat still
      // updates exactly one lane in the same clock; there is no extra stage.
      case (wr_addr_i[1:0])
        2'd0: load_pack[0*COEFF_W+:COEFF_W] <= wr_data_i;
        2'd1: load_pack[1*COEFF_W+:COEFF_W] <= wr_data_i;
        2'd2: load_pack[2*COEFF_W+:COEFF_W] <= wr_data_i;
        2'd3: load_pack[3*COEFF_W+:COEFF_W] <= wr_data_i;
      endcase
    end
  end
  always_ff @(posedge clk) begin
    if (load_b) b_words[wr_addr_i[7:2]] <= completed_word;
  end

  // A completed second-half word arrives every four accepted input beats.
  // Split its stage-0 lookup, add/subtract, and FIFO write over three clocks.
  // The final write is drained before stage 1 starts; earlier writes overlap
  // with the following input word.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      pre_a_q <= '0;
      pre_product_q <= '0;
      pre_sum_q <= '0;
      pre_diff_q <= '0;
      pre_v0 <= 0;
      pre_v1 <= 0;
      pre_upper_q0 <= 0;
      pre_upper_q1 <= 0;
    end else begin
      pre_v0 <= pre_write;
      pre_v1 <= pre_v0;
      if (pre_write) begin
        pre_a_q <= BANK_IO ? bank_load_a_i : fifo_q1;
        pre_upper_q0 <= BANK_IO ? bank_load_index_i[4] : wr_addr_i[6];
        for (int lane = 0; lane < 4; lane++)
        pre_product_q[lane*COEFF_W+:COEFF_W] <= pre_mul(
            BANK_IO ? bank_load_b_i[lane*COEFF_W+:COEFF_W] : completed_word[lane*COEFF_W+:COEFF_W]
        );
      end
      if (pre_v0) begin
        pre_upper_q1 <= pre_upper_q0;
        for (int lane = 0; lane < 4; lane++) begin
          pre_sum_q[lane*COEFF_W+:COEFF_W] <= pre_add(
              pre_a_q[lane*COEFF_W+:COEFF_W], pre_product_q[lane*COEFF_W+:COEFF_W]
          );
          pre_diff_q[lane*COEFF_W+:COEFF_W] <= pre_sub(
              pre_a_q[lane*COEFF_W+:COEFF_W], pre_product_q[lane*COEFF_W+:COEFF_W]
          );
        end
      end
    end
  end

  // Signal generator and the FIFO/BU/twiddle decoder functions. Each cycle
  // processes eight coefficients (four butterflies) or one PWM word.
  always_comb begin
    stage = tick[7:5];
    issue = tick[4:0];
    p = (op_r == OP_INTT) ? stage : (3'd7 - stage);
    // Earlier returns continue to fill the FIFOs while the final stage
    // waits for the destination reservation.
    hold_final_stage = BANK_IO && bank_result_block_i && stage == 3'd7;
    run_issue = state == RUN && op_r != OP_PWM && !hold_final_stage;
    pwm_issue = state == RUN && op_r == OP_PWM &&
                (!bank_pwm_row_i || bank_pwm_valid_i);
    bank_first = BANK_IO && run_issue && stage == (op_r == OP_PRE_NTT ? 3'd1 : 3'd0);
    // Direct bit decoding implements the group formulas without a variable
    // shifter. Middle stages alternate (F1,F3) and (F2,F1); edge stages use
    // (F1,F2). Therefore every transform issue reads F1.
    route_middle = 0;
    route_swap = 0;
    dest_to3 = 0;
    if (op_r == OP_INTT) begin
      case (stage)
        3'd3: begin
          route_middle = 1;
          route_swap   = issue[0];
        end
        3'd4: begin
          route_middle = 1;
          route_swap   = issue[1];
        end
        3'd5: begin
          route_middle = 1;
          route_swap   = issue[2];
        end
        3'd6: begin
          route_middle = 1;
          route_swap   = issue[3];
        end
        3'd7: begin
          route_middle = 1;
          route_swap   = issue[4];
        end
        default: begin
        end
      endcase
      case (stage)
        3'd2: dest_to3 = issue[0];
        3'd3: dest_to3 = issue[1];
        3'd4: dest_to3 = issue[2];
        3'd5: dest_to3 = issue[3];
        3'd6: dest_to3 = issue[4];
        default: begin
        end
      endcase
    end else begin
      case (stage)
        3'd1: begin
          route_middle = 1;
          route_swap   = issue[4];
        end
        3'd2: begin
          route_middle = 1;
          route_swap   = issue[3];
        end
        3'd3: begin
          route_middle = 1;
          route_swap   = issue[2];
        end
        3'd4: begin
          route_middle = 1;
          route_swap   = issue[1];
        end
        3'd5: begin
          route_middle = 1;
          route_swap   = issue[0];
        end
        default: begin
        end
      endcase
      case (stage)
        3'd0: dest_to3 = issue[4];
        3'd1: dest_to3 = issue[3];
        3'd2: dest_to3 = issue[2];
        3'd3: dest_to3 = issue[1];
        3'd4: dest_to3 = issue[0];
        default: begin
        end
      endcase
    end
    source_a = 0;
    source_b = 1;
    dest_a   = 0;
    dest_b   = 1;
    if (run_issue) begin
      if (route_middle) begin
        source_a = route_swap ? 2'd1 : 2'd0;
        source_b = route_swap ? 2'd0 : 2'd2;
      end
      if (dest_to3) begin
        dest_a = 2;
        dest_b = 0;
      end
    end else if (pwm_issue) begin
      source_a = tick[5] ? 2'd1 : 2'd0;
      dest_a   = source_a;
    end
  end

  // Fixed Boolean decoder: avoid variable one-hot bit indexing, which can
  // infer a control ROM. Packed masks expose all selector bits to toggles.
  always_comb begin
    for (int lane = 0; lane < 4; lane++) begin
      for (int f = 0; f < 3; f++) begin
        for (int k = 0; k < 4; k++) begin
          operand_a_sel[lane][4*f+k] = !pwm_issue &&
              (((p >= 3'd2) && source_a == f && k == lane) ||
               ((p == 3'd1) && (lane < 2 ? source_a : source_b) == f &&
                k == (lane < 2 ? lane : lane-2)) ||
               ((p == 3'd0) && (lane < 2 ? source_a : source_b) == f &&
                k == (lane < 2 ? lane*2 : (lane-2)*2)));
          operand_b_sel[lane][4*f+k] =
              (pwm_issue && source_a == f && k == lane) ||
              (!pwm_issue &&
               (((p >= 3'd2) && source_b == f && k == lane) ||
                ((p == 3'd1) && (lane < 2 ? source_a : source_b) == f &&
                 k == (lane < 2 ? lane+2 : lane)) ||
                ((p == 3'd0) && (lane < 2 ? source_a : source_b) == f &&
                 k == (lane < 2 ? lane*2+1 : (lane-2)*2+1))));
        end
      end
    end
  end
  function automatic logic [2:0] bu_encode(input logic [11:0] m, input logic side_b,
                                           input logic [1:0] lane);
    case ({
      side_b, lane
    })
      0: return {1'b0, m[4], m[0]};
      1: return {1'b0, m[2] | m[5], m[1] | m[5]};
      2: return {1'b0, m[4] | m[6], m[2] | m[6]};
      3: return {m[7], m[5] | m[6], m[3] | m[6]};
      4: return {m[4] | m[8], m[1] | m[2], m[0] | m[2] | m[8]};
      5: return {m[9], m[3] | m[5], m[1] | m[5]};
      6: return {m[10], m[5] | m[6], m[2] | m[6]};
      7: return {1'b0, m[7] | m[11], m[3] | m[11]};
    endcase
  endfunction
  function automatic logic [COEFF_W-1:0] bu_select(
      input logic [2:0] s, input logic side_b, input logic [1:0] lane, input logic [3*W-1:0] words);
    // Fixed slices only: unreachable sources do not become a 12-way mux.
    case ({
      side_b, lane, s
    })
      6'b000001: return words[0*COEFF_W+:COEFF_W];
      6'b000010: return words[4*COEFF_W+:COEFF_W];
      6'b001001: return words[1*COEFF_W+:COEFF_W];
      6'b001010: return words[2*COEFF_W+:COEFF_W];
      6'b001011: return words[5*COEFF_W+:COEFF_W];
      6'b010001: return words[2*COEFF_W+:COEFF_W];
      6'b010010: return words[4*COEFF_W+:COEFF_W];
      6'b010011: return words[6*COEFF_W+:COEFF_W];
      6'b011001: return words[3*COEFF_W+:COEFF_W];
      6'b011010: return words[5*COEFF_W+:COEFF_W];
      6'b011011: return words[6*COEFF_W+:COEFF_W];
      6'b011100: return words[7*COEFF_W+:COEFF_W];
      6'b100001: return words[0*COEFF_W+:COEFF_W];
      6'b100010: return words[1*COEFF_W+:COEFF_W];
      6'b100011: return words[2*COEFF_W+:COEFF_W];
      6'b100100: return words[4*COEFF_W+:COEFF_W];
      6'b100101: return words[8*COEFF_W+:COEFF_W];
      6'b101001: return words[1*COEFF_W+:COEFF_W];
      6'b101010: return words[3*COEFF_W+:COEFF_W];
      6'b101011: return words[5*COEFF_W+:COEFF_W];
      6'b101100: return words[9*COEFF_W+:COEFF_W];
      6'b110001: return words[2*COEFF_W+:COEFF_W];
      6'b110010: return words[5*COEFF_W+:COEFF_W];
      6'b110011: return words[6*COEFF_W+:COEFF_W];
      6'b110100: return words[10*COEFF_W+:COEFF_W];
      6'b111001: return words[3*COEFF_W+:COEFF_W];
      6'b111010: return words[7*COEFF_W+:COEFF_W];
      6'b111011: return words[11*COEFF_W+:COEFF_W];
      default:   return '0;
    endcase
  endfunction
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      for (int lane = 0; lane < 4; lane++) begin
        operand_a_sel_q[lane] <= '0;
        operand_b_sel_q[lane] <= '0;
      end
    end else begin
      for (int lane = 0; lane < 4; lane++) begin
        operand_a_sel_q[lane] <= bu_encode(operand_a_sel[lane], 0, 2'(lane));
        operand_b_sel_q[lane] <= bu_encode(operand_b_sel[lane], 1, 2'(lane));
      end
    end
  end

  always_comb begin
    for (int lane = 0; lane < 4; lane++) begin
      bf_mode[lane] = (op_r == OP_INTT && !tag[0].pwm) ? BF_GS : BF_CT;
      bf_ai[lane]   = bu_select(operand_a_sel_q[lane], 0, 2'(lane), {fifo_q3, fifo_q2, fifo_q1});
      bf_bi[lane]   = bu_select(operand_b_sel_q[lane], 1, 2'(lane), {fifo_q3, fifo_q2, fifo_q1});
      if (BANK_IO && tag[0].pwm) begin
        bf_ai[lane] = bank_pwm_add_q ? bank_pwm_c_q[lane*COEFF_W+:COEFF_W] : '0;
        bf_bi[lane] = bank_pwm_a_q[lane*COEFF_W+:COEFF_W];
      end
      if (BANK_IO && tag[0].bank_first) begin
        if (op_r == OP_PRE_NTT) begin
          logic [3:0] a0, a64, b128, b192;
          logic [COEFF_W-1:0] va0, va64, vb128, vb192;
          a0 = tag[0].word_index[0] ? bank_first_a_q[4*(lane+4)+:4] : bank_first_a_q[4*lane+:4];
          a64=tag[0].word_index[0]?bank_first_a_q[4*(lane+12)+:4]:bank_first_a_q[4*(lane+8)+:4];
          b128 = tag[0].word_index[0] ? bank_first_b_q[4*(lane+4)+:4] : bank_first_b_q[4*lane+:4];
          b192=tag[0].word_index[0]?bank_first_b_q[4*(lane+12)+:4]:bank_first_b_q[4*(lane+8)+:4];
          va0 = small_value(a0);
          va64 = small_value(a64);
          vb128 = small_product(b128);
          vb192 = small_product(b192);
          bf_ai[lane] = tag[0].word_index[4] ? pre_sub(va0, vb128) : pre_add(va0, vb128);
          bf_bi[lane] = tag[0].word_index[4] ? pre_sub(va64, vb192) : pre_add(va64, vb192);
        end else if (op_r == OP_INTT) begin
          if (lane < 2) begin
            bf_ai[lane] = bank_first_a_q[2*lane*COEFF_W+:COEFF_W];
            bf_bi[lane] = bank_first_a_q[(2*lane+1)*COEFF_W+:COEFF_W];
          end else begin
            bf_ai[lane] = bank_first_b_q[2*(lane-2)*COEFF_W+:COEFF_W];
            bf_bi[lane] = bank_first_b_q[(2*(lane-2)+1)*COEFF_W+:COEFF_W];
          end
        end else begin
          bf_ai[lane] = bank_first_a_q[lane*COEFF_W+:COEFF_W];
          bf_bi[lane] = bank_first_b_q[lane*COEFF_W+:COEFF_W];
        end
      end
      bf_zi[lane] = tag[0].pwm ? b_q[lane*COEFF_W+:COEFF_W] : tw[lane];
      // Every ROM entry is in [1, Q-1], so inverse twiddles need no zero guard.
      if (op_r == OP_INTT && !tag[0].pwm) bf_zi[lane] = COEFF_W'(Q) - tw[lane];
    end
  end

  // Direct stage decoder. These bit concatenations are the exact result of
  // the stage/group formulas checked by the Python index model; they remove
  // variable shifts and subtraction from the ROM address timing path.
  always_comb begin
    for (int lane = 0; lane < 4; lane++) begin
      logic [1:0] lane2;
      logic lane_hi;
      lane2   = lane[1:0];
      lane_hi = lane[1];
      if (op_r == OP_INTT) begin
        case (stage)
          3'd0: tw_addr[lane] = {1'b1, ~issue[4:0], ~lane2};
          3'd1: tw_addr[lane] = {2'b01, ~issue[4:0], ~lane_hi};
          3'd2: tw_addr[lane] = {3'b001, ~issue[4:0]};
          3'd3: tw_addr[lane] = {4'b0001, ~issue[4:1]};
          3'd4: tw_addr[lane] = {5'b00001, ~issue[4:2]};
          3'd5: tw_addr[lane] = {6'b000001, ~issue[4:3]};
          3'd6: tw_addr[lane] = {7'b0000001, ~issue[4]};
          default: tw_addr[lane] = 8'd1;
        endcase
      end else begin
        case (stage)
          3'd0: tw_addr[lane] = 8'd1;
          3'd1: tw_addr[lane] = {6'd0, 1'b1, issue[4]};
          3'd2: tw_addr[lane] = {5'd0, 1'b1, issue[4:3]};
          3'd3: tw_addr[lane] = {4'd0, 1'b1, issue[4:2]};
          3'd4: tw_addr[lane] = {3'd0, 1'b1, issue[4:1]};
          3'd5: tw_addr[lane] = {2'd0, 1'b1, issue[4:0]};
          3'd6: tw_addr[lane] = {1'b0, 1'b1, issue[4:0], lane_hi};
          default: tw_addr[lane] = {1'b1, issue[4:0], lane2};
        endcase
      end
    end
  end

  // Isolate the FIFO read/mux path from the GS modular subtractor. The tag
  // pipeline below grows by the same cycle so destination routing stays exact.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      for (int i = 0; i < 4; i++) begin
        bf_ai_q[i]   <= '0;
        bf_bi_q[i]   <= '0;
        bf_zi_q[i]   <= '0;
        bf_mode_q[i] <= BF_CT;
      end
    end else begin
      for (int i = 0; i < 4; i++) begin
        bf_ai_q[i]   <= bf_ai[i];
        bf_bi_q[i]   <= bf_bi[i];
        bf_zi_q[i]   <= bf_zi[i];
        bf_mode_q[i] <= bf_mode[i];
      end
    end
  end
  logic [7:0] stage_twiddle_address;
  logic [3:0][COEFF_W-1:0] stage_twiddles;
  always_comb begin
    if (tw_addr[0][7])
      stage_twiddle_address = (op_r == OP_INTT ? 8'd160 : 8'd96) |
                              {3'b0, tw_addr[0][6:2]};
    else if (tw_addr[0][6])
      stage_twiddle_address = (op_r == OP_INTT ? 8'd128 : 8'd64) |
                              {3'b0, tw_addr[0][5:1]};
    else
      stage_twiddle_address = tw_addr[0];
  end
  twiddle_rom #(.PACKED_STAGES(1)) twiddle_table (
      .clk(clk), .addr_i(stage_twiddle_address), .tw_o(), .stage_tw_o(stage_twiddles)
  );

  genvar lane;
  generate
    for (lane = 0; lane < 4; lane = lane + 1) begin : g_bf
      assign tw[lane] = stage_twiddles[lane];
      butterfly_fused #(.PUBLISHED_ORDER(1)) u_bf (
          .clk(clk),
          .rst(rst),
          .mode_i(bf_mode_q[lane]),
          .a_i(bf_ai_q[lane]),
          .b_i(bf_bi_q[lane]),
          .zeta_i(bf_zi_q[lane]),
          .a_o(bf_ao[lane]),
          .b_o(bf_bo[lane])
      );

    end
  endgenerate

  // Decode each FIFO's A/B choice in parallel with the existing result
  // registers. This is control retiming only: no additional data register,
  // return clock, FIFO storage or change to load/Pre/compute priority.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) return_use_b_q <= '0;
    else begin
      return_use_b_q[0] <= !tag[PIPE-2].pwm && tag[PIPE-2].dest_b == 0;
      return_use_b_q[1] <= !tag[PIPE-2].pwm && tag[PIPE-2].dest_b == 1;
      return_use_b_q[2] <= !tag[PIPE-2].pwm && tag[PIPE-2].dest_b == 2;
    end
  end

  // Published BU outputs are (x,y) in CT and (yi,xi) in GS. Decode return
  // positions ONE clock early into3-bit selects,as in the De_FIFO strategy.
  logic [3:0][2:0] return_select_a, return_select_b, return_next_a, return_next_b;
  logic [7:0][COEFF_W-1:0] return_values;
  function automatic logic [COEFF_W-1:0] return_mux(input logic [2:0] s,
                                                    input logic [7:0][COEFF_W-1:0] v);
    case (s)
      0: return v[0];
      1: return v[1];
      2: return v[2];
      3: return v[3];
      4: return v[4];
      5: return v[5];
      6: return v[6];
      default: return v[7];
    endcase
  endfunction
  always_comb begin
    for (int j = 0; j < 4; j++) begin
      if (tag[PIPE-3].pwm || tag[PIPE-3].p >= 3'd2) begin
        return_next_a[j] = {tag[PIPE-3].inverse, 2'(j)};
        return_next_b[j] = {!tag[PIPE-3].inverse, 2'(j)};
      end else if (tag[PIPE-3].p == 3'd1) begin
        return_next_a[j] = {1'(j >> 1) ^ tag[PIPE-3].inverse, 1'b0, 1'(j)};
        return_next_b[j] = {1'(j >> 1) ^ tag[PIPE-3].inverse, 1'b1, 1'(j)};
      end else begin
        return_next_a[j] = {1'(j) ^ tag[PIPE-3].inverse, 1'b0, 1'(j >> 1)};
        return_next_b[j] = {1'(j) ^ tag[PIPE-3].inverse, 1'b1, 1'(j >> 1)};
      end
      return_values[j]   = tag[PIPE-2].inverse ? half_mod(bf_ao[j]) : bf_ao[j];
      return_values[4+j] = tag[PIPE-2].inverse ? half_mod(bf_bo[j]) : bf_bo[j];
    end
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      return_select_a <= 0;
      return_select_b <= 0;
    end else begin
      return_select_a <= return_next_a;
      return_select_b <= return_next_b;
    end
  end
  // Result reassembly. INTT divides each stage output by two, so eight GS
  // stages incorporate the 1/256 scale without a separate scaling pass.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      result_a <= '0;
      result_b <= '0;
    end else begin
      for (int lane = 0; lane < 4; lane++) begin
        result_a[lane*COEFF_W+:COEFF_W] <= return_mux(return_select_a[lane], return_values);
        if (!tag[PIPE-2].pwm)
          result_b[lane*COEFF_W+:COEFF_W] <= return_mux(return_select_b[lane], return_values);
      end
    end
  end

  // The FIFO controls below allow one read and one write to each store on the
  // same edge. Write destinations travel with the ten-clock return pipeline.
  always_comb begin
    pop1  = 0;
    pop2  = 0;
    pop3  = 0;
    push1 = 0;
    push2 = 0;
    push3 = 0;
    if (run_issue && !bank_first) begin
      pop1 = 1;
      pop2 = !route_middle || route_swap;
      pop3 = route_middle && !route_swap;
    end else if (pwm_issue && !BANK_IO) begin
      pop1 = !tick[5];
      pop2 = tick[5];
    end
    if (pre_pop) pop1 = 1;
    if (!BANK_IO && state == IDLE && rd_en_i && rd_addr_i[1:0] == 2'd3) begin
      if (((op_r == OP_NTT || op_r == OP_PRE_NTT) && !rd_addr_i[2]) ||
          (op_r == OP_INTT && !rd_addr_i[7]) ||
          (op_r == OP_PWM && !rd_addr_i[7]))
        pop1 = 1;
      else pop2 = 1;
    end
    if (load_a && !pre_write) begin
      if (BANK_IO) begin
        push1 = 1;
        push2 = 1;
      end else if (load_dest == 0) begin
        push1 = 1;
      end else begin
        push2 = 1;
      end
    end else if (pre_v1) begin
      // Normal stage-0 destinations: first 16 words F1/F2, then F3/F1.
      if (!pre_upper_q1) begin
        push1 = 1;
        push2 = 1;
      end else begin
        push3 = 1;
        push1 = 1;
      end
    end else if (tag[PIPE-1].valid && !(BANK_IO && bank_final)) begin
      if (tag[PIPE-1].dest_a == 0) begin
        push1 = 1;
      end else if (tag[PIPE-1].dest_a == 1) begin
        push2 = 1;
      end else begin
        push3 = 1;
      end
      if (!tag[PIPE-1].pwm) begin
        if (tag[PIPE-1].dest_b == 0) begin
          push1 = 1;
        end else if (tag[PIPE-1].dest_b == 1) begin
          push2 = 1;
        end else begin
          push3 = 1;
        end
      end
    end
  end

  // Select data independently of load_a's state/wr_en/address decode.
  // Load, Pre-return and compute-return writes are mutually exclusive.
  // Only the existing push controls above enable a memory write; inactive
  // data ports need no zeroing. The independent UVM routing model checks
  // every actual write value/destination and physical FIFO update.
  always_comb begin
    push_word1 = pre_v1 ? (pre_upper_q1 ? pre_diff_q : pre_sum_q) : completed_word;
    push_word2 = pre_v1 ? pre_diff_q : completed_word;
    push_word3 = pre_sum_q;
    if (BANK_IO && load_a && !pre_write) begin
      push_word1 = bank_load_a_i;
      push_word2 = bank_load_b_i;
    end
    if (tag[PIPE-1].valid) begin
      push_word1 = return_use_b_q[0] ? result_b : result_a;
      push_word2 = return_use_b_q[1] ? result_b : result_a;
      push_word3 = return_use_b_q[2] ? result_b : result_a;
    end
  end

  always_ff @(posedge clk) begin
    if (push1) fifo1[tail1] <= push_word1;
    if (push2) fifo2[tail2] <= push_word2;
    if (push3) fifo3[tail3] <= push_word3;
    // Decode RAM enables directly from issue/route controls. Output reads
    // still occur on every requested beat; heads advance only on pop above.
    if ((run_issue && !bank_first) || (pwm_issue && !BANK_IO && !tick[5]) || pre_pop || (!BANK_IO && rd_en_i && state == IDLE))
      fifo_q1 <= fifo1[head1];
    if ((run_issue && !bank_first && (!route_middle || route_swap)) ||
        (pwm_issue && !BANK_IO && tick[5]) || (!BANK_IO && rd_en_i && state == IDLE))
      fifo_q2 <= fifo2[head2];
    if (run_issue && !bank_first && route_middle && !route_swap) fifo_q3 <= fifo3[head3];
    if (bank_first) begin
      bank_first_a_q <= bank_load_a_i;
      bank_first_b_q <= bank_load_b_i;
    end
    if (pwm_issue) begin
      if (BANK_IO) begin
        b_q <= bank_pwm_b_i;
        bank_pwm_a_q <= bank_pwm_a_i;
        bank_pwm_c_q <= bank_pwm_c_i;
        bank_pwm_add_q <= bank_pwm_row_i ? bank_pwm_accumulate_i : bank_accumulate_r;
      end else b_q <= b_words[tick[5:0]];
    end
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      head1  <= 0;
      tail1  <= 0;
      head2  <= 0;
      tail2  <= 0;
      head3  <= 0;
      tail3  <= 0;
      count1 <= 0;
      count2 <= 0;
      count3 <= 0;
      for (int i = 0; i < PIPE; i++) tag[i] <= '0;
    end else begin
      if (pop1) head1 <= head1 + 1'b1;
      if (pop2) head2 <= head2 + 1'b1;
      if (pop3) head3 <= head3 + 1'b1;
      if (push1) tail1 <= tail1 + 1'b1;
      if (push2) tail2 <= tail2 + 1'b1;
      if (push3) tail3 <= tail3 + 1'b1;
      count1 <= count1 + 6'(push1) - 6'(pop1);
      count2 <= count2 + 6'(push2) - 6'(pop2);
      count3 <= count3 + 5'(push3) - 5'(pop3);
      tag[0].valid <= run_issue || pwm_issue;
      tag[0].pwm <= pwm_issue;
      tag[0].inverse <= op_r == OP_INTT;
      tag[0].p <= p;
      tag[0].dest_a <= dest_a;
      tag[0].dest_b <= dest_b;
      tag[0].word_index <= pwm_issue ? tick[5:0] : {1'b0, issue};
      tag[0].bank_first <= bank_first;
      for (int i = 1; i < PIPE; i++) tag[i] <= tag[i-1];
    end
  end

  // Share the synchronous FIFO read ports with the output stream. The read
  // selector is registered on the same edge as fifo_q1/fifo_q2, so the
  // wrapper still observes a one-cycle read without an asynchronous RAM tap.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      read_sel_q  <= 0;
      read_lane_q <= 0;
    end else if (state == IDLE && rd_en_i) begin
      read_sel_q  <= (op_r == OP_NTT || op_r == OP_PRE_NTT) ? rd_addr_i[2] : rd_addr_i[7];
      read_lane_q <= rd_addr_i[1:0];
    end
  end
  always_comb begin
    read_word = read_sel_q ? fifo_q2 : fifo_q1;
    rd_data_o = read_word[read_lane_q*COEFF_W+:COEFF_W];
  end

  assign busy_o = state != IDLE;
  assign done_o = state == DONE;
  assign bank_final=tag[PIPE-1].pwm ||
    (tag[PIPE-1].inverse?tag[PIPE-1].p==7:tag[PIPE-1].p==0);
  assign bank_pwm_ready_o = !rst && BANK_IO && pwm_issue;
  assign bank_pwm_index_o = tick[5:0];
  assign bank_load_ready_o = !rst && bank_first;
  assign bank_load_index_o = issue;
  assign bank_result_valid_o = !rst && BANK_IO && tag[PIPE-1].valid && bank_final;
  assign bank_result_two_o = !tag[PIPE-1].pwm;
  assign bank_result_a_o = result_a;
  assign bank_result_b_o = result_b;
  assign bank_result_a_index_o=tag[PIPE-1].pwm?tag[PIPE-1].word_index:
    (tag[PIPE-1].inverse?{1'b0,tag[PIPE-1].word_index[4:0]}:{tag[PIPE-1].word_index[4:0],1'b0});
  assign bank_result_b_index_o=tag[PIPE-1].inverse?{1'b1,tag[PIPE-1].word_index[4:0]}:
    {tag[PIPE-1].word_index[4:0],1'b1};

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE;
      op_r <= OP_NTT;
      tick <= 0;
      drain <= 0;
      bank_accumulate_r <= 0;
    end else begin
      case (state)
        IDLE:
        if (start_i) begin
          op_r <= op_i;
          bank_accumulate_r <= BANK_IO && op_i == OP_PWM && bank_pwm_accumulate_i;
          tick <= (op_i == OP_PRE_NTT) ? 8'd32 : 8'd0;
          drain <= 0;
          state <= (op_i == OP_PRE_NTT && !BANK_IO) ? PRE_DRAIN : RUN;
        end
        PRE_DRAIN: state <= RUN;
        RUN:
        if (op_r != OP_PWM && hold_final_stage) begin
          // Do not consume final-stage operands before the output ports exist.
        end else if (bank_pwm_row_i && op_r == OP_PWM && !pwm_issue) begin
          // The next term waits for matrix and accumulator reads.
        end else if (bank_pwm_row_i && op_r == OP_PWM && tick == 8'd63 &&
                     bank_pwm_continue_i) begin
          tick <= 0;
        end else if ((op_r == OP_PWM && tick == 8'd63) || (op_r != OP_PWM && tick == 8'd255)) begin
          tick  <= tick + 1'b1;
          drain <= 0;
          state <= DRAIN;
        end else tick <= tick + 1'b1;
        DRAIN:
        if (drain == PIPE - 1) state <= DONE;
        else drain <= drain + 1'b1;
        DONE: state <= IDLE;
        default: state <= IDLE;
      endcase
    end
  end
`ifndef SYNTHESIS
  always @(posedge clk)
    if (!rst) begin
      if (BANK_IO && pwm_issue && !bank_pwm_valid_i) $fatal(1, "Direct PWM bank stream underrun");
      if (bank_first && (!bank_load_valid_i || bank_load_index_i != issue))
        $fatal(1, "Transform bank stream underrun/order error");
      if (bank_first && op_r == OP_PRE_NTT)
        for (int lane = 0; lane < 16; lane++) begin
          if((bank_load_a_i[4*lane+:4]>4 && bank_load_a_i[4*lane+:4]<12) ||
         (bank_load_b_i[4*lane+:4]>4 && bank_load_b_i[4*lane+:4]<12))
            $fatal(1, "Regrouped Pre-NTT input outside [-4,4]");
        end
      if (state == IDLE && wr_en_i && !wr_b_sel_i && op_i == OP_PRE_NTT &&
        !(wr_data_i <= 4 || wr_data_i >= Q-4))
        $fatal(1, "Pre-NTT requires every coefficient in [-4,4]");
      if ((load_a && !pre_write && (pre_v1 || tag[PIPE-1].valid)) || (pre_v1 && tag[PIPE-1].valid))
        $fatal(1, "Overlapping FIFO load/Pre/compute write sources");
      if (pop1 && count1 == 0) $fatal(1, "FIFO1 underflow");
      if (pop2 && count2 == 0) $fatal(1, "FIFO2 underflow");
      if (pop3 && count3 == 0) $fatal(1, "FIFO3 underflow");
      if (push1 && !pop1 && count1 == 32) $fatal(1, "FIFO1 overflow");
      if (push2 && !pop2 && count2 == 32) $fatal(1, "FIFO2 overflow");
      if (push3 && !pop3 && count3 == 16) $fatal(1, "FIFO3 overflow");
    end
`endif
endmodule
