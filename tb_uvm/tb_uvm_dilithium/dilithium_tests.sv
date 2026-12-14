`ifndef KEYGEN_FOCUSED_UVM
class dilithium_regression_test extends uvm_test;
  `uvm_component_utils(dilithium_regression_test)
  dilithium_env env;
  dilithium_config cfg;
  virtual dilithium_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg = dilithium_config::type_id::create("cfg");
    cfg.load();
    uvm_config_db#(dilithium_config)::set(this, "*", "cfg", cfg);
    if (!uvm_config_db#(virtual dilithium_if)::get(this, "", "vif", vif))
      `uvm_fatal("VIF", "Missing interface")
    env = dilithium_env::type_id::create("env", this);
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    uvm_top.print_topology();
  endfunction

  // KG-A15 BEGIN: Exhaust the canonical domain in a focused rounding instance.
  task check_power2round_domain();
    for (int a = 0; a < 8380417; a++) begin
      int high = (a + 4095) / 8192;
      int low = a - high*8192;
      vif.kg_round_input = 23'(a);
      #1ps;
      if (vif.kg_round_high !== 10'(high) || vif.kg_round_low !== 14'(low) ||
          vif.kg_round_packed !== 13'(4096-low))
        `uvm_fatal("KG-A15", $sformatf("Power2Round result mismatch for coefficient %0d", a))
    end
    $display("KG-A15 DOMAIN PASS   8,380,417 coefficients checked");
  endtask
  // KG-A15 END

  // KG-C01 / KG-C02 / KG-C05 BEGIN (shared UVM test)
  // Run each selected verification-plan test with its own sequence instance.
  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    foreach (cfg.suites[i]) begin
      dilithium_config::suite_t suite = cfg.suites[i];
      dilithium_sequence test_sequence = dilithium_sequence::type_id::create(suite.name);
      int checked_before = env.scoreboard.checked;
      int aborted_before = env.scoreboard.aborted;
      int cases_checked, combinations_checked, combinations_total;
      string description, coverage_summary;

      case (suite.name)
        "KG-C01": description = "Published NIST KeyGen cases";
        "KG-C02": description = "Custom KeyGen seed patterns";
        "KG-C05": description = "Same KeyGen seed at levels 2, 3 and 5";
        "KG-A01": description = "Check the 34 bytes absorbed by SHAKE256";
        "KG-A02": description = "Check SHAKE256 output and KeyGen seed storage";
        "KG-C09": description = "Reject invalid commands and recover";
        // KG-P02 / KG-P09 / KG-C08 BEGIN: These use the shared KeyGen sequence.
        "KG-P02": description = "Check the public-to-secret key switch";
        "KG-P09": description = "Hold completion and block a new command";
        "KG-C08": description = "Change every command field after acceptance";
        "KG-A12": description = "Check NTT multiply-add order for every KeyGen row";
        "KG-C10": description = "Toggle unused Sign and Verify pins during KeyGen";
        "KG-P07": description = "Check the public-key hash in the secret key";
        "KG-C06": description = "Track job IDs and internal wraparound";
        // KG-P03 / KG-M03 / KG-A14 / KG-P10 / KG-C11 / KG-C04 BEGIN
        "KG-P03": description = "Check every encoded key field and polynomial boundary";
        "KG-M03": description = "Check packed t1 writes and public-key reads";
        "KG-A14": description = "Check inverse NTT and modular secret addition";
        "KG-P10": description = "Hold key ready high before key valid";
        "KG-C11": description = "Reject a reset-time command and accept the fresh command";
        "KG-C04": description = "Repeat each seed with different job IDs and stalls";
        // KG-C12 / SG-C03: Keep the two verification-plan tests separate.
        "KG-C12": description = "Repeatable random KeyGen inputs and stalls";
        "SG-C03": description = "Repeat each Sign input with a different job ID and stalls";
        "SG-C04": description = "Sign independent custom keys and messages";
        "SG-C06": description = "Check Sign message hashing across SHAKE256 block boundaries";
        "SG-I08": description = "Ignore unused Sign input bytes and data during gaps";
        "SG-I09": description = "Wait on truncated Sign frames, then reset and recover";
        "SG-Z03": description = "Recover after reset with new Sign inputs, a new level, or KeyGen";
        "KG-R03": description = "Reset with a blocked key, two busy hash cores, or a RAM response";
        "KG-R04": description = "Reuse the KeyGen job ID with another seed, level, or operation";
        "SG-I04": description = "Reject a wrong, duplicate, or skipped secret-key index";
        "SG-I05": description = "Check secret-key byte counts, last flags, and surplus input";
        "SG-I06": description = "Reject malformed message metadata at every tail width";
        "SG-I07": description = "Check that Sign indices restart only at frame boundaries";
        "SG-C10": description = "Compare external and preformatted Sign messages";
        "SG-C11": description = "Sign with a changed message-mode flag or format byte";
        "SG-P06": description = "Hold Sign completion and block a new command";
        "SG-P01": description = "Check signature fields and continuous word indexing";
        "SG-P07": description = "Change when the host accepts signature words";
        "SG-P04": description = "Stall signature words at component boundaries";
        "SG-C14": description = "Latch Sign metadata and block busy starts";
        "SG-C15": description = "Ignore Verify input and unrelated command fields during Sign";
        "SG-C12": description = "Reject invalid Sign headers and recover";
        // KG-P08 / KG-M07 / KG-M02 / KG-C07 / KG-P01 / KG-A09 BEGIN
        "KG-P08": description = "Stall key output at six exact words";
        "KG-M07": description = "Reuse polynomial memory across levels 5, 2 and 5";
        "KG-M02": description = "Check matrix slot reuse and readback";
        "KG-C07": description = "Pulse a busy command and hold a valid successor";
        "KG-P01": description = "Unpack t1 and t0 across byte and word boundaries";
        "KG-A09": description = "Check every Pre-NTT output coefficient";
        "KG-P04": description = "Stall the public-key caller while hash receives";
        "KG-P05": description = "Stall the public-key hash while caller receives";
        "KG-P06": description = "Stall both public-key receivers and vary release order";
        "KG-M01": description = "Check all KeyGen bank roles and command spans";
        "KG-A03": description = "Check every matrix A coefficient";
        "KG-A15": description = "Sweep Power2Round and check three integration keys";
        // SG-C01 / VF-C01: Run the full published corpus for the selected operation.
        "SG-C01": description = "Published NIST signature generation cases";
        "VF-C01": description = "Published NIST signature verification cases";
        "VF-C02": description = "C-reference valid and invalid Verify verdicts";
        "VF-C09": description = "Verify message hashing at SHAKE256 block boundaries";
        "VF-C12": description = "Verify equivalent external and preformatted messages";
        // SG-R01 / SG-A05 / SG-A06 / SG-A09 / VF-A02: Each ID runs its own fixtures.
        "SG-R01": description = "NIST Sign success on the first attempt";
        "SG-A05": description = "Sign matrix coefficients and RAM slot reuse";
        "SG-A06": description = "Sign row multiplication, inverse NTT and decomposition";
        "SG-A09": description = "Sign challenge SHAKE bytes, sampling and NTT";
        "VF-A02": description = "Verify challenge SHAKE bytes, sampling and NTT";
        "SG-R02": description = "NIST internal Sign rejection paths";
        "SG-R03": description = "NIST internal Sign with 64 consecutive rejections";
        // KG-P08 / KG-M07 / KG-M02 / KG-C07 / KG-P01 / KG-A09 END
        // KG-P03 / KG-M03 / KG-A14 / KG-P10 / KG-C11 / KG-C04 END
        // KG-P02 / KG-P09 / KG-C08 END
        default: description = "Verification cases";
      endcase
      test_sequence.cfg = cfg;
      test_sequence.first_case = suite.first_case;
      test_sequence.end_case = suite.first_case + suite.count;
      // KG-C05 BEGIN: Confirm the three cases all have the same 32-byte seed.
      if (suite.name == "KG-C05") begin
        if (suite.count != 3)
          `uvm_fatal("KG-C05", "Expected three cases")
        for (int j = suite.first_case; j < test_sequence.end_case; j++)
          if (cfg.cases[j].seed !== cfg.cases[suite.first_case].seed)
            `uvm_fatal("KG-C05", "All three levels must use the same seed")
      end
      // KG-C05 END
      $display("%s START  %s (%0d cases)", suite.name, description, suite.count);
      if (suite.name == "KG-A15") check_power2round_domain();
      test_sequence.start(env.agent.sequencer);
      if (env.scoreboard.position != test_sequence.end_case)
        `uvm_fatal(suite.name, "Test ended before all cases retired")
      cases_checked = env.scoreboard.checked - checked_before;
      if (sign_truncation_test(suite.name) || keygen_reset_test(suite.name)) begin
        int pairs = suite.name == "SG-I09" ? 6 : 9;
        if (cases_checked != pairs || env.scoreboard.aborted - aborted_before != pairs)
          `uvm_fatal(suite.name, "Expected one checked abort per completed recovery")
        cases_checked += env.scoreboard.aborted - aborted_before;
      end
      if (cases_checked != suite.count)
        `uvm_fatal(suite.name, "Test ended before the scoreboard checked all cases")
      coverage_summary = "";
      if (suite.name == "KG-C02") begin
        env.coverage.require_seed_coverage(combinations_checked, combinations_total);
        coverage_summary = $sformatf(", %0d/%0d seed-pattern and level combinations counted",
                                     combinations_checked, combinations_total);
      end else if (suite.name == "KG-C05") begin
        env.coverage.require_same_seed_levels(combinations_checked, combinations_total);
        coverage_summary = $sformatf(", %0d/%0d levels counted for the same seed",
                                     combinations_checked, combinations_total);
      end else if (sign_verify_level_test(suite.name) || sign_truncation_test(suite.name) ||
                   verify_mu_test(suite.name) || keygen_reset_test(suite.name) ||
                   sign_framing_variants(suite.name) != 0 ||
                   suite.name inside {"SG-C06", "SG-C11", "SG-C12", "KG-A01", "KG-A02", "KG-C09", "KG-P02", "KG-P09",
                                     "KG-C08", "KG-A12", "KG-C10", "KG-P07", "KG-C06",
                                     "KG-P03", "KG-M03", "KG-A14", "KG-P10", "KG-C11", "KG-C04", "KG-C12",
                                     "KG-P08", "KG-M07", "KG-M02", "KG-C07", "KG-P01", "KG-A09",
                                     "KG-P04", "KG-P05", "KG-P06", "KG-M01", "KG-A03", "KG-A15"}) begin
        env.coverage.require_keygen_checks(suite.name, combinations_checked, combinations_total);
        coverage_summary = $sformatf(", %0d/%0d test coverage bins hit",
                                     combinations_checked, combinations_total);
      end
      $display("%s PASS   %0d/%0d cases checked%s", suite.name, cases_checked,
               suite.count, coverage_summary);
    end
    phase.drop_objection(this);
  endtask
  // KG-C01 / KG-C02 / KG-C05 END

  function void report_phase(uvm_phase phase);
    uvm_report_server server = uvm_report_server::get_server();
    int test_count = cfg.suites.size();
    if (server.get_severity_count(UVM_ERROR) == 0 &&
        server.get_severity_count(UVM_FATAL) == 0 &&
        env.scoreboard.checked + env.scoreboard.aborted == cfg.cases.size()) begin
      vif.test_passed = 1;
      if (env.scoreboard.aborted > 0)
        $display("UVM PASS      %0d %s passed, %0d completed cases and %0d reset aborts checked", test_count,
                 test_count == 1 ? string'("test") : string'("tests"),
                 env.scoreboard.checked, env.scoreboard.aborted);
      else
        $display("UVM PASS      %0d %s passed, %0d cases checked", test_count,
                 test_count == 1 ? string'("test") : string'("tests"), env.scoreboard.checked);
    end
  endfunction
endclass
`else
`include "uvm_macros.svh"
import uvm_pkg::*;

bit uvm_test_passed;
covergroup focused_checks_cg(int count) with function sample(int scenario);
  option.per_instance = 1;
  checked: coverpoint scenario { bins scenarios[] = {[0:count-1]}; }
endgroup
focused_checks_cg focused_checks;

// The UVM run phase owns the stimulus. The bench supplies the pin-level
// driver and scoreboard for its production module and returns after draining.
class keygen_focused_test extends uvm_test;
  `uvm_component_utils(keygen_focused_test)
  string suite;
  int checked_fields;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void compare_capture(string expected_path, capture_path);
    int expected_file, capture_file, want_count, got_count;
    string want, got;
    expected_file = $fopen(expected_path, "r");
    capture_file = $fopen(capture_path, "r");
    if (!expected_file || !capture_file)
      `uvm_fatal("FIXTURE", "Cannot open expected or captured output file")
    do begin
      want_count = $fscanf(expected_file, "%s", want);
      got_count = $fscanf(capture_file, "%s", got);
      if (want_count != got_count || (want_count == 1 && want.tolower() != got.tolower()))
        `uvm_fatal("SCOREBOARD", $sformatf("%s mismatch at field %0d: expected %s, got %s",
                                          suite, checked_fields, want, got))
      if (want_count == 1) checked_fields++;
    end while (want_count == 1);
    $fclose(expected_file);
    $fclose(capture_file);
    if (checked_fields < 3) `uvm_fatal("SCOREBOARD", "Empty output fixture comparison")
  endfunction

  task run_phase(uvm_phase phase);
    string expected_path, capture_path, coverage_name;
    int bins_expected, hits, total;
    phase.raise_objection(this);
    if (!$value$plusargs("KG_FOCUSED_SUITE=%s", suite) ||
        !$value$plusargs("KG_FOCUSED_BINS=%d", bins_expected) || bins_expected < 1 ||
        !$value$plusargs("KG_FOCUSED_NAME=%s", coverage_name))
      `uvm_fatal("CFG", "Missing KeyGen suite or coverage description")
    focused_checks = new(bins_expected);
    focused_checks.set_inst_name(coverage_name);
    run_checked_cases();
    if ($value$plusargs("KG_EXPECTED=%s", expected_path)) begin
      if (!$value$plusargs("KG_CAPTURE=%s", capture_path))
        `uvm_fatal("CFG", "Missing focused capture path")
      compare_capture(expected_path, capture_path);
    end
    void'(focused_checks.checked.get_inst_coverage(hits, total));
    if (hits != bins_expected || total != bins_expected)
      `uvm_fatal("COVERAGE", $sformatf("%s checked only %0d/%0d scenarios", suite, hits, total))
    phase.drop_objection(this);
  endtask

  function void check_phase(uvm_phase phase);
    uvm_report_server server = uvm_report_server::get_server();
    if (!test_passed || server.get_severity_count(UVM_ERROR) || server.get_severity_count(UVM_FATAL))
      `uvm_fatal("KG_FOCUSED", "Focused check did not complete cleanly")
    `uvm_info("UVM_PASS", $sformatf("%s passed in UVM; all required scenarios checked%s",
                                   suite, checked_fields == 0 ? "" :
                                   $sformatf(", %0d fixture fields matched", checked_fields)), UVM_NONE)
    uvm_test_passed = 1;
  endfunction
endclass

initial run_test("keygen_focused_test");
`endif

