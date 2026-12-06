// Shared Figure1 x4 Process datapath. Constant arithmetic uses shifts/adds,
// not inferred DSP multiplication. Four elastic stages,one92-bit word/clock.
// ADD/SUB share a stage0 raw operation and stage1 correction.
// Carry/borrow uses the existing high field;output high is cleared.
// Intermediate Decompose/UseHint values reuse the payload fields by stage;
// no parallel coefficient/coarse/residual register arrays are needed.
// The operation controller owns polynomial order,vector bounds and key IDs.
`default_nettype none
module poly_process #(
    parameter bit SINGLE_COMMAND = 0
) (
    input wire logic clk,
    rst,
    input_valid_i,
    output logic input_ready_o,
    input var dilithium_pkg::process_op_e input_op_i,
    input wire logic [1:0] input_param_i,
    input_kind_i,
    input wire logic [7:0] input_tag_i,
    input wire logic [3:0][22:0] input_a_i,
    input_b_i,
    input tri0 [24:0] input_hint_high_i,
    output logic output_valid_o,
    input wire logic output_ready_i,
    output dilithium_pkg::process_op_e output_op_o,
    output logic [7:0] output_tag_o,
    output logic output_error_o,
    output logic [3:0][22:0] output_data_o,
    output logic [3:0][9:0] output_high_o,
    output logic [3:0] output_reject_o,
    output_hint_o,
    output logic [2:0] output_weight_o
);
  import dilithium_pkg::*;
  typedef struct packed {
    process_op_e op;
    logic [7:0] tag;
    logic error;
    logic [3:0][22:0] data;
    logic [3:0][9:0] high;
    logic [3:0] reject, hint;
    logic [2:0] weight;
  } result_t;
  result_t value_r[4], computed, final_value, stage1_value, stage2_value;
  logic [3:0] valid_r;
  logic advance, hint_error;
  logic input_accept, late_norm, norm_conflict;
  logic [3:0] norm_reject, hints;
  logic [3:0] invalid_a, invalid_b, invalid_hint_high, invalid_hint_bit;
  logic operation_error;
  logic [2:0] hint_count;
  logic [3:0][5:0] hint_high;
  logic [3:0][9:0] rounded_high;
  logic signed [13:0] rounded_low[4];
  logic [3:0][12:0] rounded_packed;
  function automatic logic [5:0] quotient(input logic [15:0] c, input logic [1:0] level);
    logic [29:0] a, b, d, product;
    logic [26:0] other;
    a = (30'(c) << 13) + (30'(c) << 11);
    b = (30'(c) << 10) + (30'(c) << 3);
    d = (30'(c) << 1) + 30'(c);
    product = (a + b) + (d + 30'd8388608);  // c*11275+2^23,less than2^30
    other = (27'(c) << 10) + 27'(c) + 27'd2097152;
    if (level == 0) return product[29:24] > 43 ? 6'd0 : product[29:24];
    return {2'b0, other[25:22]};  // floor(.../2^22) mod16
  endfunction
  function automatic logic signed [24:0] residual(input logic [22:0] a, input logic [5:0] h,
                                                  input logic [1:0] level);
    logic [12:0] times93;
    logic [23:0] multiple;
    // alpha2=93*2^11;alpha3/5=2^19-2^9. No variable multipliers.
    times93  = ((13'(h) << 6) + (13'(h) << 5)) - ((13'(h) << 1) + 13'(h));
    multiple = level == 0 ? {times93, 11'b0} : ((24'(h) << 19) - (24'(h) << 9));
    return $signed({2'b0, a}) - $signed({1'b0, multiple});
  endfunction
  genvar lane;
  generate
    for (lane = 0; lane < 4; lane = lane + 1) begin : rounding

      power2round p2r (
          .coefficient_i(value_r[1].data[lane]),
          .high_o(rounded_high[lane]),  .low_o(rounded_low[lane]),
          .packed_t0_o(rounded_packed[lane])
      );

      assign hint_high[lane] = value_r[1].high[lane][6:1];
      assign invalid_a[lane] = input_a_i[lane] >= Q;
      assign invalid_b[lane] = input_b_i[lane] >= Q;
      assign invalid_hint_high[lane] = |input_b_i[lane][22:6];
      assign invalid_hint_bit[lane] = |input_b_i[lane][22:1];
    end
  endgenerate

  // The DMA holds one command until all its words retire. The standalone
  // interface can mix commands, so arbitrate when both stages need the checker.
  assign late_norm = SINGLE_COMMAND ? input_op_i == PROC_SUB_CNB :
      valid_r[1] && value_r[1].op == PROC_SUB_CNB;
  assign norm_conflict = !SINGLE_COMMAND && late_norm &&
      (input_op_i == PROC_CNB || input_op_i == PROC_ADD_CNB || input_op_i == PROC_ADD_CNB_MHINT);
  // The Process input checks already flag noncanonical operands. A valid
  // modular subtraction produces a canonical result, so this instance only
  // needs the norm comparison. The error flag follows the word separately.
  cnb #(.CANONICAL_INPUT(1)) norm (
      .param_i (SINGLE_COMMAND || !late_norm ? input_param_i : value_r[1].weight[1:0]),
      .kind_i  (late_norm ? 2'd1 : input_kind_i),
      .data_i  (late_norm ? value_r[1].data : input_a_i),
      .reject_o(norm_reject),
      .error_o ()
  );

  mhint make (
      .param_i(value_r[1].weight[1:0]),
      .low_i  (value_r[1].data),  .high_i (hint_high),
      .hint_o (hints),
      .count_o(hint_count),
      .error_o(hint_error)
  );

  assign advance = !valid_r[3] || output_ready_i;
  assign input_ready_o = !rst && advance && !norm_conflict;
  assign input_accept = input_valid_i && input_ready_o;
  assign output_valid_o = !rst && valid_r[3];
  assign output_op_o = value_r[3].op;
  assign output_tag_o = value_r[3].tag;
  assign output_error_o = value_r[3].error;
  assign output_data_o = value_r[3].data;
  assign output_high_o = value_r[3].high;
  assign output_reject_o = value_r[3].reject;
  assign output_hint_o = value_r[3].hint;
  assign output_weight_o = value_r[3].weight;

  always_comb begin
    computed = '0;
    computed.op = input_op_i;
    computed.tag = input_tag_i;
    // Check each error class in parallel. Operation decode qualifies a
    // reduced flag, without feeding an error accumulator through the lanes.
    case (input_op_i)
      PROC_ADD, PROC_SUB, PROC_ADD_P2R, PROC_SUB_CNB: operation_error = |invalid_b;
      PROC_ADD_CNB: operation_error = (|invalid_b) || input_kind_i == 3;
      PROC_ADD_CNB_MHINT: operation_error = (|invalid_b) || input_hint_high_i[24] || input_kind_i == 3;
      PROC_CNB: operation_error = input_kind_i == 3;
      PROC_MHINT: operation_error = |invalid_hint_high;
      PROC_USEHINT: operation_error = |invalid_hint_bit;
      default: operation_error = 0;
    endcase
    computed.error = (input_param_i == 3) || (|invalid_a) || operation_error;
    if (input_op_i == PROC_ADD_CNB || input_op_i == PROC_ADD_CNB_MHINT) computed.reject = norm_reject;
    if (input_op_i == PROC_MHINT || input_op_i == PROC_ADD_CNB_MHINT)
      computed.weight = {1'b0, input_param_i};
    for (int i = 0; i < 4; i++) begin
      logic [23:0] sum, biased;
      logic subtract;
      subtract = input_op_i == PROC_SUB || input_op_i == PROC_SUB_CNB;
      biased = {1'b0, input_a_i[i]} + 24'd127;
      sum = {1'b0, input_a_i[i]} + ({1'b0, input_b_i[i]} ^ {24{subtract}}) + 24'(subtract);
      case (input_op_i)
        PROC_ADD, PROC_SUB, PROC_ADD_P2R, PROC_ADD_CNB, PROC_SUB_CNB, PROC_ADD_CNB_MHINT: begin
          computed.data[i] = sum[22:0];
          computed.high[i][0] = sum[23];
          if (input_op_i == PROC_ADD_CNB_MHINT)
            computed.high[i][6:1] = input_hint_high_i[6*i+:6];
          if (!SINGLE_COMMAND && input_op_i == PROC_SUB_CNB)
            computed.weight = {1'b0, input_param_i};
        end
        PROC_P2R: computed.data[i] = input_a_i[i];
        PROC_CNB:  computed.reject = norm_reject;
        PROC_MHINT: begin
          computed.data[i] = input_a_i[i];
          computed.high[i][6:1] = input_b_i[i][5:0];
        end
        PROC_DECOMPOSE, PROC_USEHINT: begin
          computed.data[i] = {biased[22:7], input_a_i[i][6:0]};
          computed.weight  = {1'b0, input_param_i};
          if (input_op_i == PROC_USEHINT) begin
            computed.hint[i] = input_b_i[i] == 1;
          end
        end
        PROC_PACK: computed.data[i] = input_a_i[i];
        default: begin
        end
      endcase
    end
    stage1_value = value_r[0];
    if (value_r[0].op == PROC_ADD || value_r[0].op == PROC_SUB ||
        value_r[0].op == PROC_ADD_P2R || value_r[0].op == PROC_ADD_CNB ||
        value_r[0].op == PROC_SUB_CNB || value_r[0].op == PROC_ADD_CNB_MHINT) begin
      if (value_r[0].op != PROC_ADD_CNB_MHINT) stage1_value.high = 0;
      for (int i = 0; i < 4; i++) begin
        logic correct, subtract;
        logic [22:0] correction;
        subtract = value_r[0].op == PROC_SUB || value_r[0].op == PROC_SUB_CNB;
        correct=subtract?value_r[0].high[i][0]:
          (value_r[0].high[i][0] || value_r[0].data[i]>=Q);
        correction = subtract ? Q : 23'd8191;
        stage1_value.data[i] = correct ? value_r[0].data[i] + correction : value_r[0].data[i];
      end
    end
    if (value_r[0].op == PROC_DECOMPOSE || value_r[0].op == PROC_USEHINT) begin
      for (int i = 0; i < 4; i++) begin
        logic [15:0] upper;
        upper = value_r[0].data[i][22:7] - 16'(value_r[0].data[i][6:0] != 0);
        stage1_value.data[i] = {upper, value_r[0].data[i][6:0]};
        stage1_value.high[i] = {4'd0, quotient(value_r[0].data[i][22:7], value_r[0].weight[1:0])};
      end
    end
    stage2_value = value_r[1];
    if (value_r[1].op == PROC_SUB_CNB) begin
      stage2_value.reject = norm_reject;
      stage2_value.weight = 0;
    end
    if (value_r[1].op == PROC_MHINT || value_r[1].op == PROC_ADD_CNB_MHINT) begin
      stage2_value.error = value_r[1].error || hint_error;
      stage2_value.hint = hints;
      stage2_value.weight = hint_count;
      stage2_value.high = 0;
      for (int i = 0; i < 4; i++) stage2_value.data[i] = 23'(hints[i]);
    end
    if (value_r[1].op == PROC_P2R || value_r[1].op == PROC_ADD_P2R) begin
      for (int i = 0; i < 4; i++) begin
        stage2_value.high[i] = rounded_high[i];
        stage2_value.data[i] = value_r[1].data[i][12:0] > 13'd4096 ?
          {9'h1ff, ({1'b0, value_r[1].data[i][12:0]} + 14'd1)} :
          {10'd0, value_r[1].data[i][12:0]};
      end
    end
    if (value_r[1].op == PROC_DECOMPOSE || value_r[1].op == PROC_USEHINT) begin
      for (int i = 0; i < 4; i++) begin
        logic signed [24:0] raw;
        raw = residual(value_r[1].data[i], value_r[1].high[i][5:0], value_r[1].weight[1:0]);
        stage2_value.data[i] = raw[22:0];
        stage2_value.high[i][9:8] = raw[24:23];
      end
    end
    final_value = value_r[2];
    if (value_r[2].op == PROC_DECOMPOSE || value_r[2].op == PROC_USEHINT) begin
      final_value.hint   = 0;
      final_value.weight = 0;
      for (int i = 0; i < 4; i++) begin
        logic signed [24:0] low, raw;
        logic [5:0] corrected;
        raw = $signed({value_r[2].high[i][9:8], value_r[2].data[i]});
        low = raw > 25'sd4190208 ? raw - 25'sd8380417 : raw;
        corrected = value_r[2].high[i][5:0];
        if (value_r[2].op == PROC_USEHINT && value_r[2].hint[i]) begin
          if (value_r[2].weight[1:0] == 0)
            corrected=low>0?(value_r[2].high[i][5:0]==43?6'd0:value_r[2].high[i][5:0]+6'd1):
            (value_r[2].high[i][5:0]==0?6'd43:value_r[2].high[i][5:0]-6'd1);
          else
            corrected=low>0?{2'b0,4'(value_r[2].high[i][5:0]+6'd1)}:{2'b0,4'(value_r[2].high[i][5:0]-6'd1)};
        end
        final_value.high[i] = {4'b0, corrected};
        final_value.data[i]=value_r[2].op==PROC_USEHINT?23'(corrected):
          (low<0?23'(low+25'sd8380417):23'(low));
      end
    end
    if (final_value.error) begin
      final_value.data   = 0;
      final_value.high   = 0;
      final_value.reject = 0;
      final_value.hint   = 0;
      final_value.weight = 0;
    end
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) valid_r <= 0;
    else if (advance) valid_r <= {valid_r[2:0], input_accept};
  end
  // Invalid payload registers need no reset or zeroing. Valid bits and the
  // shared enable preserve all offered data while the downstream is stalled.
  always_ff @(posedge clk)
    if (!rst && advance) begin
      if (input_accept) value_r[0] <= computed;
      if (valid_r[0]) value_r[1] <= stage1_value;
      if (valid_r[1]) value_r[2] <= stage2_value;
      if (valid_r[2]) value_r[3] <= final_value;
    end

endmodule
`default_nettype wire

// FIPS204 D=13 decomposition; canonical input 0..q-1.
// Pure combinational arithmetic. The shared poly_process stage owns valid/tags.
`default_nettype none
module power2round (
    input wire logic [22:0] coefficient_i,
    output logic [9:0] high_o,
    output logic signed [13:0] low_o,
    output logic [12:0] packed_t0_o
);
  logic signed [14:0] low_wide;

  assign high_o = coefficient_i[22:13] + 10'(coefficient_i[12:0] > 13'd4096);
  assign low_wide = $signed(
      {2'b00, coefficient_i[12:0]}
  ) - (coefficient_i[12:0] > 13'd4096 ? 15'sd8192 : 15'sd0);
  assign low_o = 14'(low_wide);
  assign packed_t0_o = 13'(15'sd4096 - low_wide);
endmodule
`default_nettype wire

// Four centered infinity-norm checks. Equality with the bound rejects.
// kind0:z,kind1:LowBits(w-cs2),kind2:ct0. Caller reduces across vectors.
`default_nettype none
module cnb #(
    parameter bit CANONICAL_INPUT = 0
) (
    input wire logic [1:0] param_i,
    kind_i,
    input wire logic [3:0][22:0] data_i,
    output logic [3:0] reject_o,
    output logic error_o
);
  logic [22:0] lower_bound, upper_bound;
  logic [3:0] bad;
  always_comb begin
    // |centered(a)|>=B iff B<=a<=q-B for canonical coefficients.
    // Select the two constant thresholds once;no q-a or gamma-beta carry
    // chains sit between each RAM word and its four norm comparisons.
    case (kind_i)
      0:
      case (param_i)
        0: begin
          lower_bound = 23'd130994;
          upper_bound = 23'd8249423;
        end
        1: begin
          lower_bound = 23'd524092;
          upper_bound = 23'd7856325;
        end
        default: begin
          lower_bound = 23'd524168;
          upper_bound = 23'd7856249;
        end
      endcase
      1:
      case (param_i)
        0: begin
          lower_bound = 23'd95154;
          upper_bound = 23'd8285263;
        end
        1: begin
          lower_bound = 23'd261692;
          upper_bound = 23'd8118725;
        end
        default: begin
          lower_bound = 23'd261768;
          upper_bound = 23'd8118649;
        end
      endcase
      default: begin
        lower_bound = param_i == 0 ? 23'd95232 : 23'd261888;
        upper_bound = param_i == 0 ? 23'd8285185 : 23'd8118529;
      end
    endcase
  end
  genvar i;
  generate
    for (i = 0; i < 4; i = i + 1) begin : lanes
      // Keep the old unsigned-wrap result on invalid a>q as well. At a==q,
      // the old magnitude is zero (not rejected),but error_o remains asserted.
      assign reject_o[i]=(!CANONICAL_INPUT && data_i[i]>23'd8380417) ||
      (data_i[i]>=lower_bound && data_i[i]<=upper_bound);
      assign bad[i] = data_i[i] >= 23'd8380417;
    end
  endgenerate
  assign error_o = param_i == 3 || kind_i == 3 || |bad;
endmodule
`default_nettype wire

// Optimized signing convention:corrected low residue and retained w1 high.
// This is not the generic MakeHint(z,r) input interface.
`default_nettype none
module mhint (
    input wire logic [1:0] param_i,
    input wire logic [3:0][22:0] low_i,
    input wire logic [3:0][5:0] high_i,
    output logic [3:0] hint_o,
    output logic [2:0] count_o,
    output logic error_o
);
  // Centered comparisons become one canonical interval. For q=8380417:
  // hint = gamma2 < a < q-gamma2,or a==q-gamma2 with nonzero high.
  // This also preserves the old hint bits on all23-bit invalid encodings;
  // range errors are still reported independently below.
  logic [22:0] lower_bound, upper_bound;
  logic [3:0] bad;

  assign lower_bound = param_i == 0 ? 23'd95232 : 23'd261888;
  assign upper_bound = param_i == 0 ? 23'd8285185 : 23'd8118529;
  genvar i;
  generate
    for (i = 0; i < 4; i = i + 1) begin : lanes
      assign hint_o[i]=(low_i[i]>lower_bound && low_i[i]<upper_bound) ||
      (low_i[i]==upper_bound && high_i[i]!=0);
      assign bad[i] = low_i[i] >= 23'd8380417 || high_i[i] > (param_i == 0 ? 6'd43 : 6'd15);
    end
  endgenerate
  assign count_o = 3'(hint_o[0]) + 3'(hint_o[1]) + 3'(hint_o[2]) + 3'(hint_o[3]);
  assign error_o = param_i == 3 || |bad;
endmodule
`default_nettype wire
