// Passive sampling and protocol checks;never reads expected results.
class dilithium_monitor extends uvm_monitor;
  `uvm_component_utils(dilithium_monitor)
  virtual dilithium_if vif;
  dilithium_config cfg;
  bit observe_seed, rejected_command;
  string active_test;
  typedef struct packed {
    logic [1:0] op, level;
    logic [15:0] id, message_len, signature_len;
    logic [8:0] context_len;
    logic [255:0] seed, rnd;
    logic internal_message;
  } command_pins_t;
  command_pins_t accepted_pins, held_completion_pins;
  bit command_changed;
  int blocked_start_cycles;
  int kg_rows, kg_columns, kg_ntt_steps;
  // KG-C11 / KG-P10 / KG-A14: Keep evidence from the actual handshakes.
  int reset_offers = 0, kg_inverse_count, kg_add_commands;
  logic [255:0] reset_seed;
  bit kg_ready_before_valid, kg_key_started, kg_inverse_pending;
  bit [5:0] kg_key_stalls;
  int reset_epoch = 0, kg_reuse_epoch, kg_busy_pulses, kg_pre_commands;
  bit kg_waiting_successor, kg_pre_pending;
  command_pins_t kg_successor;
  // KG-M02: One independent lifetime and word map per physical slot.
  typedef enum {SLOT_FREE, SLOT_FILL, SLOT_READY, SLOT_READ} slot_state_e;
  slot_state_e kg_slots[16];
  bit [63:0] kg_a_written[16], kg_a_read_words;
  logic [91:0] kg_a_memory[16][64];
  int kg_a_issued, kg_a_completed;
  bit kg_a_active;
  int kg_slot_ordinal[16];
  int arithmetic_counts[4];
  bit sg_row_overlap_seen;
  int kg_fork_words, kg_host_first, kg_hash_first, kg_double_stalls;
  bit kg_host_seen, kg_hash_seen, kg_fork_held, kg_both_this_word, kg_both_last;
  logic [63:0] kg_fork_snapshot;
  int kg_memory_words[4][2], kg_process_steps, kg_secret_jobs, kg_compact_reads;
  int kg_pk_read_words;
  int kg_sign_offers, kg_verify_offers;
  int sg_input_frames, sg_frame_words;
  bit [3:0] sg_noisy_gaps;
  bit sg_noisy_tail;
  bit sg_extra_key_seen;
  bit sg_ready_at_start, sg_ready_always, sg_sig_was_held;
  int sg_sig_pause_runs, sg_first_sig_hold;
  int sg_signature_word_wait;
  longint unsigned sg_last_input_cycle;
  int kg_raw_commands, kg_raw_completions;
  logic [15:0] kg_live_raw_id;
  bit kg_sample_seen[int], kg_sample_pending[int];
  uvm_analysis_port #(dilithium_transaction) observed;
  longint unsigned cycle = 0, start_cycle, first_done;
  int serial = 0, active_op, peak, iw, ow, dw;
  longint unsigned hc, nc, pc;
  bit
      active = 0,
      acked = 0,
      was_reset = 1,
      seen_done = 0,
      held_key = 0,
      held_sig = 0,
      held_in = 0,
      held_done = 0;
  bit [95:0] key_snapshot;
  bit [94:0] sig_snapshot;
  bit [84:0] in_snapshot;
  bit [76:0] done_snapshot;
  bit inject = 0, injected = 0;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    observed = new("observed", this);
  endfunction
  // KG-A12 BEGIN: Compare accepted commands against the expected row schedule.
  function void check_keygen_ntt();
    int term, column;
    dilithium_pkg::ntt_request_t cmd = vif.kg_ntt;
    if (kg_ntt_steps >= kg_columns + 2*kg_rows)
      `uvm_fatal("KG-A12", "Extra NTT command")
    if (kg_ntt_steps < kg_columns) begin
      if ({cmd.op, cmd.accumulate, cmd.a_bank, cmd.d_bank, cmd.a_base, cmd.d_base} !==
          {2'd3, 1'b0, 2'(kg_ntt_steps[1]), 2'd2, 10'(64*kg_ntt_steps), 10'(64*kg_ntt_steps)})
        `uvm_fatal("KG-A12", "Incorrect Pre-NTT command before row multiplication")
    end else begin
      term = kg_ntt_steps - kg_columns;
      column = term % 2;
      if (column == 1) begin
        if ({cmd.op, cmd.accumulate, cmd.a_bank, cmd.d_bank, cmd.a_base, cmd.d_base} !==
            {2'd1, 1'b0, 2'd1, 2'd0, 10'd0, 10'd960})
          `uvm_fatal("KG-A12", "Expected inverse NTT after the final term")
      end else begin
        int matrix_slot = (term / 2 * kg_columns) % 9;
        if ({cmd.op, cmd.accumulate, cmd.row_terms, cmd.a_bank, cmd.b_bank, cmd.c_bank, cmd.d_bank,
             cmd.a_base, cmd.b_base, cmd.c_base, cmd.d_base} !==
            {2'd2, 1'b0, 4'(kg_columns), 2'd3, 2'd2, 2'd1, 2'd1,
             10'(matrix_slot*64), 10'd0, 10'd0, 10'd0})
          `uvm_fatal("KG-A12", $sformatf("Wrong multiply-add command for row %0d", term / 2))
      end
    end
    kg_ntt_steps++;
  endfunction
  // KG-A12 END

  // KG-C06 BEGIN: Match each completion to an issued ID and sampler core.
  function void check_keygen_ids();
    if ($isunknown({vif.kg_raw_take, vif.kg_raw_done, vif.seed_output,
                    vif.kg_sample_take, vif.kg_sample_done}))
      `uvm_fatal("KG-C06", "Unknown internal handshake")
    if (vif.kg_raw_take) begin
      logic [15:0] wanted = accepted_pins.id + (kg_raw_commands == 0 ? 16'd0 : 16'd1024);
      if (kg_raw_commands >= 2 || kg_raw_commands != kg_raw_completions ||
          vif.kg_raw_id !== wanted)
        `uvm_fatal("KG-C06", "Unexpected raw hash command ID")
      kg_live_raw_id = wanted;
      kg_raw_commands++;
    end
    if (vif.seed_output && (kg_raw_commands == kg_raw_completions ||
                           vif.seed_output_id !== kg_live_raw_id))
      `uvm_fatal("KG-C06", "Unexpected raw hash data ID")
    if (vif.kg_raw_done) begin
      if (kg_raw_commands == kg_raw_completions || vif.kg_raw_done_id !== kg_live_raw_id)
        `uvm_fatal("KG-C06", "Unexpected raw hash completion ID")
      kg_raw_completions++;
    end
    if (vif.kg_sample_take) begin
      int id = int'(vif.kg_sample_id);
      int suffix = (id - int'(accepted_pins.id)) & 16'hffff;
      int matrix = suffix - 256;
      bit secret_ok = suffix >= 16 && suffix < 16 + kg_rows + kg_columns;
      bit matrix_ok = matrix >= 0 && matrix / 16 < kg_rows && matrix % 16 < kg_columns;
      if ($isunknown({vif.kg_sample_id, vif.kg_sample_core}) ||
          !(secret_ok || matrix_ok) || kg_sample_seen.exists(id))
        `uvm_fatal("KG-C06", $sformatf("Unexpected or duplicate sampler command ID %04h", id))
      kg_sample_seen[id] = 1;
      kg_sample_pending[id] = vif.kg_sample_core;
    end
    if (vif.kg_sample_done) begin
      int id = int'(vif.kg_sample_done_id);
      if ($isunknown({vif.kg_sample_done_id, vif.kg_sample_done_core}) ||
          !kg_sample_pending.exists(id) || kg_sample_pending[id] !== vif.kg_sample_done_core)
        `uvm_fatal("KG-C06", $sformatf("Unexpected sampler completion ID or core %04h", id))
      kg_sample_pending.delete(id);
    end
  endfunction
  // KG-C06 END

  // KG-M02 / SG-A05 BEGIN: Check each slot from sampling to its final NTT read.
  function void check_matrix_slots();
    int ring = (active_test == "SG-A05" && accepted_pins.level == 2) ? 16 : 9;
    int id_offset = active_test == "SG-A05" ? 1024 : 256;
    if (vif.kg_sample_take && vif.kg_sample.mode == 0) begin
      int slot = kg_a_issued % ring;
      int wanted_id = int'(accepted_pins.id) + id_offset +
          16 * (kg_a_issued / kg_columns) + (kg_a_issued % kg_columns);
      if (kg_a_issued >= kg_rows*kg_columns || kg_slots[slot] != SLOT_FREE ||
          {vif.kg_sample.bank, vif.kg_sample.base, vif.kg_sample.id} !==
          {2'd3, 10'(64*slot), 16'(wanted_id)})
        `uvm_fatal("KG-M02", "Wrong matrix slot or row/column, or slot overwritten while live")
      kg_slots[slot] = SLOT_FILL;
      kg_a_written[slot] = 0;
      kg_slot_ordinal[slot] = kg_a_issued;
      kg_a_issued++;
    end
    for (int port = 0; port < 2; port++) begin
      if (vif.kg_a_write[port]) begin
        int address = int'(vif.kg_a_write_address[port]);
        int slot = address / 64;
        int word = address % 64;
        if ($isunknown({vif.kg_a_write_address[port], vif.kg_a_write_data[port]}) ||
            slot >= ring || kg_slots[slot] != SLOT_FILL || kg_a_written[slot][word])
          `uvm_fatal("KG-M02", "Unexpected physical matrix write")
        kg_a_written[slot][word] = 1;
        kg_a_memory[slot][word] = vif.kg_a_write_data[port];
        if (active_test inside {"KG-A03", "SG-A05"})
          publish(KG_MATRIX_WORD, port, 64*kg_slot_ordinal[slot] + word);
      end
    end
    if (vif.kg_sample_done) begin
      int matrix = ((int'(vif.kg_sample_done_id) - int'(accepted_pins.id)) & 'hffff) - id_offset;
      if (matrix >= 0) begin
        int ordinal = (matrix / 16)*kg_columns + matrix % 16;
        int slot = ordinal % ring;
        if (matrix % 16 >= kg_columns || ordinal >= kg_a_issued || ordinal < kg_a_completed ||
            kg_slots[slot] != SLOT_FILL || kg_a_written[slot] != '1)
          `uvm_fatal("KG-M02", "Matrix completion before all 64 words were written")
        kg_slots[slot] = SLOT_READY;
      end
    end
    if (vif.kg_a_read_start) begin
      int slot = kg_a_completed % ring;
      if (kg_a_active || kg_slots[slot] != SLOT_READY ||
          vif.kg_a_read_base !== 10'(64*slot))
        `uvm_fatal("KG-M02", "NTT used a wrong or unready matrix slot")
      kg_a_active = 1;
      kg_slots[slot] = SLOT_READ;
      kg_a_read_words = 0;
    end
    for (int port = 0; port < 2; port++) begin
      if (vif.kg_a_read[port]) begin
        int address = int'(vif.kg_a_read_address[port]);
        int slot = kg_a_completed % ring;
        int word = address % 64;
        if (!kg_a_active || $isunknown(vif.kg_a_read_address[port]) ||
            address / 64 != slot || kg_a_read_words[word] ||
            vif.kg_a_read_data[port] !== kg_a_memory[slot][word])
          `uvm_fatal("KG-M02", "Missing, duplicate or overwritten matrix data")
        kg_a_read_words[word] = 1;
      end
    end
    if (kg_a_active && vif.kg_a_read_done) begin
      if (kg_a_read_words != '1)
        `uvm_fatal("KG-M02", "Matrix slot released before all 64 words were read")
      kg_slots[kg_a_completed % ring] = SLOT_FREE;
      kg_a_completed++;
      kg_a_active = 0;
    end
  endfunction
  // KG-M02 / SG-A05 END

  // SG-A06 / SG-A09 / VF-A02 BEGIN: Send accepted arithmetic transfers for checking.
  function void publish_arithmetic(int stream, int index, logic [91:0] word_data);
    dilithium_transaction e = new("arithmetic_transfer");
    e.kind = ARITH_WORD;
    e.serial = serial;
    e.detail = stream;
    e.index = index;
    e.seed_observation = 1024'(word_data);
    observed.write(e);
  endfunction

  function void observe_arithmetic();
    int ntt_base = (arithmetic_counts[1] / 64) * 64;
    if (vif.arithmetic_take[0])
      publish_arithmetic(0, arithmetic_counts[0]++, vif.arithmetic_data[0]);
    for (int port = 0; port < 2; port++) begin
      if (vif.arithmetic_take[port + 1]) begin
        publish_arithmetic(1, ntt_base + int'(vif.arithmetic_ntt_index[port]),
                           vif.arithmetic_data[port + 1]);
        arithmetic_counts[1]++;
      end
    end
    if (vif.arithmetic_take[3])
      publish_arithmetic(2, arithmetic_counts[2]++, vif.arithmetic_data[3]);
    if (active_test == "SG-A06" && vif.arithmetic_take[4])
      publish_arithmetic(3, arithmetic_counts[3]++, vif.arithmetic_data[4]);
  endfunction
  // SG-A06 / SG-A09 / VF-A02 END

  // KG-P04 / KG-P05 / KG-P06 BEGIN: Count actual deliveries to both receivers.
  function void check_public_fork();
    if (kg_fork_held && (!vif.kg_fork_valid || vif.kg_fork_data !== kg_fork_snapshot))
      `uvm_fatal(active_test, "Public-key source changed before both receivers took the word")
    if (vif.kg_fork_valid) begin
      bit host_fire = vif.key_valid_o && vif.key_ready_i;
      if (int'(vif.key_index_o) != kg_fork_words + int'(kg_host_seen) ||
          kg_fork_words >= keygen_key_words(int'(accepted_pins.level), 0))
        `uvm_fatal(active_test, "Public-key source skipped or repeated a slot")
      if (host_fire) begin
        if (kg_host_seen || vif.key_data_o !== vif.kg_fork_data)
          `uvm_fatal(active_test, "Caller received duplicate or incorrect source data")
        if (vif.kg_block_hash && !kg_hash_seen) kg_host_first++;
        kg_host_seen = 1;
      end
      if (vif.kg_fork_hash_take) begin
        if (kg_hash_seen || vif.kg_block_hash)
          `uvm_fatal(active_test, "Hash admitted a duplicate or blocked source word")
        if (!vif.key_ready_i && !kg_host_seen) kg_hash_first++;
        kg_hash_seen = 1;
      end
      if (!vif.key_ready_i && vif.kg_block_hash) begin
        kg_both_this_word = 1;
        if (vif.key_last_o) kg_both_last = 1;
      end
      kg_fork_held = !vif.kg_fork_retire;
      kg_fork_snapshot = vif.kg_fork_data;
      if (vif.kg_fork_retire) begin
        if (!kg_host_seen || !kg_hash_seen)
          `uvm_fatal(active_test, "Public-key word retired before both deliveries")
        if (kg_both_this_word) kg_double_stalls++;
        kg_fork_words++;
        kg_host_seen = 0;
        kg_hash_seen = 0;
        kg_both_this_word = 0;
      end
    end
    if (vif.kg_hash_input_take) begin
      if ($isunknown(vif.kg_hash_input_data))
        `uvm_fatal(active_test, "Unknown hash input word")
      publish(KG_HASH_WORD);
    end
  endfunction
  // KG-P04 / KG-P05 / KG-P06 END

  // KG-M01 BEGIN: Check address bounds and total words by bank and direction.
  function void check_keygen_memory();
    for (int port = 0; port < 2; port++) begin
      if (vif.kg_memory_take[port]) begin
        if ($isunknown(vif.kg_memory.mask[port]) || vif.kg_memory.mask[port] == 0)
          `uvm_fatal("KG-M01", "Invalid memory command mask")
        for (int bank = 0; bank < 4; bank++) begin
          if (vif.kg_memory.mask[port][bank]) begin
            int base = int'(vif.kg_memory.base[port][bank]);
            int words = int'(vif.kg_memory.words[port][bank]);
            int mode = int'(vif.kg_memory.mode[port][bank]);
            bit wr = vif.kg_memory.write[port][bank];
            int high_address;
            if ($isunknown({vif.kg_memory.base[port][bank], vif.kg_memory.words[port][bank],
                            vif.kg_memory.mode[port][bank], vif.kg_memory.write[port][bank]}) ||
                words <= 0)
              `uvm_fatal("KG-M01", "Unknown or empty physical descriptor")
            case (mode)
              0: high_address = base + words - 1;
              1: high_address = base + 2*(words - 1);
              2: high_address = base + 7;
              default: high_address = base + 15;
            endcase
            if (high_address >= 1024)
              `uvm_fatal("KG-M01", "Physical descriptor exceeds bank bounds")
            if (bank <= 1 && mode == 2 && !wr) begin
              int index = base / 64;
              if (words != 32 || index >= kg_columns || bank != int'(index[1]) ||
                  base % 64 != 8*port)
                `uvm_fatal("KG-M01", "Wrong Pre-NTT source span or alternating bank")
            end else if (bank <= 1 && mode == 0 && !wr && words == 16) begin
              int compact_base = kg_compact_reads < kg_columns ? 64*kg_compact_reads :
                                 448+64*(kg_compact_reads-kg_columns);
              int compact_bank = kg_compact_reads < kg_columns ? int'(kg_compact_reads[1]) : 0;
              if (port != 0 || bank != compact_bank || base != compact_base ||
                  kg_compact_reads >= kg_columns+kg_rows)
                `uvm_fatal("KG-M01", "Wrong direct compact secret read")
              kg_compact_reads++;
            end else case (bank)
              0: begin
                if (mode == 2 && wr) begin
                  if (base != 0 || !(words inside {16,32}))
                    `uvm_fatal("KG-M01", "Wrong compact secret write span")
                end else if (mode == 3 && !wr) begin
                  if (words != 64 || base % 64 != 0 || base < 448 || base >= 448+64*kg_rows)
                    `uvm_fatal("KG-M01", "Wrong compact s2 input to row rounding")
                end else if (mode != 0 || (wr ? (!(base inside {960,992}) || words != 32) :
                                                        (base != 960 || words != 64)))
                  `uvm_fatal("KG-M01", "Wrong inverse scratch span")
              end
              1: begin
                if (base >= 576) begin
                  if (mode != 0 || port != 0 ||
                      (wr ? ((base-576) % 40 != 0 || base >= 576+40*kg_rows || words != 40) :
                            (base != 576 + kg_pk_read_words || kg_pk_read_words + words > 40*kg_rows)))
                    `uvm_fatal("KG-M01", "Wrong packed t1 span or port")
                  if (!wr) kg_pk_read_words += words;
                end else if (mode == 2 && wr) begin
                  if (base != 0 || port != 1 || !(words inside {16,32,64*kg_columns}))
                    `uvm_fatal("KG-M01", "Wrong row accumulator reservation")
                end else if (mode == 1 && !wr) begin
                  if (!(base inside {0,1}) || words != 32)
                    `uvm_fatal("KG-M01", "Wrong inverse source stride")
                end else if (mode != 0 || base != 0 || words != 64)
                  `uvm_fatal("KG-M01", "Wrong accumulator span")
              end
              2: begin
                if (base >= 512) begin
                  if (mode != 0 || words != 64 || base % 64 != 0 ||
                      base >= 512+64*kg_rows || port != (wr ? 1 : 0))
                    `uvm_fatal("KG-M01", "Wrong t0 span or port")
                end else if (base >= 64*kg_columns ||
                    (wr ? (mode != 1 || words != 32 || !(base % 64 inside {0,1})) :
                          (mode != 0 || words != 64 || base % 64 != 0)))
                  `uvm_fatal("KG-M01", "Wrong transformed-secret span")
              end
              3: begin
                if (mode == 2 && wr) begin
                  // Rolling matrix writes reserve sixteen addressed words.
                  // Total word accounting below still requires every word.
                  if (base != 0 || words != 16)
                    `uvm_fatal("KG-M01", "Wrong matrix write span")
                end else if (mode != 0 || wr || base >= 576 || base % 64 != 0 || words != 64)
                  `uvm_fatal("KG-M01", "Wrong matrix read span")
              end
            endcase
            kg_memory_words[bank][wr] += words;
          end
        end
      end
    end
    if (vif.kg_sample_take && vif.kg_sample.mode == 1) begin
      int slot = ((int'(vif.kg_sample.id) - int'(accepted_pins.id)) & 'hffff) - 16;
      int base = slot < kg_columns ? 64*slot : 448+64*(slot-kg_columns);
      int bank = slot < kg_columns ? int'(slot[1]) : 0;
      if (slot < 0 || slot >= kg_columns + kg_rows || int'(vif.kg_sample.bank) != bank ||
          vif.kg_sample.base != base)
        `uvm_fatal("KG-M01", "Wrong s1/s2 sampler address")
      kg_secret_jobs++;
    end
    if (vif.kg_process_take) begin
      dilithium_pkg::process_request_t cmd = vif.kg_process;
      int row_index = kg_process_steps;
      int pack_index = kg_process_steps - kg_rows;
      if (pack_index < 0) begin
        if ({cmd.op, cmd.a_bank, cmd.a_base, cmd.b_enable, cmd.b_compact, cmd.b_bank, cmd.b_base,
             cmd.low_enable, cmd.d_bank, cmd.d_base, cmd.pack_enable, cmd.pack_store,
             cmd.h_bank, cmd.h_base} !==
            {dilithium_pkg::PROC_ADD_P2R, 2'd0, 10'd960, 1'b1, 1'b1, 2'd0,
             10'(448+64*row_index), 1'b1, 2'd2, 10'(512+64*row_index), 1'b1, 1'b1,
             2'd1, 10'(576+40*row_index)})
          `uvm_fatal("KG-M01", "Wrong fused row operands or t1/t0 destinations")
      end else begin
        int base = 512+64*pack_index;
        if (pack_index >= kg_rows ||
            {cmd.op, cmd.a_bank, cmd.a_base, cmd.a_compact, cmd.pack_enable, cmd.pack_store} !==
            {dilithium_pkg::PROC_PACK, 2'd2, 10'(base), 1'b0, 1'b1, 1'b0})
          `uvm_fatal("KG-M01", "Wrong t0 pack source")
      end
      kg_process_steps++;
    end
  endfunction
  // KG-M01 END
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual dilithium_if)::get(this, "", "vif", vif))
      `uvm_fatal("VIF", "Missing interface")
    if (!uvm_config_db#(dilithium_config)::get(this, "", "cfg", cfg))
      `uvm_fatal("CFG", "Missing monitor configuration")
    inject = $test$plusargs("DILITHIUM_INJECT_BAD_KEY");
  endfunction
  function command_pins_t command_pins();
    return {vif.start_op_i, vif.start_param_i, vif.start_id_i, vif.start_message_len_i,
            vif.start_signature_len_i, vif.start_context_len_i, vif.start_seed_i,
            vif.start_rnd_i, vif.start_internal_message_i};
  endfunction
  function void publish(event_e kind, int core = 0, int word = 0);
    dilithium_transaction e = dilithium_transaction::type_id::create("observed_event");
    e.kind = kind;
    e.cycle = cycle;
    e.serial = serial;
    e.op = active_op;
    e.bank_ports = vif.bank_ports;
    e.datapath_idle = vif.datapath_idle;
    e.peak = peak;
    e.input_wait = iw;
    e.output_wait = ow;
    e.done_wait = dw;
    e.latency = first_done - start_cycle;
    e.ack_latency = cycle - start_cycle;
    e.hash_cycles = hc;
    e.ntt_cycles = nc;
    e.process_cycles = pc;
    case (kind)
      START: begin
        e.op = vif.start_op_i;
        e.p = vif.start_param_i;
        e.id = vif.start_id_i;
        e.seed = vif.start_seed_i;
        e.rnd = vif.start_rnd_i;
        e.ctx = vif.start_context_len_i;
        e.mlen = vif.start_message_len_i;
        e.siglen = vif.start_signature_len_i;
        e.internal_message = vif.start_internal_message_i;
      end
      SIGN_MU: e.seed_observation = {512'd0, vif.sign_mu};
      VERIFY_MU: e.seed_observation = {512'd0, vif.verify_mu};
      SIGN_MU_WORD, SIGN_DRAIN_WORD: begin
        e.data = vif.sign_drain_data;
        e.index = vif.sign_drain_index;
        e.nbytes = vif.sign_drain_bytes;
        e.last = vif.sign_mu_input_last;
      end
      INPUT_SIGN: begin
        e.data   = vif.sign_input_data_i;
        e.nbytes = vif.sign_input_bytes_i;
        e.index  = vif.sign_input_index_i;
        e.last   = vif.sign_input_last_i;
      end
      INPUT_VERIFY: begin
        e.data   = vif.verify_input_data_i;
        e.nbytes = vif.verify_input_bytes_i;
        e.index  = vif.verify_input_index_i;
        e.last   = vif.verify_input_last_i;
      end
      KEY_WORD: begin
        e.data = vif.key_data_o;
        e.nbytes = vif.key_bytes_o;
        e.index = vif.key_index_o;
        e.last = vif.key_last_o;
        e.id = vif.key_id_o;
        e.key_type = vif.key_type_o;
        if (inject && !injected) begin
          e.data ^= 1;
          injected = 1;
        end
      end
      SIG_WORD: begin
        e.data = vif.signature_data_o;
        e.nbytes = vif.signature_bytes_o;
        e.index = vif.signature_index_o;
        e.last = vif.signature_last_o;
        e.id = vif.signature_id_o;
        e.attempts = vif.sign_attempts_o;
      end
      SIGN_REJECTION: begin
        e.attempts = vif.sign_attempts_o;
        e.detail = vif.sign_rejection_reason;
      end
      RESET: begin
        e.reset_wait = cycle - sg_last_input_cycle - 1;
        e.keygen_reset_snapshot = vif.keygen_reset_snapshot;
      end
      DONE: begin
        e.command_changed = command_changed;
        e.blocked_start_cycles = blocked_start_cycles;
        e.code = vif.done_code_o;
        e.stage = vif.done_stage_o;
        e.detail = vif.done_detail_o;
        e.id = vif.done_id_o;
        e.accept = vif.verify_accept_o;
        e.attempts = vif.sign_attempts_o;
        e.rejections = vif.sign_rejections_o;
        e.nonce = vif.sign_next_nonce_o;
      end
      // KG-A01 / KG-A02 BEGIN: Send internal observations without reading expected values.
      SEED_COMMAND: begin
        e.op = int'(vif.seed_mode);
        e.index = int'(vif.seed_core);
        e.mlen = int'(vif.seed_message_len);
        e.nbytes = int'(vif.seed_output_len);
      end
      SEED_ABSORB: begin
        e.index = core;
        e.nbytes = int'(vif.seed_absorb_bytes[core]);
        e.seed_observation = 1024'(vif.seed_absorb_data[core]);
      end
      SEED_OUTPUT: begin
        e.index = int'(vif.seed_output_core);
        e.id = int'(vif.seed_output_id);
        e.nbytes = int'(vif.seed_output_bytes);
        e.seed_observation = 1024'(vif.seed_output_data);
      end
      SEED_STORED: e.seed_observation = vif.seed_material;
      // KG-A01 / KG-A02 END
      KG_T1_WRITE: begin
        e.index = int'(vif.kg_t1_write_address[core]);
        e.seed_observation = 1024'(vif.kg_t1_write_data[core]);
      end
      KG_T1_READ: begin
        e.index = int'(vif.kg_t1_read_address);
        e.seed_observation = 1024'(vif.kg_t1_read_data);
      end
      KG_ADD_INPUT: begin
        e.index = int'(vif.kg_add_input_tag);
        e.seed_observation = 1024'({vif.kg_add_b, vif.kg_add_a});
      end
      KG_ADD_RESULT: begin
        e.index = int'(vif.kg_add_result_tag);
        e.seed_observation = 1024'(vif.kg_add_data);
      end
      KG_PRE_WORD: begin
        e.index = int'(vif.kg_pre_address[core]);
        e.seed_observation = 1024'(vif.kg_pre_data[core]);
      end
      KG_MATRIX_WORD: begin
        e.index = word;
        e.seed_observation = 1024'(vif.kg_a_write_data[core]);
      end
      KG_HASH_WORD: e.data = vif.kg_hash_input_data;
      default: ;
    endcase
    observed.write(e);
  endfunction
  task run_phase(uvm_phase phase);
    forever begin
      @(posedge vif.clk);
      cycle++;
      if (vif.rst) begin
        if (!was_reset) reset_epoch++;
        // KG-C11 BEGIN: No command or output may escape while reset is asserted.
        if (serial < cfg.cases.size() && cfg.cases[serial].plan_test == "KG-C11" &&
            vif.start_valid_i === 1'b1) begin
          if ({vif.start_ready_o, vif.engine_command, vif.key_valid_o, vif.done_valid_o} !== '0)
            `uvm_fatal("KG-C11", "Reset-time command exposed a handshake")
          reset_seed = vif.start_seed_i;
          reset_offers++;
        end
        // KG-C11 END
        if (!was_reset && active) begin
          if (keygen_reset_test(active_test) &&
              {vif.start_ready_o, vif.key_valid_o, vif.signature_valid_o, vif.done_valid_o} !== '0)
            `uvm_fatal(active_test, "A public transfer escaped during KeyGen reset")
          if (sign_truncation_test(active_test) &&
              {vif.start_ready_o, vif.sign_input_ready_o, vif.signature_valid_o, vif.done_valid_o} !== '0)
            `uvm_fatal(active_test, "A public transfer escaped during reset")
          publish(RESET);
          serial++;
        end
        active = 0;
        acked = 0;
        seen_done = 0;
        held_key = 0;
        held_sig = 0;
        held_in = 0;
        held_done = 0;
        was_reset = 1;
        continue;
      end
      // KG-C11: The first edge outside reset must accept the replacement.
      if (was_reset && reset_offers > 0 &&
          ({vif.start_valid_i, vif.start_ready_o} !== 2'b11 ||
           vif.start_seed_i === reset_seed))
        `uvm_fatal("KG-C11", "Fresh command did not transfer on the first edge after reset")
      was_reset = 0;
      if (!active && serial < cfg.cases.size() && keygen_reset_test(cfg.cases[serial].plan_test) &&
          (vif.key_valid_o || vif.signature_valid_o || vif.done_valid_o || vif.fault_o))
        `uvm_fatal(cfg.cases[serial].plan_test, "Stale output or fault after KeyGen reset")
      // KG-C07 / SG-C14: The successor must stay stable until its first ready edge.
      if (kg_waiting_successor) begin
        if (vif.start_valid_i !== 1'b1 || command_pins() !== kg_successor)
          `uvm_fatal(active_test, "The held successor changed or dropped valid")
        if (vif.start_ready_o) kg_waiting_successor = 0;
      end
      if ($isunknown(
              {
                vif.start_ready_o,
                vif.busy_o,
                vif.done_valid_o,
                vif.key_valid_o,
                vif.signature_valid_o,
                vif.sign_input_ready_o,
                vif.verify_input_ready_o,
                vif.fault_o
              }
          ))
        `uvm_fatal("PROTOCOL", "Unknown handshake/control")
      if (vif.fault_o) `uvm_fatal("PROTOCOL", "Unexpected physical/service fault")
      if ($countones(vif.owners) > 1 || (vif.busy_o && vif.start_ready_o))
        `uvm_fatal("PROTOCOL", "Multiple owners or busy command acceptance")
      if ($isunknown({vif.bank_ports, vif.bank_owners, vif.bank_collision, vif.datapath_idle}))
        `uvm_fatal("PROTOCOL", "Unknown physical bank ownership")
      if (vif.bank_collision != 0)
        `uvm_fatal("PROTOCOL", "Conflicting physical bank accesses")
      if ((vif.start_ready_o || vif.done_valid_o) && (!vif.datapath_idle || vif.bank_ports != 0))
        `uvm_fatal("PROTOCOL", "Publication before physical retirement")
      if(held_key && (!vif.key_valid_o || key_snapshot!=={vif.key_id_o,vif.key_type_o,vif.key_index_o,vif.key_bytes_o,vif.key_last_o,vif.key_data_o}))
        `uvm_fatal("PROTOCOL", "Held key changed")
      if(held_sig && (!vif.signature_valid_o || sig_snapshot!=={vif.signature_id_o,vif.signature_index_o,vif.signature_bytes_o,vif.signature_last_o,vif.signature_data_o}))
        `uvm_fatal("PROTOCOL", "Held signature changed")
      if(held_done && (!vif.done_valid_o || done_snapshot!=={vif.done_id_o,vif.done_code_o,vif.done_stage_o,vif.done_detail_o,vif.verify_accept_o,vif.sign_attempts_o,vif.sign_rejections_o,vif.sign_next_nonce_o}))
        `uvm_fatal("PROTOCOL", "Held completion changed")
      if(held_in && !vif.done_valid_o && (in_snapshot!==(active_op==1?{vif.sign_input_index_i,vif.sign_input_bytes_i,vif.sign_input_last_i,vif.sign_input_data_i}:{vif.verify_input_index_i,vif.verify_input_bytes_i,vif.verify_input_last_i,vif.verify_input_data_i})))
        `uvm_fatal("PROTOCOL", "Held input changed")
      held_key = vif.key_valid_o && !vif.key_ready_i;
      key_snapshot = {
        vif.key_id_o,
        vif.key_type_o,
        vif.key_index_o,
        vif.key_bytes_o,
        vif.key_last_o,
        vif.key_data_o
      };
      held_sig = vif.signature_valid_o && !vif.signature_ready_i;
      sig_snapshot = {
        vif.signature_id_o,
        vif.signature_index_o,
        vif.signature_bytes_o,
        vif.signature_last_o,
        vif.signature_data_o
      };
      held_done = vif.done_valid_o && !vif.done_ready_i;
      done_snapshot = {
        vif.done_id_o,
        vif.done_code_o,
        vif.done_stage_o,
        vif.done_detail_o,
        vif.verify_accept_o,
        vif.sign_attempts_o,
        vif.sign_rejections_o,
        vif.sign_next_nonce_o
      };
      held_in = active_op == 1 ? vif.sign_input_valid_i && !vif.sign_input_ready_o :
                active_op == 2 && vif.verify_input_valid_i && !vif.verify_input_ready_o;
      in_snapshot=active_op==1?{vif.sign_input_index_i,vif.sign_input_bytes_i,vif.sign_input_last_i,vif.sign_input_data_i}:{vif.verify_input_index_i,vif.verify_input_bytes_i,vif.verify_input_last_i,vif.verify_input_data_i};
      if (active && acked && vif.start_ready_o) begin
        publish(RETIRED);
        serial++;
        active = 0;
        acked  = 0;
      end
      if (vif.start_valid_i && vif.start_ready_o) begin
        if (active) `uvm_fatal("PROTOCOL", "Overlapping accepted commands")
        active = 1;
        active_op = vif.start_op_i;
        if (serial >= cfg.cases.size()) `uvm_fatal("PROTOCOL", "Unexpected extra start")
        active_test = cfg.cases[serial].plan_test;
        sg_input_frames = 0;
        sg_frame_words = 0;
        sg_noisy_gaps = '0;
        sg_noisy_tail = 0;
        sg_extra_key_seen = 0;
        sg_ready_at_start = vif.signature_ready_i;
        sg_ready_always = 1;
        sg_sig_was_held = 0;
        sg_sig_pause_runs = 0;
        sg_first_sig_hold = 0;
        sg_signature_word_wait = 0;
        sg_last_input_cycle = cycle;
        // SG-C15: The irrelevant command fields must be exercised at acceptance.
        if (active_test == "SG-C15" && {vif.start_seed_i, vif.start_signature_len_i} !== '1)
          `uvm_fatal("SG-C15", "Missing unrelated fields on accepted Sign command")
        // KG-M07 BEGIN: Keep RAM live across the three differently seeded jobs.
        if (active_test == "KG-M07") begin
          if (vif.start_id_i == 0) kg_reuse_epoch = reset_epoch;
          if (reset_epoch != kg_reuse_epoch ||
              vif.start_param_i !== (vif.start_id_i == 1 ? 2'd0 : 2'd2))
            `uvm_fatal("KG-M07", "Expected 5 -> 2 -> 5 without reset")
          if (vif.start_id_i != 0 && vif.start_seed_i === cfg.cases[serial-1].seed)
            `uvm_fatal("KG-M07", "Memory reuse needs different seeds")
        end
        // KG-M07 END
        if (active_test == "KG-C11" && reset_offers < 2)
          `uvm_fatal("KG-C11", "Expected a held command during reset")
        reset_offers = 0;
        kg_ready_before_valid = 0;
        kg_key_started = 0;
        kg_inverse_pending = 0;
        kg_inverse_count = 0;
        kg_add_commands = 0;
        kg_key_stalls = 0;
        kg_busy_pulses = 0;
        kg_pre_commands = 0;
        kg_pre_pending = 0;
        kg_a_issued = 0;
        kg_a_completed = 0;
        kg_a_active = 0;
        foreach (arithmetic_counts[i]) arithmetic_counts[i] = 0;
        sg_row_overlap_seen = 0;
        foreach (kg_slots[slot]) kg_slots[slot] = SLOT_FREE;
        kg_fork_words = 0;
        kg_host_first = 0;
        kg_hash_first = 0;
        kg_double_stalls = 0;
        kg_host_seen = 0;
        kg_hash_seen = 0;
        kg_fork_held = 0;
        kg_both_this_word = 0;
        kg_both_last = 0;
        kg_process_steps = 0;
        kg_secret_jobs = 0;
        kg_compact_reads = 0;
        foreach (kg_memory_words[bank, wr]) kg_memory_words[bank][wr] = 0;
        kg_pk_read_words = 0;
        accepted_pins = command_pins();
        kg_rows = cfg.cases[serial].p == 0 ? 4 : cfg.cases[serial].p == 1 ? 6 : 8;
        kg_columns = cfg.cases[serial].p == 0 ? 4 : cfg.cases[serial].p == 1 ? 5 : 7;
        kg_ntt_steps = 0;
        kg_sign_offers = 0;
        kg_verify_offers = 0;
        kg_raw_commands = 0;
        kg_raw_completions = 0;
        kg_sample_seen.delete();
        kg_sample_pending.delete();
        command_changed = 0;
        blocked_start_cycles = 0;
        // SG-C12: Header-only fixtures must be rejected before Sign requests data.
        rejected_command = vif.start_op_i == 3 || vif.start_param_i == 3 ||
                           (active_test == "SG-C12" && cfg.cases[serial].first == "-");
        observe_seed = 0;
        foreach (cfg.suites[i])
          if (serial >= cfg.suites[i].first_case &&
              serial < cfg.suites[i].first_case + cfg.suites[i].count)
            observe_seed = cfg.suites[i].name inside {"KG-A01", "KG-A02"};
        start_cycle = cycle;
        first_done = 0;
        seen_done = 0;
        peak = 0;
        iw = 0;
        ow = 0;
        dw = 0;
        hc = 0;
        nc = 0;
        pc = 0;
        publish(START);
      end
      if (active) begin
        // SG-I09: The incomplete job must remain busy without publishing a result.
        if (sign_truncation_test(active_test) && cfg.cases[serial].abort_cycles && cycle > start_cycle) begin
          if ({vif.done_valid_o, vif.signature_valid_o, vif.start_ready_o, vif.busy_o} !== 4'b0001)
            `uvm_fatal(active_test, "The incomplete frame stopped waiting before reset")
          if (vif.sign_input_valid_i && vif.sign_input_ready_o) sg_last_input_cycle = cycle;
        end
        // SG-P04: Track the hold of the word currently offered by the DUT.
        if (active_test == "SG-P04" && held_sig) begin
          sg_signature_word_wait++;
          if (vif.done_valid_o)
            `uvm_fatal("SG-P04", "Completion while a signature word is stalled")
        end
        // SG-P07: Measure the actual readiness pattern and the first-word hold.
        if (active_test == "SG-P07" && cycle > start_cycle && !seen_done) begin
          sg_ready_always &= vif.signature_ready_i;
          if (held_sig && !sg_sig_was_held) sg_sig_pause_runs++;
          if (held_sig && vif.signature_index_o == 0) sg_first_sig_hold++;
          sg_sig_was_held = held_sig;
        end
        // SG-I05: Require the surplus word to actually reach a blocked input.
        if (active_test == "SG-I05" && vif.sign_input_valid_i && !vif.sign_input_ready_o &&
            vif.sign_input_data_i == 64'hfedc_ba98_7654_3210 && vif.sign_input_last_i &&
            vif.sign_input_index_i == size_bytes(cfg.cases[serial].first) / 8)
          sg_extra_key_seen = 1;
        // SG-I06: Forward each drained word and the observed SHAKE completion.
        if (active_test == "SG-I06") begin
          if (vif.sign_drain_word) publish(SIGN_DRAIN_WORD);
          if (vif.sign_drain_done) publish(SIGN_DRAIN_DONE);
        end
        // SG-C10 / SG-C11: Send the digest sample before checking the final signature.
        if (sign_mu_test(active_test) && vif.sign_mu_take) publish(SIGN_MU);
        // VF-C02 / VF-C09 / VF-C12: Send the finished digest to the scoreboard.
        if (verify_mu_test(active_test) && vif.verify_mu_take) publish(VERIFY_MU);
        // SG-C06: Forward the exact bytes offered to the message hash.
        if (active_test == "SG-C06" && vif.sign_mu_input_take) publish(SIGN_MU_WORD);
        // KG-P08 BEGIN: Count only the six observed hold points.
        if (active_test == "KG-P08" && held_key) begin
          int words = keygen_key_words(int'(accepted_pins.level), vif.key_type_o);
          int offset = vif.key_type_o ? 3 : 0;
          if (vif.done_valid_o) `uvm_fatal("KG-P08", "Completion while a key word is held")
          case (int'(vif.key_index_o))
            0: kg_key_stalls[offset] = 1;
            words / 2: kg_key_stalls[offset + 1] = 1;
            words - 1: kg_key_stalls[offset + 2] = 1;
            default: `uvm_fatal("KG-P08", "Stall at an unplanned key index")
          endcase
        end
        // KG-P08 END
        // KG-C07 / SG-C14 BEGIN: Distinguish the busy pulse from the held request.
        if (active_test inside {"KG-C07", "SG-C14"} && !accepted_pins.id[0] &&
            cycle > start_cycle && vif.busy_o && vif.start_valid_i && !vif.start_ready_o) begin
          if (vif.start_id_i == cfg.cases[serial + 1].id) begin
            if (kg_busy_pulses != 1)
              `uvm_fatal(active_test, "Missing or repeated busy pulse")
            if (!kg_waiting_successor) kg_successor = command_pins();
            kg_waiting_successor = 1;
          end else kg_busy_pulses++;
        end
        // KG-C07 END
        if ((active_test inside {"KG-M02", "KG-A03", "KG-M01"}) ||
            (active_test == "SG-A05" && vif.sg_matrix_live))
          check_matrix_slots();
        if ((active_test == "SG-A06" && !vif.challenge_phase) ||
            ((active_test inside {"SG-A09", "VF-A02"}) && vif.challenge_phase))
          observe_arithmetic();
        if (active_test == "SG-A06" && vif.sg_row_overlap) sg_row_overlap_seen = 1;
        if (active_test == "KG-M01") check_keygen_memory();
        if (keygen_fork_test(active_test)) begin
          check_public_fork();
          if (cycle - start_cycle > 100000)
            `uvm_fatal(active_test, $sformatf("Public-key fork timeout after word %0d", kg_fork_words))
        end
        // KG-A09 BEGIN: Require Pre-NTT for all s1 polynomials and observe bank 2.
        if (active_test == "KG-A09") begin
          if (vif.kg_ntt_take && (kg_pre_commands < kg_columns || vif.kg_ntt.op == 3)) begin
            if (kg_pre_pending || kg_pre_commands >= kg_columns ||
                {vif.kg_ntt.op, vif.kg_ntt.a_bank, vif.kg_ntt.d_bank, vif.kg_ntt.a_base,
                 vif.kg_ntt.d_base} !== {2'd3, 2'(kg_pre_commands[1]), 2'd2, 10'(64*kg_pre_commands),
                                         10'(64*kg_pre_commands)})
              `uvm_fatal("KG-A09", "Expected one Pre-NTT per s1 polynomial")
            kg_pre_commands++;
            kg_pre_pending = 1;
          end
          for (int port = 0; port < 2; port++) begin
            if (vif.kg_pre_write[port]) begin
              if (!kg_pre_pending || vif.kg_pre_address[port][9:6] !== 4'(kg_pre_commands - 1))
                `uvm_fatal("KG-A09", "Pre-NTT result wrote the wrong polynomial")
              publish(KG_PRE_WORD, port);
            end
          end
          if (vif.kg_ntt_done && kg_pre_pending) kg_pre_pending = 0;
        end
        // KG-A09 END
        // KG-P10 BEGIN: Observe ready ahead of valid and require it to remain high.
        if (active_test == "KG-P10") begin
          if (vif.key_ready_i !== 1'b1)
            `uvm_fatal("KG-P10", "Key ready dropped during the always-ready case")
          if (!kg_key_started && !vif.key_valid_o) kg_ready_before_valid = 1;
          if (vif.key_valid_o) kg_key_started = 1;
        end
        // KG-P10 END
        // KG-M03 BEGIN: Forward accepted bank traffic for reference comparison.
        if (active_test == "KG-M03") begin
          for (int port = 0; port < 2; port++)
            if (vif.kg_t1_write[port]) publish(KG_T1_WRITE, port);
          if (vif.kg_t1_read) publish(KG_T1_READ);
        end
        // KG-M03 END
        // KG-A14 BEGIN: One completed inverse NTT must precede each row add.
        if (active_test == "KG-A14") begin
          if (vif.kg_ntt_take && vif.kg_ntt.op == 1) begin
            if (kg_inverse_pending || kg_inverse_count != kg_add_commands)
              `uvm_fatal("KG-A14", "Extra inverse command before the row add")
            kg_inverse_pending = 1;
          end
          if (vif.kg_ntt_done && kg_inverse_pending) begin
            kg_inverse_pending = 0;
            kg_inverse_count++;
          end
          if (vif.kg_add_command) begin
            if (kg_inverse_count != kg_add_commands + 1)
              `uvm_fatal("KG-A14", "Add accepted without a completed inverse")
            kg_add_commands++;
          end
          if (vif.kg_add_input) publish(KG_ADD_INPUT);
          if (vif.kg_add_result) publish(KG_ADD_RESULT);
        end
        // KG-A14 END
        if (active_test inside {"KG-A12", "KG-M01"}) begin
          if ($isunknown(vif.kg_ntt_take)) `uvm_fatal(active_test, "Unknown NTT handshake")
          if (vif.kg_ntt_take) check_keygen_ntt();
        end
        if (active_test == "KG-C06") check_keygen_ids();
        // KG-C10 BEGIN: Require real offers with both unrelated streams blocked.
        if (active_test == "KG-C10" && cycle > start_cycle) begin
          if ({vif.sign_input_ready_o, vif.verify_input_ready_o, vif.signature_valid_o} !== '0)
            `uvm_fatal("KG-C10", "KeyGen exposed an unrelated stream")
          kg_sign_offers += int'(vif.sign_input_valid_i);
          kg_verify_offers += int'(vif.verify_input_valid_i);
        end
        // KG-C10 END
        // SG-C15 BEGIN: Count changing Verify offers and check operation isolation.
        if (active_test == "SG-C15" && cycle > start_cycle) begin
          if ({vif.verify_input_ready_o, vif.key_valid_o} !== '0)
            `uvm_fatal("SG-C15", "Sign exposed the Verify input or KeyGen output")
          if (vif.verify_input_valid_i && vif.start_seed_i != '1 &&
              vif.start_signature_len_i != '1)
            kg_verify_offers++;
        end
        // SG-C15 END
        // KG-C08 BEGIN: Observe all changed fields on the pins after acceptance.
        if (active_test == "KG-C08" && cycle > start_cycle && !seen_done) begin
          if (command_pins() !== ~accepted_pins)
            `uvm_fatal("KG-C08", "Expected all command fields to change after acceptance")
          command_changed = 1;
        end
        // KG-C08 END
        // SG-C14: Check the one clock of changed metadata before another command is offered.
        if (active_test == "SG-C14" && cycle == start_cycle + 1) begin
          if (vif.start_valid_i || command_pins() !== ~accepted_pins)
            `uvm_fatal("SG-C14", "Accepted command fields did not all change")
          command_changed = 1;
        end
        // KG-P09 / SG-P06 BEGIN: Check for stable completion and no new work.
        // Also prove that the attempted new command cannot start any work.
        if (active_test inside {"KG-P09", "SG-P06"} && held_done) begin
          if (dw == 0) held_completion_pins = command_pins();
          if ({vif.start_ready_o, vif.engine_command, vif.hash_active, vif.ntt_busy,
               vif.process_busy, vif.bank_ports} !== '0)
            `uvm_fatal(active_test, "Held completion allowed new work")
          if (vif.start_valid_i && command_pins() !== held_completion_pins)
            blocked_start_cycles++;
        end
        // KG-P09 / SG-P06 END
        // KG-C09 / SG-C12 BEGIN: Rejected commands cannot start work or offer output.
        if (rejected_command &&
            {vif.owners, vif.engine_command, vif.hash_active, vif.ntt_busy, vif.process_busy,
             vif.bank_ports, vif.key_valid_o, vif.signature_valid_o,
             vif.sign_input_ready_o, vif.verify_input_ready_o} !== '0)
          `uvm_fatal(active_test, "Rejected command started work or offered output")
        // KG-C09 / SG-C12 END
        // KG-A01 / KG-A02 BEGIN: Sample only accepted seed-expansion events.
        if (observe_seed && vif.seed_phase) begin
          if (vif.seed_command) publish(SEED_COMMAND);
          for (int core = 0; core < 2; core++)
            if (vif.seed_absorb[core]) publish(SEED_ABSORB, core);
          if (vif.seed_output) publish(SEED_OUTPUT);
          if (vif.seed_stored) publish(SEED_STORED);
        end
        // KG-A01 / KG-A02 END
        if (cycle - start_cycle > 3000000) `uvm_fatal("WATCHDOG", "Command timeout")
        if ($countones(vif.bank_ports) > peak) peak = $countones(vif.bank_ports);
        iw += int'(held_in);
        ow += int'(held_key || held_sig);
        dw += int'(held_done);
        hc += int'(|vif.hash_active);
        nc += int'(vif.ntt_busy);
        pc += int'(vif.process_busy);
        if (vif.done_valid_o && !seen_done) begin
          first_done = cycle;
          seen_done  = 1;
        end
      end
      // SG-I08 BEGIN: Confirm the noisy gaps and the unused lanes reached the interface.
      if (active && active_test == "SG-I08" && sg_input_frames < 2) begin
        if (!vif.sign_input_valid_i && vif.sign_input_data_i == 64'hbadc_0ffe_1718_1920 &&
            vif.sign_input_index_i == '1 && vif.sign_input_last_i && vif.sign_input_bytes_i == 0)
          sg_noisy_gaps[2*sg_input_frames + int'(sg_frame_words != 0)] = 1;
        if (vif.sign_input_valid_i && vif.sign_input_ready_o) begin
          if (vif.sign_input_last_i && vif.sign_input_bytes_i < 8)
            sg_noisy_tail = (vif.sign_input_data_i >> (8*vif.sign_input_bytes_i)) ==
                            (64'h89ab_cdef_7654_3210 >> (8*vif.sign_input_bytes_i));
          sg_frame_words++;
          if (vif.sign_input_last_i) begin
            sg_input_frames++;
            sg_frame_words = 0;
          end
        end
      end
      // SG-I08 END
      if (vif.sign_input_valid_i && vif.sign_input_ready_o) publish(INPUT_SIGN);
      if (vif.verify_input_valid_i && vif.verify_input_ready_o) publish(INPUT_VERIFY);
      // KG-C01 / KG-C05 BEGIN (shared): Send each transferred key word to the scoreboard.
      if (vif.key_valid_o && vif.key_ready_i) begin
        if ($isunknown(
                {
                  vif.key_data_o,
                  vif.key_bytes_o,
                  vif.key_id_o,
                  vif.key_index_o,
                  vif.key_last_o,
                  vif.key_type_o
                }
            ))
          `uvm_fatal("PROTOCOL", "Unknown key payload")
        publish(KEY_WORD);
      end
      // KG-C01 / KG-C05 END
      // SG-R01 / SG-R02 / SG-R03: Report each rejection before any signature.
      if (sign_rejection_test(active_test) && vif.sign_rejection_reason != 0)
        publish(SIGN_REJECTION);
      if (vif.signature_valid_o && vif.signature_ready_i) begin
        // SG-P04: Each targeted word must have held for exactly three clocks.
        if (active_test == "SG-P04") begin
          int expected_hold = stall_signature_word(int'(accepted_pins.level), int'(vif.signature_index_o),
                                                  int'(accepted_pins.signature_len)) ? 3 : 0;
          if (sg_signature_word_wait != expected_hold)
            `uvm_fatal("SG-P04", $sformatf("Signature word %0d held %0d clocks, expected %0d",
                       vif.signature_index_o, sg_signature_word_wait, expected_hold))
          sg_signature_word_wait = 0;
        end
        if ($isunknown(
                {
                  vif.signature_data_o,
                  vif.signature_bytes_o,
                  vif.signature_id_o,
                  vif.signature_index_o,
                  vif.signature_last_o
                }
            ))
          `uvm_fatal("PROTOCOL", "Unknown signature payload")
        publish(SIG_WORD);
      end
      if (vif.done_valid_o && vif.done_ready_i) begin
        // SG-P07: Require the intended pattern to be observable for this job.
        if (active_test == "SG-P07") begin
          case (cfg.cases[serial].profile)
            0, 1: if (sg_ready_at_start != (cfg.cases[serial].profile == 0) || !sg_ready_always || ow != 0)
              `uvm_fatal("SG-P07", "Early or continuous readiness was not applied")
            2: if (sg_sig_pause_runs < 2)
              `uvm_fatal("SG-P07", "Missing repeated signature stalls")
            3: if (sg_first_sig_hold < 96 || ow != sg_first_sig_hold)
              `uvm_fatal("SG-P07", "Long hold must stall only the first signature word")
          endcase
        end
        if (active_test == "SG-I05" && cfg.cases[serial].extra_key_word && !sg_extra_key_seen)
          `uvm_fatal("SG-I05", "The extra key word was never offered")
        if (active_test == "SG-I08" && (sg_input_frames != 2 || sg_noisy_gaps != '1 || !sg_noisy_tail || iw == 0))
          `uvm_fatal("SG-I08", "Missing a noisy gap, poisoned tail, or stalled input word")
        if ($isunknown(
                {
                  vif.done_id_o,
                  vif.done_code_o,
                  vif.done_stage_o,
                  vif.done_detail_o,
                  vif.verify_accept_o,
                  vif.sign_attempts_o,
                  vif.sign_rejections_o,
                  vif.sign_next_nonce_o,
                  vif.bank_ports,
                  vif.datapath_idle
                }
            ))
          `uvm_fatal("PROTOCOL", "Unknown completion")
        if (active_test inside {"KG-A12", "KG-M01"} &&
            kg_ntt_steps != kg_columns + 2*kg_rows)
          `uvm_fatal(active_test, "Missing NTT commands before completion")
        if (active_test == "KG-C06" &&
            (kg_sample_pending.num() != 0 || kg_raw_completions != 2 ||
             kg_sample_seen.num() != kg_rows * kg_columns + kg_rows + kg_columns))
          `uvm_fatal("KG-C06", "Missing issued IDs or completions")
        if (active_test == "KG-C10" && (kg_sign_offers < 2 || kg_verify_offers < 2))
          `uvm_fatal("KG-C10", "Both irrelevant streams must make repeated offers")
        if (active_test == "SG-C15" && kg_verify_offers < 2)
          `uvm_fatal("SG-C15", "Missing repeated Verify offers with varied command fields")
        if (active_test == "KG-P10" && (!kg_ready_before_valid || !kg_key_started))
          `uvm_fatal("KG-P10", "Missing ready-before-valid key transfer")
        if (active_test == "KG-A14" && (kg_add_commands != kg_rows || kg_inverse_pending))
          `uvm_fatal("KG-A14", "Missing inverse/add work at completion")
        if (active_test == "KG-P08" && kg_key_stalls != '1)
          `uvm_fatal("KG-P08", "Missing a required key stall")
        if (active_test inside {"KG-C07", "SG-C14"} && !accepted_pins.id[0] &&
            (kg_busy_pulses != 1 || !kg_waiting_successor))
          `uvm_fatal(active_test, "Missing busy pulse or held successor at completion")
        if (active_test == "SG-A06" && !sg_row_overlap_seen)
          `uvm_fatal("SG-A06", "No Decompose output transferred while the next matrix row was running")
        if (active_test inside {"KG-M02", "KG-A03", "KG-M01", "SG-A05"} &&
            (kg_a_issued != kg_rows*kg_columns || kg_a_completed != kg_a_issued))
          `uvm_fatal(active_test, "Missing matrix writes, reads or reuse")
        if (active_test == "KG-M01") begin
          int k = kg_rows;
          int l = kg_columns;
          int bank1_s1 = 2*(l/4) + int'(l%4 == 3);
          int expected_reads[4] = '{64*(l+2*k)+16*(l+k)-80*bank1_s1,
                                    64*k*l+40*k+80*bank1_s1, 64*k*(l+1), 64*k*l};
          int expected_writes[4] = '{16*(l+k)+64*k-16*bank1_s1,
                                     64*k*l+40*k+16*bank1_s1, 64*(l+k), 64*k*l};
          if (kg_process_steps != 2*k || kg_secret_jobs != k+l || kg_compact_reads != k+l)
            `uvm_fatal("KG-M01", "Missing secret sampler or Process roles")
          for (int bank = 0; bank < 4; bank++)
            if (kg_memory_words[bank][0] != expected_reads[bank] ||
                kg_memory_words[bank][1] != expected_writes[bank])
              `uvm_fatal("KG-M01", $sformatf("bank %0d reads %0d/%0d writes %0d/%0d", bank,
                         kg_memory_words[bank][0], expected_reads[bank],
                         kg_memory_words[bank][1], expected_writes[bank]))
        end
        if (keygen_fork_test(active_test)) begin
          if (kg_fork_words != keygen_key_words(int'(accepted_pins.level), 0) || kg_fork_held ||
              (active_test == "KG-P04" && kg_hash_first != 3) ||
              (active_test == "KG-P05" && kg_host_first != 3) ||
              (active_test == "KG-P06" &&
               (kg_double_stalls != 3 || !kg_both_last || kg_hash_first == 0 || kg_host_first == 0)))
            `uvm_fatal(active_test, "Missing public-key fork transfers or directed stall order")
        end
        if (active_test == "KG-A09" && (kg_pre_commands != kg_columns || kg_pre_pending))
          `uvm_fatal("KG-A09", "Missing Pre-NTT commands at completion")
        publish(DONE);
        acked = 1;
      end
    end
  endtask
endclass
