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

