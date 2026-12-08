// Compact FIPS 204 KeyGen using fixed bank roles and bounded queues.
// No64-region allocator,leases or per-helper copied contexts. One A ring,
// one row accumulator,and early secret Pre-NTT overlap with the sampler.
`default_nettype none
module keygen #(
    parameter bit PIPELINE_INPUT = 0,
    parameter bit LOCAL_CONTROL  = 0
) (
    input wire logic clk,
    rst,
    start_valid_i,
    output logic start_ready_o,
    input wire logic [1:0] start_param_i,
    input wire logic [15:0] start_id_i,
    input wire logic [255:0] start_seed_i,
    output dilithium_pkg::request_t service_o,
    input var dilithium_pkg::response_t service_i,
    output logic key_valid_o,
    input wire logic key_ready_i,
    output logic [63:0] key_data_o,
    output logic [3:0] key_bytes_o,
    output logic key_type_o,
    key_last_o,
    output logic [9:0] key_index_o,
    output logic [15:0] key_id_o,
    output logic done_valid_o,
    input wire logic done_ready_i,
    output logic [2:0] done_code_o,
    output logic [15:0] done_id_o,
    output logic fault_o
);
  import dilithium_pkg::*;
  typedef enum logic [5:0] {
    IDLE,
    SEED_CMD,
    SEED_FEED,
    SEED_WAIT,
    S1_READY,
    S1_CMD,
    S1_RUN,
    TERM_READY,
    TERM_CMD,
    TERM_RUN,
    INV_CMD,
    INV_RUN,
    FINAL_ROW,
    PK_MEM_CMD,
    PK_HASH_CMD,
    PK_HEADER,
    PK_BODY,
    PK_DRAIN,
    SK_HEADER,
    SK_FIELD_CMD,
    SK_FIELD_STREAM,
    REPORT,
    HALT
  } state_e;
  typedef enum logic [1:0] {
    P_IDLE,
    P_CMD,
    P_FEED,
    P_WAIT
  } producer_e;
  typedef enum logic [1:0] {ROW_IDLE, ROW_WAIT_S2, ROW_CMD, ROW_RUN} row_state_e;
  typedef enum logic [2:0] {
    PREFIX_IDLE, PREFIX_HASH_CMD, PREFIX_HEADER, PREFIX_READ_CMD,
    PREFIX_BODY, PREFIX_DRAIN, PREFIX_DONE
  } prefix_state_e;
  typedef struct packed {
    logic [1:0] kind;
    logic [3:0] index, row, column, slot;
  } descriptor_t;
  state_e state;
  producer_e producer;
  row_state_e row_process;
  logic [3:0] process_row_r;
  descriptor_t descriptor_r[2], current;
  descriptor_t outstanding_sample_r[2];
  logic [1:0] level_r, batch_size_r;
  logic [3:0]
      k_r,
      l_r,
      s1_next_r,
      s2_next_r,
      a_row_r,
      a_column_r,
      a_write_r,
      a_read_r,
      transform_r,
      row_r;
  logic [3:0] sample_word_r, seed_word_r, header_r, poly_r;
  logic selected_r, secret_phase_r, s1_credit_r, released_prev_r;
  logic [6:0] s1_ready_r;
  logic [7:0] s2_ready_r;
  logic [8:0] a_reserved_r, a_ready_r;
  logic [15:0] id_r, public_hash_id_r;
  // One workspace:words0..3 hold xi before hashing,then rho;words4..11
  // hold rho-prime during sampling,then tr after sampling is finished.
  // Words12..15 retain key. The live phases need only one64-bit read port.
  logic [1023:0] material_r;
  logic [3:0] material_read_word;
  logic [2:0] material_write_word;
  logic material_write;
  logic [63:0] material_word;
  logic [3:0] raw_count_r;
  logic [2:0] tr_count_r;
  logic hash_retired_r, bank_retired_r, hash_sent_r;
  logic [1:0] section_r;
  logic compact_cmd, compact_stream, compact_take, compact_done, compact_bad_data, compact_bad_read;
  logic compact_offer, compact_pop, compact_room, compact_replay, compact_append;
  logic [5:0] compact_chunks_r;
  logic [3:0] compact_bytes_r, compact_bytes_after_pop;
  logic [95:0] compact_bits_r, compact_bits_after_pop;
  logic [31:0] compact_upper_r[8];
  logic [31:0] compact_nibbles, eta4_word, compact_payload;
  logic [23:0] eta2_word;
  logic [7:0] compact_upper_bad_r;
  logic [1:0] compact_low_bad;
  logic [9:0] compact_base;
  logic compact_bank;
  logic sk_field_done;
  logic source_valid, source_ready, source_fire;
  logic [63:0] source_data;
  logic [9:0] pk_source_index_r;
  prefix_state_e prefix_state;
  logic [9:0] prefix_end_index;
  // Bound the burst so it can drain before the final row needs Process.
  localparam logic [10:0] PREFIX_WORDS = 96;
  logic prefix_start, prefix_read_cmd, prefix_body, prefix_drain;
  logic pk_header, pk_body;
  logic [63:0] early_key_words[8];
  logic [2:0] early_read_r, early_write_r;
  logic [3:0] early_count_r;
  logic early_suffix_r, early_valid, early_push, early_pop, early_capture, public_phase;
  logic key_fire;
  logic [9:0] pk_words, sk_words;
  logic producer_enabled;
  logic [15:0] sample_id;
  logic [15:0] sample_offset;
  logic [8:0] sample_low_sum;
  logic [7:0] id_high_plus_one_r, id_high_plus_two_r;
  logic [15:0] sample_nonce;
  logic [1:0] sample_bank;
  logic [9:0] sample_base;
  logic raw_source_valid, raw_source_ready, sample_source_valid, sample_source_ready;
  logic [63:0] raw_source_data, sample_source_data;
  logic [63:0] input_stage_data_r;
  logic input_stage_raw_r, input_stage_valid_r, input_stage_room, input_stage_push, input_stage_pop;
  // One shared66-bit input boundary for the two mutually framed hash sources.
  // The engine retains message/core ownership from command acceptance until
  // its actual final input beat,so a buffered tail cannot enter the next job.
  generate
    if (PIPELINE_INPUT) begin : g_message_stage
      assign input_stage_pop=input_stage_valid_r &&
      (input_stage_raw_r?service_i.raw.input_ready:service_i.sample.input_ready);
      assign input_stage_room=!rst && state!=IDLE && state!=REPORT && state!=HALT &&
      (!input_stage_valid_r || input_stage_pop);
      assign raw_source_ready = input_stage_room;
      assign sample_source_ready = input_stage_room && !raw_source_valid;
      assign input_stage_push = input_stage_room && (raw_source_valid || sample_source_valid);

      always_ff @(posedge clk or posedge rst) begin
        if (rst) input_stage_valid_r <= 0;
        else if (state == IDLE || state == REPORT || state == HALT) input_stage_valid_r <= 0;
        else
          case ({
            input_stage_push, input_stage_pop
          })
            2'b10: input_stage_valid_r <= 1;
            2'b01: input_stage_valid_r <= 0;
            default: begin
            end
          endcase
      end
      always_ff @(posedge clk)
        if (input_stage_push) begin
          input_stage_data_r <= raw_source_valid ? raw_source_data : sample_source_data;
          input_stage_raw_r  <= raw_source_valid;
        end
      // synthesis translate_off
      logic held;
      logic [64:0] held_word;
      always @(posedge clk) begin
        if (rst || state == IDLE || state == REPORT || state == HALT) held <= 0;
        else begin
          if(held && (!input_stage_valid_r || {input_stage_raw_r,input_stage_data_r}!==held_word))
            $fatal(1, "KeyGen staged message changed while stalled");
          held <= input_stage_valid_r && !input_stage_pop;
          held_word <= {input_stage_raw_r, input_stage_data_r};
        end
      end
      // synthesis translate_on
    end else begin : g_direct_input
      assign raw_source_ready = service_i.raw.input_ready;
      assign sample_source_ready = service_i.sample.input_ready;
      assign input_stage_data_r = 0;
      assign input_stage_valid_r = 0;
      assign input_stage_raw_r = 0;
    end
  endgenerate

  function automatic logic [9:0] public_words(input logic [3:0] k);
    return 10'd4 + {1'b0, k, 5'b0} + {3'b0, k, 3'b0};
  endfunction
  function automatic logic [9:0] secret_words(input logic [1:0] level, input logic [3:0] k, l);
    logic [4:0] n;
    n = {1'b0, k} + {1'b0, l};
    return 10'd16+(level==1?{1'b0,n,4'b0}:
      {2'b0,n,3'b0}+{3'b0,n,2'b0})+
      {1'b0,k,5'b0}+{2'b0,k,4'b0}+{4'b0,k,2'b0};
  endfunction
  function automatic logic [15:0] descriptor_id(input descriptor_t d, input logic [15:0] id,
                                                input logic [3:0] columns);
    return id + descriptor_offset(d, columns);
  endfunction
  function automatic logic [15:0] descriptor_offset(input descriptor_t d,
                                                    input logic [3:0] columns);
    logic [5:0] secret_offset;
    // The secret suffix is at most46,including all four-bit input values.
    // Finish this short sum before the single addition to the command ID.
    secret_offset = 6'd16 + {2'b0, d.index} + (d.kind == 2 ? {2'b0, columns} : 6'd0);
    return d.kind == 1 ? {8'd1, d.row, d.column} : {10'd0, secret_offset};
  endfunction
  function automatic logic descriptor_matches(input descriptor_t d, input logic [15:0] id,
                                              response_id, input logic [3:0] columns);
    logic [15:0] offset, carry_in, carry_out;
    // Equality to a modular sum does not require computing that sum: the
    // proposed result determines carries locally,then adjacent carries agree.
    offset = descriptor_offset(d, columns);
    carry_in = id ^ offset ^ response_id;
    carry_out = (id & offset) | ((id | offset) & ~response_id);
    return !carry_in[0] && carry_in[15:1] == carry_out[14:0];
  endfunction
  function automatic descriptor_t secret_descriptor(input int index, input bit second);
    descriptor_t d;
    d = '0;
    d.kind = second ? 2 : 0;
    d.index = 4'(index);
    return d;
  endfunction
  function automatic descriptor_t matrix_descriptor(input int row, column, slot);
    descriptor_t d;
    d = '0;
    d.kind = 1;
    d.row = 4'(row);
    d.column = 4'(column);
    d.slot = 4'(slot);
    return d;
  endfunction
  logic [1:0][15:0] expected_sample_id_r;
  logic [1:0] expected_sample_valid_r, sample_match, sample_event_mask_r;
  logic sample_take, sample_event_r, sample_bad;

  assign sample_take = service_i.sample.done_valid && service_o.sample.done_ready;
  assign sample_bad=service_i.sample.done_code!=0 || sample_match==0 || sample_match==3 ||
    (sample_event_r && |(sample_match & sample_event_mask_r));
  genvar completion_slot;
  generate
    for (
        completion_slot = 0; completion_slot < 2; completion_slot = completion_slot + 1
    ) begin : g_completion_match
      assign sample_match[completion_slot]=expected_sample_valid_r[completion_slot] &&
      service_i.sample.done_id==expected_sample_id_r[completion_slot];
    end
  endgenerate
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      expected_sample_id_r <= 0;
      expected_sample_valid_r <= 0;
      outstanding_sample_r[0] <= '0;
      outstanding_sample_r[1] <= '0;
      sample_event_r <= 0;
      sample_event_mask_r <= 0;
    end else begin
      sample_event_r <= LOCAL_CONTROL && sample_take && !sample_bad;
      if (sample_take) sample_event_mask_r <= sample_match;
      if (sample_take) expected_sample_valid_r <= expected_sample_valid_r & ~sample_match;
      if (producer == P_CMD && service_i.sample.ready) begin
        expected_sample_id_r[service_i.sample.core] <= service_o.sample.id;
        expected_sample_valid_r[service_i.sample.core] <= 1;
        outstanding_sample_r[service_i.sample.core] <= current;
      end
    end
  end
  assign current = descriptor_r[selected_r];
  // Descriptor offsets use at most one high-byte increment and one carry.
  // Compute both high-byte alternatives when accepting the host command.
  assign sample_offset = descriptor_offset(current, l_r);
  assign sample_low_sum = {1'b0, id_r[7:0]} + {1'b0, sample_offset[7:0]};
  assign sample_id[7:0] = sample_low_sum[7:0];
  assign sample_id[15:8] = (sample_offset[8] && sample_low_sum[8]) ? id_high_plus_two_r :
                           (sample_offset[8] || sample_low_sum[8]) ? id_high_plus_one_r : id_r[15:8];

  // synthesis translate_off
  always @(posedge clk)
    if (!rst && producer == P_CMD && sample_id !== descriptor_id(current, id_r, l_r))
      $fatal(1, "KeyGen sample ID differs from the descriptor");
  // synthesis translate_on
  assign sample_nonce = current.kind == 2 ? 16'(l_r) + 16'(current.index) : 16'(current.index);
  // Alternate the two-polynomial s1 batches between banks 0 and 1.
  // Pre-NTT can then read one batch while the sampler writes the next.
  assign sample_bank = current.kind == 1 ? 2'd3 :
                       current.kind == 0 ? {1'b0, current.index[1]} : 2'd0;
  assign sample_base=current.kind==1?{current.slot,6'd0}:
    current.kind==2?10'd448+{current.index,6'd0}:{current.index,6'd0};
  assign producer_enabled = state >= S1_READY && state <= FINAL_ROW;
  assign start_ready_o = !rst && state == IDLE && !fault_o;
  assign done_valid_o = !rst && (state == REPORT || state == HALT);
  assign done_id_o = id_r;
  assign key_id_o = id_r;
  assign key_bytes_o = 8;
  // Lengths are fixed for the entire command. Capture them with k/l so the
  // key-stream terminal decision does not traverse secret-length arithmetic.
  // Preserve the reset/invalid-level lengths as well as the three valid ones.
  assign key_type_o = state == SK_HEADER || state == SK_FIELD_CMD || state == SK_FIELD_STREAM;
  assign key_last_o = key_index_o + 10'd1 == (key_type_o ? sk_words : pk_words);
  assign prefix_end_index = 10'(PREFIX_WORDS) + 10'd4;
  // The raw hash holds the shared Keccak input until the last word. Start
  // early only when sampling is finished and the host has taken the prefix.
  assign prefix_start = prefix_state == PREFIX_IDLE &&
                        state == INV_RUN && service_i.ntt.source_released &&
                        row_r + 1'b1 == k_r && row_process == ROW_IDLE &&
                        producer == P_IDLE && a_row_r == k_r && s2_next_r == k_r &&
                        expected_sample_valid_r == 0 && key_index_o >= prefix_end_index;
  assign prefix_read_cmd = prefix_state == PREFIX_READ_CMD;
  assign prefix_body = prefix_state == PREFIX_BODY;
  assign prefix_drain = prefix_state == PREFIX_DRAIN;
  assign pk_header = state == PK_HEADER || prefix_state == PREFIX_HEADER;
  assign pk_body = state == PK_BODY || prefix_body;
  assign source_valid = pk_header || (pk_body && service_i.bank.read_valid[0][1]);

  always_comb begin
    material_read_word = current.kind == 1 ? sample_word_r : sample_word_r + 4'd4;
    if (state == SEED_FEED) material_read_word = seed_word_r;
    else if (pk_header) material_read_word = header_r;
    else if (state == SK_HEADER)
      material_read_word=header_r<4?header_r:
      header_r<8?header_r+4'd8:header_r-4'd4;
  end
  assign material_word = material_r[64*material_read_word+:64];
  assign material_write_word=state<=SEED_WAIT?raw_count_r[2:0]:3'd2+{1'b0,tr_count_r[1:0]};
  assign source_data = pk_header ? material_word : service_i.bank.read_data[0][1][63:0];
  assign public_phase = state >= S1_READY && state <= PK_DRAIN;
  assign early_valid = public_phase && (key_index_o < 4 || early_count_r != 0);
  assign key_fire = key_valid_o && key_ready_i;
  assign source_ready = (pk_source_index_r < key_index_o ||
                        (pk_source_index_r == key_index_o && key_fire)) &&
                        (hash_sent_r || raw_source_ready);
  assign source_fire = source_valid && source_ready;
  // Capture a prefix of the packed public key. A slow host never blocks
  // rounding or NTT. If the FIFO fills, replay the suffix from RAM.
  assign early_capture = row_process == ROW_RUN && service_i.poly_process.packed_stored &&
                         !early_suffix_r;
  assign early_pop = early_valid && key_index_o >= 4 && key_fire;
  assign early_push = early_capture && (early_count_r < 8 || early_pop);
  assign compact_cmd = state == SK_FIELD_CMD && section_r != 3;
  assign compact_stream = state == SK_FIELD_STREAM && section_r != 3;
  assign compact_base = (section_r == 2 ? 10'd448 : 10'd0) + {poly_r, 6'd0};
  assign compact_bank = section_r == 1 && poly_r[1];
  assign compact_take = compact_stream && service_i.bank.read_valid[0][compact_bank] &&
                        service_o.bank.read_ready[0][compact_bank];
  assign compact_offer = compact_bytes_r >= 8;
  assign compact_pop = compact_stream && compact_offer && key_ready_i;
  assign compact_bytes_after_pop = compact_pop ? compact_bytes_r - 4'd8 : compact_bytes_r;
  assign compact_bits_after_pop = compact_pop ? {64'd0, compact_bits_r[95:64]} : compact_bits_r;
  assign compact_room = compact_stream && compact_chunks_r < 32 && compact_bytes_after_pop <= 8;
  assign compact_replay = compact_room && compact_chunks_r[3];
  assign compact_append = compact_take || compact_replay;
  assign compact_nibbles = compact_chunks_r[3] ? compact_upper_r[compact_chunks_r[2:0]] :
                                                 service_i.bank.read_data[0][compact_bank][31:0];
  assign compact_payload = level_r == 1 ? eta4_word : {8'd0, eta2_word};
  assign compact_done = compact_stream && service_i.bank.done_valid[0][compact_bank] &&
                        compact_chunks_r == 32 && compact_bytes_r == 0;
  assign compact_bad_data = (compact_take && compact_low_bad[compact_bank]) ||
                            (compact_replay && compact_upper_bad_r[compact_chunks_r[2:0]]);
  assign compact_bad_read = compact_stream && service_i.bank.done_valid[0][compact_bank] &&
                            service_i.bank.done_error[0][compact_bank];
  assign sk_field_done = section_r == 3 ? service_i.poly_process.done_valid : compact_done;

  // Each compact secret stores eight low halves followed by eight upper halves.
  // Read each physical word once and replay its upper half in key order.
  function automatic logic compact_secret_bad(input logic [31:0] word_data,
                                               input logic eta4);
    logic [7:0] bad_lane;
    for (int lane = 0; lane < 8; lane++) begin
      logic [3:0] nibble;
      nibble = word_data[4*lane+:4];
      bad_lane[lane] = eta4 ? (nibble > 4 && nibble < 12) : (nibble > 2 && nibble < 14);
    end
    return |bad_lane;
  endfunction
  // Reduce each live bank to an error bit before selecting its result.
  // Upper halves already wait in the replay buffer, so store their check
  // with the payload and report it on the same replay edge as before.
  genvar bank;
  generate for (bank = 0; bank < 2; bank++) begin : g_compact_bank_check
    assign compact_low_bad[bank] = compact_secret_bad(service_i.bank.read_data[0][bank][31:0],
                                                      level_r == 1);
  end
  endgenerate

  genvar compact_lane;
  generate for (compact_lane = 0; compact_lane < 8; compact_lane = compact_lane + 1) begin : g_secret_encode
    wire [3:0] nibble = compact_nibbles[4*compact_lane+:4];
    assign eta2_word[3*compact_lane+:3] = 3'd2 - nibble[2:0];
    assign eta4_word[4*compact_lane+:4] = 4'd4 - nibble;
  end endgenerate
  assign raw_source_valid = state == SEED_FEED || (source_valid && !hash_sent_r);
  assign sample_source_valid = producer == P_FEED;
  assign raw_source_data=state==SEED_FEED?
    (seed_word_r==4?{48'd0,4'd0,l_r,4'd0,k_r}:material_word):source_data;
  assign sample_source_data=current.kind==1?
    (sample_word_r==4?{48'd0,4'd0,current.row,4'd0,current.column}:material_word):
    (sample_word_r==8?{48'd0,sample_nonce}:material_word);

  always_comb begin
    service_o = '0;
    key_valid_o = 0;
    key_data_o = 0;
    service_o.sample.valid = producer == P_CMD;
    service_o.sample.batch_last = selected_r + 2'd1 == batch_size_r;
    service_o.sample.mode = current.kind == 1 ? 0 : 1;
    service_o.sample.param = level_r;
    service_o.sample.bank = sample_bank;
    service_o.sample.base = sample_base;
    service_o.sample.id = sample_id;
    service_o.sample.message_len = current.kind == 1 ? 34 : 66;
    service_o.sample.input_valid=PIPELINE_INPUT?(input_stage_valid_r && !input_stage_raw_r):sample_source_valid;
    service_o.sample.input_data = PIPELINE_INPUT ? input_stage_data_r : sample_source_data;
    service_o.sample.done_ready = producer_enabled || |expected_sample_valid_r;
    service_o.raw.mode = 1;
    service_o.raw.id = state <= SEED_WAIT ? id_r : public_hash_id_r;
    service_o.raw.message_len = state <= SEED_WAIT ? 34 : 16'(pk_words) * 16'd8;
    service_o.raw.output_len = state <= SEED_WAIT ? 128 : 64;
    service_o.raw.valid = state == SEED_CMD || state == PK_HASH_CMD ||
                          prefix_state == PREFIX_HASH_CMD;
    service_o.raw.input_valid=PIPELINE_INPUT?(input_stage_valid_r && input_stage_raw_r):raw_source_valid;
    service_o.raw.input_data = PIPELINE_INPUT ? input_stage_data_r : raw_source_data;
    // IDLE is not a raw-hash owner. Other operations share this response bus.
    service_o.raw.output_ready=state>=SEED_CMD && state<=SEED_WAIT?raw_count_r<8:state>=PK_HASH_CMD && state<=PK_DRAIN && tr_count_r<4;
    service_o.raw.done_ready=state==SEED_WAIT?raw_count_r==8:
      state>=PK_HEADER && state<=PK_DRAIN && tr_count_r==4 && !hash_retired_r;
    service_o.ntt.valid = state == S1_CMD || state == TERM_CMD ||
                          (state == INV_CMD && row_process == ROW_IDLE);
    service_o.ntt.op = state == S1_CMD ? 3 : state == INV_CMD ? 1 : 2;
    if (state == TERM_CMD) service_o.ntt.row_terms = l_r;
    service_o.ntt.row_next_ready = state == TERM_RUN && a_ready_r[a_read_r];
    service_o.ntt.a_bank = state == S1_CMD ? {1'b0, transform_r[1]} :
                           state == INV_CMD ? 2'd1 : 2'd3;
    service_o.ntt.a_base=state==S1_CMD?{transform_r,6'd0}:state==INV_CMD?10'd0:{a_read_r,6'd0};
    service_o.ntt.b_bank = 2;
    service_o.ntt.b_base = 0;
    service_o.ntt.c_bank = 1;
    service_o.ntt.c_base = 0;
    service_o.ntt.d_bank = state == S1_CMD ? 2'd2 : state == INV_CMD ? 2'd0 : 2'd1;
    service_o.ntt.d_base = state == S1_CMD ? {transform_r,6'd0} :
                           state == INV_CMD ? 10'd960 : 10'd0;
    service_o.ntt.done_ready = state == S1_RUN || state == TERM_RUN || state == INV_RUN;
    service_o.poly_process.valid = (row_process == ROW_CMD && state != HALT) ||
                                    (state == SK_FIELD_CMD && section_r == 3);
    service_o.poly_process.op = row_process != ROW_IDLE ? PROC_ADD_P2R : PROC_PACK;
    service_o.poly_process.param = level_r;
    service_o.poly_process.a_bank = row_process != ROW_IDLE ? 2'd0 : 2'd2;
    service_o.poly_process.a_base = row_process != ROW_IDLE ? 10'd960 : 10'd512 + {poly_r,6'd0};
    service_o.poly_process.b_enable = row_process != ROW_IDLE;
    service_o.poly_process.b_compact = row_process != ROW_IDLE;
    service_o.poly_process.b_bank = 0;
    service_o.poly_process.b_base = 10'd448 + {process_row_r, 6'd0};
    // PWM reads transformed s1 on bank 2's A port, leaving B for t0.
    service_o.poly_process.low_enable = row_process != ROW_IDLE;
    service_o.poly_process.d_bank = 2;
    service_o.poly_process.d_base = 10'd512 + {process_row_r, 6'd0};
    service_o.poly_process.pack_enable = row_process != ROW_IDLE || state == SK_FIELD_CMD;
    service_o.poly_process.pack_store = row_process != ROW_IDLE;
    service_o.poly_process.pack_op = 1;
    // Store packed t1 beyond the accumulator, away from the matrix writer.
    service_o.poly_process.h_bank = 1;
    service_o.poly_process.h_base = 10'd576 + {1'b0, process_row_r, 5'b0} + {3'b0, process_row_r, 3'b0};
    service_o.poly_process.done_ready = row_process == ROW_RUN ||
                                         (state == SK_FIELD_STREAM && section_r == 3);
    service_o.poly_process.packed_ready = state == SK_FIELD_STREAM && section_r == 3 && key_ready_i;
    service_o.bank.command_valid[0] = state == PK_MEM_CMD || prefix_read_cmd || compact_cmd;
    service_o.bank.mask[0] = (compact_cmd && !compact_bank) ? 4'b0001 : 4'b0010;
    service_o.bank.base[0][0] = compact_base;
    service_o.bank.words[0][0] = 16;
    service_o.bank.read_ready[0][0] = !compact_bank && compact_room && !compact_chunks_r[3];
    service_o.bank.done_ready[0][0] = !compact_bank && compact_done;
    service_o.bank.base[0][1] = compact_cmd ? compact_base :
        (prefix_state == PREFIX_DONE ? 10'd576 + 10'(PREFIX_WORDS) : 10'd576);
    service_o.bank.words[0][1] = compact_cmd ? 11'd16 :
        prefix_read_cmd ? PREFIX_WORDS :
        prefix_state == PREFIX_DONE ? 11'(pk_words) - 11'(prefix_end_index) :
        11'(pk_words - 10'd4);
    service_o.bank.read_ready[0][1] = (pk_body && source_ready) ||
                                      (compact_bank && compact_room && !compact_chunks_r[3]);
    service_o.bank.done_ready[0][1] = state == PK_DRAIN || prefix_drain ||
                                     (compact_bank && compact_done);
    if (source_valid) begin
      key_valid_o = !prefix_body && prefix_state != PREFIX_HEADER &&
                    pk_source_index_r == key_index_o;
      key_data_o  = source_data;
    end
    if (early_valid) begin
      key_valid_o = 1;
      key_data_o = key_index_o < 4 ? material_r[64*key_index_o[1:0]+:64] :
                                    early_key_words[early_read_r];
    end
    if (state == SK_HEADER) begin
      key_valid_o = 1;
      key_data_o  = material_word;
    end
    if (state == SK_FIELD_STREAM) begin
      key_valid_o = !fault_o && (compact_stream ? compact_offer : service_i.poly_process.packed_valid);
      key_data_o  = compact_stream ? compact_bits_r[63:0] : service_i.poly_process.packed_data;
    end
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      compact_chunks_r <= 0;
      compact_bytes_r <= 0;
      compact_bits_r <= 0;
    end else if (compact_cmd) begin
      compact_chunks_r <= 0;
      compact_bytes_r <= 0;
      compact_bits_r <= 0;
    end else if (compact_stream) begin
      if (compact_append) begin
        compact_chunks_r <= compact_chunks_r + 1'b1;
        compact_bytes_r <= compact_bytes_after_pop + (level_r == 1 ? 4'd4 : 4'd3);
        compact_bits_r <= compact_bits_after_pop | (96'(compact_payload) << {compact_bytes_after_pop,3'b000});
      end else if (compact_pop) begin
        compact_bytes_r <= compact_bytes_after_pop;
        compact_bits_r <= compact_bits_after_pop;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (compact_take) begin
      compact_upper_r[compact_chunks_r[2:0]] <= service_i.bank.read_data[0][compact_bank][63:32];
      compact_upper_bad_r[compact_chunks_r[2:0]] <= compact_secret_bad(
          service_i.bank.read_data[0][compact_bank][63:32], level_r == 1
      );
    end
  end

  // synthesis translate_off
  always @(posedge clk)
    if (!rst && compact_append && compact_bad_data !== compact_secret_bad(compact_nibbles, level_r == 1))
      $fatal(1, "Compact-secret check disagrees with the packed word");
  // synthesis translate_on
  always_ff @(posedge clk) begin
    if (early_push) early_key_words[early_write_r] <= service_i.poly_process.packed_data;
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      early_read_r <= 0;  early_write_r <= 0;
      early_count_r <= 0;  early_suffix_r <= 0;
    end else if (state == IDLE) begin
      early_read_r <= 0;  early_write_r <= 0;
      early_count_r <= 0;  early_suffix_r <= 0;
    end else begin
      if (early_pop) early_read_r <= early_read_r + 1'b1;
      if (early_push) early_write_r <= early_write_r + 1'b1;
      if (early_capture && !early_push) early_suffix_r <= 1;
      case ({early_push, early_pop})
        2'b10: early_count_r <= early_count_r + 1'b1;
        2'b01: early_count_r <= early_count_r - 1'b1;
        default: ;
      endcase
    end
  end
  assign material_write = service_i.raw.output_valid && service_o.raw.output_ready &&
                          service_i.raw.output_id == service_o.raw.id &&
                          service_i.raw.output_bytes == 16;
  genvar word_index;
  generate
    for (word_index = 0; word_index < 8; word_index = word_index + 1) begin : material_words
      always_ff @(posedge clk or posedge rst) begin
        if (rst) material_r[128*word_index+:128] <= 0;
        else if (word_index < 2 && state == IDLE && (LOCAL_CONTROL || start_valid_i))
          material_r[128*word_index+:128] <= 128'(start_seed_i >> (128 * word_index));
        else if (material_write && material_write_word == 3'(word_index))
          material_r[128*word_index+:128] <= service_i.raw.output_data;
      end
    end
  endgenerate
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE;
      producer <= P_IDLE;
      row_process <= ROW_IDLE;
      process_row_r <= 0;
      level_r <= 0;
      id_r <= 0;
      id_high_plus_one_r <= 8'd1;
      id_high_plus_two_r <= 8'd2;
      public_hash_id_r <= 0;
      pk_words <= 10'd4;  sk_words <= 10'd16;
      k_r <= 0;  l_r <= 0;
      s1_next_r <= 0;  s2_next_r <= 0;
      a_row_r <= 0;  a_column_r <= 0;
      a_write_r <= 0;  a_read_r <= 0;
      transform_r <= 0;
      row_r <= 0;
      sample_word_r <= 0;
      seed_word_r <= 0;
      header_r <= 0;
      poly_r <= 0;
      selected_r <= 0;
      secret_phase_r <= 0;
      s1_credit_r <= 0;
      released_prev_r <= 0;
      s1_ready_r <= 0;  s2_ready_r <= 0;
      a_reserved_r <= 0;
      a_ready_r <= 0;
      batch_size_r <= 0;
      descriptor_r[0] <= '0;
      descriptor_r[1] <= '0;
      raw_count_r <= 0;
      tr_count_r <= 0;
      prefix_state <= PREFIX_IDLE;
      hash_retired_r <= 0;
      bank_retired_r <= 0;
      pk_source_index_r <= 0;
      hash_sent_r <= 0;
      section_r <= 0;
      key_index_o <= 0;
      done_code_o <= 0;
      fault_o <= 0;
    end else begin
      case (prefix_state)
        PREFIX_IDLE: if (prefix_start) begin
          prefix_state <= PREFIX_HASH_CMD;
          header_r <= 0;
        end
        PREFIX_HASH_CMD: if (service_i.raw.ready) prefix_state <= PREFIX_HEADER;
        PREFIX_HEADER: if (source_fire) begin
          if (header_r == 3) prefix_state <= PREFIX_READ_CMD;
          else header_r <= header_r + 1'b1;
        end
        PREFIX_READ_CMD: if (service_i.bank.command_ready[0]) prefix_state <= PREFIX_BODY;
        PREFIX_BODY: if (source_fire && pk_source_index_r + 10'd1 == prefix_end_index)
          prefix_state <= PREFIX_DRAIN;
        PREFIX_DRAIN: if (service_i.bank.done_valid[0][1]) prefix_state <= PREFIX_DONE;
        default: ;
      endcase

      released_prev_r <= service_i.ntt.source_released;
      if (secret_phase_r && service_i.ntt.source_released && !released_prev_r) s1_credit_r <= 1;
      if (key_fire) key_index_o <= key_index_o + 1'b1;
      if (source_fire) begin
        pk_source_index_r <= pk_source_index_r + 1'b1;
        hash_sent_r <= 0;
      end else if (source_valid) begin
        if (raw_source_valid && raw_source_ready) hash_sent_r <= 1;
      end
      if (service_i.raw.output_valid && service_o.raw.output_ready) begin
        if (service_i.raw.output_id != service_o.raw.id || service_i.raw.output_bytes != 16) begin
          fault_o <= 1;
          state <= HALT;
          done_code_o <= 2;
        end else if (state <= SEED_WAIT) raw_count_r <= raw_count_r + 1'b1;
        else tr_count_r <= tr_count_r + 1'b1;
      end
      if (service_i.raw.done_valid && service_o.raw.done_ready && state >= PK_HEADER)
        hash_retired_r <= 1;
      if (state == PK_DRAIN && service_i.bank.done_valid[0][1]) bank_retired_r <= 1;
      // Independent sampling producer:only two descriptors and9 A readiness
      // bits. It continues while the polynomial/Process controller runs.
      case (producer)
        P_IDLE:
        if (producer_enabled) begin
          if (secret_phase_r && s1_next_r < l_r && (s1_next_r == 0 || s1_credit_r)) begin
            descriptor_r[0] <= secret_descriptor(int'(s1_next_r), 0);
            if (s1_next_r + 1'b1 < l_r) begin
              descriptor_r[1] <= secret_descriptor(int'(s1_next_r) + 1, 0);
              batch_size_r <= 2;
              s1_next_r <= s1_next_r + 2;
            end else begin
              batch_size_r <= 1;
              s1_next_r <= s1_next_r + 1'b1;
            end
            s1_credit_r <= 0;
            selected_r <= 0;
            sample_word_r <= 0;
            producer <= P_CMD;
          // Matrix storage is independent of the secret transform banks.
          // Once all secret commands are fed, use the next free context
          // while their final packets and Pre-NTT work are still draining.
          end else if (!secret_phase_r || s1_next_r == l_r) begin
            if (a_row_r < k_r && !a_reserved_r[a_write_r]) begin
              descriptor_r[0] <= matrix_descriptor(
                  int'(a_row_r), int'(a_column_r), int'(a_write_r)
              );
              a_reserved_r[a_write_r] <= 1;
              a_write_r <= a_write_r == 8 ? 0 : a_write_r + 1'b1;
              if (a_column_r + 1'b1 == l_r) begin
                a_column_r <= 0;  a_row_r <= a_row_r + 1'b1;
              end else a_column_r <= a_column_r + 1'b1;
              // Prepare the matrix terms first. The row's secret addend is
              // needed only after its final multiply and inverse transform.
              if (s2_next_r < k_r &&
                  (level_r == 0 ? s2_next_r <= row_r :
                   (s2_next_r <= a_row_r && a_column_r + 1'b1 == l_r))) begin
                descriptor_r[1] <= secret_descriptor(int'(s2_next_r), 1);
                s2_next_r <= s2_next_r + 1'b1;
                batch_size_r <= 2;
              end else begin
                logic [3:0] next_row, next_column, next_slot;
                next_row = a_row_r;  next_column = a_column_r + 1'b1;
                next_slot = a_write_r == 8 ? 0 : a_write_r + 1'b1;
                if (next_column == l_r) begin
                  next_column = 0;  next_row = a_row_r + 1'b1;
                end
                if (next_row < k_r && !a_reserved_r[next_slot]) begin
                  descriptor_r[1] <= matrix_descriptor(
                      int'(next_row), int'(next_column), int'(next_slot)
                  );
                  a_reserved_r[next_slot] <= 1;
                  a_write_r <= next_slot == 8 ? 0 : next_slot + 1'b1;
                  if (next_column + 1'b1 == l_r) begin
                    a_column_r <= 0;  a_row_r <= next_row + 1'b1;
                  end else begin
                    a_column_r <= next_column + 1'b1;  a_row_r <= next_row;
                  end
                  batch_size_r <= 2;
                end else batch_size_r <= 1;
              end
              selected_r <= 0;
              sample_word_r <= 0;
              producer <= P_CMD;
            end else if (s2_next_r < k_r) begin
              descriptor_r[0] <= secret_descriptor(int'(s2_next_r), 1);
              s2_next_r <= s2_next_r + 1'b1;
              batch_size_r <= 1;
              selected_r <= 0;
              sample_word_r <= 0;
              producer <= P_CMD;
            end
          end
        end
        P_CMD:
        if (service_i.sample.ready) begin
          sample_word_r <= 0;
          producer <= P_FEED;
        end
        P_FEED:
        if (sample_source_ready) begin
          if (sample_word_r == (current.kind == 1 ? 4 : 8)) begin
            if (selected_r + 2'd1 == batch_size_r) producer <= P_WAIT;
            else begin
              selected_r <= 1;
              producer   <= P_CMD;
            end
          end else sample_word_r <= sample_word_r + 1'b1;
        end
        P_WAIT: producer <= P_IDLE;
        default: producer <= P_IDLE;
      endcase
      if (LOCAL_CONTROL ? sample_event_r : sample_take) begin
        logic matched;
        matched = 0;
        for (int i = 0; i < 2; i++)
        if (LOCAL_CONTROL ? sample_event_mask_r[i] : sample_match[i]) begin
          matched = 1;
          case (outstanding_sample_r[i].kind)
            0: s1_ready_r[outstanding_sample_r[i].index] <= 1;
            1: a_ready_r[outstanding_sample_r[i].slot] <= 1;
            2: s2_ready_r[outstanding_sample_r[i].index] <= 1;
          endcase
        end
        if (!matched || (!LOCAL_CONTROL && service_i.sample.done_code != 0)) begin
          fault_o <= 1;
          state <= HALT;
          done_code_o <= 2;
        end
      end
      if (LOCAL_CONTROL && sample_take && sample_bad) begin
        fault_o <= 1;
        done_code_o <= 2;
      end
      case (row_process)
        ROW_IDLE: if (state == INV_RUN && service_i.ntt.done_valid) begin
          process_row_r <= row_r;
          row_process <= ROW_WAIT_S2;
        end
        ROW_WAIT_S2: if (s2_ready_r[process_row_r]) row_process <= ROW_CMD;
        ROW_CMD: if (service_o.poly_process.valid && service_i.poly_process.ready)
          row_process <= ROW_RUN;
        ROW_RUN: if (service_i.poly_process.done_valid) row_process <= ROW_IDLE;
        default: row_process <= ROW_IDLE;
      endcase
      case (state)
        IDLE:
        if (start_valid_i) begin
          level_r <= start_param_i;
          id_r <= start_id_i;
          id_high_plus_one_r <= start_id_i[15:8] + 8'd1;
          id_high_plus_two_r <= start_id_i[15:8] + 8'd2;
          public_hash_id_r <= start_id_i + 16'd1024;
          k_r <= rows(start_param_i);  l_r <= columns(start_param_i);
          pk_words <= public_words(rows(start_param_i));  sk_words <= secret_words(start_param_i, rows(start_param_i), columns(start_param_i));
          done_code_o <= start_param_i == 3 ? 1 : 0;
          state <= start_param_i == 3 ? REPORT : SEED_CMD;
          producer <= P_IDLE;
          s1_next_r <= 0;  s2_next_r <= 0;
          a_row_r <= 0;  a_column_r <= 0;
          a_write_r <= 0;  a_read_r <= 0;
          transform_r <= 0;
          row_r <= 0;
          s1_ready_r <= 0;  s2_ready_r <= 0;
          a_ready_r <= 0;
          a_reserved_r <= 0;
          s1_credit_r <= 0;
          secret_phase_r <= 1;
          released_prev_r <= 0;
          raw_count_r <= 0;
          seed_word_r <= 0;
          key_index_o <= 0;
          tr_count_r <= 0;
          prefix_state <= PREFIX_IDLE;
          hash_retired_r <= 0;
          bank_retired_r <= 0;
          pk_source_index_r <= 0;
          hash_sent_r <= 0;
          section_r <= 0;
        end
        SEED_CMD: if (service_i.raw.ready) state <= SEED_FEED;
        SEED_FEED:
        if (raw_source_ready) begin
          if (seed_word_r == 4) state <= SEED_WAIT;
          else seed_word_r <= seed_word_r + 1'b1;
        end
        SEED_WAIT: if (service_i.raw.done_valid && service_o.raw.done_ready) state <= S1_READY;
        S1_READY: if (s1_ready_r[transform_r]) state <= S1_CMD;
        S1_CMD: if (service_i.ntt.ready) state <= S1_RUN;
        S1_RUN:
        if (service_i.ntt.done_valid) begin
          if (transform_r + 1'b1 == l_r) begin
            secret_phase_r <= 0;
            state <= TERM_READY;
          end else begin
            transform_r <= transform_r + 1'b1;
            state <= S1_READY;
          end
        end
        TERM_READY: if (a_ready_r[a_read_r]) state <= TERM_CMD;
        TERM_CMD: if (service_i.ntt.ready) state <= TERM_RUN;
        TERM_RUN: begin
          if (service_i.ntt.row_term_retired) begin
            a_reserved_r[a_read_r] <= 0;
            a_ready_r[a_read_r] <= 0;
            a_read_r <= a_read_r == 8 ? 0 : a_read_r + 1'b1;
          end
          if (service_i.ntt.done_valid) state <= INV_CMD;
        end
        INV_CMD: if (service_o.ntt.valid && service_i.ntt.ready) state <= INV_RUN;
        INV_RUN:
        if (service_i.ntt.done_valid) begin
          if (row_r + 1'b1 == k_r) state <= FINAL_ROW;
          else begin
            row_r <= row_r + 1'b1;
            state <= TERM_READY;
          end
        end
        FINAL_ROW:
        if (row_process == ROW_IDLE && (prefix_state == PREFIX_IDLE || prefix_state == PREFIX_DONE))
          state <= PK_MEM_CMD;
        PK_MEM_CMD:
        if (service_i.bank.command_ready[0]) begin
          state <= prefix_state == PREFIX_DONE ? PK_BODY : PK_HASH_CMD;
          header_r <= 0;
        end
        PK_HASH_CMD: if (service_i.raw.ready) state <= PK_HEADER;
        PK_HEADER:
        if (source_fire) begin
          if (header_r == 3) state <= PK_BODY;
          else header_r <= header_r + 1'b1;
        end
        PK_BODY: if (source_fire && pk_source_index_r + 10'd1 == pk_words) state <= PK_DRAIN;
        PK_DRAIN:
        if (hash_retired_r && bank_retired_r && !service_i.sample.active) begin
          state <= SK_HEADER;
          header_r <= 0;
          key_index_o <= 0;
        end
        SK_HEADER:
        if (key_ready_i) begin
          if (header_r == 15) begin
            section_r <= 1;
            poly_r <= 0;
            state <= SK_FIELD_CMD;
          end else header_r <= header_r + 1'b1;
        end
        SK_FIELD_CMD: if (compact_cmd ? service_i.bank.command_ready[0] :
                                        service_i.poly_process.ready) state <= SK_FIELD_STREAM;
        SK_FIELD_STREAM:
        if (sk_field_done) begin
          if (poly_r + 1'b1 == (section_r == 1 ? l_r : k_r)) begin
            if (section_r == 3) state <= REPORT;
            else begin
              section_r <= section_r + 1'b1;
              poly_r <= 0;
              state <= SK_FIELD_CMD;
            end
          end else begin
            poly_r <= poly_r + 1'b1;
            state  <= SK_FIELD_CMD;
          end
        end
        REPORT: if (done_ready_i) state <= IDLE;
        HALT: state <= HALT;
        default: state <= IDLE;
      endcase
      // Real child failures require coordinated reset;fixed stale RAM words
      // are never made public after an internal protocol/arithmetic failure.
      // Bad secret data raises the existing fault register on the detection
      // edge. The output is quarantined immediately, and fault_o parks the FSM.
      if (compact_bad_data) begin
        fault_o <= 1;
        done_code_o <= 2;
      end
      if(state!=IDLE && state!=REPORT && (compact_bad_read || service_i.sample.fault ||
        ((state == PK_DRAIN || prefix_drain) && service_i.bank.done_valid[0][1] &&
         service_i.bank.done_error[0][1]) ||
        (service_i.ntt.done_valid && service_o.ntt.done_ready && service_i.ntt.done_code!=0) ||
        (service_i.poly_process.done_valid && service_o.poly_process.done_ready && service_i.poly_process.done_code!=0)))begin
        fault_o <= 1;
        done_code_o <= 2;
        state <= HALT;
      end
      if (fault_o) begin
        state <= HALT;
        prefix_state <= PREFIX_IDLE;
      end
    end
  end
endmodule
`default_nettype wire
