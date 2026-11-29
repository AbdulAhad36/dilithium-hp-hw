// KG-A01 / KG-A02 BEGIN: Use a separate coverage instance for each seed check.
covergroup seed_check_cg with function sample (int p);
  option.per_instance = 1;
  cp_level: coverpoint p {
    bins level2 = {0};
    bins level3 = {1};
    bins level5 = {2};
  }
endgroup
// KG-A01 / KG-A02 END

// KG-P02 / KG-P09 / KG-C08 BEGIN: One level bin per checked interface behavior.
covergroup keygen_interface_cg with function sample (int p);
  option.per_instance = 1;
  cp_level: coverpoint p {
    bins level2 = {0};
    bins level3 = {1};
    bins level5 = {2};
  }
endgroup
// KG-P02 / KG-P09 / KG-C08 END

// Analysis subscriber;only scoreboard-checked retirements earn coverage.
class dilithium_coverage extends uvm_subscriber #(dilithium_transaction);
  `uvm_component_utils(dilithium_coverage)
  int checked = 0, prev_op = 4;
  keygen_interface_cg new_keygen_levels[string];
  // KG-M07: Count the three positions of the checked 5 -> 2 -> 5 sequence.
  covergroup keygen_memory_reuse_cg with function sample (int id);
    option.per_instance = 1;
    cp_job: coverpoint id {
      bins first_level5 = {0};
      bins middle_level2 = {1};
      bins last_level5 = {2};
    }
  endgroup
  covergroup keygen_id_cg with function sample (int id);
    option.per_instance = 1;
    cp_id: coverpoint id {
      bins ids[] = {0, 1, 16'h7fff, 16'h8000, 16'hfffe, 16'hffff};
    }
  endgroup
  // KG-C01 BEGIN (shared): Count successful KeyGen jobs in a separate bin for each level.
  covergroup operation_cg with function sample (int op, int p);
    option.per_instance = 1;
    cp_op: coverpoint op {bins keygen = {0}; bins sign = {1}; bins verify = {2};}
    cp_level: coverpoint p {bins level2 = {0}; bins level3 = {1}; bins level5 = {2};}
    op_level: cross cp_op, cp_level;
  endgroup
  // KG-C01 END

  // KG-C02 BEGIN: Count each checked seed pattern at each KeyGen level.
  bit check_seed_patterns;
  typedef enum {
    SEED_ZEROS, SEED_ONES, SEED_AA55, SEED_55AA, SEED_ASCENDING, SEED_DESCENDING, SEED_UNEVEN,
    SEED_UNKNOWN
  } seed_pattern_e;

  function seed_pattern_e seed_pattern(string origin);
    case (origin)
      "KG-C02_zeros": return SEED_ZEROS;
      "KG-C02_ones": return SEED_ONES;
      "KG-C02_aa55": return SEED_AA55;
      "KG-C02_55aa": return SEED_55AA;
      "KG-C02_ascending": return SEED_ASCENDING;
      "KG-C02_descending": return SEED_DESCENDING;
      "KG-C02_uneven": return SEED_UNEVEN;
      default: return SEED_UNKNOWN;
    endcase
  endfunction

  covergroup seed_pattern_cg with function sample (seed_pattern_e pattern, int p);
    option.per_instance = 1;
    cp_pattern: coverpoint pattern {
      bins zeros = {SEED_ZEROS};
      bins ones = {SEED_ONES};
      bins aa55 = {SEED_AA55};
      bins alternating_55aa = {SEED_55AA};
      bins ascending = {SEED_ASCENDING};
      bins descending = {SEED_DESCENDING};
      bins uneven = {SEED_UNEVEN};
      illegal_bins unknown_pattern = {SEED_UNKNOWN};
    }
    cp_level: coverpoint p {
      bins level2 = {0};
      bins level3 = {1};
      bins level5 = {2};
    }
    pattern_level: cross cp_pattern, cp_level;
  endgroup
  // KG-C02 END

  // KG-C05 BEGIN: Give each level a bin specific to this same-seed test.
  bit check_same_seed_levels;
  covergroup same_seed_level_cg with function sample (int p);
    option.per_instance = 1;
    cp_level: coverpoint p {
      bins level2 = {0};
      bins level3 = {1};
      bins level5 = {2};
    }
  endgroup
  // KG-C05 END

  seed_check_cg seed_input_levels, seed_expansion_levels;
  keygen_interface_cg key_switch_levels, completion_stall_levels, command_latch_levels;

  // KG-C09 BEGIN: Count each exact error response and the subsequent successful recovery.
  covergroup invalid_command_cg with function sample (int code);
    option.per_instance = 1;
    cp_outcome: coverpoint code {
      bins recovery = {0};
      bins bad_level = {1};
      bins bad_opcode = {2};
    }
  endgroup
  // KG-C09 END

  covergroup command_cg with function sample (int op, int id, int ctx, int mlen);
    option.per_instance = 1;
    cp_id: coverpoint id {bins zero = {0}; bins max = {65535}; bins other = {[1 : 65534]};}
    cp_context: coverpoint ctx {
      bins empty = {0};
      bins one = {1};
      bins short = {[2 : 32]};
      bins long = {[33 : 254]};
      bins max = {255};
    }
    cp_message: coverpoint mlen {
      bins empty = {0};
      bins tail = {[1 : 7]};
      bins block = {[8 : 135]};
      bins mid_size = {[136 : 1024]};
      bins long_message = {[1025 : 65535]};
    }
  endgroup
  covergroup outcome_cg with function sample (int op, int code, bit accept);
    option.per_instance = 1;
    cp_op: coverpoint op {bins operations[] = {[0 : 3]};}
    cp_code: coverpoint code {
      bins ok = {0};
      bins bad_command = {1};
      bins unsupported = {2};
      bins input_error = {3};
      bins arithmetic_error = {4};
      bins equation_error = {5};
      bins publication_error = {6};
    }
    cp_verify: coverpoint accept iff (op == 2 && code == 0) {bins valid = {1}; bins invalid = {0};}
  endgroup
  covergroup transport_cg with function sample (int op, bit iw, bit ow, bit dw);
    option.per_instance = 1;
    cp_op: coverpoint op {bins operations[] = {[0 : 2]};}
    cp_input_wait: coverpoint iw;
    cp_output_wait: coverpoint ow;
    cp_done_wait: coverpoint dw;
    op_input: cross cp_op, cp_input_wait;
    op_output: cross cp_op, cp_output_wait{
      ignore_bins verify_no_encoded_output=binsof(cp_op) intersect{2} && binsof(cp_output_wait) intersect{
        1
      };
    }
  endgroup
  covergroup tail_cg with function sample (int channel, int nbytes);
    option.per_instance = 1;
    cp_channel: coverpoint channel {bins input_data = {0}; bins key = {1}; bins signature = {2};}
    cp_bytes: coverpoint nbytes {bins tails[] = {[1 : 8]};}
    channel_bytes: cross cp_channel, cp_bytes{
      ignore_bins fixed_key_words=binsof(cp_channel) intersect{1} && binsof(cp_bytes) intersect{
        [1 : 7]
      };
    }
  endgroup
  covergroup retry_cg with function sample (int p, int attempts);
    option.per_instance = 1;
    cp_level: coverpoint p {bins levels[] = {[0 : 2]};}
    cp_attempts: coverpoint attempts {
      bins first = {1}; bins few = {[2 : 4]}; bins several = {[5 : 15]}; bins many = {[16 : 65535]};
    }
    level_retry: cross cp_level, cp_attempts;
  endgroup
  covergroup sequence_cg with function sample (int prev, int op);
    option.per_instance = 1;
    cp_previous: coverpoint prev {bins operations[] = {[0 : 3]};}
    cp_current: coverpoint op {bins operations[] = {[0 : 3]};}
    ordered_pair: cross cp_previous, cp_current;
  endgroup
  covergroup memory_cg with function sample (int op, int peak);
    option.per_instance = 1;
    cp_op: coverpoint op {bins operations[] = {[0 : 2]};}
    cp_peak: coverpoint peak {
      bins empty = {0};
      bins one_two = {[1 : 2]};
      bins three_four = {[3 : 4]};
      bins five_six = {[5 : 6]};
      bins seven_eight = {[7 : 8]};
    }
    op_peak: cross cp_op, cp_peak;
  endgroup
  covergroup reset_cg with function sample (int op, int recovery);
    option.per_instance = 1;
    cp_abort: coverpoint op {bins operations[] = {[0 : 2]};}
    cp_recovery: coverpoint recovery {bins operations[] = {[0 : 2]};}
    abort_recovery: cross cp_abort, cp_recovery;
  endgroup
  function new(string name, uvm_component parent);
    super.new(name, parent);
    operation_cg = new;
    command_cg = new;
    outcome_cg = new;
    transport_cg = new;
    tail_cg = new;
    retry_cg = new;
    sequence_cg = new;
    memory_cg = new;
    reset_cg = new;
    check_seed_patterns = $test$plusargs("DILITHIUM_UVM_SEED_PATTERNS");
    if (check_seed_patterns)
      seed_pattern_cg = new;
    check_same_seed_levels = $test$plusargs("DILITHIUM_UVM_SAME_SEED_LEVELS");
    if (check_same_seed_levels)
      same_seed_level_cg = new;
    if ($test$plusargs("DILITHIUM_CHECK_KG_A01")) begin
      seed_input_levels = new;
      seed_input_levels.set_inst_name("KG-A01_seed_input_levels");
    end
    if ($test$plusargs("DILITHIUM_CHECK_KG_A02")) begin
      seed_expansion_levels = new;
      seed_expansion_levels.set_inst_name("KG-A02_seed_expansion_levels");
    end
    if ($test$plusargs("DILITHIUM_CHECK_KG_C09"))
      invalid_command_cg = new;
    // KG-P02 / KG-P09 / KG-C08 BEGIN: Only selected tests contribute bins.
    if ($test$plusargs("DILITHIUM_CHECK_KG_P02")) begin
      key_switch_levels = new;
      key_switch_levels.set_inst_name("KG-P02_key_switch_levels");
    end
    if ($test$plusargs("DILITHIUM_CHECK_KG_P09")) begin
      completion_stall_levels = new;
      completion_stall_levels.set_inst_name("KG-P09_completion_stall_levels");
    end
    if ($test$plusargs("DILITHIUM_CHECK_KG_C08")) begin
      command_latch_levels = new;
      command_latch_levels.set_inst_name("KG-C08_command_latch_levels");
    end
    // KG-P02 / KG-P09 / KG-C08 END
    // KG-A12 / KG-C10 / KG-P07 / KG-C06: Create bins only for selected tests.
    begin
      string levels_tests[20] = '{"KG-A12", "KG-C10", "KG-P07", "KG-P03", "KG-M03",
                                 "KG-A14", "KG-P10", "KG-C11", "KG-C04", "KG-P08",
                                 "KG-M02", "KG-C07", "KG-P01", "KG-A09", "KG-P04", "KG-P05",
                                 "KG-P06", "KG-M01", "KG-A03", "KG-A15"};
      foreach (levels_tests[i])
        if ($test$plusargs({"DILITHIUM_CHECK_KG_", levels_tests[i].substr(3, 5)})) begin
          keygen_interface_cg levels_cg = new;
          levels_cg.set_inst_name({levels_tests[i], "_checked_levels"});
          new_keygen_levels[levels_tests[i]] = levels_cg;
        end
    end
    if ($test$plusargs("DILITHIUM_CHECK_KG_C06")) keygen_id_cg = new;
    if ($test$plusargs("DILITHIUM_CHECK_KG_M07")) keygen_memory_reuse_cg = new;
  endfunction
  function void write(dilithium_transaction t);
    dilithium_transaction e = t;
    checked++;
    outcome_cg.sample(e.op, e.code, e.accept);
    if (e.code == 0)
      foreach (e.checked_tail_bytes[j])
      tail_cg.sample(e.checked_tail_channels[j], e.checked_tail_bytes[j]);
    if (e.code == 0 && e.recovered_from_op >= 0) reset_cg.sample(e.recovered_from_op, e.op);
    if (prev_op < 4) sequence_cg.sample(prev_op, e.op);
    prev_op = e.op;
    // KG-C01 BEGIN (shared): Sample the operation and level after a checked job reports success.
    if (e.code == 0 && e.op < 3) begin
      operation_cg.sample(e.op, e.p);
      command_cg.sample(e.op, e.id, e.ctx, e.mlen);
      transport_cg.sample(e.op, e.input_wait != 0, e.output_wait != 0, e.done_wait != 0);
      memory_cg.sample(e.op, e.peak);
      if (e.op == 1) retry_cg.sample(e.p, e.attempts);
    end
    // KG-C01 END

    // KG-C02 BEGIN: Only successful KeyGen results from the scoreboard count.
    if (check_seed_patterns && e.checked_suite == "KG-C02" && e.op == 0 && e.code == 0)
      seed_pattern_cg.sample(seed_pattern(e.checked_origin), e.p);
    // KG-C02 END
    // KG-C05 BEGIN: Count the level after both keys match and the job retires.
    if (check_same_seed_levels && e.checked_suite == "KG-C05" && e.op == 0 && e.code == 0)
      same_seed_level_cg.sample(e.p);
    // KG-C05 END
    // KG-A01 / KG-A02 / KG-C09 BEGIN: Sample only after the scoreboard accepts the case.
    case (e.checked_suite)
      "KG-A01": if (e.code == 0) seed_input_levels.sample(e.p);
      "KG-A02": if (e.code == 0) seed_expansion_levels.sample(e.p);
      "KG-C09": invalid_command_cg.sample(e.code);
      // KG-P02 / KG-P09 / KG-C08 BEGIN: Sample only after successful checked retirement.
      "KG-P02": if (e.code == 0) key_switch_levels.sample(e.p);
      "KG-P09": if (e.code == 0) completion_stall_levels.sample(e.p);
      "KG-C08": if (e.code == 0) command_latch_levels.sample(e.p);
      "KG-C06": if (e.code == 0) keygen_id_cg.sample(e.id);
      "KG-M07": if (e.code == 0) keygen_memory_reuse_cg.sample(e.id);
      "KG-C07":
        if (e.code == 0 && e.id[0]) new_keygen_levels[e.checked_suite].sample(e.p);
      "KG-C04":
        if (e.code == 0 && e.output_wait > 0) new_keygen_levels[e.checked_suite].sample(e.p);
      "KG-A12", "KG-C10", "KG-P07", "KG-P03", "KG-M03", "KG-A14", "KG-P10", "KG-C11",
      "KG-P08", "KG-M02", "KG-P01", "KG-A09", "KG-P04", "KG-P05", "KG-P06", "KG-M01", "KG-A03", "KG-A15":
        if (e.code == 0 && new_keygen_levels.exists(e.checked_suite))
          new_keygen_levels[e.checked_suite].sample(e.p);
      // KG-P02 / KG-P09 / KG-C08 END
      default: ;
    endcase
    // KG-A01 / KG-A02 / KG-C09 END
  endfunction

  // KG-C02 BEGIN: Fail if any pattern and level combination was missed.
  function void require_seed_coverage(output int combinations_checked, combinations_total);
    void'(seed_pattern_cg.pattern_level.get_inst_coverage(combinations_checked, combinations_total));
    if (combinations_total == 0 || combinations_checked != combinations_total)
      `uvm_fatal("KG-C02", "Missing checked seed pattern and KeyGen level combination")
  endfunction
  // KG-C02 END

  // KG-C05 BEGIN: Require successful KeyGen at all three levels.
  function void require_same_seed_levels(output int levels_checked, levels_total);
    if (!check_same_seed_levels)
      `uvm_fatal("KG-C05", "Same-seed coverage is disabled")
    void'(same_seed_level_cg.cp_level.get_inst_coverage(levels_checked, levels_total));
    if (levels_total != 3 || levels_checked != levels_total)
      `uvm_fatal("KG-C05", "Missing a checked KeyGen level")
  endfunction
  // KG-C05 END

  // KG-A01 / KG-A02 / KG-C09 BEGIN: Every bin for the selected test must be covered.
  function void require_keygen_checks(string suite, output int hits, total);
    case (suite)
      "KG-A01": void'(seed_input_levels.cp_level.get_inst_coverage(hits, total));
      "KG-A02": void'(seed_expansion_levels.cp_level.get_inst_coverage(hits, total));
      "KG-C09": void'(invalid_command_cg.cp_outcome.get_inst_coverage(hits, total));
      "KG-P02": void'(key_switch_levels.cp_level.get_inst_coverage(hits, total));
      "KG-P09": void'(completion_stall_levels.cp_level.get_inst_coverage(hits, total));
      "KG-C08": void'(command_latch_levels.cp_level.get_inst_coverage(hits, total));
      "KG-C06": void'(keygen_id_cg.cp_id.get_inst_coverage(hits, total));
      "KG-M07": void'(keygen_memory_reuse_cg.cp_job.get_inst_coverage(hits, total));
      "KG-A12", "KG-C10", "KG-P07", "KG-P03", "KG-M03", "KG-A14", "KG-P10", "KG-C11", "KG-C04",
      "KG-P08", "KG-M02", "KG-C07", "KG-P01", "KG-A09", "KG-P04", "KG-P05", "KG-P06", "KG-M01", "KG-A03", "KG-A15":
        void'(new_keygen_levels[suite].cp_level.get_inst_coverage(hits, total));
      default: `uvm_fatal(suite, "Unknown focused KeyGen coverage check")
    endcase
    if (total != (suite == "KG-C06" ? 6 : 3) || hits != total)
      `uvm_fatal(suite, "Missing a required functional coverage bin")
  endfunction
  // KG-A01 / KG-A02 / KG-C09 END
endclass
