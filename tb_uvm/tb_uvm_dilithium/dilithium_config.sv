class dilithium_config extends uvm_object;
  `uvm_object_utils(dilithium_config)
  dilithium_transaction cases[$];
  typedef struct {
    string name, directory, prefix, token;
    int first_case, count;
  } suite_t;
  suite_t suites[$];
  uvm_active_passive_enum is_active = UVM_ACTIVE;
  function new(string name = "dilithium_config");
    super.new(name);
  endfunction
  function void load();
    int count;
    string basename;
    suite_t suite;
    if (!$value$plusargs("DILITHIUM_SUITE_COUNT=%d", count) || count < 1)
      `uvm_fatal("FIXTURE", "Missing UVM suite list. Run sim/dilithium/run_uvm.do.")
    if (!$value$plusargs("DILITHIUM_BASENAME=%s", basename)) basename = "uvm";
    for (int i = 0; i < count; i++) begin
      if (!$value$plusargs($sformatf("DILITHIUM_SUITE_%0d_NAME=%%s", i), suite.name) ||
          !$value$plusargs($sformatf("DILITHIUM_SUITE_%0d_DIR=%%s", i), suite.directory))
        `uvm_fatal("FIXTURE", $sformatf("Missing name or directory for suite %0d", i))
      suite.prefix = {suite.directory, "/", basename};
      suite.first_case = cases.size();
      load_suite(suite);
      suites.push_back(suite);
    end
  endfunction
  // Skip blank space and full-line # comments before the next fixture record.
  static function void skip_fixture_comments(int f);
    int ch;
    string comment_line;
    do begin
      ch = $fgetc(f);
      if (ch == 35) begin // '#'
        void'($fgets(comment_line, f));
        ch = 10;
      end
    end while (ch inside {9, 10, 13, 32});
    if (ch != -1) void'($ungetc(ch, f));
  endfunction

  function void load_suite(ref suite_t suite);
    int f, n, rc;
    string t;
    dilithium_transaction c;
    f = $fopen({suite.directory, "/uvm_inputs.txt"}, "r");
    if (!f || $fscanf(f, "%s %d", suite.token, n) != 2 || n < 1)
      `uvm_fatal("FIXTURE", "Missing or unreadable UVM inputs. Run sim/dilithium/run_uvm.do.")
    suite.count = n;
    repeat (n) begin
      skip_fixture_comments(f);
      c = dilithium_transaction::type_id::create($sformatf("case_%0d", cases.size()));
      rc = $fscanf(
          f,
          "%d %d %d %d %d %d %d %d %d %h %h %s %s %s",
          c.serial,
          c.op,
          c.p,
          c.id,
          c.ctx,
          c.mlen,
          c.siglen,
          c.profile,
          c.abort_cycles,
          c.seed,
          c.rnd,
          c.first,
          c.second,
          c.body
      );
      if (rc != 14 || c.serial != cases.size() - suite.first_case)
        `uvm_fatal("FIXTURE", "Malformed input row")
      // SG-I04 / SG-I07: Read the targeted frame, word, and malformed wire value.
      if (sign_framing_variants(suite.name) != 0) begin
        if ($fscanf(f, "%d %d %d %d %d %d %d", c.frame_variant, c.bad_frame, c.bad_frame_word,
                    c.bad_wire_index, c.bad_wire_bytes, c.bad_wire_last, c.extra_key_word) != 7 ||
            c.op != 1 || !(c.bad_frame inside { -1, 0, 1 }) ||
            c.frame_variant < 0 || c.frame_variant >= sign_framing_variants(suite.name) ||
            !(c.bad_wire_index inside {[-1:65535]}) || !(c.bad_wire_bytes inside {[-1:15]}) ||
            !(c.bad_wire_last inside {[-1:1]}))
          `uvm_fatal(suite.name, "Invalid Sign framing fixture")
      end
      // SG-C01 / VF-C01 BEGIN (shared): Read the published internal/external mode.
      if (sign_rejection_test(suite.name) || sign_mu_test(suite.name) || verify_mu_test(suite.name) ||
          suite.name inside {"SG-C01", "VF-C01", "VF-A02"}) begin
        int mode, expected_op;
        expected_op = verify_mu_test(suite.name) || suite.name inside {"VF-C01", "VF-A02"} ? 2 : 1;
        if ($fscanf(f, "%d", mode) != 1 || !(mode inside {0, 1}) ||
            c.op != expected_op || (mode == 1 && c.ctx != 0 && suite.name != "SG-C12"))
          `uvm_fatal(suite.name, "Invalid Sign or Verify interface in fixture")
        if ((suite.name inside {"SG-R02", "SG-R03"}) && mode != 1)
          `uvm_fatal(suite.name, "Rejection KAT requires the internal Sign interface")
        c.internal_message = mode == 1;
      end
      // SG-C01 / VF-C01 END
      c.serial = cases.size();
      c.plan_test = suite.name;
      cases.push_back(c);
    end
    skip_fixture_comments(f);
    if ($fscanf(f, "%s", t) == 1) `uvm_fatal("FIXTURE", "Trailing input row")
    $fclose(f);
  endfunction
endclass
