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
  int kg_sign_offers, kg_verify_offers;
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
    if (kg_ntt_steps >= kg_columns + kg_rows * (kg_columns + 1))
      `uvm_fatal("KG-A12", "Extra NTT command")
    if (kg_ntt_steps < kg_columns) begin
      if ({cmd.op, cmd.accumulate, cmd.a_bank, cmd.d_bank, cmd.a_base, cmd.d_base} !==
          {2'd3, 1'b0, 2'd0, 2'd2, 10'(64*kg_ntt_steps), 10'(64*kg_ntt_steps)})
        `uvm_fatal("KG-A12", "Incorrect Pre-NTT command before row multiplication")
    end else begin
      term = kg_ntt_steps - kg_columns;
      column = term % (kg_columns + 1);
      if (column == kg_columns) begin
        if ({cmd.op, cmd.accumulate, cmd.a_bank, cmd.d_bank, cmd.a_base, cmd.d_base} !==
            {2'd1, 1'b0, 2'd1, 2'd0, 10'd0, 10'd960})
          `uvm_fatal("KG-A12", "Expected inverse NTT after the final term")
      end else begin
        int matrix_slot = (term / (kg_columns + 1) * kg_columns + column) % 9;
        if ({cmd.op, cmd.accumulate, cmd.a_bank, cmd.b_bank, cmd.c_bank, cmd.d_bank,
             cmd.a_base, cmd.b_base, cmd.c_base, cmd.d_base} !==
            {2'd2, (column != 0), 2'd3, 2'd2, 2'd1, 2'd1,
             10'(matrix_slot*64), 10'(column*64), 10'd0, 10'd0})
          `uvm_fatal("KG-A12", $sformatf("Wrong multiply-add command for row %0d column %0d",
                     term / (kg_columns + 1), column))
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
  function void publish(event_e kind, int core = 0);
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
      default: ;
    endcase
    observed.write(e);
  endfunction
  task run_phase(uvm_phase phase);
    forever begin
      @(posedge vif.clk);
      cycle++;
      if (vif.rst) begin
        if (!was_reset && active) begin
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
      was_reset = 0;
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
        rejected_command = vif.start_op_i == 3 || vif.start_param_i == 3;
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
        if (active_test == "KG-A12") begin
          if ($isunknown(vif.kg_ntt_take)) `uvm_fatal("KG-A12", "Unknown NTT handshake")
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
        // KG-C08 BEGIN: Observe all changed fields on the pins after acceptance.
        if (active_test == "KG-C08" && cycle > start_cycle && !seen_done) begin
          if (command_pins() !== ~accepted_pins)
            `uvm_fatal("KG-C08", "Expected all command fields to change after acceptance")
          command_changed = 1;
        end
        // KG-C08 END
        // KG-P09 BEGIN: The shared held-completion check above protects the payload.
        // Also prove that the attempted new command cannot start any work.
        if (active_test == "KG-P09" && held_done) begin
          if (dw == 0) held_completion_pins = command_pins();
          if ({vif.start_ready_o, vif.engine_command, vif.hash_active, vif.ntt_busy,
               vif.process_busy, vif.bank_ports} !== '0)
            `uvm_fatal("KG-P09", "Held completion allowed new work")
          if (vif.start_valid_i && command_pins() !== held_completion_pins)
            blocked_start_cycles++;
        end
        // KG-P09 END
        // KG-C09 BEGIN: Rejected commands cannot start work or offer output.
        if (rejected_command &&
            {vif.owners, vif.engine_command, vif.hash_active, vif.ntt_busy, vif.process_busy,
             vif.bank_ports, vif.key_valid_o, vif.signature_valid_o,
             vif.sign_input_ready_o, vif.verify_input_ready_o} !== '0)
          `uvm_fatal("KG-C09", "Rejected command started work or offered output")
        // KG-C09 END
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
      if (vif.signature_valid_o && vif.signature_ready_i) begin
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
        if (active_test == "KG-A12" && kg_ntt_steps != kg_columns + kg_rows * (kg_columns + 1))
          `uvm_fatal("KG-A12", "Missing NTT commands before completion")
        if (active_test == "KG-C06" &&
            (kg_sample_pending.num() != 0 || kg_raw_completions != 2 ||
             kg_sample_seen.num() != kg_rows * kg_columns + kg_rows + kg_columns))
          `uvm_fatal("KG-C06", "Missing issued IDs or completions")
        if (active_test == "KG-C10" && (kg_sign_offers < 2 || kg_verify_offers < 2))
          `uvm_fatal("KG-C10", "Both irrelevant streams must make repeated offers")
        publish(DONE);
        acked = 1;
      end
    end
  endtask
endclass
