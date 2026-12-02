`timescale 1ps / 1ps
module tb_top;
  import uvm_pkg::*;
  import dilithium_uvm_pkg::*;
  logic clk = 0;
  // Match the timing-first integration target:6.500ns (153.85MHz).
  always begin
    #3250 clk = 1;
    #3250 clk = 0;
  end
  dilithium_if vif (clk);

  dilithium dut (
      .start_internal_message_i(vif.start_internal_message_i),
      .key_valid_o(vif.key_valid_o),  .key_ready_i(vif.key_ready_i),
      .key_data_o(vif.key_data_o),
      .key_bytes_o(vif.key_bytes_o),
      .key_type_o(vif.key_type_o),
      .key_last_o(vif.key_last_o),
      .key_index_o(vif.key_index_o),
      .key_id_o(vif.key_id_o),
      .clk(clk),
      .rst(vif.rst),
      .start_valid_i(vif.start_valid_i),  .start_ready_o(vif.start_ready_o),
      .busy_o(vif.busy_o),
      .start_op_i(vif.start_op_i),
      .start_param_i(vif.start_param_i),
      .start_id_i(vif.start_id_i),
      .start_seed_i(vif.start_seed_i),
      .start_message_len_i(vif.start_message_len_i),
      .start_context_len_i(vif.start_context_len_i),
      .start_rnd_i(vif.start_rnd_i),
      .sign_input_valid_i(vif.sign_input_valid_i),  .sign_input_ready_o(vif.sign_input_ready_o),
      .sign_input_data_i(vif.sign_input_data_i),
      .sign_input_bytes_i(vif.sign_input_bytes_i),
      .sign_input_index_i(vif.sign_input_index_i),
      .sign_input_last_i(vif.sign_input_last_i),
      .start_signature_len_i(vif.start_signature_len_i),
      .verify_input_valid_i(vif.verify_input_valid_i),  .verify_input_ready_o(vif.verify_input_ready_o),
      .verify_input_data_i(vif.verify_input_data_i),
      .verify_input_bytes_i(vif.verify_input_bytes_i),
      .verify_input_index_i(vif.verify_input_index_i),
      .verify_input_last_i(vif.verify_input_last_i),
      .verify_accept_o(vif.verify_accept_o),
      .signature_valid_o(vif.signature_valid_o),  .signature_ready_i(vif.signature_ready_i),
      .signature_data_o(vif.signature_data_o),
      .signature_bytes_o(vif.signature_bytes_o),
      .signature_index_o(vif.signature_index_o),
      .signature_last_o(vif.signature_last_o),
      .signature_id_o(vif.signature_id_o),
      .done_stage_o(vif.done_stage_o),
      .done_detail_o(vif.done_detail_o),
      .sign_attempts_o(vif.sign_attempts_o),
      .sign_rejections_o(vif.sign_rejections_o),
      .sign_next_nonce_o(vif.sign_next_nonce_o),
      .done_valid_o(vif.done_valid_o),  .done_ready_i(vif.done_ready_i),
      .done_code_o(vif.done_code_o),
      .done_id_o(vif.done_id_o),
      .fault_o(vif.fault_o)
  );

  // Observation probes are internal;they are not production FPGA ports.
  assign vif.main_state = dut.state;
  assign vif.owners = {dut.selected_v, dut.selected_s, dut.selected_k};
  assign vif.hash_active = dut.datapath.hash_sampler.engine_active;
  assign vif.ntt_busy = dut.datapath.polynomial.core_busy;
  assign vif.process_busy = !dut.datapath.process_ready;
  assign vif.datapath_idle = dut.response.idle;
  assign vif.bank_owners = dut.datapath.memory.router.owner_r;
  assign vif.bank_collision = dut.datapath.collision_o;

  // KG-A01 / KG-A02 BEGIN: Observe SHAKE as wired in the production datapath.
  assign vif.seed_phase = dut.selected_k &&
      dut.keygen_controller.state inside {dut.keygen_controller.SEED_CMD,
          dut.keygen_controller.SEED_FEED, dut.keygen_controller.SEED_WAIT};
  assign vif.seed_command = dut.datapath.hash_sampler.engine.hash.request_valid_i &&
                            dut.datapath.hash_sampler.engine.hash.request_ready_o;
  assign vif.seed_mode = dut.datapath.hash_sampler.engine.hash.keccak_mode_i;
  assign vif.seed_core = dut.datapath.hash_sampler.engine.hash.request_core_o;
  assign vif.seed_message_len = dut.datapath.hash_sampler.engine.hash.message_len_i;
  assign vif.seed_output_len = dut.datapath.hash_sampler.engine.hash.output_len_i;
  for (genvar c = 0; c < 2; c++) begin : g_seed_probe
    assign vif.seed_absorb[c] = dut.datapath.hash_sampler.engine.hash.g_core[c].u_core.absorb_wr_en;
    assign vif.seed_absorb_data[c] = dut.datapath.hash_sampler.engine.hash.g_core[c].u_core.input_data_i;
    assign vif.seed_absorb_bytes[c] =
        dut.datapath.hash_sampler.engine.hash.g_core[c].u_core.input_bytes_this_word;
  end
  assign vif.seed_output = dut.response.raw.output_valid && dut.k_request.raw.output_ready;
  assign vif.seed_output_core = dut.response.raw.output_core;
  assign vif.seed_output_id = dut.response.raw.output_id;
  assign vif.seed_output_bytes = dut.response.raw.output_bytes;
  assign vif.seed_output_data = dut.response.raw.output_data;
  assign vif.seed_stored = dut.response.raw.done_valid && dut.k_request.raw.done_ready;
  assign vif.seed_material = dut.keygen_controller.material_r;
  // KG-A01 / KG-A02 END

  // KG-C09 BEGIN: Observe commands even when an engine has not become busy yet.
  assign vif.engine_command = |{dut.request.sample.valid, dut.request.raw.valid,
      dut.request.ntt.valid, dut.request.poly_process.valid,
      dut.request.bank.command_valid, dut.request.bank.write_valid};
  // KG-C09 END

  // KG-A12 / KG-C06 BEGIN: Sample the selected requests on the shared bus.
  assign vif.kg_ntt = dut.request.ntt;
  assign vif.kg_ntt_take = dut.request.ntt.valid && dut.response.ntt.ready;
  assign vif.kg_a_read_start = dut.datapath.client_command_valid_i[0][0] &&
      dut.datapath.client_command_ready_o[0][0] && dut.datapath.client_command_mask_i[0][0][3];
  assign vif.kg_a_read_base = dut.datapath.client_command_base_i[0][0][3];
  assign vif.kg_a_read_done = dut.response.ntt.row_term_retired;
  assign vif.kg_sample_take = dut.request.sample.valid && dut.response.sample.ready;
  assign vif.kg_sample_done = dut.response.sample.done_valid && dut.request.sample.done_ready;
  assign vif.kg_sample_core = dut.response.sample.core;
  assign vif.kg_sample_done_core = dut.response.sample.done_core;
  assign vif.kg_sample_id = dut.request.sample.id;
  assign vif.kg_sample_done_id = dut.response.sample.done_id;
  assign vif.kg_raw_take = dut.request.raw.valid && dut.response.raw.ready;
  assign vif.kg_raw_done = dut.response.raw.done_valid && dut.request.raw.done_ready;
  assign vif.kg_raw_id = dut.request.raw.id;
  assign vif.kg_raw_done_id = dut.response.raw.done_id;
  // KG-A12 / KG-C06 END

  // KG-M03 BEGIN: Observe Process-owned commits and public-key readback.
  for (genvar port = 0; port < 2; port++) begin : g_t1_write
    assign vif.kg_t1_write[port] = vif.bank_owners[port][1] == 2 &&
        dut.datapath.memory.storage.banks.bank[1].queued_valid[port] &&
        dut.datapath.memory.storage.banks.bank[1].queued_ready[port] &&
        dut.datapath.memory.storage.banks.bank[1].queued_write[port];
    assign vif.kg_t1_write_address[port] =
        dut.datapath.memory.storage.banks.bank[1].queued_address[port];
    assign vif.kg_t1_write_data[port] = dut.datapath.memory.storage.banks.bank[1].queued_data[port];
  end
  assign vif.kg_t1_read = dut.response.bank.read_valid[0][1] && dut.request.bank.read_ready[0][1];
  assign vif.kg_t1_read_address = dut.response.bank.read_address[0][1];
  assign vif.kg_t1_read_data = dut.response.bank.read_data[0][1];
  // KG-M03 END

  // KG-A14 BEGIN: Observe the fused operation's operands and corrected sum.
  assign vif.kg_ntt_done = dut.response.ntt.done_valid && dut.request.ntt.done_ready;
  assign vif.kg_add_command = dut.request.poly_process.op == dilithium_pkg::PROC_ADD_P2R &&
      dut.request.poly_process.valid && dut.response.poly_process.ready;
  assign vif.kg_add_input = dut.datapath.process_path.op_r == dilithium_pkg::PROC_ADD_P2R &&
      dut.datapath.process_path.process_valid && dut.datapath.process_path.process_ready;
  assign vif.kg_add_result = dut.datapath.process_path.process_unit.advance &&
      dut.datapath.process_path.process_unit.valid_r[0] &&
      dut.datapath.process_path.process_unit.stage1_value.op == dilithium_pkg::PROC_ADD_P2R;
  assign vif.kg_add_input_tag = dut.datapath.process_path.operand_feed_tag;
  assign vif.kg_add_result_tag = dut.datapath.process_path.process_unit.stage1_value.tag[5:0];
  assign vif.kg_add_a = dut.datapath.process_path.operand_feed_a;
  assign vif.kg_add_b = dut.datapath.process_path.operand_feed_b;
  assign vif.kg_add_data = dut.datapath.process_path.process_unit.stage1_value.data;
  // KG-A14 END

  // KG-M02 / KG-A09 BEGIN: Observe writes committed to RAM and A reads by NTT.
  assign vif.kg_sample = dut.request.sample;
  for (genvar port = 0; port < 2; port++) begin : g_matrix_pre_probe
    assign vif.kg_a_write[port] = vif.bank_owners[port][3] == 1 &&
        dut.datapath.memory.storage.banks.bank[3].queued_valid[port] &&
        dut.datapath.memory.storage.banks.bank[3].queued_ready[port] &&
        dut.datapath.memory.storage.banks.bank[3].queued_write[port];
    assign vif.kg_a_write_address[port] = dut.datapath.memory.storage.banks.bank[3].queued_address[port];
    assign vif.kg_a_write_data[port] = dut.datapath.memory.storage.banks.bank[3].queued_data[port];
    assign vif.kg_a_read[port] = dut.datapath.client_read_ready_i[0][port][3] &&
        dut.datapath.client_read_valid_o[0][port][3];
    assign vif.kg_a_read_address[port] = dut.datapath.client_read_address_o[0][port][3];
    assign vif.kg_a_read_data[port] = dut.datapath.client_read_data_o[0][port][3];
    assign vif.kg_pre_write[port] = vif.bank_owners[port][2] == 0 &&
        dut.datapath.memory.storage.banks.bank[2].queued_valid[port] &&
        dut.datapath.memory.storage.banks.bank[2].queued_ready[port] &&
        dut.datapath.memory.storage.banks.bank[2].queued_write[port];
    assign vif.kg_pre_address[port] = dut.datapath.memory.storage.banks.bank[2].queued_address[port];
    assign vif.kg_pre_data[port] = dut.datapath.memory.storage.banks.bank[2].queued_data[port];
  end
  // KG-M02 / KG-A09 END

  // KG-P04 / KG-P05 / KG-P06 BEGIN: Backpressure at the elastic fork boundary.
  // Gate room, which gates both the raw-ready signal and the register push.
  // The hash can still consume any word already in the register.
  // The driver can request a stall before the first word exists. Apply it
  // only at the public-key fork so seed and sampler input can still run.
  always @(vif.kg_block_hash or vif.kg_fork_valid) begin
    if (vif.kg_block_hash && vif.kg_fork_valid)
      force dut.keygen_controller.input_stage_room = 1'b0;
    else release dut.keygen_controller.input_stage_room;
  end
  assign vif.kg_fork_valid = dut.selected_k && dut.keygen_controller.source_valid;
  assign vif.kg_fork_retire = vif.kg_fork_valid && dut.keygen_controller.source_fire;
  assign vif.kg_fork_hash_take = vif.kg_fork_valid &&
      dut.keygen_controller.raw_source_valid && dut.keygen_controller.raw_source_ready;
  assign vif.kg_fork_data = dut.keygen_controller.source_data;
  assign vif.kg_hash_input_take = dut.selected_k &&
      dut.keygen_controller.state inside {dut.keygen_controller.PK_HEADER,
          dut.keygen_controller.PK_BODY, dut.keygen_controller.PK_DRAIN} &&
      dut.k_request.raw.input_valid && dut.response.raw.input_ready;
  assign vif.kg_hash_input_data = dut.k_request.raw.input_data;
  // KG-P04 / KG-P05 / KG-P06 END

  // KG-M01 BEGIN: Sample admitted commands after routing to the two physical ports.
  assign vif.kg_memory_take = dut.datapath.memory.memory_command_valid_o &
      dut.datapath.memory.memory_command_ready_i;
  assign vif.kg_memory.mask = dut.datapath.memory.memory_command_mask_o;
  assign vif.kg_memory.write = dut.datapath.memory.memory_command_write_o;
  assign vif.kg_memory.base = dut.datapath.memory.memory_command_base_o;
  assign vif.kg_memory.words = dut.datapath.memory.memory_command_words_o;
  assign vif.kg_memory.mode = dut.datapath.memory.memory_command_mode_o;
  assign vif.kg_process = dut.request.poly_process;
  assign vif.kg_process_take = vif.kg_process.valid && dut.response.poly_process.ready;
  // KG-M01 END

  // KG-A15 BEGIN: Run the rounding sweep without a KeyGen operation per input.
  power2round rounding_probe (
      .coefficient_i(vif.kg_round_input),
      .high_o(vif.kg_round_high),
      .low_o(vif.kg_round_low),
      .packed_t0_o(vif.kg_round_packed)
  );
  // KG-A15 END

  // SG-R02 / SG-R03 BEGIN: Observe the same rejection handshakes as tb_main.
  always_comb begin
    vif.sign_rejection_reason = 0;
    if (dut.state == dut.EXECUTE && dut.op_r == 1) begin
      if (dut.s_request.poly_process.done_ready && dut.response.poly_process.done_valid &&
          dut.response.poly_process.reject) begin
        case (dut.sign_controller.state)
          dut.sign_controller.Z_NORM_RUN:   vif.sign_rejection_reason = 1;
          dut.sign_controller.R0_NORM_RUN,
          dut.sign_controller.R0_SUB_RUN:  vif.sign_rejection_reason = 2;
          dut.sign_controller.CT0_NORM_RUN,
          dut.sign_controller.R0_ADD_RUN: vif.sign_rejection_reason = 3;
          default: ;
        endcase
      end
      if ((dut.sign_controller.state == dut.sign_controller.MHINT_RUN &&
           dut.response.poly_process.done_valid && dut.sign_controller.hint_reject) ||
          (dut.sign_controller.state == dut.sign_controller.HINT_RESULT &&
           dut.sign_controller.hint_result && dut.sign_controller.hint_reject))
        vif.sign_rejection_reason = 4;
    end
  end
  // SG-R02 / SG-R03 END

  for (genvar p = 0; p < 2; p++) begin : g_ports
    for (genvar b = 0; b < 4; b++) begin : g_banks
      assign vif.bank_ports[4*p+b] = vif.bank_owners[p][b] != 3;
      // Only the actual owner may receive a memory handshake or payload.
      for (genvar c = 0; c < 3; c++) begin : g_clients
        always @(posedge clk)
          if(!vif.rst && vif.bank_owners[p][b]!=c &&
          (dut.datapath.client_write_ready_o[c][p][b] ||
           dut.datapath.client_read_valid_o[c][p][b] ||
           dut.datapath.client_done_valid_o[c][p][b]))
            $fatal(1, "Bank port routed to a non-owner client");
      end
    end
  end
  initial begin
    uvm_config_db#(virtual dilithium_if)::set(null, "*", "vif", vif);
    run_test();
  end
  initial begin
    #(64'd4000000000000);
    $fatal(1, "Dilithium UVM global watchdog");
  end
endmodule

