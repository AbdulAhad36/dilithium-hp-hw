`timescale 1ps / 1ps
interface dilithium_if (
    input logic clk
);
  // Actual production command/data/status pins.
  logic key_valid_o;
  logic key_ready_i;
  logic [63:0] key_data_o;
  logic [3:0] key_bytes_o;
  logic key_type_o;
  logic key_last_o;
  logic [9:0] key_index_o;
  logic [15:0] key_id_o;
  logic rst;
  logic start_valid_i;
  logic start_ready_o;
  logic busy_o;
  logic [2:0] keygen_reset_targets, keygen_reset_snapshot;
  logic [1:0] start_op_i;
  logic [1:0] start_param_i;
  logic [15:0] start_id_i;
  logic [255:0] start_seed_i;
  logic [15:0] start_message_len_i;
  logic [8:0] start_context_len_i;
  logic start_internal_message_i;
  logic [255:0] start_rnd_i;
  logic sign_input_valid_i;
  logic sign_input_ready_o;
  logic [63:0] sign_input_data_i;
  logic [3:0] sign_input_bytes_i;
  logic [15:0] sign_input_index_i;
  logic sign_input_last_i;
  logic [15:0] start_signature_len_i;
  logic verify_input_valid_i;
  logic verify_input_ready_o;
  logic [63:0] verify_input_data_i;
  logic [3:0] verify_input_bytes_i;
  logic [15:0] verify_input_index_i;
  logic verify_input_last_i;
  logic verify_accept_o;
  logic signature_valid_o;
  logic signature_ready_i;
  logic [63:0] signature_data_o;
  logic [3:0] signature_bytes_o;
  logic [9:0] signature_index_o;
  logic signature_last_o;
  logic [15:0] signature_id_o;
  logic [2:0] done_stage_o;
  logic [2:0] done_detail_o;
  logic [16:0] sign_attempts_o;
  logic [16:0] sign_rejections_o;
  logic [2:0] sign_rejection_reason;
  // SG-C10: Observe the message digest when the mask formatter accepts it.
  logic sign_mu_take;
  logic [511:0] sign_mu;
  logic verify_mu_take;
  logic [511:0] verify_mu;
  logic sign_mu_input_take, sign_mu_input_last;
  // SG-I06: Observe completion and the actual padded words sent to SHAKE.
  logic sign_drain_word, sign_drain_done;
  logic [63:0] sign_drain_data;
  logic [15:0] sign_drain_index;
  logic [3:0] sign_drain_bytes;
  logic [16:0] sign_next_nonce_o;
  logic done_valid_o;
  logic done_ready_i;
  logic [2:0] done_code_o;
  logic [15:0] done_id_o;
  logic fault_o;
  // Verification-only observations;not exposed by the dilithium top.
  logic [7:0] bank_ports;
  logic [1:0][3:0][1:0] bank_owners;
  logic [3:0] bank_collision;
  logic datapath_idle;
  logic [2:0] owners, main_state;
  logic [1:0] hash_active;
  logic ntt_busy, process_busy, test_passed = 0;
  // KG-A01 / KG-A02: Observe native SHAKE commands, absorbs and the KeyGen return path.
  logic seed_phase, seed_command, seed_mode, seed_core, seed_output, seed_stored;
  logic [15:0] seed_message_len, seed_output_len;
  logic [1:0] seed_absorb;
  logic [1:0][3:0] seed_absorb_bytes;
  logic [1:0][63:0] seed_absorb_data;
  logic seed_output_core;
  logic [15:0] seed_output_id;
  logic [4:0] seed_output_bytes;
  logic [127:0] seed_output_data;
  logic [1023:0] seed_material;
  // KG-C09: Any engine command means the top forwarded a request.
  logic engine_command;
  // KG-A12 / KG-C06: Commands and completions on the shared datapath.
  dilithium_pkg::ntt_request_t kg_ntt;
  logic kg_ntt_take, kg_sample_take, kg_sample_done, kg_raw_take, kg_raw_done;
  logic kg_sample_core, kg_sample_done_core;
  logic [15:0] kg_sample_id, kg_sample_done_id, kg_raw_id, kg_raw_done_id;

  // KG-M03: Accepted writes at physical bank 3 and public-key read responses.
  logic [1:0] kg_t1_write;
  logic [1:0][9:0] kg_t1_write_address;
  logic [1:0][91:0] kg_t1_write_data;
  logic kg_t1_read;
  logic [9:0] kg_t1_read_address;
  logic [91:0] kg_t1_read_data;
  // KG-A14: Inverse retirement and accepted Process operands/results.
  logic kg_ntt_done, kg_add_command, kg_add_input, kg_add_result;
  logic kg_a_read_start, kg_a_read_done;
  logic [9:0] kg_a_read_base;
  logic [5:0] kg_add_input_tag, kg_add_result_tag;
  logic [91:0] kg_add_a, kg_add_b, kg_add_data;
  // KG-M02 / KG-A09: Accepted data at the bank, with addresses and ownership.
  dilithium_pkg::sample_request_t kg_sample;
  logic [1:0] kg_a_write, kg_a_read, kg_pre_write;
  logic [1:0][9:0] kg_a_write_address, kg_a_read_address, kg_pre_address;
  logic [1:0][91:0] kg_a_write_data, kg_a_read_data, kg_pre_data;
  // KG-P04/P05/P06: Separate deliveries at the public-key fork and hash ingress.
  bit kg_block_hash;
  logic kg_fork_valid, kg_fork_retire, kg_fork_hash_take, kg_hash_input_take;
  logic [63:0] kg_fork_data, kg_hash_input_data;
  // KG-M01: Commands accepted by the physical bank command schedulers.
  logic [1:0] kg_memory_take;
  dilithium_pkg::bank_request_t kg_memory;
  dilithium_pkg::process_request_t kg_process;
  logic kg_process_take;
  // KG-A15: Independent focused instance of the production rounding module.
  logic [22:0] kg_round_input;
  logic [9:0] kg_round_high;
  logic signed [13:0] kg_round_low;
  logic [12:0] kg_round_packed;
  // SG-A05 / SG-A06 / SG-A09 / VF-A02: actual arithmetic transfer probes.
  logic sg_matrix_live;
  logic challenge_phase;
  logic sg_row_overlap;
  logic [4:0] arithmetic_take;
  logic [4:0][91:0] arithmetic_data;
  logic [1:0][5:0] arithmetic_ntt_index;
endinterface

