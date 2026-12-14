`ifndef KEYGEN_FOCUSED_UVM
`ifndef KEYGEN_SAMPLER_UVM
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
  // KG-R03 / KG-R04: Record live work before reset clears the DUT's valid bits.
  assign vif.keygen_reset_targets = {|dut.response.bank.read_valid,
                                    &dut.datapath.hash_sampler.engine.hash_busy,
                                    vif.key_valid_o && !vif.key_ready_i};
  always @(negedge clk)
    if (!vif.rst) vif.keygen_reset_snapshot <= vif.keygen_reset_targets;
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

  // SG-R01 / SG-R02 / SG-R03 BEGIN: Observe signing rejections before output.
  // SG-C10 BEGIN: Observe the full message digest at the next formatter command.
  assign vif.sign_mu_take = dut.sign_controller.state == dut.sign_controller.MASK_CMD &&
                            dut.sign_controller.format_ready;
  assign vif.sign_mu = dut.sign_controller.mu_r;
  // SG-C10 END
  // VF-C02 / VF-C09 / VF-C12: Observe the stored digest before challenge hashing.
  assign vif.verify_mu_take = dut.verify_controller.state == dut.verify_controller.MU_RUN &&
                            dut.verify_controller.raw_finished_r &&
                            dut.verify_controller.format_finished_r &&
                            dut.verify_controller.format_code_r == 0;
  assign vif.verify_mu = dut.verify_controller.mu_r;

  // SG-C06: Observe the input words handed from the formatter to SHAKE for mu.
  assign vif.sign_mu_input_take = dut.sign_controller.state == dut.sign_controller.MU_RUN &&
                                  dut.sign_controller.format_input_valid &&
                                  dut.sign_controller.service_i.raw.input_ready;
  assign vif.sign_mu_input_last = dut.sign_controller.format_input_last;
  // SG-I06 BEGIN: Observe transfers while the malformed message is drained.
  wire sign_mu_draining = dut.sign_controller.state == dut.sign_controller.MU_RUN &&
                          dut.sign_controller.formatter.draining_r;
  assign vif.sign_drain_word = sign_mu_draining && vif.sign_mu_input_take;
  assign vif.sign_drain_done = sign_mu_draining && dut.sign_controller.raw_done_take;
  assign vif.sign_drain_data = dut.sign_controller.format_input_data;
  assign vif.sign_drain_index = dut.sign_controller.format_input_index;
  assign vif.sign_drain_bytes = dut.sign_controller.format_input_bytes;
  // SG-I06 END
  always_comb begin
    vif.sign_rejection_reason = 0;
    if (dut.state == dut.EXECUTE && dut.op_r == 1) begin
      if (dut.sign_controller.z_reject_event) vif.sign_rejection_reason = 1;
      if (dut.sign_controller.r0_reject_event) vif.sign_rejection_reason = 2;
      if (dut.s_request.poly_process.done_ready && dut.response.poly_process.done_valid &&
          dut.response.poly_process.reject) begin
        case (dut.sign_controller.state)
          dut.sign_controller.CT0_NORM_RUN,
          dut.sign_controller.R0_ADD_RUN: vif.sign_rejection_reason = 3;
          default: ;
        endcase
      end
      if (dut.sign_controller.hint_row_reject_event ||
          (dut.sign_controller.state == dut.sign_controller.HINT_RESULT &&
           dut.sign_controller.hint_result && dut.sign_controller.hint_reject))
        vif.sign_rejection_reason = 4;
    end
  end
  // SG-R01 / SG-R02 / SG-R03 END

  // SG-A05 BEGIN: Observe bank 3 only during Sign's matrix lifetime.
  assign vif.sg_matrix_live = dut.selected_s &&
      dut.sign_controller.state >= dut.sign_controller.MU_CMD &&
      dut.sign_controller.state <= dut.sign_controller.DECOMP_RUN;
  // SG-A05 END

  // SG-A06 / SG-A09 / VF-A02 BEGIN: Observe accepted words and challenge bytes.
  wire sign_challenge = dut.selected_s &&
      (dut.sign_controller.state inside {dut.sign_controller.CHAL_FEED, dut.sign_controller.CHAL_WAIT});
  wire verify_challenge = dut.selected_v &&
      dut.verify_controller.state >= dut.verify_controller.CHAL_FEED &&
      dut.verify_controller.state <= dut.verify_controller.CHAL_WAIT;
  wire challenge_ntt = (dut.selected_s && dut.sign_controller.state == dut.sign_controller.CHAL_NTT_RUN) ||
      (dut.selected_v && dut.verify_controller.state == dut.verify_controller.CHAL_NTT_RUN);
  wire row_inverse = dut.selected_s && dut.sign_controller.state == dut.sign_controller.INV_ROW_RUN;
  wire row_product = dut.selected_s && dut.sign_controller.state == dut.sign_controller.TERM_RUN;
  wire decompose_row = dut.selected_s &&
      dut.datapath.process_path.op_r == dilithium_pkg::PROC_DECOMPOSE;
  wire [1:0] ntt_bank = dut.datapath.polynomial.destination_r;
  wire challenge = sign_challenge || verify_challenge;
  assign vif.challenge_phase = challenge || challenge_ntt;
  assign vif.arithmetic_take[0] = row_product ?
      dut.datapath.polynomial.memory_write_valid_o[1][ntt_bank] &&
      dut.datapath.polynomial.memory_write_ready_i[1][ntt_bank] :
      challenge && dut.datapath.hash_sampler.packet_valid && dut.datapath.hash_sampler.packet_ready;
  assign vif.arithmetic_data[0] = row_product ? dut.datapath.polynomial.result_a :
      dut.datapath.hash_sampler.packet_data;
  for (genvar p = 0; p < 2; p++) begin : g_arithmetic_ntt
    assign vif.arithmetic_take[p+1] = (row_inverse || challenge_ntt) &&
        dut.datapath.polynomial.memory_write_valid_o[p][ntt_bank] &&
        dut.datapath.polynomial.memory_write_ready_i[p][ntt_bank];
    assign vif.arithmetic_data[p+1] = dut.datapath.polynomial.memory_write_data_o[p][ntt_bank];
    assign vif.arithmetic_ntt_index[p] = p == 0 ? dut.datapath.polynomial.result_index_a :
        dut.datapath.polynomial.result_index_b;
  end
  assign vif.arithmetic_take[3] = challenge ?
      dut.datapath.hash_sampler.engine.sample.u_ball.byte_valid_i &&
      dut.datapath.hash_sampler.engine.sample.u_ball.byte_ready_o :
      decompose_row && dut.datapath.process_path.low_fire;
  assign vif.arithmetic_data[3] = challenge ?
      92'(dut.datapath.hash_sampler.engine.sample.u_ball.byte_i) :
      dut.datapath.process_path.result_data;
  assign vif.arithmetic_take[4] = decompose_row && dut.datapath.process_path.high_fire;
  assign vif.arithmetic_data[4] = dut.datapath.process_path.pack_data;
  assign vif.sg_row_overlap = row_product && dut.sign_controller.decomp_pending_r &&
      (vif.arithmetic_take[3] || vif.arithmetic_take[4]);
  // SG-A06 / SG-A09 / VF-A02 END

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
`else
`timescale 1ns / 1ps
`include "uvm_macros.svh"

// Focused KeyGen verification with the production sampler width and bank packets.
module tb_keygen_sampler;
  import uvm_pkg::*;
  localparam int Q = 8380417;
  function automatic int unsigned matrix_candidate(byte unsigned b0, b1, b2);
    return int'(b0) + 256*int'(b1) + 65536*int'(b2 & 8'h7f);
  endfunction

  // Scalar FIPS formula. A value of -99 marks a rejected nibble.
  function automatic int secret_candidate(int nibble, bit eta4);
    if (eta4) return nibble < 9 ? 4 - nibble : -99;
    return nibble < 15 ? 2 - (nibble % 5) : -99;
  endfunction
  bit clk = 0;
  always #5 clk = ~clk;

  logic rst = 1;
  logic job_valid_i = 0, job_ready_o;
  logic job_core_i;
  logic [15:0] job_id_i;
  logic [1:0] job_mode_i, job_param_i;
  logic [63:0] input_data_i;
  logic [4:0] input_bytes_i;
  logic input_core_i, input_last_i, input_valid_i = 0, input_ready_o;
  logic output_core_o, output_last_o, output_valid_o, output_ready_i;
  logic [15:0] output_id_o;
  logic [7:0] output_index_o;
  logic [91:0] output_bank_data_o;
  logic [4:0] output_bank_count_o;
  logic status_valid_o, status_core_o, status_ready_i;
  logic [15:0] status_id_o;
  logic [2:0] status_code_o;
  logic [1:0] active_o, source_stop_o;

  logic [1:0] regroup_start;
  logic regroup_ready, regroup_valid, regroup_core, regroup_last, regroup_fault;
  logic [3:0] regroup_word;
  logic [91:0] regroup_data;
  bit regroup_allow, packet_allow;
  bit test_passed;
  int cycle = 0, job_count = 0, transcript;
  int regroup_capture;
  int emitted[2], words[2], completed_cores[$], status_stalls;
  bit live[2], stop_seen[2], secret_job[2], hold_status, held_status;
  logic [19:0] status_payload;
  logic [15:0] ids[2];
  logic [1:0] params[2];
  typedef int coefficient_queue_t[$];
  coefficient_queue_t expected[2];
  string suite, result_path;
  bit probe_reset = 1, probe_start;
  logic probe_start_ready, probe_fault, probe_done;
  logic [2:0] probe_code;
  dilithium_pkg::request_t probe_request;
  dilithium_pkg::response_t probe_response;

  // Use the production controller options for malformed sampler replies.
  keygen #(.PIPELINE_INPUT(1), .LOCAL_CONTROL(1)) completion_probe (
      .clk(clk), .rst(probe_reset), .start_valid_i(probe_start), .start_ready_o(probe_start_ready),
      .start_param_i(2'd0), .start_id_i(16'h1200), .start_seed_i(256'd0),
      .service_o(probe_request), .service_i(probe_response),
      .key_valid_o(), .key_ready_i(1'b0), .key_data_o(), .key_bytes_o(), .key_type_o(),
      .key_last_o(), .key_index_o(), .key_id_o(),
      .done_valid_o(probe_done), .done_ready_i(1'b0), .done_code_o(probe_code),
      .done_id_o(), .fault_o(probe_fault)
  );

  sampler #(.BANK_IO(1), .INPUT_DWIDTH(64)) dut (
      .bridge_admit_o(), .bridge_limit_o(), .output_data_o(), .*
  );
  assign regroup_start = job_valid_i && job_ready_o && job_mode_i == 1
                       ? (job_core_i ? 2'b10 : 2'b01) : 2'b00;
  assign output_ready_i = packet_allow && (!secret_job[output_core_o] || regroup_ready);
  assign status_ready_i = !hold_status && (!secret_job[status_core_o] || words[status_core_o] == 16);

  secret_regroup regroup (
      .clk(clk), .rst(rst), .job_start_i(regroup_start),
      .input_valid_i(output_valid_o && packet_allow && secret_job[output_core_o]),
      .input_ready_o(regroup_ready), .input_core_i(output_core_o),
      .input_last_i(output_last_o), .input_index_i(output_index_o),
      .input_data_i(output_bank_data_o[63:0]),
      .output_valid_o(regroup_valid), .output_ready_i(regroup_allow),
      .output_core_o(regroup_core), .output_last_o(regroup_last),
      .output_word_o(regroup_word), .output_data_o(regroup_data), .fault_o(regroup_fault)
  );

  covergroup checked_sampler_cg(int count) with function sample(int check_index);
    option.per_instance = 1;
    checks: coverpoint check_index { bins checked[] = {[0:count-1]}; }
  endgroup
  checked_sampler_cg results;

  always @(negedge clk) begin
    cycle++;
    packet_allow = cycle % 11 > 2;
    regroup_allow = cycle % 13 > 3;
  end

  // KG-A04 / KG-A05: Compare every transferred packed lane and its metadata.
  // KG-A10: Compare every regrouped RAM word with the scalar polynomial order.
  always @(posedge clk) if (!rst) begin
    if (regroup_fault !== 1'b0) $fatal(1, "Secret regroup fault");
    if (held_status && (!status_valid_o ||
        {status_core_o, status_id_o, status_code_o} !== status_payload))
      $fatal(1, "A stalled sampler completion changed");
    held_status = status_valid_o && !status_ready_i;
    status_payload = {status_core_o, status_id_o, status_code_o};
    if (held_status) status_stalls++;
    if (job_valid_i && job_ready_o) begin
      if (live[job_core_i] || expected[job_core_i].size() != 256) $fatal(1, "Unexpected sampler command");
      emitted[job_core_i] = 0;
      words[job_core_i] = 0;
      live[job_core_i] = 1;
      stop_seen[job_core_i] = 0;
      secret_job[job_core_i] = job_mode_i == 1;
      params[job_core_i] = job_param_i;
      ids[job_core_i] = job_id_i;
    end
    for (int c = 0; c < 2; c++)
      if (live[c] && source_stop_o[c]) stop_seen[c] = 1;
    if (output_valid_o && output_ready_i) begin
      automatic int c = int'(output_core_o);
      automatic int lanes = secret_job[c] ? 16 : 4;
      if (!live[c] || output_id_o !== ids[c] ||
          output_index_o !== 8'(emitted[c]) || output_bank_count_o !== 5'(lanes) ||
          emitted[c] + lanes > 256 || output_last_o !== (emitted[c] + lanes == 256))
        $fatal(1, "Bad packet metadata for job %0d at coefficient %0d", ids[c], emitted[c]);
      if (secret_job[c] && output_bank_data_o[91:64] !== 0)
        $fatal(1, "Nonzero secret packet padding");
      for (int lane = 0; lane < lanes; lane++) begin
        if (!secret_job[c] ? output_bank_data_o[23*lane+:23] !== 23'(expected[c][emitted[c] + lane])
                           : output_bank_data_o[4*lane+:4] !== 4'(expected[c][emitted[c] + lane]))
          $fatal(1, "Sampler data mismatch for job %0d at coefficient %0d", ids[c], emitted[c] + lane);
      end
      emitted[c] += lanes;
    end
    if (regroup_valid && regroup_allow) begin
      automatic int c = int'(regroup_core);
      if (!live[c] || !secret_job[c] || words[c] >= 16 || regroup_word !== 4'(words[c]) ||
          regroup_last !== (words[c] == 15) || regroup_data[91:64] !== 0)
        $fatal(1, "Bad regroup metadata for job %0d at word %0d", ids[c], words[c]);
      for (int lane = 0; lane < 16; lane++) begin
        automatic int source_index = 128*(words[c] / 8) + 8*(words[c] % 8) + 64*(lane / 8) + lane % 8;
        if (regroup_data[4*lane+:4] !== 4'(expected[c][source_index]))
          $fatal(1, "Secret regroup mismatch at word %0d lane %0d, coefficient %0d",
                 words[c], lane, source_index);
        if (suite == "KG-A10") begin
          automatic int value = int'($signed(regroup_data[4*lane+:4]));
          results.sample(params[c] == 1 ? 1280 + 9*source_index + value + 4
                                          : 5*source_index + value + 2);
        end
      end
      if (regroup_capture) $fdisplay(regroup_capture, "%016h", regroup_data[63:0]);
      words[c]++;
    end
    if (status_valid_o && status_ready_i) begin
      automatic int c = int'(status_core_o);
      if (!live[c] || status_id_o !== ids[c] ||
          status_code_o !== 0 || !stop_seen[c] || emitted[c] != 256 || (secret_job[c] && words[c] != 16))
        $fatal(1, "Bad sampler completion for job %0d", ids[c]);
      $fdisplay(transcript, "%0d,%0d,%0d,%0d,%0d,%0d", ids[c], c, secret_job[c],
                params[c], emitted[c], words[c]);
      $display("%s [CHECKED] job %0d core %0d, %0d coefficients, %0d regroup words",
               suite, ids[c], c, emitted[c], words[c]);
      live[c] = 0;
      completed_cores.push_back(c);
      job_count++;
    end
  end

  task automatic launch_job(input int mode, param, core, id);
    @(negedge clk);
    job_id_i = 16'(id);
    job_core_i = 1'(core);
    job_mode_i = 2'(mode);
    job_param_i = 2'(param);
    job_valid_i = 1;
    do @(posedge clk); while (!job_ready_o);
    @(negedge clk);
    job_valid_i = 0;
  endtask

  task automatic feed_job(input int core, first, limit, ref byte unsigned stream[$]);
    for (int pos = first; pos < limit; pos += 8) begin
      int count = stream.size() - pos < 8 ? stream.size() - pos : 8;
      input_core_i = 1'(core);
      input_bytes_i = 5'(count);
      input_last_i = pos + count == stream.size();
      input_data_i = '1;
      for (int lane = 0; lane < count; lane++) input_data_i[8*lane+:8] = stream[pos + lane];
      input_valid_i = 1;
      do begin
        @(posedge clk);
        if (!input_ready_o && (source_stop_o[core] || !active_o[core]))
          $fatal(1, "Sampler stopped before the last input beat for job %0d", ids[core]);
      end while (!input_ready_o);
      @(negedge clk);
      input_valid_i = 0;
    end
  endtask

  task automatic drive_job(input int mode, param, ref byte unsigned stream[$]);
    int core = job_count % 2;
    launch_job(mode, param, core, job_count);
    feed_job(core, 0, stream.size(), stream);
    while (live[core] || active_o != 0) @(negedge clk);
  endtask

  task automatic matrix_word(ref byte unsigned stream[$], input int candidate, core);
    int decoded = matrix_candidate(8'(candidate), 8'(candidate >> 8), 8'(candidate >> 16));
    for (int b = 0; b < 3; b++) stream.push_back(8'(candidate >> (8*b)));
    if (decoded < Q) expected[core].push_back(decoded);
  endtask

  // KG-A04: The first legal coefficient follows a 513-candidate rejection run.
  task automatic check_matrix();
    byte unsigned stream[$];
    for (int core = 0; core < 2; core++) begin
      expected[core].delete();
      stream.delete();
      repeat (513) matrix_word(stream, Q, core);
      matrix_word(stream, Q - 1, core);
      matrix_word(stream, Q + 1, core);
      matrix_word(stream, 23'h7fffff, core);
      for (int i = 0; i < 255; i++)
        matrix_word(stream, 24'h800000 | ((i*31793 + 101*core) % Q), core);
      // The final beat contains two extra legal candidates after the 256th.
      // Keep them out of the expectation to check that the sampler clips them.
      repeat (6) stream.push_back(0);
      drive_job(0, 0, stream);
    end
    for (int i = 0; i < 5; i++) results.sample(i);
  endtask

  // KG-A05: Exercise all 16 nibble candidates and carry across eight-byte beats.
  task automatic check_secret_candidates();
    byte unsigned stream[$];
    bit [15:0] seen;
    for (int param = 0; param < 2; param++) begin
      expected[param].delete();
      stream.delete();
      seen = 0;
      for (int i = 0; expected[param].size() < 256; i++) begin
        int lo = i % 16;
        int hi = (5*i + 3) % 16;
        int decoded = secret_candidate(lo, param == 1);
        stream.push_back(8'(lo | (hi << 4)));
        seen[lo] = 1;
        seen[hi] = 1;
        if (decoded != -99) expected[param].push_back(decoded);
        decoded = secret_candidate(hi, param == 1);
        if (expected[param].size() < 256 && decoded != -99) expected[param].push_back(decoded);
      end
      drive_job(1, param, stream);
      for (int raw = 0; raw < 16; raw++)
        if (seen[raw]) results.sample(16*param + raw);
    end
  endtask

  // KG-A10: Rotate through the legal signed values at every polynomial position.
  task automatic check_regroup();
    byte unsigned stream[$];
    for (int param = 0; param < 2; param++) begin
      int eta = param == 0 ? 2 : 4;
      int values = 2*eta + 1;
      for (int rotation = 0; rotation < values; rotation++) begin
        int core = job_count % 2;
        expected[core].delete();
        stream.delete();
        for (int i = 0; i < 256; i += 2) begin
          int lo = (i + rotation) % values;
          int hi = (i + rotation + 1) % values;
          stream.push_back(8'(lo | (hi << 4)));
          expected[core].push_back(eta - lo);
          expected[core].push_back(eta - hi);
        end
        drive_job(1, param, stream);
      end
    end
  endtask

  // KG-A06 / KG-A18: Both jobs are live when the shorter stream finishes.
  task automatic check_contexts();
    byte unsigned matrix[$], secret[$];
    if (suite == "KG-A06") begin
      for (int core = 0; core < 2; core++) begin
        matrix.delete();
        expected[core].delete();
        for (int i = 0; i < 256; i++) matrix_word(matrix, 17*i + core, core);
        drive_job(0, 0, matrix);
        results.sample(core);
      end
    end
    for (int first = 0; first < 2; first++) begin
      int peer = 1 - first;
      int start_completed = job_count;
      int start_stalls = status_stalls;
      matrix.delete();
      secret.delete();
      expected[first].delete();
      expected[peer].delete();
      for (int i = 0; i < 256; i++) matrix_word(matrix, 7919*i + 17 + first, peer);
      for (int i = 0; i < 256; i += 2) begin
        int lo = i % 9;
        int hi = (i + 1) % 9;
        secret.push_back(8'(lo | (hi << 4)));
        expected[first].push_back(secret_candidate(lo, 1));
        expected[first].push_back(secret_candidate(hi, 1));
      end
      // Launch the delayed peer first. One beat leaves two residual matrix bytes.
      launch_job(0, 0, peer, start_completed);
      feed_job(peer, 0, 8, matrix);
      launch_job(1, 1, first, start_completed + 1);
      hold_status = 1;
      feed_job(first, 0, secret.size(), secret);
      while (!status_valid_o) @(negedge clk);
      if (status_core_o != first || active_o != 2'b11 || stop_seen[peer])
        $fatal(1, "Missing first completion while the peer is delayed");
      // The peer must continue while the first completion is held.
      feed_job(peer, 8, matrix.size(), matrix);
      while (!stop_seen[peer]) @(negedge clk);
      if (status_stalls <= start_stalls || job_count != start_completed)
        $fatal(1, "Missing simultaneous active/held-completion witness");
      hold_status = 0;
      while (active_o != 0 || live[0] || live[1]) @(negedge clk);
      if (job_count != start_completed + 2 || completed_cores[start_completed] != first ||
          completed_cores[start_completed + 1] != peer)
        $fatal(1, "Wrong completion order or duplicate credit");
      results.sample((suite == "KG-A06" ? 2 : 0) + first);
    end
  endtask

  // KG-A18: A foreign, not-yet-issued, or duplicate ID must earn no credit.
  task automatic reject_unissued_completions();
    logic [15:0] ids_issued[2];
    for (int variant = 0; variant < 3; variant++) begin
      @(negedge clk);
      probe_reset = 1;
      probe_response = '0;
      repeat (2) @(negedge clk);
      probe_reset = 0;
      probe_start = 1;
      probe_response.raw.ready = 1;
      probe_response.raw.input_ready = 1;
      do @(posedge clk); while (!probe_start_ready);
      @(negedge clk);
      probe_start = 0;
      while (completion_probe.state != completion_probe.SEED_WAIT) @(negedge clk);
      probe_response.raw.output_id = probe_request.raw.id;
      probe_response.raw.output_bytes = 16;
      probe_response.raw.output_valid = 1;
      repeat (8) begin
        do @(posedge clk); while (!probe_request.raw.output_ready);
        @(negedge clk);
      end
      probe_response.raw.output_valid = 0;
      probe_response.raw.done_id = probe_request.raw.id;
      probe_response.raw.done_valid = 1;
      do @(posedge clk); while (!probe_request.raw.done_ready);
      @(negedge clk);
      probe_response.raw.done_valid = 0;
      probe_response.sample.ready = 1;
      probe_response.sample.input_ready = 1;
      for (int c = 0; c < 2; c++) begin
        probe_response.sample.core = 1'(c);
        do @(posedge clk); while (!probe_request.sample.valid);
        ids_issued[c] = probe_request.sample.id;
        @(negedge clk);
      end
      probe_response.sample.ready = 0;
      if (ids_issued[0] != 16'h1210 || ids_issued[1] != 16'h1211 || probe_fault)
        $fatal(1, "KG-A18 did not observe the intended sample jobs");
      if (variant == 2) begin
        probe_response.sample.done_id = ids_issued[0];
        probe_response.sample.done_valid = 1;
        do @(posedge clk); while (!probe_request.sample.done_ready);
        @(negedge clk);
        probe_response.sample.done_valid = 0;
        @(negedge clk);
        if (probe_fault || completion_probe.s1_ready_r != 7'b0000001)
          $fatal(1, "KG-A18 legitimate first completion did not earn credit");
      end
      case (variant)
        0: probe_response.sample.done_id = 16'h3410;
        1: probe_response.sample.done_id = 16'h1212;
        2: probe_response.sample.done_id = ids_issued[0];
      endcase
      probe_response.sample.done_valid = 1;
      do @(posedge clk); while (!probe_request.sample.done_ready);
      @(negedge clk);
      probe_response.sample.done_valid = 0;
      if (!probe_fault || probe_code != 2)
        $fatal(1, "KG-A18 accepted an invalid completion ID");
      repeat (2) @(negedge clk);
      if (!probe_fault || !probe_done || probe_code != 2 ||
          completion_probe.s1_ready_r != (variant == 2 ? 7'b0000001 : 7'd0))
        $fatal(1, "KG-A18 invalid completion changed the readiness credit");
      results.sample(2 + variant);
      $display("KG-A18 [CHECKED] rejected invalid completion variant %0d", variant);
    end
  endtask

  class keygen_sampler_test extends uvm_test;
    `uvm_component_utils(keygen_sampler_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
      int hits, total, bins_expected, jobs_expected = 2;
      string regroup_path;
      phase.raise_objection(this);
      if (!$value$plusargs("KG_SAMPLER_SUITE=%s", suite) ||
          !$value$plusargs("KG_SAMPLER_CSV=%s", result_path))
        `uvm_fatal("KG_SAMPLER_CFG", "Missing suite or CSV path")
      case (suite)
        "KG-A04": bins_expected = 5;
        "KG-A05": bins_expected = 32;
        "KG-A06": begin bins_expected = 4; jobs_expected = 6; end
        "KG-A10": begin bins_expected = 3584; jobs_expected = 14; end
        "KG-A18": begin bins_expected = 5; jobs_expected = 4; end
        default: `uvm_fatal("KG_SAMPLER_CFG", "Unknown suite")
      endcase
      results = new(bins_expected);
      results.set_inst_name(suite);
      transcript = $fopen(result_path, "w");
      if (!transcript) `uvm_fatal("KG_SAMPLER_CFG", "Cannot open checked-job CSV")
      if (suite == "KG-A10") begin
        if (!$value$plusargs("KG_REGROUP_CAPTURE=%s", regroup_path))
          `uvm_fatal("KG-A10", "Missing regroup capture path")
        regroup_capture = $fopen(regroup_path, "w");
        if (!regroup_capture) `uvm_fatal("KG-A10", "Cannot open regroup capture")
      end
      $fdisplay(transcript, "job,core,mode,param,coefficients,regroup_words");
      repeat (3) @(negedge clk);
      rst = 0;
      case (suite)
        "KG-A04": check_matrix();
        "KG-A05": check_secret_candidates();
        "KG-A06", "KG-A18": check_contexts();
        "KG-A10": check_regroup();
      endcase
      if (suite == "KG-A18") reject_unissued_completions();
      void'(results.checks.get_inst_coverage(hits, total));
      if (hits != bins_expected || total != bins_expected ||
          job_count != jobs_expected)
        `uvm_fatal(suite, $sformatf("Incomplete checks, %0d/%0d bins, %0d jobs",
                                 hits, total, job_count))
      $fclose(transcript);
      if (regroup_capture) $fclose(regroup_capture);
      `uvm_info(suite, $sformatf("%s PASS   %0d jobs, %0d/%0d bins", suite, job_count, hits, total), UVM_NONE)
      test_passed = 1;
      phase.drop_objection(this);
    endtask
  endclass

  initial run_test("keygen_sampler_test");
  initial begin
    #1ms;
    $fatal(1, "KeyGen sampler watchdog expired");
  end
endmodule
`endif
`else
`timescale 1ns/1ps
module kg_uvm_bank_pipe;
 bit test_passed;
 logic clk=0;always #5 clk=~clk;
 logic rst=1;
 logic [1:0] input_valid_i=0,input_write_i=0,input_ready_o;
 logic [1:0][9:0] input_address_i=0;
 logic [1:0][91:0] input_data_i=0;
 logic [1:0] output_valid_o,output_write_o,output_ready_i;
 logic [1:0][9:0] output_address_o,response_address;
 logic [1:0][91:0] output_data_o,response_data;
 logic [1:0] response_valid,response_write,response_ready=3;
 logic collision;
 bank_request_pipe dut(.*);
 poly_bram ram(.clk(clk),.rst(rst),
  .a_valid_i(output_valid_o[0]),.a_write_i(output_write_o[0]),.a_address_i(output_address_o[0]),.a_data_i(output_data_o[0]),.a_ready_o(output_ready_i[0]),
  .a_response_valid_o(response_valid[0]),.a_response_write_o(response_write[0]),.a_response_address_o(response_address[0]),.a_response_data_o(response_data[0]),.a_response_ready_i(response_ready[0]),
  .b_valid_i(output_valid_o[1]),.b_write_i(output_write_o[1]),.b_address_i(output_address_o[1]),.b_data_i(output_data_o[1]),.b_ready_o(output_ready_i[1]),
  .b_response_valid_o(response_valid[1]),.b_response_write_o(response_write[1]),.b_response_address_o(response_address[1]),.b_response_data_o(response_data[1]),.b_response_ready_i(response_ready[1]),.collision_o(collision));
 typedef struct packed {bit write;bit [9:0] address;bit [91:0] data;int age;} item_t;
 item_t pending_a[$],pending_b[$],expected_a[$],expected_b[$];
 bit [91:0] logical_model[1024],physical_model[1024];
 bit [1:0] admitted,committed;
 int ages=0,accepted=0,issued=0,reads=0,writes=0,replies=0,age_checks=0;
 int full_clocks=0,renewals=0,bypass=0,resets=0,reset_pending=0,reset_read_phases=0;
 bit [1:0] response_full_seen, request_full_seen;
 int held_read_checks, discarded_responses;
 bit [1:0] held_read;
 logic [1:0][9:0] held_address;
 logic [1:0][91:0] held_data;
 task automatic issue(input int p,ref item_t own[$],ref item_t other[$]);
  item_t e;
  if(own.size()==0)$fatal(1,"RAM issued an unaccepted request");
  e=own[0];
  if({output_write_o[p],output_address_o[p],output_data_o[p]}!=={e.write,e.address,e.data})$fatal(1,"Queue reordered/corrupted request");
  foreach(other[j])begin
   if(other[j].age<e.age && other[j].address==e.address && (other[j].write || e.write))$fatal(1,"Younger conflicting request overtook older request");
   age_checks++;
  end
  e=own.pop_front();issued++;
  if(e.write)physical_model[e.address]=e.data;
 endtask
 task automatic accept(input int p,ref item_t pending[$],ref item_t expected[$]);
  item_t e,reply;
  e.write=input_write_i[p];e.address=input_address_i[p];e.data=input_data_i[p];e.age=ages++;
  pending.push_back(e);reply=e;
  if(e.write)begin logical_model[e.address]=e.data;writes++;end
  else begin reply.data=logical_model[e.address];reads++;end
  expected.push_back(reply);accepted++;
  if(pending.size()>2 || expected.size()>4)$fatal(1,"Exceeded bounded physical-port storage");
 endtask
 task automatic reply(input int p,ref item_t expected[$]);
  item_t e;
  if(response_valid[p])begin
   if(expected.size()==0)$fatal(1,"Unowned RAM response");
   e=expected[0];
   if({response_write[p],response_address[p]}!=={e.write,e.address})$fatal(1,"Response order/metadata");
   if(!e.write && response_data[p]!==e.data)$fatal(1,"Read differs from acceptance-ordered independent memory model");
   if(response_ready[p])begin e=expected.pop_front();replies++;end
  end
 endtask
 always @(posedge clk)begin
  admitted=input_valid_i & input_ready_o;committed=output_valid_o & output_ready_i;
  if(rst)begin
   discarded_responses += expected_a.size() + expected_b.size();
   held_read=0;
   pending_a.delete();pending_b.delete();expected_a.delete();expected_b.delete();admitted=0;committed=0;
   for(int a=0;a<1024;a++)logical_model[a]=physical_model[a];
  end else begin
   // KG-M05: Observe both response slots full and keep checking stalled read data.
   response_full_seen |= {ram.b_pending_valid && ram.b_skid_valid,
                          ram.a_pending_valid && ram.a_skid_valid};
   for (int port = 0; port < 2; port++) begin
    if (dut.count_r[port] == 2) request_full_seen[port] = 1;
    if (held_read[port]) begin
     if (!response_valid[port] || response_write[port] ||
         response_data[port] !== held_data[port] || response_address[port] !== held_address[port])
      $fatal(1, "Read response changed while stalled");
     held_read_checks++;
    end
    held_read[port] = response_valid[port] && !response_write[port] && !response_ready[port];
    held_data[port] = response_data[port];
    held_address[port] = response_address[port];
   end
   reply(0,expected_a);reply(1,expected_b);
   if(committed[0])issue(0,pending_a,pending_b);
   if(committed[1])issue(1,pending_b,pending_a);
   // Same-edge source acceptance order is A then B,independent of the DUT's age bits.
   if(admitted[0])accept(0,pending_a,expected_a);
   if(admitted[1])accept(1,pending_b,expected_b);
   if(dut.count_r[0]==2 || dut.count_r[1]==2)full_clocks++;
   if((|(admitted & committed)))renewals++;
   if(committed[1] && dut.count_r[0]==2 && response_valid[0] && !response_ready[0])bypass++;
   if(collision)$fatal(1,"Queue ordering failed to serialize conflicting heads");
  end
 end
 task automatic occupied_reset(input bit phase);
  int wait_count;
  input_valid_i=0;response_ready=3;wait_count=0;
  while(expected_a.size() || expected_b.size())begin
   @(negedge clk);if(wait_count++>1000)$fatal(1,"Pre-reset drain stalled");
  end
  if(dut.read_r[0]!=phase)begin
   input_valid_i=1;input_write_i=1;input_address_i[0]=10;input_data_i[0]=92'(accepted);
   do @(negedge clk);while(!admitted[0]);input_valid_i=0;
   while(expected_a.size())@(negedge clk);
  end
  input_valid_i=3;input_write_i=3;response_ready=0;
  for(int n=0;n<14;n++)begin
   for(int p=0;p<2;p++)if(admitted[p] || n==0)begin
    input_address_i[p]=10'(10+p);input_data_i[p]=92'(accepted+p);
   end
   @(negedge clk);
  end
  if(dut.count_r[0]!=2 || dut.count_r[1]!=2 || dut.read_r[0]!=phase)$fatal(1,"Reset did not cover full queue/pointer phase");
  reset_pending+=pending_a.size()+pending_b.size();reset_read_phases|=1<<dut.read_r[0];
  rst=1;input_valid_i=0;repeat(3)@(negedge clk);rst=0;resets++;
 endtask
 task automatic run_checked_cases();
  int seed,unused,watchdog;
  seed=20261029;unused=$urandom(seed);
  for(int a=0;a<1024;a++)begin logical_model[a]=0;physical_model[a]=0;end
  repeat(3)@(negedge clk);rst=0;
  // Real RAM,all initialized addresses,continuous dual-port II1 at both boundaries.
  for(int n=0;n<256;n++)begin
   input_valid_i=3;input_write_i=n<128?3:0;response_ready=3;
   input_address_i[0]=10'(2*(n%32));input_address_i[1]=10'(2*(n%32)+1);
   input_data_i[0]=92'(n)*92'h123456789ab;input_data_i[1]=~input_data_i[0];
   @(negedge clk);
   if(admitted!=3 || (n>=3 && committed!=3))$fatal(1,"Dual-port continuous rate below II1");
  end
  input_valid_i=0;repeat(8)@(negedge clk);
  for(int n=0;n<20000;n++)begin
   if(n inside {1000,7000,14000})occupied_reset(n==7000);
   for(int p=0;p<2;p++)begin
    if(admitted[p] || !input_valid_i[p])begin
     input_valid_i[p]=$urandom_range(0,4)!=0;input_write_i[p]=$urandom_range(0,1);
     input_address_i[p]=10'($urandom_range(0,63));input_data_i[p]={$urandom(),$urandom(),28'($urandom())};
    end
    response_ready[p]=(n%200>=40) && $urandom_range(0,3)!=0;
   end
   if(n%500<70)response_ready[0]=0;
   @(negedge clk);
  end
  input_valid_i=0;response_ready=3;watchdog=0;
  while(expected_a.size() || expected_b.size())begin @(negedge clk);if(watchdog++>1000)$fatal(1,"Failed to drain after backpressure release");end
  if(full_clocks==0 || renewals==0 || bypass==0 || reset_pending!=12 || resets!=3 || reset_read_phases!=3 || reads<1000 || age_checks==0)$fatal(1,"Missing request-pipeline pressure scenario");
  if (request_full_seen != 2'b11 || response_full_seen != 2'b11 ||
      held_read_checks == 0 || (|response_valid) || replies + discarded_responses != accepted)
   $fatal(1, "Request/response occupancy, drain, or reply accounting incomplete");
  $display("KG-M05 PASS   %0d accepted, %0d replies, %0d reset discards, %0d held-read checks",
           accepted, replies, discarded_responses, held_read_checks);
  for (int port = 0; port < 2; port++) begin
   if (request_full_seen[port]) focused_checks.sample(port);
   if (response_full_seen[port]) focused_checks.sample(2 + port);
  end
  focused_checks.sample(4); // Held read metadata and data matched.
  focused_checks.sample(5); // All requests accounted for after draining.
  $display("DILITHIUM_BANK_PIPE_PASS:%0d accepted/%0d issued/%0d replies/%0d reads/%0d writes/%0d age checks/%0d full clocks/%0d renewals/%0d independent bypasses/%0d resets/%0d discarded pending/reset phases%0d;real RAM/acceptance-ordered model/dual-port II1",accepted,issued,replies,reads,writes,age_checks,full_clocks,renewals,bypass,resets,reset_pending,reset_read_phases);
  test_passed = 1;
 endtask

  `include "dilithium_tests.sv"
 initial begin #1000000;$fatal(1,"Bank-pipe watchdog");end
endmodule

`timescale 1ns/1ps
module kg_uvm_memory;
  bit test_passed;
  parameter bit CYCLE_REFERENCE=0,COHERENT_ADMISSION=0,LOCAL_DESCRIPTOR=0;
  import dilithium_pkg::*;
  logic clk=0;always #5 clk=~clk;
  logic rst=1;
  logic [1:0] command_valid_i,command_ready_o;
  logic [1:0][3:0] busy_o,done_valid_o,done_ready_i,done_error_o;
  logic [1:0][3:0][1:0] command_mode_i;
  logic [1:0][3:0] command_mask_i,command_write_i,write_valid_i,write_ready_o;
  logic [1:0][3:0] read_valid_o,read_ready_i,read_last_o;
  logic [1:0][3:0][9:0] command_base_i,read_address_o;
  logic [1:0][3:0][10:0] command_words_i;
  logic [1:0][3:0][91:0] write_data_i,read_data_o;
  wire [1:0][3:0][9:0] write_address_i='0;
  logic [3:0] collision_o;
  memory #(.COHERENT_ADMISSION(COHERENT_ADMISSION),.LOCAL_DESCRIPTOR(LOCAL_DESCRIPTOR)) dut(.*);
  generate if(CYCLE_REFERENCE)begin:timing_reference
    for(genvar p=0;p<2;p++)begin:port_shadow
      logic ready;
      logic [3:0] busy,write_ready,read_valid,read_last,done_valid,done_error;
      logic [3:0] request_valid,request_write,response_ready;
      logic [3:0][91:0] read_data,request_data;
      logic [3:0][9:0] read_address,request_address;
      int compared=0;
      // Compare the optimized paired capture to the unchanged safe standalone
      // capture. Driver commands obey ready,so coherent admission is equivalent.
      memory_port #(.COHERENT_ADMISSION(0)) reference_port(
        .clk(clk),.rst(rst),.command_valid_i(command_valid_i[p]),.command_ready_o(ready),.busy_o(busy),
        .command_mask_i(command_mask_i[p]),.command_write_i(command_write_i[p]),
        .command_base_i(command_base_i[p]),.command_words_i(command_words_i[p]),.command_mode_i(command_mode_i[p]),
        .write_valid_i(write_valid_i[p]),.write_ready_o(write_ready),.write_data_i(write_data_i[p]),
        .write_address_i(write_address_i[p]),.read_valid_o(read_valid),.read_ready_i(read_ready_i[p]),
        .read_data_o(read_data),.read_address_o(read_address),.read_last_o(read_last),
        .done_valid_o(done_valid),.done_ready_i(done_ready_i[p]),.done_error_o(done_error),
        .request_valid_o(request_valid),.request_write_o(request_write),.request_address_o(request_address),
        .request_data_o(request_data),.request_ready_i(dut.request_ready[p]),
        .response_valid_i(dut.response_valid[p]),.response_write_i(dut.response_write[p]),
        .response_address_i(dut.response_address[p]),.response_data_i(dut.response_data[p]),
        .response_ready_o(response_ready));
      always @(posedge clk)if(!rst)begin
        if({ready,busy,write_ready,read_valid,read_last,read_data,read_address,done_valid,done_error,
            request_valid,request_write,request_data,response_ready} !==
           {command_ready_o[p],busy_o[p],write_ready_o[p],read_valid_o[p],read_last_o[p],read_data_o[p],
            read_address_o[p],done_valid_o[p],done_error_o[p],dut.request_valid[p],dut.request_write[p],
            dut.request_data[p],dut.response_ready[p]})
          $fatal(1,"Memory timing change altered a control/data pin/cycle port%0d",p);
        for(int b=0;b<4;b++)if(request_valid[b] && request_address[b]!==dut.request_address[p][b])
          $fatal(1,"Memory timing change altered accepted request address port%0d bank%0d",p,b);
        compared++;
      end
      final $display("MEMORY_PORT_CYCLE_REFERENCE_PASS:coherent%0d port%0d cycles%0d",COHERENT_ADMISSION,p,compared);
    end
  end endgenerate
  typedef struct packed {logic [9:0] address;logic [91:0] data;} read_t;
  read_t expected[2][4][$];
  typedef struct packed {logic writing;logic [9:0] address;logic [91:0] data;} request_t;
  request_t physical_expected[2][4][$];
  logic [1:0][3:0] physical_fire,physical_write;
  logic [1:0][3:0][9:0] physical_address;
  logic [1:0][3:0][91:0] physical_data;
  int physical_requests=0,queued_conflicts=0;
  // Observe the RAM boundary after the new registered request queues.
  for(genvar bank_probe=0;bank_probe<4;bank_probe++)begin:physical_probe
    for(genvar port_probe=0;port_probe<2;port_probe++)begin:physical_port
      assign physical_fire[port_probe][bank_probe]=dut.banks.bank[bank_probe].queued_valid[port_probe] && dut.banks.bank[bank_probe].queued_ready[port_probe];
      assign physical_write[port_probe][bank_probe]=dut.banks.bank[bank_probe].queued_write[port_probe];
      assign physical_address[port_probe][bank_probe]=dut.banks.bank[bank_probe].queued_address[port_probe];
      assign physical_data[port_probe][bank_probe]=dut.banks.bank[bank_probe].queued_data[port_probe];
    end
  end
  logic [91:0] model[4][1024];
  logic initialized[4][1024];
  logic [91:0] held_data[2][4];logic [9:0] held_addr[2][4];logic held_last[2][4],held[2][4];
  int sent[2][4],received[2][4],epoch[2][4],command_epoch[2],base_cfg[2][4],words_cfg[2][4];
  int mode_cfg[2][4];
  bit write_cfg[2][4],write_stalled[2][4];
  bit gaps=0,drive=0;
  int cycles=0,writes=0,reads=0,requests=0,max_parallel=0,collisions=0,stable_checks=0,commands=0;
  bit [2:0] keygen_boundary_reads[2][4];
  bit independent_physical_pair;
  function automatic logic [91:0] pattern(input int bank,address,e);
    return {23'(e*17+bank),23'(address^32'h123456),23'(address+e*31),23'(bank*1024+address)};
  endfunction
  function automatic int address_offset(input int index,mode);
    case(mode)
      1:return 2*index;
      2:return (index/2)%8;
      3:return (index/32)*8+(index/2)%8;
      default:return index;
    endcase
  endfunction
  always @(negedge clk)if(drive && !rst)begin
    for(int p=0;p<2;p++)for(int b=0;b<4;b++)begin
      if(!write_stalled[p][b])begin
        write_valid_i[p][b]=busy_o[p][b] && !done_valid_o[p][b] && write_cfg[p][b] &&
          sent[p][b]<words_cfg[p][b] && (!gaps || (cycles+3*b+p)%7!=0);
        write_data_i[p][b]=pattern(b,base_cfg[p][b]+address_offset(sent[p][b],mode_cfg[p][b]),epoch[p][b]);
      end
      read_ready_i[p][b]=!gaps || (cycles+2*b+3*p)%9>2;
    end
  end
  always @(posedge clk)begin
    int parallel_count;read_t next_read;request_t next_request;
    cycles++;
    if(rst)begin
      for(int p=0;p<2;p++)for(int b=0;b<4;b++)begin
        expected[p][b].delete();physical_expected[p][b].delete();sent[p][b]=0;received[p][b]=0;held[p][b]=0;write_stalled[p][b]=0;
        base_cfg[p][b]=0;words_cfg[p][b]=0;write_cfg[p][b]=0;mode_cfg[p][b]=0;epoch[p][b]=0;
      end
    end else begin
      parallel_count=0;
      for(int p=0;p<2;p++)begin
        if(command_valid_i[p] && command_ready_o[p])begin
          commands++;
          for(int b=0;b<4;b++)if(command_mask_i[p][b] || (command_mask_i[p]==0 && b==0))begin
            sent[p][b]=0;received[p][b]=0;base_cfg[p][b]=int'(command_base_i[p][b]);
            words_cfg[p][b]=int'(command_words_i[p][b]);mode_cfg[p][b]=int'(command_mode_i[p][b]);
            write_cfg[p][b]=command_write_i[p][b];epoch[p][b]=command_epoch[p];
          end
        end
        for(int b=0;b<4;b++)begin
          if(held[p][b])begin
            if(!read_valid_o[p][b] || read_data_o[p][b]!==held_data[p][b] ||
               read_address_o[p][b]!==held_addr[p][b] || read_last_o[p][b]!==held_last[p][b])
              $fatal(1,"Unstable bank response port%0d bank%0d",p,b);
            stable_checks++;
          end
          held[p][b]=read_valid_o[p][b] && !read_ready_i[p][b];
          held_data[p][b]=read_data_o[p][b];held_addr[p][b]=read_address_o[p][b];held_last[p][b]=read_last_o[p][b];
          write_stalled[p][b]=write_valid_i[p][b] && !write_ready_o[p][b];
          if(write_valid_i[p][b] && write_ready_o[p][b])sent[p][b]++;
          if(read_valid_o[p][b] && read_ready_i[p][b])begin
            if(expected[p][b].size()==0)$fatal(1,"Unexpected read response");
            next_read=expected[p][b].pop_front();
            if(read_address_o[p][b]!==next_read.address || read_data_o[p][b]!==next_read.data)
              $fatal(1,"Bank payload/address mismatch p%0d b%0d a%0d",p,b,read_address_o[p][b]);
            if(read_address_o[p][b]!==10'(base_cfg[p][b]+address_offset(received[p][b],mode_cfg[p][b])) ||
              read_last_o[p][b] !== (received[p][b]+1==words_cfg[p][b]))
              $fatal(1,"Bank burst order/last mismatch");
            case (read_address_o[p][b])
              0: keygen_boundary_reads[p][b][0] = 1;
              63: keygen_boundary_reads[p][b][1] = 1;
              1023: keygen_boundary_reads[p][b][2] = 1;
              default: ;
            endcase
            received[p][b]++;reads++;
          end
        end
      end
      // Physical issue must match an earlier accepted request exactly.
      // Front acceptance is not RAM issue after adding the request pipeline.
      for(int p=0;p<2;p++)for(int b=0;b<4;b++)if(physical_fire[p][b])begin
        if(physical_expected[p][b].size()==0)$fatal(1,"RAM issued an unaccepted bank request");
        next_request=physical_expected[p][b].pop_front();
        if({physical_write[p][b],physical_address[p][b],physical_data[p][b]}!==
           {next_request.writing,next_request.address,next_request.data})$fatal(1,"Physical bank request reordered/corrupted");
        physical_requests++;
      end
      // Independent acceptance-order model:A precedes B on the same edge.
      // Conflicting writes may both enqueue;the backend must serialize them.
      for(int p=0;p<2;p++)for(int b=0;b<4;b++)
        if(dut.request_valid[p][b] && dut.request_ready[p][b])begin
          parallel_count++;requests++;
          next_request.writing=dut.request_write[p][b];next_request.address=dut.request_address[p][b];next_request.data=dut.request_data[p][b];
          physical_expected[p][b].push_back(next_request);
          if(physical_expected[p][b].size()>2)$fatal(1,"Bank request queue exceeded its bound");
          if(dut.request_write[p][b])begin
            if(dut.request_data[p][b]!==pattern(b,dut.request_address[p][b],epoch[p][b]))$fatal(1,"Bank write payload/order mismatch");
            model[b][dut.request_address[p][b]]=dut.request_data[p][b];initialized[b][dut.request_address[p][b]]=1;writes++;
          end else begin
            if(!initialized[b][dut.request_address[p][b]])$fatal(1,"Test read never initialized word");
            next_read.address=dut.request_address[p][b];next_read.data=model[b][next_read.address];expected[p][b].push_back(next_read);
          end
        end
      for(int b=0;b<4;b++)begin
        if (physical_fire[0][b] && physical_fire[1][b] &&
            physical_address[0][b] != physical_address[1][b])
          independent_physical_pair = 1;
        if(collision_o[b])collisions++;
        if(dut.request_valid[0][b] && dut.request_ready[0][b] && dut.request_valid[1][b] && dut.request_ready[1][b] &&
           dut.request_address[0][b]==dut.request_address[1][b] && (dut.request_write[0][b] || dut.request_write[1][b]))queued_conflicts++;
        if(physical_fire[0][b] && physical_fire[1][b] && physical_address[0][b]==physical_address[1][b] &&
           (physical_write[0][b] || physical_write[1][b]))$fatal(1,"Physical collision accepted");
      end
      if(parallel_count>max_parallel)max_parallel=parallel_count;
    end
  end
  task automatic launch(input int p,input logic [3:0] mask,writes_mask,
                        input int base,count,e,input int mode=0);
    @(negedge clk);
    command_mask_i[p]=mask;command_write_i[p]=writes_mask;command_epoch[p]=e;
    for(int b=0;b<4;b++)begin
      command_base_i[p][b]=10'(base);command_words_i[p][b]=11'(count);command_mode_i[p][b]=2'(mode);
    end
    #1;if(!command_ready_o[p])$fatal(1,"Selected bank ports not idle at launch");
    command_valid_i[p]=1;@(negedge clk);command_valid_i[p]=0;
  endtask
  task automatic retire(input int p,input bit error=0,input logic [3:0] selected=0);
    int watchdog;logic [3:0] mask;
    mask=selected!=0?selected:command_mask_i[p]!=0?command_mask_i[p]:4'b0001;
    watchdog=0;
    while((done_valid_o[p]&mask)!=mask)begin @(negedge clk);watchdog++;if(watchdog>20000)$fatal(1,"Memory burst timeout");end
    if((done_error_o[p]&mask)!==(error?mask:4'b0))$fatal(1,"Unexpected burst status port%0d",p);
    for(int b=0;b<4;b++)if(mask[b] && physical_expected[p][b].size()!=0)
      $fatal(1,"Bank burst reported complete before its queued requests reached RAM");
    repeat(4)begin @(negedge clk);if((done_valid_o[p]&mask)!=mask || (done_error_o[p]&mask)!==(error?mask:4'b0))$fatal(1,"Unstable completion");end
    done_ready_i[p]=mask;@(negedge clk);done_ready_i[p]=0;
  endtask
  task automatic check_maps;
    span_t s,t;int k,l;bit seen[4][1024];
    for(int level=0;level<3;level++)begin
      k=int'(rows(2'(level)));l=int'(columns(2'(level)));
      foreach(seen[b,w])seen[b][w]=0;
      for(int role=0;role<=int'(ROLE_W1);role++)if(role!=int'(ROLE_ROW))begin
        int n;n=(role==int'(ROLE_Y) || role==int'(ROLE_S1) || role==int'(ROLE_YHAT))?l:
          role==int'(ROLE_W1)?1:k;
        for(int i=0;i<n;i++)begin
          s=span(2'(level),role_e'(role),5'(i));
          if(!s.valid || int'(s.base)+int'(s.words)>1024)$fatal(1,"Invalid fixed Sign span");
          for(int w=int'(s.base);w<int'(s.base)+int'(s.words);w++)begin
            if(seen[s.bank][w])$fatal(1,"Fixed Sign regions alias level%0d role%0d",level,role);
            seen[s.bank][w]=1;
          end
        end
      end
      // Level5's last w0 intentionally takes the accumulator only AFTER
      // its final row;before then the accumulator is otherwise disjoint.
      s=span(2'(level),ROLE_ROW,0);t=span(2'(level),ROLE_W0,5'(k-1));
      if(level==2 && (s.bank!=t.bank || s.base!=t.base))$fatal(1,"Missing final-row scratch reuse");
      s=span(2'(level),ROLE_PK_T1,0);
      if(!s.valid || int'(s.base)+int'(s.words)>1024 || s.base<9*64)$fatal(1,"KeyGen packed t1 overlaps A ring");
      if(span(2'(level),ROLE_Y,5'(l)).valid || span(2'(level),ROLE_T0,5'(k)).valid)
        $fatal(1,"Out-of-range role accepted");
    end
    if(span(3,ROLE_Y,0).valid)$fatal(1,"Invalid level accepted");
  endtask
  task automatic run_checked_cases();
    command_valid_i=0;command_mask_i=0;command_write_i=0;command_base_i=0;command_words_i=0;
    write_valid_i=0;write_data_i=0;read_ready_i=0;done_ready_i=0;command_mode_i=0;command_epoch[0]=1;command_epoch[1]=2;
    foreach(initialized[b,w])initialized[b][w]=0;
    check_maps();repeat(3)@(negedge clk);rst=0;drive=1;
    launch(0,15,15,0,1024,1);retire(0);
    // Terminal capacity around every relevant carry boundary,with both read
    // and write handshakes. The real-RAM scoreboards remain the data oracle.
    if(CYCLE_REFERENCE)begin
      int counts[15]='{1,2,3,31,33,63,65,127,129,255,257,511,513,1023,1024};
      foreach(counts[i])begin
        launch(0,1,1,0,counts[i],20+i);retire(0);
        launch(1,1,0,0,counts[i],0);retire(1);
      end
    end
    fork launch(0,15,0,0,1024,1);launch(1,15,0,0,1024,1);join
    fork retire(0);retire(1);join
    gaps=1;
    fork launch(0,15,15,64,128,2);launch(1,15,0,512,128,1);join
    fork retire(0);retire(1);join
    // Both streams begin at the same address:the physical A/B collision
    // policy must serialize each conflict and preserve every accepted write.
    fork launch(0,15,15,256,128,3);launch(1,15,15,256,128,4);join
    fork retire(0);retire(1);join
    launch(0,15,0,256,128,0);retire(0);
    launch(0,0,0,0,64,0);retire(0,1);
    launch(0,1,2,0,64,0);retire(0,1);
    launch(0,1,0,1000,25,0);retire(0,1);
    launch(1,1,0,0,0,0);retire(1,1);
    // Free bank1 is admitted on portA while bank0 is still streaming.
    launch(0,1,0,0,256,0);
    launch(0,2,2,700,64,6);
    retire(0,0,2);retire(0,0,1);
    fork launch(0,15,15,0,32,7,1);launch(1,15,15,1,32,8,1);join
    fork retire(0);retire(1);join
    launch(0,15,0,0,64,0);retire(0);
    launch(0,1,0,1000,13,0,1);retire(0,1);
    // Pre-NTT repeats each compact word twice,then revisits the8 words;
    // natural secret serialization walks all16 compact words in quarters.
    launch(0,15,0,0,32,0,2);retire(0);
    launch(1,15,0,0,64,0,3);retire(1);
    launch(0,1,0,1020,32,0,2);retire(0,1);
    launch(1,1,0,1010,64,0,3);retire(1,1);
    launch(0,1,0,0,31,0,2);retire(0,1);
    fork launch(0,15,0,0,1024,0);launch(1,15,0,0,1024,0);join
    repeat(8)@(negedge clk);rst=1;write_valid_i=0;repeat(3)@(negedge clk);rst=0;
    fork launch(0,15,15,900,64,5);launch(1,15,0,0,64,0);join
    fork retire(0);retire(1);join
    launch(1,15,0,900,64,0);retire(1);
    if(max_parallel!=8 || queued_conflicts==0 || stable_checks==0)$fatal(1,"Missing real port concurrency/stall/collision stimulus");
    for(int p=0;p<2;p++)for(int b=0;b<4;b++)if(physical_expected[p][b].size()!=0)$fatal(1,"Bank completed before physical requests drained");
    // KG-M04 / KG-M08: Credit only checked physical operations and boundary reads.
    if (collisions != 0 || !independent_physical_pair)
      $fatal(1, "Physical RAM conflict or missing independent access witness");
    foreach (keygen_boundary_reads[p,b])
      if (keygen_boundary_reads[p][b] != 3'b111)
        $fatal(1, "Boundary read not checked on port %0d bank %0d", p, b);
    if ($test$plusargs("KG_M08")) begin
      foreach (keygen_boundary_reads[p,b])
        for (int boundary = 0; boundary < 3; boundary++)
          if (keygen_boundary_reads[p][b][boundary]) focused_checks.sample(12*p + 3*b + boundary);
      focused_checks.sample(24); // Invalid descriptors above completed with error.
    end else begin
      focused_checks.sample(0); // Independent same-bank physical access.
      focused_checks.sample(1); // Queued conflict, serialized at the RAM.
    end
    $display("KG-M04 PASS   %0d queued conflicts, %0d parallel requests, %0d verified reads",
             queued_conflicts, max_parallel, reads);
    $display("KG-M08 PASS   addresses 0, 63 and 1023 read back on all 8 ports, invalid ranges rejected");
    $display("DILITHIUM_DIRECT_MEMORY_PASS:commands%0d writes%0d reads%0d accepted_requests%0d physical_requests%0d max_parallel%0d queued_conflicts%0d physical_collisions%0d stable_checks%0d;all3 maps/reset and both boundaries checked",
      commands,writes,reads,requests,physical_requests,max_parallel,queued_conflicts,collisions,stable_checks);
    test_passed = 1;
  endtask

  `include "dilithium_tests.sv"
  initial begin #5000000;$fatal(1,"Global memory watchdog");end
endmodule

`timescale 1ns/1ps
module kg_uvm_ntt_dma #(parameter bit TIMING_PIPELINE=0,parameter bit REGISTER_RETIREMENT=0);
  bit test_passed;
  import ntt_pkg::*;
  logic clk=0;always #5 clk=~clk;
  logic rst=1,command_valid_i=0,command_ready_o,command_accumulate_i=0;
  logic [3:0] command_row_terms_i=0;
  logic command_row_next_ready_i=0,command_row_wide_ring_i=0,row_term_retired_o,row_wait_matrix_o;
  logic command_check_z_i=0,done_z_reject_o;
  logic [1:0] command_z_level_i=0;
  ntt_op_e command_op_i;
  logic [1:0] command_a_bank_i=0,command_b_bank_i=2,command_c_bank_i=1,command_d_bank_i=1;
  logic [9:0] command_a_base_i=0,command_b_base_i=0,command_c_base_i=0,command_d_base_i=0;
  logic done_valid_o,done_ready_i=0,source_released_o;logic [1:0] done_code_o;
  logic [1:0] memory_command_valid_o,memory_command_ready_i;
  logic [1:0][3:0] memory_command_mask_o,memory_command_write_o,memory_write_valid_o,memory_write_ready_i;
  logic [1:0][3:0][9:0] memory_command_base_o;
  logic [1:0][3:0][9:0] memory_write_address_o;
  logic [1:0][3:0][10:0] memory_command_words_o;
  logic [1:0][3:0][1:0] memory_command_mode_o;
  logic [1:0][3:0][91:0] memory_write_data_o,memory_read_data_i;
  logic [1:0][3:0] memory_read_valid_i,memory_read_ready_o,memory_done_valid_i,memory_done_error_i,memory_done_ready_o;
  ntt_dma dut(.*);
  logic host=1;
  logic [1:0] command_valid,command_ready;
  logic [1:0][3:0] command_mask,command_write,write_valid,write_ready,read_valid,read_ready,read_last;
  logic [1:0][3:0][9:0] command_base,read_address;
  logic [1:0][3:0][10:0] command_words;
  logic [1:0][3:0][1:0] command_mode;
  logic [1:0][3:0][91:0] write_data,read_data;
  logic [1:0][3:0] busy,done_valid,done_ready,done_error;
  logic [3:0] collision;
  logic [1:0] hcommand_valid=0;
  logic [1:0][3:0] hcommand_mask=0,hcommand_write=0,hwrite_valid=0,hread_ready=0,hdone_ready=0;
  logic [1:0][3:0][9:0] hcommand_base=0;
  logic [1:0][3:0][10:0] hcommand_words=0;
  logic [1:0][3:0][1:0] hcommand_mode=0;
  logic [1:0][3:0][91:0] hwrite_data=0;
  logic [2:0][1:0] client_command_valid_i,client_command_ready_o;
  logic [2:0][1:0][3:0] client_command_mask_i,client_command_write_i,client_write_valid_i,client_write_ready_o;
  logic [2:0][1:0][3:0][9:0] client_command_base_i,client_read_address_o;
  logic [2:0][1:0][3:0][10:0] client_command_words_i;
  logic [2:0][1:0][3:0][1:0] client_command_mode_i;
  logic [2:0][1:0][3:0][91:0] client_write_data_i,client_read_data_o;
  wire [2:0][1:0][3:0][9:0] client_write_address_i='0;
  logic [2:0][1:0][3:0] client_read_valid_o,client_read_ready_i,client_read_last_o;
  logic [2:0][1:0][3:0] client_done_valid_o,client_done_error_o,client_done_ready_i;
  logic side_command=0,side_write=0,side_done_ready=0;
  int side_port=0,side_bank=3,split_renewals=0,reserved_split_checks=0;
  bit reuse_source;
  bit keygen_ntt_boundary;
  int dest_hold_cycles, reuse_writes, reuse_cases;
  logic [1:0][3:0] hold_dest_mask;
  logic [91:0] side_data;
  int side_words=0,overlap_cycles=0,side_received=0;
  bit side_read=0;
  logic [91:0] initial_words[4][64];
  logic [22:0] a[256],b[256],c[256];
  int issued[4],received,cycles=0,words_written=0,words_read=0,engine_words=0,commands=0;
  int input_file,output_file,n,serial,operation;string token;
  assign client_command_valid_i[0]=memory_command_valid_o;
  assign client_command_mask_i[0]=memory_command_mask_o;
  assign client_command_write_i[0]=memory_command_write_o;
  assign client_command_base_i[0]=memory_command_base_o;
  assign client_command_words_i[0]=memory_command_words_o;
  assign client_command_mode_i[0]=memory_command_mode_o;
  assign client_write_valid_i[0]=memory_write_valid_o;
  assign client_write_data_i[0]=memory_write_data_o;
  assign client_read_ready_i[0]=memory_read_ready_o;
  assign client_done_ready_i[0]=memory_done_ready_o & ~hold_dest_mask;
  assign memory_command_ready_i=client_command_ready_o[0];
  assign memory_write_ready_i=client_write_ready_o[0];
  assign memory_read_valid_i=client_read_valid_o[0];
  assign memory_read_data_i=client_read_data_o[0];
  assign memory_done_valid_i=client_done_valid_o[0] & ~hold_dest_mask;
  assign memory_done_error_i=client_done_error_o[0];
  assign client_command_valid_i[2]=hcommand_valid;
  assign client_command_mask_i[2]=hcommand_mask;
  assign client_command_write_i[2]=hcommand_write;
  assign client_command_base_i[2]=hcommand_base;
  assign client_command_words_i[2]=hcommand_words;
  assign client_command_mode_i[2]=hcommand_mode;
  assign client_write_valid_i[2]=hwrite_valid;
  assign client_write_data_i[2]=hwrite_data;
  assign client_read_ready_i[2]=hread_ready;
  assign client_done_ready_i[2]=hdone_ready;
  assign command_ready=client_command_ready_o[2];
  assign write_ready=client_write_ready_o[2];
  assign read_valid=client_read_valid_o[2];
  assign read_data=client_read_data_o[2];
  assign read_address=client_read_address_o[2];
  assign read_last=client_read_last_o[2];
  assign done_valid=client_done_valid_o[2];
  assign done_error=client_done_error_o[2];
  // KG-A17: Withhold only destination completion after the source release.
  always_comb begin
    hold_dest_mask = 0;
    if (reuse_source && source_released_o && dest_hold_cycles < 8) begin
      hold_dest_mask[0][command_d_bank_i] = 1;
      hold_dest_mask[1][command_d_bank_i] = 1;
    end
  end
  always_comb begin
    client_command_valid_i[1]=0;client_command_valid_i[1][side_port]=side_command;
    client_command_mask_i[1]=0;client_command_mask_i[1][side_port]=4'b1 << side_bank;
    client_command_write_i[1]=client_command_mask_i[1];client_command_base_i[1]=0;
    client_command_words_i[1]=0;client_command_words_i[1][side_port][side_bank]=64;
    client_command_mode_i[1]=0;client_write_valid_i[1]=0;client_write_valid_i[1][side_port][side_bank]=side_write;
    client_write_data_i[1]=0;client_write_data_i[1][side_port][side_bank]=side_data;
    client_read_ready_i[1]=0;client_done_ready_i[1]=0;client_done_ready_i[1][side_port][side_bank]=side_done_ready;
  end
  bank_fabric #(.TIMING_PIPELINE(TIMING_PIPELINE),.REGISTER_RETIREMENT(REGISTER_RETIREMENT)) memory(
    .clk(clk),.rst(rst),.client_command_valid_i(client_command_valid_i),
    .client_command_ready_o(client_command_ready_o),.client_command_mask_i(client_command_mask_i),
    .client_command_write_i(client_command_write_i),.client_command_base_i(client_command_base_i),
    .client_command_words_i(client_command_words_i),.client_command_mode_i(client_command_mode_i),
    .client_write_valid_i(client_write_valid_i),.client_write_ready_o(client_write_ready_o),.client_write_data_i(client_write_data_i),.client_write_address_i(client_write_address_i),
    .client_read_valid_o(client_read_valid_o),.client_read_ready_i(client_read_ready_i),.client_read_data_o(client_read_data_o),
    .client_read_address_o(client_read_address_o),.client_read_last_o(client_read_last_o),
    .client_done_valid_o(client_done_valid_o),.client_done_error_o(client_done_error_o),
    .client_done_ready_i(client_done_ready_i),.collision_o(collision));
  always @(negedge clk)begin
    cycles++;
    if(!rst && dut.state==dut.READ_RETIRE && dut.sent_r==1)begin
      if(memory.router.owner_r[1][command_a_bank_i]!=0 || !dut.read_done ||
         !memory.memory_done_valid_i[1][command_a_bank_i] ||
         !memory.router.retire_pending_r[1][command_a_bank_i])$fatal(1,"Split renewal lost reserved read port");
      reserved_split_checks++;
    end
  end
  always @(posedge clk)if(!rst)begin
    if(REGISTER_RETIREMENT &&
      |(memory.memory_done_ready_o & ~memory.router.completion_ack_r))
      $fatal(1,"Physical retirement occurred before the client acknowledgement was registered");
    if (|(hold_dest_mask & client_done_valid_o[0])) begin
      if (done_valid_o) $fatal(1, "NTT completion escaped while destination was held");
      dest_hold_cycles <= dest_hold_cycles + 1;
    end
    if(side_write && client_write_ready_o[1][side_port][side_bank])begin
      side_words++;
      if(dut.core_busy)overlap_cycles++;
      if (reuse_source && !done_valid_o && source_released_o) reuse_writes++;
    end
    if(dut.state==dut.READ_RETIRE && dut.read_done && memory_command_valid_o==3 &&
       memory_command_ready_i==1)split_renewals++;
    if(!host)begin
      for(int p=0;p<2;p++)for(int k=0;k<4;k++)begin
        if(memory_write_valid_o[p][k] && memory_write_ready_i[p][k])engine_words++;
      end
    end else begin
      for(int k=0;k<4;k++)if(hwrite_valid[0][k] && write_ready[0][k])begin issued[k]++;words_written++;end
      if(read_valid[0][command_d_bank_i] && hread_ready[0][command_d_bank_i])begin
        if(read_address[0][command_d_bank_i]!=command_d_base_i+received || read_last[0][command_d_bank_i]!=(received==63))
          $fatal(1,"DMA result read address/order mismatch");
        for(int lane=0;lane<4;lane++)$fwrite(output_file,"%06h ",read_data[0][command_d_bank_i][23*lane+:23]);
        received++;words_read++;
      end
      if(side_read && read_valid[0][side_bank] && hread_ready[0][side_bank])begin
        if(read_address[0][side_bank]!=side_received || read_data[0][side_bank]!==92'(side_received*17+serial*97))
          $fatal(1,"Concurrent client RAM data/address mismatch");
        side_received++;
      end
    end
  end
  task automatic initialize_memory;
    @(negedge clk);host=1;hcommand_mask[0]=7;hcommand_write[0]=7;hcommand_words[0]='{default:11'd64};
    if(command_op_i==OP_PRE_NTT)hcommand_words[0][command_a_bank_i]=16;
    for(int k=0;k<4;k++)issued[k]=0;
    hcommand_base=0;hcommand_valid=1;
    @(posedge clk);while(!command_ready[0])@(posedge clk);
    @(negedge clk);hcommand_valid=0;
    while((done_valid[0]&7)!=7)begin
      for(int k=0;k<3;k++)begin
        hwrite_valid[0][k]=issued[k]<int'(hcommand_words[0][k]);
        hwrite_data[0][k]=initial_words[k][issued[k]%64];
      end
      @(negedge clk);
    end
    hwrite_valid=0;hdone_ready[0]=7;@(negedge clk);hdone_ready=0;
  endtask
  task automatic concurrent_writer;
    while(!dut.core_busy)@(negedge clk);
    // On every in-place unary operation,contend exactly when both read ports
    // finish. Client1 wins B's free bank3 while NTT renews A;B must stay owned
    // by NTT until its renewal wins on the following clock.
    if (reuse_source) begin
      while (!source_released_o) @(negedge clk);
      if (done_valid_o) $fatal(1, "Source release did not precede completion");
    end else if(side_port==1)begin
      while(!(dut.state==dut.READ_RETIRE && memory_command_valid_o==3))@(negedge clk);
    end else @(negedge clk);
    side_command=1;
    @(posedge clk);while(!client_command_ready_o[1][side_port])@(posedge clk);
    @(negedge clk);side_command=0;
    for(int w=0;w<64;w++)begin
      side_write=1;side_data=92'(w*17+serial*97);
      @(posedge clk);while(!client_write_ready_o[1][side_port][side_bank])@(posedge clk);
      @(negedge clk);side_write=0;
      if(w%7==0)@(negedge clk);
    end
    while(!client_done_valid_o[1][side_port][side_bank])@(negedge clk);
    if(client_done_error_o[1][side_port][side_bank])$fatal(1,"Concurrent bank writer error");
    side_done_ready=1;@(negedge clk);side_done_ready=0;
  endtask
  task automatic capture_side;
    @(negedge clk);side_read=1;side_received=0;
    hcommand_mask[0]=4'b1 << side_bank;hcommand_write=0;hcommand_base=0;hcommand_words[0][side_bank]=64;
    hcommand_valid=1;@(posedge clk);while(!command_ready[0])@(posedge clk);
    @(negedge clk);hcommand_valid=0;hread_ready[0][side_bank]=1;
    while(!done_valid[0][side_bank])@(negedge clk);
    hread_ready=0;hdone_ready[0]=4'b1 << side_bank;@(negedge clk);hdone_ready=0;side_read=0;
    if(side_received!=64)$fatal(1,"Concurrent write readback incomplete");
  endtask
  task automatic check_destination_reservation;
    if (!reuse_source) return;
    do @(negedge clk); while (!(|(hold_dest_mask & client_done_valid_o[0])));
    hcommand_mask = 0;
    hcommand_mask[0][command_d_bank_i] = 1;
    hcommand_mask[1][command_d_bank_i] = 1;
    hcommand_write = 0;
    hcommand_write[1][command_d_bank_i] = 1;
    hcommand_words = 0;
    for (int port = 0; port < 2; port++)
      hcommand_words[port][command_d_bank_i] = 1;
    hcommand_valid = 3;
    repeat (4) begin
      @(posedge clk);
      if (|command_ready) $fatal(1, "Destination read or write admitted while NTT owned it");
    end
    @(negedge clk);
    hcommand_valid = 0;
  endtask
  task automatic execute;
    int watchdog;
    @(negedge clk);host=0;command_valid_i=1;
    #1;if(!command_ready_o)$fatal(1,"NTT DMA not command-ready");
    @(negedge clk);command_valid_i=0;watchdog=0;
    while(!done_valid_o)begin
      @(negedge clk);
      if(watchdog++>1000)$fatal(1,"NTT DMA timeout case%0d state%0d inputs%0d outputs%0d",serial,dut.state,dut.inputs_r,dut.outputs_r);
    end
    if(done_code_o!=0)$fatal(1,"NTT DMA error case%0d code%0d state%0d inputs%0d outputs%0d",serial,done_code_o,dut.state,dut.inputs_r,dut.outputs_r);
    repeat(3)begin @(negedge clk);if(!done_valid_o || done_code_o!=0)$fatal(1,"DMA completion unstable");end
    done_ready_i=1;@(negedge clk);done_ready_i=0;commands++;
  endtask
  task automatic capture;
    @(negedge clk);host=1;received=0;
    hcommand_mask[0]=4'b1<<command_d_bank_i;hcommand_write=0;
    hcommand_base[0][command_d_bank_i]=command_d_base_i;hcommand_words[0][command_d_bank_i]=64;
    hcommand_valid=1;@(posedge clk);while(!command_ready[0])@(posedge clk);
    @(negedge clk);hcommand_valid=0;
    while((done_valid[0]&hcommand_mask[0])!=hcommand_mask[0])begin
      hread_ready[0][command_d_bank_i]=cycles%7>1;@(negedge clk);
    end
    hread_ready=0;hdone_ready[0]=hcommand_mask[0];@(negedge clk);hdone_ready=0;
    if(received!=64)$fatal(1,"DMA capture missing words");
    $fwrite(output_file,"\n");
  endtask
  task automatic check_withdrawal;
    side_port=0;
    side_command=1;
    hcommand_mask[0]=1;
    hcommand_write[0]=1;
    hcommand_words[0][0]=1;
    hcommand_valid[0]=1;
    @(posedge clk);
    if(client_command_ready_o[1][0] || command_ready[0])
      $fatal(1,"Memory command accepted before staging");
    @(negedge clk);
    if(!client_command_ready_o[1][0] || command_ready[0])
      $fatal(1,"Expected side command to win before withdrawal");
    side_command=0;
    @(posedge clk);
    if(client_command_ready_o[1][0] || command_ready[0] || memory.memory_command_valid_o[0])
      $fatal(1,"Withdrawn winner crossed the grant boundary");
    @(negedge clk);
    if(memory.router.owner_r[0][3]!=3 || !command_ready[0])
      $fatal(1,"Canceled offer reserved a bank or blocked the next transfer");
    @(posedge clk);
    @(negedge clk);
    if(memory.router.owner_r[0][0]!=2 || memory.router.owner_r[0][3]!=3)
      $fatal(1,"Wrong ownership after surviving offer was accepted");
    hcommand_valid=0;
    rst=1;
    repeat(2)@(negedge clk);
    rst=0;
    $display("BANK_STAGED_WITHDRAWAL_PASS:withdrawn winner skipped;surviving offer granted");
  endtask
  task automatic run_checked_cases();
    string directory;
    int regroup_file;
    logic [63:0] packed_word;
    if (!$value$plusargs("KG_UNIT_DIR=%s", directory)) directory = "sim/dilithium";
    keygen_ntt_boundary = $test$plusargs("KG_A11") || $test$plusargs("KG_A10");
    if ($test$plusargs("KG_A10")) begin
      regroup_file = $fopen({directory, "/regroup_words.txt"}, "r");
      if (!regroup_file) $fatal(1, "KG-A10 regroup capture missing");
    end
    input_file=$fopen({directory,"/ntt_inputs.txt"},"r");
    output_file=$fopen({directory,"/ntt_dma_outputs.txt"},"w");
    if(!input_file || !output_file || $fscanf(input_file,"%s %d",token,n)!=2)$fatal(1,"Prepare NTT fixtures");
    $fdisplay(output_file,"%s %0d",token,n);
    repeat(3)@(negedge clk);rst=0;
    if(REGISTER_RETIREMENT)check_withdrawal();
    for(int test=0;test<n;test++)begin
      if($fscanf(input_file,"%d %d",serial,operation)!=2 || serial!=test)$fatal(1,"DMA fixture case");
      for(int i=0;i<256;i++)if($fscanf(input_file,"%h",a[i])!=1)$fatal(1,"DMA fixture A");
      for(int i=0;i<256;i++)if($fscanf(input_file,"%h",b[i])!=1)$fatal(1,"DMA fixture B");
      for(int i=0;i<256;i++)if($fscanf(input_file,"%h",c[i])!=1)$fatal(1,"DMA fixture C");
      command_op_i=ntt_op_e'(operation==4?2:operation);command_accumulate_i=operation==4;
      command_a_bank_i=0;command_b_bank_i=2;command_c_bank_i=1;
      command_d_bank_i=command_op_i==OP_PWM?1:(test%2==0?0:2);
      side_port=command_op_i!=OP_PWM && command_d_bank_i==command_a_bank_i?1:0;
      reuse_source = $test$plusargs("KG_A17") && command_op_i != OP_PWM &&
                     command_d_bank_i != command_a_bank_i;
      side_bank = reuse_source ? int'(command_a_bank_i) : 3;
      dest_hold_cycles = 0;
      reuse_writes = 0;
      foreach(initial_words[k,w])initial_words[k][w]=0;
      for(int w=0;w<64;w++)for(int lane=0;lane<4;lane++)begin
        initial_words[0][w][23*lane+:23]=a[4*w+lane];
        initial_words[2][w][23*lane+:23]=b[4*w+lane];
        initial_words[1][w][23*lane+:23]=c[4*w+lane];
      end
      if(command_op_i==OP_PRE_NTT)for(int w=0;w<16;w++)begin
        int index;initial_words[0][w]=0;
        for(int lane=0;lane<16;lane++)begin
          index=128*(w/8)+8*(w%8)+(lane%8)+(lane>=8?64:0);
          initial_words[0][w][4*lane+:4]=4'(a[index]<=4?a[index]:longint'(a[index])-8380417);
        end
      end
      // KG-A10: Feed the words actually emitted by the sampler regroup block.
      if (regroup_file) begin
        if (command_op_i != OP_PRE_NTT) $fatal(1, "KG-A10 requires Pre-NTT");
        for (int w = 0; w < 16; w++) begin
          if ($fscanf(regroup_file, "%h", packed_word) != 1)
            $fatal(1, "Missing regroup word %0d case %0d", w, serial);
          initial_words[0][w] = {28'd0, packed_word};
        end
      end
      initialize_memory();
      fork execute(); concurrent_writer(); check_destination_reservation(); join
      if (reuse_source) begin
        if (dest_hold_cycles != 8 || reuse_writes == 0)
          $fatal(1, "Missing source reuse or delayed destination retirement");
        reuse_cases++;
      end
      $fdisplay(output_file,"%0d",serial);capture();capture_side();
      if (keygen_ntt_boundary) focused_checks.sample(serial);
      else if (reuse_source) focused_checks.sample(command_op_i == OP_PRE_NTT ? 2 : int'(command_op_i));
    end
    $fclose(input_file);$fclose(output_file);
    if (regroup_file) begin
      if ($fscanf(regroup_file, "%h", packed_word) == 1)
        $fatal(1, "KG-A10 regroup capture has trailing words");
      $fclose(regroup_file);
    end
    if(overlap_cycles==0 || side_words!=n*64)$fatal(1,"Missing actual NTT/concurrent-client overlap");
    if (!keygen_ntt_boundary && (split_renewals != 48 || reserved_split_checks < 48))
      $fatal(1,"Missing deliberate split-port renewals");
    $display("DILITHIUM_NTT_SPLIT_RENEWAL_PASS:%0d deliberate split A/B renewals/%0d reserved-port checks",split_renewals,reserved_split_checks);
    if (!keygen_ntt_boundary)
      $display("KG-M06 PASS   %0d deliberate split renewals, %0d reservation checks", split_renewals, reserved_split_checks);
    if (!keygen_ntt_boundary && !$test$plusargs("KG_A17")) begin
      if (split_renewals != 0) focused_checks.sample(0);
      if (reserved_split_checks != 0) focused_checks.sample(1);
      if (overlap_cycles != 0) focused_checks.sample(2);
    end
    if ($test$plusargs("KG_A17")) begin
      if (reuse_cases == 0) $fatal(1, "No source reuse cases");
      $display("KG-A17 PASS   %0d source-reuse cases with delayed destination completion", reuse_cases);
    end
    $display("DILITHIUM_NTT_DMA_CAPTURE_PASS:commands%0d input_words%0d engine_written%0d readback_words%0d concurrent_writes%0d overlap_cycles%0d;independent Python compare required",commands,words_written,engine_words,words_read,side_words,overlap_cycles);
    test_passed = 1;
  endtask

  `include "dilithium_tests.sv"
  initial begin #10000000;$fatal(1,"NTT DMA global watchdog");end
endmodule

`timescale 1ns/1ps
module kg_uvm_process;
  bit test_passed;
  import dilithium_pkg::*;
  parameter bit EXHAUSTIVE=1;
  logic clk=0;always #5 clk=~clk;
  logic rst=1,input_valid_i,input_ready_o,output_valid_o,output_ready_i;
  process_op_e input_op_i,output_op_o;
  logic [1:0] input_param_i,input_kind_i;
  logic [7:0] input_tag_i,output_tag_o;
  logic [3:0][22:0] input_a_i,input_b_i,output_data_o;
  logic [24:0] input_hint_high_i = 0;
  logic [3:0][9:0] output_high_o;
  logic [3:0] output_reject_o,output_hint_o;
  logic [2:0] output_weight_o;logic output_error_o;
  poly_process dut(.*);
  typedef struct packed {
    process_op_e op;logic [7:0] tag;logic error;
    logic [3:0][22:0] data;logic [3:0][9:0] high;
    logic [3:0] reject,hint;logic [2:0] weight;
  } result_t;
  result_t expected[$],held_value;
  bit held=0,gaps=0;int cycles=0,accepted=0,checked=0,errors_checked=0,stalls=0,tag=0;
  int decomp_coefficients=0;
  function automatic result_t reference_value;
    result_t r;int a,b,h,lo,gamma,alpha,beta,bound,magnitude;
    r='0;r.op=input_op_i;r.tag=input_tag_i;r.error=input_param_i==3;
    gamma=input_param_i==0?95232:261888;alpha=2*gamma;
    beta=input_param_i==0?78:input_param_i==1?196:120;
    for(int i=0;i<4;i++)begin
      a=int'(input_a_i[i]);b=int'(input_b_i[i]);r.error|=a>=8380417;
      case(input_op_i)
        PROC_ADD:begin r.error|=b>=8380417;r.data[i]=23'((a+b)%8380417);end
        PROC_SUB:begin r.error|=b>=8380417;r.data[i]=23'((a+8380417-b)%8380417);end
        PROC_P2R:begin
          h=(a+4095)/8192;lo=a-h*8192;r.high[i]=10'(h);r.data[i]=23'(lo<0?lo+8380417:lo);
        end
        PROC_DECOMPOSE,PROC_USEHINT:begin
          // Independent mathematical interval division,not the RTL's
          // reciprocal constants/shift-add implementation.
          h=(a+gamma-1)/alpha;
          if(h==8380416/alpha)begin h=0;lo=a-8380417;end
          else lo=a-h*alpha;
          if(input_op_i==PROC_USEHINT)begin
            r.error|=b>1;
            if(b==1)h=(h+(lo>0?1:-1)+8380416/alpha)%(8380416/alpha);
            r.data[i]=23'(h);
          end else r.data[i]=23'(lo<0?lo+8380417:lo);
          r.high[i]=10'(h);
        end
        PROC_CNB:begin
          bound=input_kind_i==0?(input_param_i==0?131072:524288)-beta:
            input_kind_i==1?gamma-beta:gamma;
          r.error|=input_kind_i==3;magnitude=a<=4190208?a:8380417-a;
          r.reject[i]=magnitude>=bound;
        end
        PROC_MHINT:begin
          r.error|=b>(input_param_i==0?43:15);lo=a<=4190208?a:a-8380417;
          r.hint[i]=lo>gamma || lo< -gamma || (lo== -gamma && b!=0);
          r.data[i]=23'(r.hint[i]);r.weight=r.weight+3'(r.hint[i]);
        end
        PROC_ADD_CNB_MHINT: begin
          h = int'(input_hint_high_i[6*i+:6]);
          r.error |= b >= 8380417 || input_hint_high_i[24] || h > (input_param_i == 0 ? 43 : 15);
          magnitude = a <= 4190208 ? a : 8380417 - a;
          r.reject[i] = magnitude >= gamma;
          lo = (a + b) % 8380417;
          if (lo > 4190208) lo -= 8380417;
          r.hint[i] = lo > gamma || lo < -gamma || (lo == -gamma && h != 0);
          r.data[i] = 23'(r.hint[i]);
          r.weight += 3'(r.hint[i]);
        end
        PROC_PACK:r.data[i]=23'(a);
        default:r.error=1;
      endcase
    end
    if(r.error)begin r.data=0;r.high=0;r.reject=0;r.hint=0;r.weight=0;end
    return r;
  endfunction
  function automatic result_t observed;
    return {output_op_o,output_tag_o,output_error_o,output_data_o,output_high_o,
      output_reject_o,output_hint_o,output_weight_o};
  endfunction
  always @(negedge clk)output_ready_i=rst?0:(!gaps || cycles%13>3);
  always @(posedge clk)begin
    result_t want;
    cycles++;
    if(rst)begin expected.delete();held=0;end
    else begin
      if(held)begin
        if(!output_valid_o || observed()!==held_value)$fatal(1,"Unstable x4 Process output");
        stalls++;
      end
      held=output_valid_o && !output_ready_i;held_value=observed();
      if(output_valid_o && output_ready_i)begin
        if(expected.size()==0)$fatal(1,"Unexpected Process output");
        want=expected.pop_front();
        if(observed()!==want)$fatal(1,"Process mismatch op%0d tag%0d got%h want%h",output_op_o,output_tag_o,observed(),want);
        checked++;if(want.error)errors_checked++;
      end
      if(input_valid_i && input_ready_o)begin
        want=reference_value();expected.push_back(want);accepted++;
        if(input_op_i==PROC_DECOMPOSE && !want.error)decomp_coefficients+=4;
      end
    end
  end
  task automatic send(input process_op_e op,input int level,kind,
                       input logic [3:0][22:0] a,b,
                       input logic [24:0] hint_high = 0);
    @(negedge clk);input_valid_i=1;input_op_i=op;input_param_i=2'(level);input_kind_i=2'(kind);
    input_a_i=a;input_b_i=b;input_tag_i=8'(tag);tag++;
    input_hint_high_i = hint_high;
    @(posedge clk);while(!input_ready_o)@(posedge clk);
  endtask
  task automatic drain;
    int watchdog;@(negedge clk);input_valid_i=0;watchdog=0;
    while(expected.size()!=0 || output_valid_o)begin
      @(negedge clk);if(watchdog++>100)$fatal(1,"Process drain timeout");
    end
  endtask
  // KG-A16: Move each boundary through a single lane and all four lanes.
  task automatic keygen_arithmetic_boundaries();
    int boundaries[8] = '{0, 1, 4095, 4096, 4097, 8380416, 8380417, 8388607};
    int before_count = checked;
    logic [3:0][22:0] a, b;
    for (int level = 0; level < 3; level++)
      foreach (boundaries[i])
        for (int placement = 0; placement < 5; placement++) begin
          a = '{23'd23, 23'd17, 23'd11, 23'd5};
          b = '{default:23'd1};
          for (int lane = 0; lane < 4; lane++)
            if (placement == 4 || placement == lane) a[lane] = 23'(boundaries[i]);
          send(PROC_ADD, level, 0, a, b);
          send(PROC_P2R, level, 0, a, b);
        end
    drain();
    if (checked - before_count != 240) $fatal(1, "Missing KeyGen arithmetic results");
    for (int scenario = 0; scenario < checked - before_count; scenario++)
      focused_checks.sample(scenario);
    $display("KG-A16 PASS   240 checked Add/Power2Round words, 8 boundaries x 5 placements x 3 levels");
  endtask
  task automatic run_checked_cases();
    logic [3:0][22:0] a,b;int seed,gamma,bound;
    input_valid_i=0;input_op_i=PROC_ADD;input_param_i=0;input_kind_i=0;input_tag_i=0;
    input_a_i=0;input_b_i=0;output_ready_i=0;seed=20261025;void'($urandom(seed));
    repeat(3)@(negedge clk);rst=0;gaps=1;
    keygen_arithmetic_boundaries();
    for(int level=0;level<3;level++)begin
      gamma=level==0?95232:261888;
      for(int h=0;h<(level==0?44:16);h++)for(int d=-2;d<=2;d++)begin
        for(int i=0;i<4;i++)begin a[i]=23'((2*gamma*h+gamma+d+i+8380417)%8380417);b[i]=23'(i%2);end
        send(PROC_DECOMPOSE,level,0,a,b);send(PROC_USEHINT,level,0,a,b);
      end
      for(int kind=0;kind<3;kind++)for(int d=-2;d<=2;d++)begin
        bound=kind==0?(level==0?131072-78:level==1?524288-196:524288-120):
          kind==1?gamma-(level==0?78:level==1?196:120):gamma;
        for(int i=0;i<4;i++)a[i]=23'(i[0]?8380417-bound-d:bound+d);
        send(PROC_CNB,level,kind,a,0);
      end
      for(int d=-2;d<=2;d++)begin
        for(int i=0;i<4;i++)begin a[i]=23'(i[0]?8380417-gamma-d:gamma+d);b[i]=23'(i%2);end
        send(PROC_MHINT,level,0,a,b);
      end
      for (int delta = -2; delta <= 2; delta++) begin
        // The ct0 values hit both norm boundaries. The sum hits the
        // negative hint boundary with zero and nonzero high parts.
        a = {23'(gamma + delta), 23'(8380417 - gamma - delta),
             23'(gamma + delta), 23'(8380417 - gamma - delta)};
        for (int lane = 0; lane < 4; lane++)
          b[lane] = 23'((2 * 8380417 - gamma - int'(a[lane])) % 8380417);
        send(PROC_ADD_CNB_MHINT, level, 2, a, b, {1'b0, 6'd0, 6'd1, 6'd0, 6'd1});
      end
      send(PROC_ADD_CNB_MHINT, level, 2, '0, '0, {1'b1, 24'd0});
      send(PROC_ADD_CNB_MHINT, level, 2, '0, '0, 25'd63);
    end
    for(int n=0;n<5000;n++)begin
      for(int i=0;i<4;i++)begin a[i]=23'($urandom_range(8380416,0));b[i]=23'($urandom_range(8380416,0));end
      case(n%7)
        5:for(int i=0;i<4;i++)b[i]=23'($urandom_range(n%3==0?43:15,0));
        6:for(int i=0;i<4;i++)b[i]=23'(i%2);
        default:begin end
      endcase
      send(process_op_e'(n%7),n%3,(n/3)%3,a,b);
    end
    for(int op=0;op<8;op++)begin
      a='{default:23'd8380416};b='{default:23'd1};
      send(process_op_e'(op),3,0,a,b);
      a[2]=23'd8380417;send(process_op_e'(op),0,0,a,b);
    end
    a=0;b='{default:23'd2};send(PROC_USEHINT,0,0,a,b);
    b='{default:23'd64};send(PROC_MHINT,0,0,a,b);
    send(PROC_CNB,0,3,a,0);drain();
    // Reset with live pipeline words,then reuse tags and different data.
    repeat(3)send(PROC_ADD,0,0,92'd12,92'd7);
    @(negedge clk);rst=1;input_valid_i=0;repeat(3)@(negedge clk);rst=0;tag=0;
    send(PROC_SUB,2,0,92'd2,92'd17);drain();gaps=0;
    if(EXHAUSTIVE)for(int level=0;level<3;level++)begin
      for(int base=0;base<8380417;base+=4)begin
        for(int i=0;i<4;i++)a[i]=23'(base+i<8380417?base+i:8380416);
        send(PROC_DECOMPOSE,level,0,a,0);
      end
      drain();$display("DILITHIUM_DECOMPOSE_CANONICAL_DOMAIN_PASS:level%0d all8380417 inputs",level);
    end
    if(stalls==0 || errors_checked==0)$fatal(1,"Missing Process stalls/invalid inputs");
    $display("DILITHIUM_PROCESS_PASS:accepted%0d checked%0d invalid_words%0d stalled_checks%0d decomposed_coefficients%0d exhaustive%0d;interval-division oracle/reset checked",
      accepted,checked,errors_checked,stalls,decomp_coefficients,EXHAUSTIVE);
    test_passed = 1;
  endtask

  `include "dilithium_tests.sv"
  initial begin #300000000;$fatal(1,"Global Process watchdog");end
endmodule

`timescale 1ns/1ps
module kg_uvm_sampler_writer #(parameter bit MIXED_ORDER=0,DIFFERENT_BANKS=0,STRESS_QUEUE=0,
                           parameter int INPUT_BYTES=16);
  bit test_passed;
  logic clk=0;always #5 clk=~clk;
  logic rst=1,job_valid=0,job_ready,job_core=0,job_batch_last=0,writer_ready,sampler_ready;
  logic [1:0] job_mode=0,job_param=0;
  logic [15:0] job_id=0;
  logic [8*INPUT_BYTES-1:0] input_data=0;logic [4:0] input_bytes=0;
  logic input_core=0,input_last=0,input_valid=0,input_ready;
  logic packet_valid,packet_ready,packet_core,packet_last;
  logic [15:0] packet_id;logic [7:0] packet_index;
  logic [91:0] packet_data;logic [4:0] packet_count;
  logic status_valid,status_ready,status_core;logic [15:0] status_id;logic [2:0] status_code;
  logic done_valid,done_ready,done_core;logic [15:0] done_id;logic [2:0] done_code;
  logic writer_fault;logic [1:0] active,source_stop,writer_active;
  int cycles=0,serial[2],ids[2],mode[2],param[2],aborting[2],bad_bytes[2],lengths[2];
  logic [7:0] data[2][4096];logic [91:0] captured[1024];
  bit retired[2];int jobs=0,statuses=0,words=0,input_file,output_file,n;
  string token;
  always @(negedge clk)cycles++;
  assign job_ready=sampler_ready && writer_ready;
  assign done_ready=cycles%7!=0;
  logic [1:0][1:0] dut_command_valid_i,dut_command_ready_o;
  logic [1:0][1:0][3:0] dut_command_mask_i,dut_command_write_i,dut_write_valid_i,dut_write_ready_o;
  logic [1:0][1:0][3:0][9:0] dut_command_base_i,dut_read_address_o;
  logic [1:0][1:0][3:0][10:0] dut_command_words_i;
  logic [1:0][1:0][3:0][1:0] dut_command_mode_i;
  logic [1:0][1:0][3:0][91:0] dut_write_data_i,dut_read_data_o;
  logic [1:0][1:0][3:0] dut_read_valid_o,dut_read_ready_i,dut_read_last_o,dut_done_valid_o,dut_done_error_o,dut_done_ready_i;
  assign dut_command_valid_i[1]=0;assign dut_command_mask_i[1]=0;assign dut_command_write_i[1]=0;
  assign dut_command_base_i[1]=0;assign dut_command_words_i[1]=0;assign dut_command_mode_i[1]=0;
  assign dut_write_valid_i[1]=0;assign dut_write_data_i[1]=0;assign dut_read_ready_i[1]=0;assign dut_done_ready_i[1]=0;
  logic [1:0][1:0][3:0][9:0] dut_write_address_i;
  assign dut_write_address_i[1]=0;
  kg_uvm_writer_banks #(.TIMING_PIPELINE(1), .REGISTER_RETIREMENT(1)) banks(.*);
  assign dut_read_ready_i[0]=0;
  sampler #(.BANK_IO(1), .INPUT_DWIDTH(8*INPUT_BYTES)) sample(
    .clk(clk),.rst(rst),.job_valid_i(job_valid && writer_ready),.job_ready_o(sampler_ready),
    .job_core_i(job_core),.job_id_i(job_id),.job_mode_i(job_mode),.job_param_i(job_param),
    .input_data_i(input_data),.input_bytes_i(input_bytes),.input_core_i(input_core),.input_last_i(input_last),
    .input_valid_i(input_valid),.input_ready_o(input_ready),.output_data_o(),
    .output_core_o(packet_core),.output_last_o(packet_last),.output_valid_o(packet_valid),
    .output_id_o(packet_id),.output_index_o(packet_index),.output_ready_i(packet_ready),
    .status_valid_o(status_valid),.status_core_o(status_core),.status_id_o(status_id),
    .status_code_o(status_code),.status_ready_i(status_ready),.active_o(active),.source_stop_o(source_stop),
    .output_bank_data_o(packet_data),.output_bank_count_o(packet_count));
  logic [1:0][3:0] probe_write_valid,probe_write_ready;
  logic [1:0][3:0] probe_gate;
  int queue_peak=0,queue_held=0,queue_renew=0,dual_writes=0;
  int mixed_dual_writes, mixed_context_writes[2];
  assign probe_gate={8{!STRESS_QUEUE || cycles%97>=23}};
  assign dut_write_valid_i[0]=probe_write_valid & probe_gate;
  assign probe_write_ready=dut_write_ready_o[0] & probe_gate;
  always @(posedge clk)if(!rst)begin
    if(dut.normal_count_r>queue_peak)queue_peak=dut.normal_count_r;
    if(dut.normal_count_r==2)queue_held++;
    if(dut.normal_push && dut.normal_ready)queue_renew++;
    if($countones(probe_write_valid[1] & probe_write_ready[1])==2)dual_writes++;
    // KG-A07: Count only writes that overlap a live matrix/secret pair.
    if (MIXED_ORDER && writer_active == 2'b11 && mode[0] == 1 && mode[1] == 0) begin
      for (int bank = 0; bank < 4; bank++)
        if (probe_write_valid[1][bank] && probe_write_ready[1][bank])
          mixed_context_writes[dut.write_core_r[bank]]++;
      if ($countones(probe_write_valid[1] & probe_write_ready[1]) == 2)
        mixed_dual_writes++;
    end
  end
  sampler_writer dut(
    .clk(clk),.rst(rst),.job_valid_i(job_valid && sampler_ready),.job_ready_o(writer_ready),
    .job_core_i(job_core),.job_batch_last_i(job_batch_last),.job_mode_i(job_mode),.job_bank_i(DIFFERENT_BANKS?{1'b0,job_core}:2'd0),
    .job_base_i(job_core?10'd64:10'd0),.job_id_i(job_id),
    .packet_valid_i(packet_valid),.packet_ready_o(packet_ready),.packet_core_i(packet_core),
    .packet_last_i(packet_last),.packet_id_i(packet_id),.packet_index_i(packet_index),
    .packet_data_i(packet_data),.packet_count_i(packet_count),
    .status_valid_i(status_valid),.status_core_i(status_core),.status_id_i(status_id),
    .status_code_i(status_code),.status_ready_o(status_ready),.done_valid_o(done_valid),
    .done_ready_i(done_ready),.done_core_o(done_core),.done_id_o(done_id),.done_code_o(done_code),
    .fault_o(writer_fault),.active_o(writer_active),.memory_write_address_o(dut_write_address_i[0]),
    .memory_command_valid_o(dut_command_valid_i[0]),
    .memory_command_ready_i(dut_command_ready_o[0]),
    .memory_command_mask_o(dut_command_mask_i[0]),
    .memory_command_write_o(dut_command_write_i[0]),
    .memory_command_base_o(dut_command_base_i[0]),
    .memory_command_words_o(dut_command_words_i[0]),
    .memory_command_mode_o(dut_command_mode_i[0]),
    .memory_write_valid_o(probe_write_valid),
    .memory_write_ready_i(probe_write_ready),
    .memory_write_data_o(dut_write_data_i[0]),
    .memory_done_valid_i(dut_done_valid_o[0]),
    .memory_done_error_i(dut_done_error_o[0]),
    .memory_done_ready_o(dut_done_ready_i[0]));
  always @(posedge clk)if(!rst)begin
    if(writer_fault)$fatal(1,"Packed sampler writer protocol fault");
    if (|banks.collision_o) $fatal(1, "Physical RAM collision during mixed writer test");
    if(job_valid && job_ready)begin retired[job_core]=0;jobs++;end
    if(done_valid && done_ready)begin
      if(done_id!=ids[done_core] || done_code!=0 || retired[done_core])$fatal(1,"Writer completion ownership");
      retired[done_core]=1;statuses++;
    end
  end
  task automatic launch(input int c);
    @(negedge clk);job_core=1'(c);job_id=16'(ids[c]);job_mode=2'(mode[c]);job_param=2'(param[c]);
    job_batch_last=c==1;job_valid=1;
    @(posedge clk);while(!job_ready)@(posedge clk);
    @(negedge clk);job_valid=0;
  endtask
  task automatic feed(input int c,position,packet,output int amount);
    amount=packet%3==0?INPUT_BYTES:packet%3==1?7:1;
    if(amount>lengths[c]-position)amount=lengths[c]-position;
    @(negedge clk);input_core=1'(c);input_bytes=5'(amount);input_data='1;
    for(int i=0;i<amount;i++)input_data[8*i+:8]=data[c][position+i];
    input_last=position+amount==lengths[c];input_valid=1;
    @(posedge clk);while(!input_ready)@(posedge clk);
    @(negedge clk);input_valid=0;
  endtask
  task automatic run_checked_cases();
    int position[2],packets[2],amount,turn,watchdog,nwords;
    string directory, output_name;
    if (!$value$plusargs("KG_UNIT_DIR=%s", directory)) directory = "sim/dilithium";
    input_file=$fopen({directory, MIXED_ORDER ? "/writer_mixed_inputs.txt" : "/sampler_inputs.txt"}, "r");
    output_name = MIXED_ORDER ? (DIFFERENT_BANKS ? "/writer_mixed_different_outputs.txt" :
                                                     "/writer_mixed_same_outputs.txt") : "/sampler_writer_outputs.txt";
    output_file=$fopen({directory, output_name}, "w");
    if(!input_file || !output_file || $fscanf(input_file,"%s %d",token,n)!=2)$fatal(1,"Prepare sampler inputs");
    $fdisplay(output_file,"%s 112",token);
    retired[0]=1;retired[1]=1;repeat(3)@(negedge clk);rst=0;
    for(int pair=0;pair<n/2;pair++)begin
      for(int c=0;c<2;c++)begin
        if($fscanf(input_file,"%d %d %d %d %d %d %d",serial[c],ids[c],mode[c],param[c],aborting[c],bad_bytes[c],lengths[c])!=7)$fatal(1,"Writer fixtures");
        for(int i=0;i<lengths[c];i++)if($fscanf(input_file,"%h",data[c][i])!=1)$fatal(1,"Writer raw bytes");
        position[c]=0;packets[c]=0;
      end
      if(param[0]==3 || aborting[0] || bad_bytes[0]>=0 || lengths[0]<=10)continue;
      launch(0);launch(1);turn=0;watchdog=0;
      while(!retired[0] || !retired[1])begin
        int c;c=turn;turn=1-turn;
        if(position[c]<lengths[c] && !source_stop[c] && !retired[c])begin
          feed(c,position[c],packets[c],amount);position[c]+=amount;packets[c]++;
        end else @(negedge clk);
        if(watchdog++>20000)$fatal(1,"Sampler writer pair timeout");
      end
      for(int c=0;c<2;c++)begin
        nwords=mode[c]==1?16:64;
        banks.read_bank(DIFFERENT_BANKS?c:0,c*64,nwords,captured);
        $fdisplay(output_file,"%0d %0d",serial[c],nwords);
        for(int w=0;w<nwords;w++)begin $fdisplay(output_file,"%023h",captured[w]);words++;end
      end
    end
    if(jobs!=112 || statuses!=112)$fatal(1,"Incomplete sampler writer campaign");
    $fclose(input_file);$fclose(output_file);
    $display("DILITHIUM_SAMPLER_WRITER_CAPTURE_PASS:112 full polynomials/%0d physical words;interleaved same-bank B-port writes;independent Python compare required",words);
    if(STRESS_QUEUE && (queue_peak!=2 || queue_held==0 || queue_renew==0))$fatal(1,"Normal queue stress missing");
    $display("DILITHIUM_WRITER_NORMAL_QUEUE_PASS:depth%0d full_cycles%0d simultaneous_renewals%0d",queue_peak,queue_held,queue_renew);
    if(MIXED_ORDER && DIFFERENT_BANKS && dual_writes==0)$fatal(1,"No independent bank dual write");
    $display("DILITHIUM_WRITER_MIXED_BANK_PASS:mixed%0d different%0d dual_write_cycles%0d",MIXED_ORDER,DIFFERENT_BANKS,dual_writes);
    begin
      if (mixed_context_writes[0] == 0 || mixed_context_writes[1] == 0 ||
          (DIFFERENT_BANKS && mixed_dual_writes == 0))
        $fatal(1, "Missing actual secret/matrix write overlap");
      focused_checks.sample(0);
      focused_checks.sample(1);
      if (DIFFERENT_BANKS) focused_checks.sample(2);
      $display("KG-A07 WRITES PASS   different_banks=%0d secret=%0d matrix=%0d dual=%0d",
               DIFFERENT_BANKS, mixed_context_writes[0], mixed_context_writes[1], mixed_dual_writes);
    end
    test_passed = 1;
  endtask

  `include "dilithium_tests.sv"
  initial begin #10000000;$fatal(1,"Sampler writer global watchdog");end
endmodule

// Reusable integration fixture:two real clients plus a verification-only host.
// All transfers traverse the production router,port FSMs and physical banks.
`timescale 1ns/1ps
module kg_uvm_writer_banks #(parameter bit TIMING_PIPELINE=0, REGISTER_RETIREMENT=0) (
  input logic clk,rst,
  input logic [1:0][1:0] dut_command_valid_i,
  output logic [1:0][1:0] dut_command_ready_o,
  input logic [1:0][1:0][3:0] dut_command_mask_i,dut_command_write_i,
  input logic [1:0][1:0][3:0][9:0] dut_command_base_i,
  input logic [1:0][1:0][3:0][10:0] dut_command_words_i,
  input logic [1:0][1:0][3:0][1:0] dut_command_mode_i,
  input logic [1:0][1:0][3:0] dut_write_valid_i,
  output logic [1:0][1:0][3:0] dut_write_ready_o,
  input logic [1:0][1:0][3:0][91:0] dut_write_data_i,
  input logic [1:0][1:0][3:0][9:0] dut_write_address_i,
  output logic [1:0][1:0][3:0] dut_read_valid_o,
  input logic [1:0][1:0][3:0] dut_read_ready_i,
  output logic [1:0][1:0][3:0][91:0] dut_read_data_o,
  output logic [1:0][1:0][3:0][9:0] dut_read_address_o,
  output logic [1:0][1:0][3:0] dut_read_last_o,dut_done_valid_o,dut_done_error_o,
  input logic [1:0][1:0][3:0] dut_done_ready_i
);
  logic [2:0][1:0] client_command_valid_i,client_command_ready_o;
  logic [2:0][1:0][3:0] client_command_mask_i,client_command_write_i,client_write_valid_i,client_write_ready_o;
  logic [2:0][1:0][3:0][9:0] client_command_base_i,client_read_address_o;
  logic [2:0][1:0][3:0][10:0] client_command_words_i;
  logic [2:0][1:0][3:0][1:0] client_command_mode_i;
  logic [2:0][1:0][3:0][91:0] client_write_data_i,client_read_data_o;
  logic [2:0][1:0][3:0][9:0] client_write_address_i;
  logic [2:0][1:0][3:0] client_read_valid_o,client_read_ready_i,client_read_last_o;
  logic [2:0][1:0][3:0] client_done_valid_o,client_done_error_o,client_done_ready_i;
  logic [3:0] collision_o;logic idle_o;
  assign client_command_valid_i[1:0]=dut_command_valid_i;
  assign client_command_mask_i[1:0]=dut_command_mask_i;
  assign client_command_write_i[1:0]=dut_command_write_i;
  assign client_command_base_i[1:0]=dut_command_base_i;
  assign client_command_words_i[1:0]=dut_command_words_i;
  assign client_command_mode_i[1:0]=dut_command_mode_i;
  assign client_write_valid_i[1:0]=dut_write_valid_i;
  assign client_write_data_i[1:0]=dut_write_data_i;
  assign client_write_address_i[1:0]=dut_write_address_i;
  assign client_write_address_i[2]=0;
  assign client_read_ready_i[1:0]=dut_read_ready_i;
  assign client_done_ready_i[1:0]=dut_done_ready_i;
  assign dut_command_ready_o=client_command_ready_o[1:0];
  assign dut_write_ready_o=client_write_ready_o[1:0];
  assign dut_read_valid_o=client_read_valid_o[1:0];
  assign dut_read_data_o=client_read_data_o[1:0];
  assign dut_read_address_o=client_read_address_o[1:0];
  assign dut_read_last_o=client_read_last_o[1:0];
  assign dut_done_valid_o=client_done_valid_o[1:0];
  assign dut_done_error_o=client_done_error_o[1:0];
  bank_fabric #(.TIMING_PIPELINE(TIMING_PIPELINE), .REGISTER_RETIREMENT(REGISTER_RETIREMENT)) memory(.*);
  int host_commands=0,host_writes=0,host_reads=0;
  task automatic begin_burst(input int bank,base,n,input bit writing);
    int watchdog;
    @(negedge clk);client_command_mask_i[2][0]=4'b1<<bank;
    client_command_write_i[2][0]=writing?(4'b1<<bank):0;
    client_command_base_i[2][0][bank]=10'(base);client_command_words_i[2][0][bank]=11'(n);
    client_command_valid_i[2][0]=1;watchdog=0;
    @(posedge clk);while(!client_command_ready_o[2][0])begin
      @(posedge clk);if(watchdog++>2000)$fatal(1,"Fixture bank reservation timeout");
    end
    @(negedge clk);client_command_valid_i[2][0]=0;host_commands++;
  endtask
  task automatic end_burst(input int bank);
    int watchdog;watchdog=0;
    while(!client_done_valid_o[2][0][bank])begin
      @(negedge clk);if(watchdog++>2000)$fatal(1,"Fixture burst completion timeout");
    end
    if(client_done_error_o[2][0][bank])$fatal(1,"Fixture burst error");
    client_done_ready_i[2][0][bank]=1;@(negedge clk);client_done_ready_i[2][0][bank]=0;
  endtask
  task automatic write_bank(input int bank,base,n,input logic [91:0] values[1024]);
    int watchdog;begin_burst(bank,base,n,1);
    for(int w=0;w<n;w++)begin
      client_write_valid_i[2][0][bank]=1;client_write_data_i[2][0][bank]=values[w];watchdog=0;
      @(posedge clk);while(!client_write_ready_o[2][0][bank])begin
        @(posedge clk);if(watchdog++>2000)$fatal(1,"Fixture write timeout");
      end
      host_writes++;@(negedge clk);
    end
    client_write_valid_i[2][0][bank]=0;end_burst(bank);
  endtask
  task automatic read_bank(input int bank,base,n,output logic [91:0] values[1024]);
    int watchdog,w;
    begin_burst(bank,base,n,0);w=0;watchdog=0;
    while(w<n)begin
      client_read_ready_i[2][0][bank]=watchdog%7>1;
      @(posedge clk);
      if(client_read_valid_o[2][0][bank] && client_read_ready_i[2][0][bank])begin
        if(client_read_address_o[2][0][bank]!=base+w || client_read_last_o[2][0][bank]!=(w+1==n))$fatal(1,"Fixture read framing");
        values[w]=client_read_data_o[2][0][bank];w++;host_reads++;
      end
      @(negedge clk);if(watchdog++>20000)$fatal(1,"Fixture read timeout");
    end
    client_read_ready_i[2][0][bank]=0;end_burst(bank);
  endtask
  initial begin
    client_command_valid_i[2]=0;client_command_mask_i[2]=0;client_command_write_i[2]=0;
    client_command_base_i[2]=0;client_command_words_i[2]=0;client_command_mode_i[2]=0;
    client_write_valid_i[2]=0;client_write_data_i[2]=0;client_read_ready_i[2]=0;client_done_ready_i[2]=0;
  end
endmodule
`endif

