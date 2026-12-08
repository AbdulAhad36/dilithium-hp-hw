// Pure final-FIPS Verify,with fixed bank lifetimes and one shared engine set.
// Frames:PK,SIG,ctx||M. Encoding/norm failure and digest mismatch are invalid
// signatures(code0/accept0);transport failure remains an explicit service error.
`default_nettype none
module verify #(
    parameter bit LOCAL_CONTROL = 0
) (
    input wire logic clk,
    rst,
    start_valid_i,
    output logic start_ready_o,
    busy_o,
    fault_o,
    input wire logic [1:0] start_param_i,
    input wire logic [15:0] start_id_i,
    start_message_len_i,
    start_signature_len_i,
    input wire logic [8:0] start_context_len_i,
    input tri0 start_internal_message_i,
    input wire logic input_valid_i,
    output logic input_ready_o,
    input wire logic [63:0] input_data_i,
    input wire logic [3:0] input_bytes_i,
    input wire logic [15:0] input_index_i,
    input wire logic input_last_i,
    output logic done_valid_o,
    input wire logic done_ready_i,
    output logic [15:0] done_id_o,
    output logic [2:0] done_code_o,
    done_stage_o,
    done_detail_o,
    output logic done_accept_o,
    output dilithium_pkg::request_t service_o,
    input var dilithium_pkg::response_t service_i
);
  import dilithium_pkg::*;
  typedef enum logic [5:0] {
    IDLE,
    INPUT_CMD,
    INPUT_WAIT,
    INPUT_RETIRE,
    CHAL_CMD,
    CHAL_FEED,
    MU_CMD,
    MU_RUN,
    CHAL_WAIT,
    CHAL_NTT_CMD,
    CHAL_NTT_RUN,
    PREP_CMD,
    PREP_RUN,
    TERM_READY,
    TERM_CMD,
    TERM_RUN,
    CT1_CMD,
    CT1_RUN,
    INV_CMD,
    INV_RUN,
    PACK_CMD,
    PACK_RUN,
    MATRIX_DRAIN,
    W1_READ_CMD,
    CHASH_CMD,
    CHASH_RUN,
    CHASH_DRAIN,
    DRAIN,
    REPORT,
    HALT
  } state_e;
  typedef enum logic [1:0] {
    P_IDLE,
    P_CMD,
    P_FEED,
    P_WAIT
  } producer_e;
  typedef struct packed {logic [3:0] row, column, slot;} descriptor_t;
  state_e state;
  producer_e producer;
  descriptor_t descriptor_r[2], current;
  logic [1:0] level_r, batch_size_r, batch_done_r;
  logic selected_r, accept_r, input_bad_r;
  logic [15:0] id_r, message_r, signature_len_r;
  logic [8:0] context_r;
  logic internal_message_r;
  logic [17:0] message_total;
  logic [3:0]
      k_r,
      l_r,
      row_r,
      a_row_r,
      a_column_r,
      a_write_r,
      a_read_r,
      sample_word_r,
      challenge_word_r;
  logic [15:0] a_reserved_r, a_ready_r;
  logic [511:0] mu_r, digest_r;
  logic [255:0] rho;
  logic [511:0] tr, ctilde;
  logic input_tr_write;
  logic [1:0] input_tr_index;
  logic [127:0] input_tr_data;

  assign tr = mu_r;  // tr->mu->computed challenge,one fixed512-bit bank.
  logic input_command_ready, input_done, input_fault, input_payload_ready;
  logic [2:0] input_code;
  logic [15:0] input_done_id;
  request_t input_request;
  logic input_owner_r, select_input_request, bad_command;
  logic t1_overlap, t1_launch, z_launch;
  logic early_ntt_pending_r, early_ntt_t1_r;
  logic [3:0] t1_slot_r, t1_last_slot_r, z_done_r;
  logic t1_complete_r, z_complete_r, last_t1, last_z;
  logic prepare_t1, forward_t1, forward_command;
  ntt_request_t ntt_request;
  logic
      formatter_ready,
      formatter_done,
      formatter_payload_ready,
      format_request,
      format_sampling,
      format_mode,
      format_input_valid;
  logic [2:0] formatter_code;
  logic [15:0] formatter_done_id, format_id, format_length, format_output_length;
  logic [1:0] format_op, format_param;
  logic [63:0] format_input_data;
  logic [3:0] format_input_bytes;
  logic [15:0] format_input_index;
  logic format_input_last;
  logic [2:0] raw_count_r, raw_expected;
  logic raw_core_r, format_finished_r, raw_finished_r, bank_finished_r;
  logic [2:0] format_code_r;
  logic [7:0] memory_word_r, w1_words;
  logic [15:0] ctilde_bytes;
  logic [ 3:0] ctilde_words;
  logic raw_phase, ntt_wait, process_wait, producer_enabled, digest_equal;
  logic take_raw_word, clear_hash_words, first_digest_word;
  logic [127:0] hash_write_data, hash_first_data, hash_upper_data;
  logic [9:0] packed_row_offset;

  assign packed_row_offset = {2'b0, row_r, 4'b0} + (level_r == 0 ? {3'b0, row_r, 3'b0} : 10'd0);

  function automatic logic [3:0] next_ring(input logic [3:0] position, input logic [1:0] level);
    return position == (level == 2 ? 4'd15 : 4'd8) ? 4'd0 : position + 1'b1;
  endfunction
  function automatic logic [15:0] sample_id(input descriptor_t d, input logic [15:0] id);
    return id + 16'd1024 + {8'd0, d.row, d.column};
  endfunction
  logic [1:0][15:0] expected_sample_id_r;
  logic [1:0] expected_sample_valid_r, sample_match, sample_event_mask_r;
  logic sample_take, sample_event_r, sample_bad;
  logic challenge_take, challenge_pending_r, challenge_done_r, challenge_bad;
  logic [15:0] expected_challenge_id_r;

  assign sample_take=producer!=P_IDLE && service_i.sample.done_valid && service_o.sample.done_ready;
  assign challenge_take = challenge_pending_r && service_i.sample.done_valid && service_o.sample.done_ready;
  assign challenge_bad=service_i.sample.done_code!=0 || service_i.sample.done_id!=expected_challenge_id_r;
  assign sample_bad=service_i.sample.done_code!=0 || sample_match==0 || sample_match==3 ||
    |(sample_match & batch_done_r) || (sample_event_r && |(sample_match & sample_event_mask_r));
  genvar completion_slot;
  generate
    for (
        completion_slot = 0; completion_slot < 2; completion_slot = completion_slot + 1
    ) begin : g_completion_match
      assign sample_match[completion_slot]=expected_sample_valid_r[completion_slot] &&
      completion_slot<int'(batch_size_r) && service_i.sample.done_id==expected_sample_id_r[completion_slot];
    end
  endgenerate
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      expected_sample_id_r <= 0;
      expected_sample_valid_r <= 0;
      sample_event_r <= 0;
      sample_event_mask_r <= 0;
      challenge_pending_r <= 0;
      challenge_done_r <= 0;
      expected_challenge_id_r <= 0;
    end else begin
      sample_event_r <= LOCAL_CONTROL && sample_take && !sample_bad;
      if (sample_take) sample_event_mask_r <= sample_match;
      if (challenge_take) begin
        challenge_pending_r <= 0;
        challenge_done_r <= !challenge_bad;
      end
      if (producer == P_IDLE) expected_sample_valid_r <= 0;
      if (producer == P_CMD && service_i.sample.ready) begin
        expected_sample_id_r[selected_r] <= service_o.sample.id;
        expected_sample_valid_r[selected_r] <= 1;
      end
      if (state == CHAL_CMD && service_i.sample.ready) begin
        expected_challenge_id_r <= service_o.sample.id;
        challenge_pending_r <= 1;
        challenge_done_r <= 0;
      end
    end
  end
  assign current = descriptor_r[selected_r];
  assign message_total=(start_internal_message_i?18'd64:18'd66+18'(start_context_len_i))+18'(start_message_len_i);
  assign ctilde_bytes = level_r == 0 ? 32 : level_r == 1 ? 48 : 64;
  assign ctilde_words = level_r == 0 ? 4 : level_r == 1 ? 6 : 8;
  assign w1_words = level_r == 2 ? 128 : 96;
  assign format_op = state == MU_CMD || state == MU_RUN ? 0 : 2;
  assign raw_phase = state == MU_RUN || state == CHASH_RUN || state == CHASH_DRAIN;
  // Start producing matrix terms as soon as the challenge sampler retires.
  assign producer_enabled = (state == MU_RUN && challenge_done_r) ||
                            (state >= CHAL_NTT_CMD && state <= PACK_RUN);
  assign ntt_wait = early_ntt_pending_r || state == CHAL_NTT_RUN || state == PREP_RUN ||
                    state == TERM_RUN || state == CT1_RUN || state == INV_RUN;
  assign t1_launch = state == INPUT_WAIT && t1_overlap && !early_ntt_pending_r && !t1_complete_r;
  assign z_launch = state >= CHAL_CMD && state <= CHAL_WAIT && !early_ntt_pending_r && !z_complete_r;
  assign prepare_t1 = z_complete_r;
  assign last_t1 = t1_slot_r == t1_last_slot_r;
  assign last_z = z_done_r + 4'd1 == l_r;
  assign forward_t1 = t1_launch || (state == PREP_CMD && prepare_t1);
  assign forward_command = t1_launch || z_launch || state == PREP_CMD;
  assign process_wait = state == PACK_RUN;
  // Phase overlay: Mu is read only through the CHASH prefix; afterwards this
  // same512-bit bank holds the computed challenge. The debug alias is valid
  // as a digest after hashing,not a second independently retained value.
  assign digest_r = mu_r;
  assign digest_equal=level_r==0?digest_r[255:0]==ctilde[255:0]:level_r==1?digest_r[383:0]==ctilde[383:0]:digest_r==ctilde;
  assign start_ready_o=!rst && !fault_o && state==IDLE && service_i.idle && input_command_ready && formatter_ready;
  assign busy_o = state != IDLE;
  assign done_valid_o = !rst && !fault_o && state == REPORT;
  assign done_id_o = id_r;
  assign done_accept_o = done_valid_o && done_code_o == 0 && accept_r;
  assign input_ready_o=!rst && !fault_o && (state==INPUT_WAIT?input_payload_ready:state==MU_RUN?formatter_payload_ready:1'b0);

  // Both sources write the same four words at different times. Share their
  // data mux, and use a fixed enable per word to avoid a wide indexed write.
  assign take_raw_word = raw_phase && service_i.raw.output_valid && service_o.raw.output_ready;
  assign clear_hash_words = state == IDLE && (LOCAL_CONTROL || (start_valid_i && start_ready_o));
  assign first_digest_word = take_raw_word && state != MU_RUN && raw_count_r == 0;
  assign hash_write_data = take_raw_word ? service_i.raw.output_data : input_tr_data;
  assign hash_first_data = clear_hash_words ? 128'd0 : hash_write_data;
  assign hash_upper_data = clear_hash_words || first_digest_word ? 128'd0 : hash_write_data;
  genvar word_index;
  generate for (word_index = 0; word_index < 4; word_index++) begin : g_hash_words
    always_ff @(posedge clk or posedge rst) begin
      if (rst) mu_r[128*word_index+:128] <= 0;
      else if (clear_hash_words || first_digest_word ||
               (take_raw_word && raw_count_r == 3'(word_index)) ||
               (input_tr_write && input_tr_index == 2'(word_index)))
        mu_r[128*word_index+:128] <= word_index == 0 ? hash_first_data : hash_upper_data;
    end
  end
  endgenerate

  verify_input #(.EXTERNAL_TR(1)) inputs (
      .clk(clk),
      .rst(rst),
      .command_valid_i(state == INPUT_CMD),  .command_ready_o(input_command_ready),
      .busy_o(),
      .fault_o(input_fault),
      .command_param_i(level_r),
      .command_id_i(id_r),
      .command_signature_len_i(signature_len_r),
      .input_valid_i(state == INPUT_WAIT && input_valid_i),  .input_ready_o(input_payload_ready),
      .input_data_i(input_data_i),
      .input_bytes_i(input_bytes_i),
      .input_index_i(input_index_i),
      .input_last_i(input_last_i),
      .rho_o(rho),
      .tr_o(),
      .ctilde_o(ctilde),
      .tr_write_valid_o(input_tr_write),
      .tr_write_index_o(input_tr_index),
      .tr_write_data_o(input_tr_data),
      .done_valid_o(input_done),  .done_ready_i(state == INPUT_WAIT),
      .done_code_o(input_code),
      .done_id_o(input_done_id),
      .t1_overlap_o(t1_overlap),
      .service_o(input_request),  .service_i(service_i)
  );

  sign_hash_message #(.STABLE_PREFIX_INPUTS(1)) formatter (
      .clk(clk),
      .rst(rst),
      .command_valid_i(state == MU_CMD || state == CHASH_CMD),  .command_ready_o(formatter_ready),
      .busy_o(),
      .command_op_i(format_op),
      .command_param_i(level_r),
      .command_id_i(id_r + 16'd256 + 16'(format_op)),
      .command_message_len_i(message_r),
      .command_nonce_i(16'd0),
      .command_context_len_i(context_r),
      .command_internal_message_i(internal_message_r),
      .command_tr_i(tr),
      .command_mu_i(mu_r),
      .command_mask_seed_i(512'd0),
      .command_key_i(256'd0),
      .command_rnd_i(256'd0),
      .payload_valid_i(state==MU_RUN?input_valid_i:state==CHASH_RUN && service_i.bank.read_valid[0][1]),  .payload_ready_o(formatter_payload_ready),
      .payload_data_i(state == MU_RUN ? input_data_i : service_i.bank.read_data[0][1][63:0]),
      .payload_bytes_i(state == MU_RUN ? input_bytes_i : 4'd8),
      .payload_index_i(state == MU_RUN ? input_index_i : 16'(memory_word_r)),
      .payload_last_i(state == MU_RUN ? input_last_i : memory_word_r + 1'b1 == w1_words),
      .request_valid_o(format_request),  .request_ready_i(service_i.raw.ready),
      .request_sampling_o(format_sampling),
      .request_mode_o(format_mode),
      .request_param_o(format_param),
      .request_id_o(format_id),
      .request_message_len_o(format_length),
      .request_output_len_o(format_output_length),
      .input_valid_o(format_input_valid),  .input_ready_i(service_i.raw.input_ready),
      .input_data_o(format_input_data),
      .input_bytes_o(format_input_bytes),
      .input_index_o(format_input_index),
      .input_last_o(format_input_last),
      .done_valid_o(formatter_done),  .done_ready_i(raw_phase),
      .done_code_o(formatter_code),
      .done_id_o(formatter_done_id)
  );

  always_comb begin
    service_o = '0;
    service_o.raw.valid = format_request;
    service_o.raw.mode = format_mode;
    service_o.raw.id = format_id;
    service_o.raw.message_len = format_length;
    service_o.raw.output_len = format_output_length;
    service_o.raw.input_valid = format_input_valid;
    service_o.raw.input_data = format_input_data;
    service_o.raw.output_ready = raw_phase && raw_count_r < raw_expected;
    service_o.raw.done_ready=raw_phase && raw_count_r==raw_expected && format_finished_r && !raw_finished_r;
    service_o.sample.valid = producer == P_CMD;
    service_o.sample.batch_last = selected_r + 2'd1 == batch_size_r;
    service_o.sample.mode = 0;
    service_o.sample.param = level_r;
    service_o.sample.bank = 3;
    service_o.sample.base = {current.slot, 6'd0};
    service_o.sample.id = sample_id(current, id_r);
    service_o.sample.message_len = 34;
    service_o.sample.input_valid = producer == P_FEED;
    service_o.sample.done_ready = producer != P_IDLE;
    service_o.sample.input_data=sample_word_r==4?{48'd0,4'd0,current.row,4'd0,current.column}:rho[64*sample_word_r+:64];
    if (state == CHAL_CMD || state == CHAL_FEED) begin
      service_o.sample.valid = state == CHAL_CMD;
      service_o.sample.batch_last = 1;
      service_o.sample.mode = 3;
      service_o.sample.bank = 0;
      service_o.sample.base = 960;
      service_o.sample.id = id_r + 16'd512;
      service_o.sample.message_len = ctilde_bytes;
      service_o.sample.input_valid = state == CHAL_FEED;
      service_o.sample.input_data = ctilde[64*challenge_word_r+:64];
    end
    if (challenge_pending_r) service_o.sample.done_ready = 1;
    service_o.poly_process.param = level_r;
    service_o.poly_process.done_ready = process_wait;
    if (state == PACK_CMD) begin
      service_o.poly_process.valid = 1;
      service_o.poly_process.op = PROC_USEHINT;
      service_o.poly_process.a_bank = 0;
      service_o.poly_process.a_base = 960;
      service_o.poly_process.b_enable = 1;
      service_o.poly_process.b_bank = 1;
      service_o.poly_process.b_base = 10'd64 + {row_r, 6'd0};
      service_o.poly_process.pack_enable = 1;
      service_o.poly_process.pack_store = 1;
      service_o.poly_process.h_bank = 1;
      service_o.poly_process.h_base = 10'd576 + packed_row_offset;
    end
    service_o.bank.command_valid[0] = state == W1_READ_CMD;
    service_o.bank.mask[0] = 2;
    service_o.bank.base[0][1] = 576;
    service_o.bank.words[0][1] = 11'(w1_words);
    service_o.bank.read_ready[0][1] = state == CHASH_RUN && formatter_payload_ready;
    service_o.bank.done_ready[0][1] = state == CHASH_RUN || state == CHASH_DRAIN;
    if (select_input_request) service_o = input_request;
    service_o.ntt = ntt_request;
    if (fault_o) service_o = '0;
  end

  always_comb begin
    ntt_request = '0;
    ntt_request.done_ready = ntt_wait;
    ntt_request.row_next_ready = state == TERM_RUN && a_ready_r[a_read_r];
    // Early and remaining transforms use the same counters and command.
    if (forward_command) begin
      ntt_request.valid = 1;
      ntt_request.a_bank = forward_t1 ? 2'd0 : 2'd2;
      ntt_request.a_base = {forward_t1 ? t1_slot_r : z_done_r, 6'd0};
      ntt_request.d_bank = ntt_request.a_bank;
      ntt_request.d_base = ntt_request.a_base;
    end else begin
      case (state)
        CHAL_NTT_CMD: begin
          ntt_request.valid = 1;
          ntt_request.a_base = 960;
          ntt_request.d_bank = 2;
          ntt_request.d_base = 896;
        end
        TERM_CMD: begin
          ntt_request.valid = 1;
          ntt_request.op = 2;
          ntt_request.row_terms = l_r;
          ntt_request.row_wide_ring = level_r == 2;
          ntt_request.a_bank = 3;
          ntt_request.a_base = {a_read_r, 6'd0};
          ntt_request.b_bank = 2;
          ntt_request.c_bank = 1;
          ntt_request.d_bank = 1;
        end
        CT1_CMD: begin
          // The loader stores negated t1, so accumulate the product directly.
          ntt_request.valid = 1;
          ntt_request.op = 2;
          ntt_request.accumulate = 1;
          ntt_request.a_bank = 2;
          ntt_request.a_base = 896;
          ntt_request.b_base = 10'd448 + {row_r, 6'd0};
          ntt_request.c_bank = 1;
          ntt_request.d_bank = 1;
        end
        INV_CMD: begin
          ntt_request.valid = 1;
          ntt_request.op = 1;
          ntt_request.a_bank = 1;
          ntt_request.d_base = 960;
        end
        default: begin
        end
      endcase
    end
  end
  assign bad_command=start_param_i==3 || start_context_len_i>255 ||
    (start_internal_message_i && start_context_len_i!=0) || message_total>65535;
  assign select_input_request=LOCAL_CONTROL?input_owner_r:
    (state==INPUT_CMD || state==INPUT_WAIT || state==INPUT_RETIRE);
  // Drive the wide request mux from a local register through input drain.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) input_owner_r <= 0;
    else if (state == IDLE && start_valid_i && start_ready_o) input_owner_r <= !bad_command;
    else if (fault_o || (state == INPUT_RETIRE && input_command_ready)) input_owner_r <= 0;
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      early_ntt_pending_r <= 0;
      early_ntt_t1_r <= 0;
      t1_slot_r <= 4'd7;
      t1_last_slot_r <= 0;
      z_done_r <= 0;
      t1_complete_r <= 0;
      z_complete_r <= 0;
    end else if (state == IDLE && start_valid_i && start_ready_o) begin
      early_ntt_pending_r <= 0;
      // t1 starts at word 448, or slot 7. Keep the aligned base ready
      // before the transform command can be issued.
      t1_slot_r <= 4'd7;
      t1_last_slot_r <= 4'd6 + rows(start_param_i);
      z_done_r <= 0;
      t1_complete_r <= 0;
      z_complete_r <= 0;
    end else if ((early_ntt_pending_r || state == PREP_RUN) && service_i.ntt.done_valid) begin
      early_ntt_pending_r <= 0;
      if (early_ntt_pending_r ? early_ntt_t1_r : prepare_t1) begin
        t1_slot_r <= t1_slot_r + 1'b1;
        t1_complete_r <= last_t1;
      end else begin
        z_done_r <= z_done_r + 1'b1;
        z_complete_r <= last_z;
      end
    end else if ((t1_launch || z_launch) && service_i.ntt.ready) begin
      early_ntt_pending_r <= 1;
      early_ntt_t1_r <= t1_launch;
    end
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE;
      producer <= P_IDLE;
      level_r <= 0;
      id_r <= 0;
      message_r <= 0;
      signature_len_r <= 0;
      context_r <= 0;
      internal_message_r <= 0;
      k_r <= 0;  l_r <= 0;
      row_r <= 0;
      accept_r <= 0;
      input_bad_r <= 0;
      a_row_r <= 0;  a_column_r <= 0;
      a_write_r <= 0;  a_read_r <= 0;
      a_reserved_r <= 0;
      a_ready_r <= 0;
      descriptor_r[0] <= '0;
      descriptor_r[1] <= '0;
      batch_size_r <= 0;
      batch_done_r <= 0;
      selected_r <= 0;
      sample_word_r <= 0;
      challenge_word_r <= 0;
      raw_count_r <= 0;
      raw_expected <= 0;
      raw_core_r <= 0;
      format_finished_r <= 0;
      raw_finished_r <= 0;
      bank_finished_r <= 0;
      format_code_r <= 0;
      memory_word_r <= 0;
      done_code_o <= 0;
      done_stage_o <= 0;
      done_detail_o <= 0;
      fault_o <= 0;
    end else begin
      if ((state == MU_CMD || state == CHASH_CMD) && formatter_ready) begin
        raw_count_r <= 0;
        raw_expected <= state == MU_CMD ? 3'd4 : level_r == 0 ? 3'd2 : level_r == 1 ? 3'd3 : 3'd4;
        format_finished_r <= 0;
        raw_finished_r <= 0;
        format_code_r <= 0;
      end
      if (format_request && service_i.raw.ready) raw_core_r <= service_i.raw.core;
      if (formatter_done && raw_phase) begin
        format_finished_r <= 1;
        format_code_r <= formatter_code;
      end
      // The input phase validates its own PK hash tags. This formatter owns
      // raw responses only during mu/challenge hashing,after input retirement.
      if (take_raw_word) raw_count_r <= raw_count_r + 1'b1;
      if (raw_phase && service_i.raw.done_valid && service_o.raw.done_ready) raw_finished_r <= 1;
      if (service_i.bank.read_valid[0][1] && service_o.bank.read_ready[0][1])
        memory_word_r <= memory_word_r + 1'b1;
      if (service_i.bank.done_valid[0][1] && service_o.bank.done_ready[0][1]) bank_finished_r <= 1;
      case (producer)
        P_IDLE:
        if (producer_enabled && a_row_r < k_r && !a_reserved_r[a_write_r]) begin
          logic [3:0] next_row, next_column, next_slot;
          descriptor_r[0] <= '{row: a_row_r, column: a_column_r, slot: a_write_r};
          a_reserved_r[a_write_r] <= 1;
          next_row = a_row_r;  next_column = a_column_r + 1'b1;
          next_slot = next_ring(a_write_r, level_r);
          if (next_column == l_r) begin
            next_column = 0;  next_row = a_row_r + 1'b1;
          end
          if (next_row < k_r && !a_reserved_r[next_slot]) begin
            descriptor_r[1] <= '{row: next_row, column: next_column, slot: next_slot};
            a_reserved_r[next_slot] <= 1;
            batch_size_r <= 2;
            a_write_r <= next_ring(next_slot, level_r);
            if (next_column + 1'b1 == l_r) begin
              a_column_r <= 0;  a_row_r <= next_row + 1'b1;
            end else begin
              a_column_r <= next_column + 1'b1;  a_row_r <= next_row;
            end
          end else begin
            batch_size_r <= 1;
            a_write_r <= next_slot;
            a_column_r <= next_column;  a_row_r <= next_row;
          end
          selected_r <= 0;
          sample_word_r <= 0;
          batch_done_r <= 0;
          producer <= P_CMD;
        end
        P_CMD:
        if (service_i.sample.ready) begin
          sample_word_r <= 0;
          producer <= P_FEED;
        end
        P_FEED:
        if (service_i.sample.input_ready) begin
          if (sample_word_r == 4) begin
            if (selected_r + 2'd1 == batch_size_r) producer <= P_WAIT;
            else begin
              selected_r <= 1;
              producer   <= P_CMD;
            end
          end else sample_word_r <= sample_word_r + 1'b1;
        end
        P_WAIT:  if (batch_done_r == (batch_size_r == 1 ? 1 : 3)) producer <= P_IDLE;
        default: producer <= P_IDLE;
      endcase
      case (state)
        IDLE:
        if (start_valid_i && start_ready_o) begin
          level_r <= start_param_i;
          id_r <= start_id_i;
          message_r <= start_message_len_i;
          signature_len_r <= start_signature_len_i;
          context_r <= start_context_len_i;
          internal_message_r <= start_internal_message_i;
          k_r <= rows(start_param_i);  l_r <= columns(start_param_i);
          done_code_o <= 0;
          done_stage_o <= 0;
          done_detail_o <= 0;
          accept_r <= 0;
          input_bad_r <= 0;
          row_r <= 0;
          challenge_word_r <= 0;
          a_row_r <= 0;  a_column_r <= 0;
          a_write_r <= 0;  a_read_r <= 0;
          a_reserved_r <= 0;
          a_ready_r <= 0;
          producer <= P_IDLE;
          state <= INPUT_CMD;
          if (bad_command) begin
            done_code_o <= 1;
            state <= REPORT;
          end
        end
        INPUT_CMD: if (input_command_ready) state <= INPUT_WAIT;
        INPUT_WAIT:
        if (input_done) begin
          input_bad_r <= input_code != 0;
          state <= INPUT_RETIRE;
          if (input_done_id != id_r) begin
            done_code_o  <= 6;
            done_stage_o <= 1;
          end else if (input_code != 0 && input_code != 2) begin
            done_code_o   <= 3;
            done_stage_o  <= 1;
            done_detail_o <= input_code;
          end
        end
        INPUT_RETIRE:
        if (input_command_ready) state <= input_bad_r || done_code_o != 0 ? DRAIN : CHAL_CMD;
        CHAL_CMD: if (service_i.sample.ready) state <= CHAL_FEED;
        CHAL_FEED:
        if (service_i.sample.input_ready) begin
          // Finish using the common Keccak input before offering the message.
          if (challenge_word_r + 1'b1 == ctilde_words) state <= MU_CMD;
          else challenge_word_r <= challenge_word_r + 1'b1;
        end
        MU_CMD: if (formatter_ready) state <= MU_RUN;
        MU_RUN:
        if (raw_finished_r && format_finished_r) begin
          if (format_code_r != 0) begin
            done_code_o <= 4;
            done_stage_o <= 2;
            done_detail_o <= format_code_r;
            state <= DRAIN;
          end else state <= challenge_done_r ? CHAL_NTT_CMD : CHAL_WAIT;
        end
        CHAL_WAIT: if (challenge_done_r) state <= CHAL_NTT_CMD;
        CHAL_NTT_CMD: if (service_i.ntt.ready) state <= CHAL_NTT_RUN;
        CHAL_NTT_RUN:
        if (service_i.ntt.done_valid)
          state <= z_complete_r && t1_complete_r ? TERM_READY : PREP_CMD;
        PREP_CMD: if (service_i.ntt.ready) state <= PREP_RUN;
        PREP_RUN:
        if (service_i.ntt.done_valid) begin
          if (prepare_t1 ? last_t1 : last_z && t1_complete_r)
            state <= TERM_READY;
          else state <= PREP_CMD;
        end
        TERM_READY: if (a_ready_r[a_read_r]) state <= TERM_CMD;
        TERM_CMD: if (service_i.ntt.ready) state <= TERM_RUN;
        TERM_RUN: begin
          // The DMA keeps the row accumulator until all columns finish.
          // Release each matrix slot after its last word enters the NTT.
          if (service_i.ntt.row_term_retired) begin
            a_ready_r[a_read_r] <= 0;
            a_reserved_r[a_read_r] <= 0;
            a_read_r <= next_ring(a_read_r, level_r);
          end
          if (service_i.ntt.done_valid) state <= CT1_CMD;
        end
        CT1_CMD: if (service_i.ntt.ready) state <= CT1_RUN;
        CT1_RUN: if (service_i.ntt.done_valid) state <= INV_CMD;
        INV_CMD: if (service_i.ntt.ready) state <= INV_RUN;
        INV_RUN: if (service_i.ntt.done_valid) state <= PACK_CMD;
        PACK_CMD: if (service_i.poly_process.ready) state <= PACK_RUN;
        PACK_RUN:
        if (service_i.poly_process.done_valid) begin
          if (row_r + 1'b1 == k_r) state <= MATRIX_DRAIN;
          else begin
            row_r <= row_r + 1'b1;
            state <= TERM_READY;
          end
        end
        MATRIX_DRAIN:
        if (producer == P_IDLE && service_i.idle) begin
          memory_word_r <= 0;
          bank_finished_r <= 0;
          state <= W1_READ_CMD;
        end
        W1_READ_CMD: if (service_i.bank.command_ready[0]) state <= CHASH_CMD;
        CHASH_CMD: if (formatter_ready) state <= CHASH_RUN;
        CHASH_RUN: if (format_finished_r) state <= CHASH_DRAIN;
        CHASH_DRAIN:
        if (format_finished_r && raw_finished_r && bank_finished_r) begin
          accept_r <= digest_equal;
          state <= DRAIN;
        end
        DRAIN:
        if (service_i.idle && formatter_ready && input_command_ready && producer == P_IDLE)
          state <= REPORT;
        REPORT: if (done_ready_i) state <= IDLE;
        HALT: state <= HALT;
        default: begin
          fault_o <= 1;
          state   <= HALT;
        end
      endcase
      if (LOCAL_CONTROL ? sample_event_r : sample_take) begin
        logic matched;
        matched = 0;
        for (int i = 0; i < 2; i++)
        if((LOCAL_CONTROL?sample_event_mask_r[i]:
          (i<int'(batch_size_r) && service_i.sample.done_id==sample_id(
                descriptor_r[i], id_r
            ))) && !batch_done_r[i]) begin
          matched = 1;
          batch_done_r[i] <= 1;
          a_ready_r[descriptor_r[i].slot] <= 1;
        end
        if (!matched || (!LOCAL_CONTROL && service_i.sample.done_code != 0)) begin
          fault_o <= 1;
          state   <= HALT;
        end
      end
      if (LOCAL_CONTROL && sample_take && sample_bad) fault_o <= 1;
      if (fault_o) state <= HALT;
      if(state!=IDLE && state!=REPORT && (input_fault || service_i.sample.fault ||
        (challenge_take && challenge_bad) ||
        (ntt_wait && service_i.ntt.done_valid && service_i.ntt.done_code!=0) ||
        (process_wait && service_i.poly_process.done_valid && service_i.poly_process.done_code!=0) ||
        (formatter_done && raw_phase && formatter_done_id!=format_id) ||
        (raw_phase && service_o.raw.output_ready && service_i.raw.output_valid && (service_i.raw.output_id!=format_id || service_i.raw.output_core!=raw_core_r || service_i.raw.output_bytes!=16)) ||
        (raw_phase && service_o.raw.done_ready && service_i.raw.done_valid && (service_i.raw.done_id!=format_id || service_i.raw.done_core!=raw_core_r)) ||
        (service_o.bank.read_ready[0][1] && service_i.bank.read_valid[0][1] && (service_i.bank.read_address[0][1]!=10'd576+10'(memory_word_r) || service_i.bank.read_last[0][1]!=(memory_word_r+1'b1==w1_words))) ||
        (service_o.bank.done_ready[0][1] && service_i.bank.done_valid[0][1] && service_i.bank.done_error[0][1]) ||
        (state==CHASH_DRAIN && format_finished_r && format_code_r!=0)))begin
        fault_o <= 1;
        state   <= HALT;
      end
    end
  end
  // synthesis translate_off
`ifndef SYNTHESIS
  always @(posedge clk)
    if(!rst && raw_phase &&
    service_i.raw.output_valid && service_o.raw.output_ready && formatter.prefix_left_r!=0)
      $fatal(1, "Verify overlay overwrote an unconsumed tr/mu prefix");
  always @(posedge clk)
    if (!rst && input_tr_write && state != INPUT_WAIT)
      $fatal(1, "Verify tr write outside input ownership");
`endif
  // synthesis translate_on
endmodule
`default_nettype wire
