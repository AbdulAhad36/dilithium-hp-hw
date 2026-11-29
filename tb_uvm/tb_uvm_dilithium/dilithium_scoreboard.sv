// Independent NIST expectations stay here;the driver sees only inputs.
class dilithium_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(dilithium_scoreboard)
  uvm_analysis_imp #(dilithium_transaction, dilithium_scoreboard) observed;
  uvm_analysis_port #(dilithium_transaction) accepted;
  dilithium_config cfg;
  dilithium_transaction current, result;
  int
      checked = 0,
      aborted = 0,
      position = 0,
      frame = 0,
      offset = 0,
      pkpos = 0,
      skpos = 0,
      sigpos = 0,
      pending_reset = -1;
  int codes[$], stages[$], details[$], accepts[$], tails[$], channels[$];
  string pks[$], sks[$], sigs[$], origins[$];
  string seed_expansions[$];
  string coefficient_refs[$], low_coefficient_refs[$];
  string sign_expected_rejections[$], rejection_order;
  string actual_pk, actual_sk;
  bit [447:0] kg_pre_words;
  int kg_pre_count;
  int kg_matrix_count, kg_hash_words;
  int seed_core, seed_words, seed_beats;
  bit seed_finished, key_switch_checked;
  int kg_rows, kg_columns, kg_eta_bits, kg_eta_bytes;
  int kg_field_ends[$], kg_field;
  string kg_fields[$];
  int kg_t1_writes, kg_t1_reads, kg_add_inputs, kg_add_results;
  int csv[$], witness[$], key_capture[$], suite_index = 0;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    observed = new("observed", this);
    accepted = new("accepted", this);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(dilithium_config)::get(this, "", "cfg", cfg))
      `uvm_fatal("CFG", "Missing fixtures")
    foreach (cfg.suites[i]) load_expected(cfg.suites[i]);
  endfunction
  function void load_expected(dilithium_config::suite_t suite);
    int f, n, i, code, stage, detail, accept, rc;
    int latency_file, checked_file, keys_file;
    string token, pk, sk, sig, origin, seed_expansion, coefficients, low_coefficients, reasons;
    // KG-C01 BEGIN (shared): Load the expected keys and NIST case labels.
    f = $fopen({suite.directory, "/uvm_expected.txt"}, "r");
    if (!f || $fscanf(f, "%s %d", token, n) != 2 || token != suite.token || n != suite.count)
      `uvm_fatal("GOLD", "Expected-file freshness")
    repeat (n) begin
      dilithium_config::skip_fixture_comments(f);
      rc = $fscanf(f, "%d %d %d %d %d %s %s %s %s", i, code, stage, detail, accept, pk, sk, sig,
                   origin);
      if (rc != 9 || i != codes.size() - suite.first_case) `uvm_fatal("GOLD", "Expected row")
      seed_expansion = "-";
      coefficients = "-";
      low_coefficients = "-";
      reasons = "";
      if (sign_rejection_test(suite.name) && $fscanf(f, "%s", reasons) != 1)
        `uvm_fatal(suite.name, "Missing expected signing rejection order")
      sign_expected_rejections.push_back(reasons);
      if (suite.name == "KG-A02" &&
          ($fscanf(f, "%s", seed_expansion) != 1 || size_bytes(seed_expansion) != 128 ||
           seed_expansion.len() != 256))
        `uvm_fatal("KG-A02", "Expected 128 seed-expansion bytes")
      if (suite.name == "KG-A09" &&
          ($fscanf(f, "%s", coefficients) != 1 ||
           size_bytes(coefficients) != 768 * (cfg.cases[suite.first_case + i].p + 4 +
                                              (cfg.cases[suite.first_case + i].p == 2))))
        `uvm_fatal("KG-A09", "Incomplete C reference s1_hat")
      if (suite.name == "KG-P01" &&
          ($fscanf(f, "%s %s", coefficients, low_coefficients) != 2 ||
           size_bytes(coefficients) != 512 * (4 + 2*cfg.cases[suite.first_case + i].p) ||
           size_bytes(low_coefficients) != size_bytes(coefficients)))
        `uvm_fatal("KG-P01", "Incomplete C reference t1/t0")
      if (suite.name == "KG-A03") begin
        int level = cfg.cases[suite.first_case + i].p;
        int rows = 4 + 2*level;
        int columns = level == 0 ? 4 : level == 1 ? 5 : 7;
        if ($fscanf(f, "%s", coefficients) != 1 || size_bytes(coefficients) != 768*rows*columns)
          `uvm_fatal("KG-A03", "Incomplete C reference A_hat")
      end
      codes.push_back(code);
      stages.push_back(stage);
      details.push_back(detail);
      accepts.push_back(accept);
      pks.push_back(pk);
      sks.push_back(sk);
      sigs.push_back(sig);
      origins.push_back(origin);
      seed_expansions.push_back(seed_expansion);
      coefficient_refs.push_back(coefficients);
      low_coefficient_refs.push_back(low_coefficients);
    end
    dilithium_config::skip_fixture_comments(f);
    if ($fscanf(f, "%s", origin) == 1) `uvm_fatal("GOLD", "Trailing expected row")
    // KG-C01 END
    $fclose(f);
    latency_file = $fopen({suite.prefix, "_latency.csv"}, "w");
    checked_file = $fopen({suite.prefix, "_checked.csv"}, "w");
    keys_file = $fopen({suite.prefix, "_outputs.txt"}, "w");
    if (!latency_file || !checked_file || !keys_file)
      `uvm_fatal("REPORT", "Cannot open suite reports")
    csv.push_back(latency_file);
    witness.push_back(checked_file);
    key_capture.push_back(keys_file);
    $fdisplay(
        latency_file,
        "case,op,param,id,latency_to_valid_cycles,latency_to_ack_cycles,input_wait,output_wait,done_wait,peak_bank_ports,hash_active_cycles,ntt_busy_cycles,process_busy_cycles");
    $fdisplay(checked_file, "case,op,param,id,code,accept,origin,source_token");
    $fdisplay(keys_file, "%s %0d", suite.token, suite.count);
    $fdisplay(keys_file, "# K  case key_type word_index hex_word valid_bytes");
    $fdisplay(keys_file, "# D  case (key bytes, protocol and retirement checks passed)");
    $fdisplay(keys_file, "# Key types 0=public, 1=secret. The first byte is at the right of each word.");
  endfunction
  function void require(bit condition, string why);
    if (!condition)
      `uvm_fatal(
          "SCOREBOARD", $sformatf("case%0d %s; coverage credit withheld", position, why)
      )
  endfunction
  function string input_frame();
    if (current.op == 1) return frame == 0 ? current.first : current.body;
    return frame == 0 ? current.first : frame == 1 ? current.second : current.body;
  endfunction
  // KG-C01 / KG-C02 / KG-C05 BEGIN (shared): Check word framing and compare each expected byte.
  function void check_word(dilithium_transaction e, string golden, ref int pos,
                           input bit input_data = 0, input string field = "");
    int n = size_bytes(golden) - pos;
    if (n > 8) n = 8;
    require(n > 0 && e.index == pos / 8 && e.nbytes == n && e.last == (pos + n == size_bytes(golden
            )), "word order/size/last");
    for (int b = 0; b < n; b++)
      require(e.data[8*b+:8] == octet(golden, pos + b),
              $sformatf("byte mismatch %s index%0d", field, pos + b));
    if (!input_data)
      for (int b = n; b < 8; b++) require(e.data[8*b+:8] == 0, "nonzero output tail");
    pos += n;
    tails.push_back(n);
    channels.push_back(input_data ? 0 : (e.kind == KEY_WORD ? 1 : 2));
  endfunction
  // KG-C01 / KG-C02 / KG-C05 END

  // KG-P03 BEGIN: Divide the C-reference byte streams into their actual fields.
  function void add_key_field(string name, int nbytes);
    int start = kg_field_ends.size() == 0 ? 0 : kg_field_ends[$];
    kg_fields.push_back(name);
    kg_field_ends.push_back(start + nbytes);
  endfunction

  function void prepare_key_fields();
    kg_fields.delete();
    kg_field_ends.delete();
    kg_field = 0;
    add_key_field("pk.rho", 32);
    for (int i = 0; i < kg_rows; i++) add_key_field($sformatf("pk.t1[%0d]", i), 320);
    require(kg_field_ends[$] == size_bytes(pks[position]), "KG-P03 public layout length");
    add_key_field("sk.rho", 32);
    add_key_field("sk.K", 32);
    add_key_field("sk.tr", 64);
    for (int i = 0; i < kg_columns; i++) add_key_field($sformatf("sk.s1[%0d]", i), kg_eta_bytes);
    for (int i = 0; i < kg_rows; i++) add_key_field($sformatf("sk.s2[%0d]", i), kg_eta_bytes);
    for (int i = 0; i < kg_rows; i++) add_key_field($sformatf("sk.t0[%0d]", i), 416);
    require(kg_field_ends[$] == size_bytes(pks[position]) + size_bytes(sks[position]),
            "KG-P03 total layout length");
  endfunction
  // KG-P03 END

  // KG-M03 BEGIN: Match every packed t1 bank word against the C-reference public key.
  function void check_t1_word(dilithium_transaction e);
    int word = e.kind == KG_T1_WRITE ? kg_t1_writes : kg_t1_reads;
    logic [63:0] expected_word;
    require(word < 40 * kg_rows && e.index == 576 + word, "KG-M03 t1 bank address/order");
    for (int b = 0; b < 8; b++)
      expected_word[8*b+:8] = octet(pks[position], 32 + 8*word + b);
    require(e.seed_observation[91:0] === {28'd0, expected_word}, "KG-M03 packed t1 bank data");
    if (e.kind == KG_T1_WRITE) kg_t1_writes++;
    else begin
      require(kg_t1_writes == 40 * kg_rows, "KG-M03 public read before all t1 writes");
      kg_t1_reads++;
    end
  endfunction
  // KG-M03 END

  // KG-A14 BEGIN: Recover reference coefficients from the independently encoded keys.
  function int unpack_field(string encoded, int bit_offset, int width);
    int bits = 0;
    for (int i = 0; i < width; i++) begin
      int offset = bit_offset + i;
      byte unsigned value = octet(encoded, offset / 8);
      bits |= int'(value[offset % 8]) << i;
    end
    return bits;
  endfunction

  function void check_add_word(dilithium_transaction e);
    int word = e.kind == KG_ADD_INPUT ? kg_add_inputs : kg_add_results;
    int q = int'(dilithium_pkg::Q);
    int s2_base = 128 + kg_columns * kg_eta_bytes;
    int t0_base = s2_base + kg_rows * kg_eta_bytes;
    require(word < kg_rows * 64 && e.index == word % 64, "KG-A14 row word order");
    for (int lane = 0; lane < 4; lane++) begin
      int coefficient = 4 * word + lane;
      int t1 = unpack_field(pks[position], 8*32 + 10*coefficient, 10);
      int t0 = 4096 - unpack_field(sks[position], 8*t0_base + 13*coefficient, 13);
      int t = (t1 << 13) + t0;
      int eta = kg_eta_bits == 3 ? 2 : 4;
      int s2 = eta - unpack_field(sks[position], 8*s2_base + kg_eta_bits*coefficient, kg_eta_bits);
      if (e.kind == KG_ADD_INPUT) begin
        require(e.seed_observation[23*lane+:23] === 23'((t - s2 + q) % q),
                $sformatf("KG-A14 inverse-scaled coefficient %0d", coefficient));
        require(e.seed_observation[92 + 23*lane+:23] === 23'((s2 + q) % q),
                $sformatf("KG-A14 s2 coefficient %0d", coefficient));
      end else
        require(e.seed_observation[23*lane+:23] === 23'(t),
                $sformatf("KG-A14 modular sum coefficient %0d", coefficient));
    end
    if (e.kind == KG_ADD_INPUT) kg_add_inputs++;
    else kg_add_results++;
  endfunction
  // KG-A14 END

  // KG-A09 BEGIN: Compare each naturally indexed RAM word with canonical C NTT output.
  function void check_pre_word(dilithium_transaction e);
    string expected = coefficient_refs[position];
    require(e.index >= 0 && e.index < kg_columns*64 && !kg_pre_words[e.index],
            "KG-A09 duplicate or out-of-range Pre-NTT word");
    for (int lane = 0; lane < 4; lane++) begin
      int c = 4*e.index + lane;
      logic [23:0] reference_value = {octet(expected, 3*c+2), octet(expected, 3*c+1),
                                      octet(expected, 3*c)};
      require({1'b0, e.seed_observation[23*lane+:23]} === reference_value,
              $sformatf("KG-A09 s1_hat coefficient %0d", c));
    end
    kg_pre_words[e.index] = 1;
    kg_pre_count++;
  endfunction
  // KG-A09 END

  // KG-A03 BEGIN: Compare actual sampler writes with the independent matrix.
  function void check_matrix_word(dilithium_transaction e);
    string expected = coefficient_refs[position];
    require(e.index >= 0 && e.index < kg_rows*kg_columns*64, "KG-A03 matrix word address");
    for (int lane = 0; lane < 4; lane++) begin
      int c = 4*e.index + lane;
      logic [23:0] ref_value = {octet(expected, 3*c+2), octet(expected, 3*c+1),
                               octet(expected, 3*c)};
      require({1'b0, e.seed_observation[23*lane+:23]} === ref_value,
              $sformatf("KG-A03 A_hat polynomial %0d coefficient %0d", c/256, c%256));
    end
    kg_matrix_count++;
  endfunction
  // KG-A03 END

  // KG-P04 / KG-P05 / KG-P06 BEGIN: Check the actual hash ingress byte stream.
  function void check_hash_word(dilithium_transaction e);
    require(8*kg_hash_words + 8 <= size_bytes(pks[position]), "Extra public-key hash word");
    for (int b = 0; b < 8; b++)
      require(e.data[8*b+:8] === octet(pks[position], 8*kg_hash_words + b),
              $sformatf("Public-key hash byte %0d", 8*kg_hash_words + b));
    kg_hash_words++;
  endfunction
  // KG-P04 / KG-P05 / KG-P06 END

  // KG-P01 BEGIN: Decode actual key bytes by bit offset, independent of C packing.
  function void check_packed_coefficients();
    string high = coefficient_refs[position];
    string low = low_coefficient_refs[position];
    int t0_base = 128 + (kg_columns + kg_rows)*kg_eta_bytes;
    for (int c = 0; c < 256*kg_rows; c++) begin
      int t1 = unpack_field(actual_pk, 8*32 + 10*c, 10);
      int t0 = 4096 - unpack_field(actual_sk, 8*t0_base + 13*c, 13);
      int expected_t1 = int'(shortint'({octet(high, 2*c+1), octet(high, 2*c)}));
      int expected_t0 = int'(shortint'({octet(low, 2*c+1), octet(low, 2*c)}));
      require(t1 == expected_t1 && t0 == expected_t0,
              $sformatf("KG-P01 unpacked t1/t0 coefficient %0d", c));
    end
  endfunction
  // KG-P01 END

  // KG-A01 / KG-A02 BEGIN: Check the SHAKE request and exactly 34 absorbed bytes.
  function void check_seed_absorb(dilithium_transaction e);
    logic [63:0] expected_word;
    if (e.kind == SEED_COMMAND) begin
      require(seed_core < 0 && e.index inside {0, 1} && e.op == 1 &&
              e.mlen == 34 && e.nbytes == 128, "KG-A01 wrong SHAKE256 seed request");
      seed_core = e.index;
      return;
    end
    require(seed_core >= 0 && e.index == seed_core && seed_words < 5,
            "KG-A01 unexpected seed absorb");
    if (seed_words < 4) begin
      expected_word = current.seed[64*seed_words+:64];
      require(e.nbytes == 8 && e.seed_observation[63:0] === expected_word,
              "KG-A01 wrong seed bytes");
    end else begin
      case (current.p)
        0: expected_word = 64'h0404;
        1: expected_word = 64'h0506;
        2: expected_word = 64'h0708;
        default: require(0, "KG-A01 unknown param");
      endcase
      require(e.nbytes == 2 && e.seed_observation[15:0] === expected_word[15:0],
              "KG-A01 wrong k/l bytes or more than two bytes absorbed on the last word");
    end
    seed_words++;
  endfunction
  // KG-A01 / KG-A02 END

  // KG-A02 BEGIN: Compare SHAKE beats and then the complete rho/rhoprime/K storage.
  function void check_seed_expansion(dilithium_transaction e);
    string expected = seed_expansions[position];
    if (e.kind == SEED_OUTPUT) begin
      require(seed_words == 5 && e.index == seed_core && e.id == current.id &&
              e.nbytes == 16 && seed_beats < 8, "KG-A02 wrong seed expansion beat");
      for (int b = 0; b < 16; b++)
        require(e.seed_observation[8*b+:8] === octet(expected, 16*seed_beats + b),
                $sformatf("KG-A02 SHAKE output byte %0d", 16*seed_beats + b));
      seed_beats++;
    end else begin
      require(seed_beats == 8 && !seed_finished, "KG-A02 incomplete or repeated expansion");
      for (int b = 0; b < 128; b++)
        require(e.seed_observation[8*b+:8] === octet(expected, b),
                $sformatf("KG-A02 stored rho/rhoprime/K byte %0d", b));
      seed_finished = 1;
    end
  endfunction
  // KG-A02 END

  function void write(dilithium_transaction e);
    string suite_name;
    // KG-C01 / KG-C05 BEGIN (shared): Check the seed and level that the DUT accepted.
    if (e.kind == START) begin
      if (suite_index + 1 < cfg.suites.size() &&
          position == cfg.suites[suite_index + 1].first_case)
        suite_index++;
      require(current == null && position < cfg.cases.size() && e.serial == position,
              "unexpected command");
      current = cfg.cases[position];
      require(
          {e.op,e.p,e.id,e.ctx,e.mlen,e.siglen,e.seed,e.rnd,e.internal_message}==
          {current.op,current.p,current.id,current.ctx,current.mlen,current.siglen,
           current.seed,current.rnd,current.internal_message},
          "accepted metadata");
      frame  = 0;
      rejection_order = "";
      offset = 0;
      pkpos  = 0;
      skpos  = 0;
      sigpos = 0;
      seed_core = -1;
      seed_words = 0;
      seed_beats = 0;
      seed_finished = 0;
      key_switch_checked = 0;
      kg_rows = current.p == 0 ? 4 : current.p == 1 ? 6 : 8;
      kg_columns = current.p == 0 ? 4 : current.p == 1 ? 5 : 7;
      kg_eta_bits = current.p == 1 ? 4 : 3;
      kg_eta_bytes = 32 * kg_eta_bits;
      if (current.plan_test == "KG-P03") prepare_key_fields();
      kg_t1_writes = 0;
      kg_t1_reads = 0;
      kg_add_inputs = 0;
      kg_add_results = 0;
      kg_pre_words = 0;
      kg_pre_count = 0;
      kg_matrix_count = 0;
      kg_hash_words = 0;
      actual_pk = "";
      actual_sk = "";
      result = null;
      tails.delete();
      channels.delete();
      return;
    end
    // KG-C01 / KG-C05 END
    require(current != null && e.serial == position, "event without command");
    suite_name = cfg.suites[suite_index].name;
    case (e.kind)
      SEED_COMMAND, SEED_ABSORB: check_seed_absorb(e);
      SEED_OUTPUT, SEED_STORED:
        if (suite_name == "KG-A02") check_seed_expansion(e);
      KG_T1_WRITE, KG_T1_READ: check_t1_word(e);
      KG_ADD_INPUT, KG_ADD_RESULT: check_add_word(e);
      KG_PRE_WORD: check_pre_word(e);
      KG_MATRIX_WORD: check_matrix_word(e);
      KG_HASH_WORD: check_hash_word(e);
      INPUT_SIGN, INPUT_VERIFY: begin
        require(
            (e.kind==INPUT_SIGN && current.op==1)||(e.kind==INPUT_VERIFY && current.op==2),
            "wrong input owner");
        check_word(e, input_frame(), offset, 1);
        if (offset == size_bytes(input_frame())) begin
          frame++;
          offset = 0;
        end
      end
      // KG-C01 / KG-C02 / KG-C05 BEGIN: Check and record the public key before the secret key.
      KEY_WORD: begin
        string key_field = "";
        require(current.op == 0 && e.id == current.id && result == null, "key owner/id");
        // KG-P03: Every word must fit inside the independently computed field layout.
        if (suite_name == "KG-P03") begin
          require(kg_field < kg_fields.size() && pkpos + skpos + e.nbytes <= kg_field_ends[kg_field],
                  "KG-P03 output crossed an unexpected field boundary");
          key_field = kg_fields[kg_field];
        end
        if (e.key_type) begin
          require(pkpos == size_bytes(pks[position]), "secret before public key");
          // KG-P02 BEGIN: The previous word check required last on the final public word.
          if (suite_name == "KG-P02" && skpos == 0) begin
            require(e.index == 0, "KG-P02 secret key did not start at index zero");
            key_switch_checked = 1;
          end
          // KG-P02 END
          check_word(e, sks[position], skpos, 0, key_field);
        end else check_word(e, pks[position], pkpos, 0, key_field);
        if (suite_name == "KG-P03" && pkpos + skpos == kg_field_ends[kg_field]) kg_field++;
        // KG-P01: Retain the actual bytes after the transfer metadata passes.
        if (suite_name == "KG-P01")
          for (int b = 0; b < e.nbytes; b++) begin
            string hex_byte = $sformatf("%02h", e.data[8*b+:8]);
            if (e.key_type) actual_sk = {actual_sk, hex_byte};
            else actual_pk = {actual_pk, hex_byte};
          end
        $fdisplay(key_capture[suite_index], "K %0d %0d %0d %016h %0d",
                  position - cfg.suites[suite_index].first_case,
                  e.key_type, e.index, e.data, e.nbytes);
      end
      // KG-C01 / KG-C02 / KG-C05 END
      // SG-R02 / SG-R03 BEGIN: Match every rejected attempt and the accepted signature.
      SIGN_REJECTION: begin
        require(current.op == 1 && sigpos == 0 && e.attempts == rejection_order.len()+1,
                "Unexpected Sign rejection or output from a rejected attempt");
        rejection_order = {rejection_order, $sformatf("%0d", e.detail)};
        require(rejection_order.len() <= sign_expected_rejections[position].len() &&
                rejection_order == sign_expected_rejections[position].substr(0, rejection_order.len()-1),
                $sformatf("Wrong Sign rejection order: observed %s, expected %s",
                          rejection_order, sign_expected_rejections[position]));
        $fdisplay(key_capture[suite_index], "R %0d %0d %0d",
                  position - cfg.suites[suite_index].first_case, e.attempts, e.detail);
      end
      SIG_WORD: begin
        require(current.op == 1 && e.id == current.id && result == null, "signature owner/id");
        if (sign_rejection_test(suite_name)) begin
          require(e.attempts == sign_expected_rejections[position].len()+1,
                  "Signature transferred before the expected final attempt");
          $fdisplay(key_capture[suite_index], "S %0d %0d %016h %0d %0d",
                    position - cfg.suites[suite_index].first_case, e.index, e.data, e.nbytes, e.last);
        end
        check_word(e, sigs[position], sigpos);
      end
      DONE: begin
        // KG-C01 BEGIN (shared): Check the completion status and confirm all expected bytes arrived.
        require(
            !current.abort_cycles && result==null && e.id==current.id && e.code==codes[position] && e.stage==stages[position] && e.detail==details[position] && int'(e.accept)==accepts[position],
            "completion/verdict");
        require(pkpos == size_bytes(pks[position]) && skpos == size_bytes(sks[position]
                ) && sigpos == size_bytes(sigs[position]), "missing output bytes");
        // KG-C01 END
        if (current.op == 1 && e.code == 0) begin
          require(frame == (size_bytes(current.body) ? 2 : 1) && offset == 0, "Sign input frames");
          require(
              e.attempts>=1 && e.rejections==e.attempts-1 && e.nonce==e.attempts*(current.p==0?4:current.p==1?5:7),
              "Sign retry counters");
          if (sign_rejection_test(suite_name)) begin
            require(rejection_order == sign_expected_rejections[position] &&
                    e.rejections == rejection_order.len(), "Incomplete Sign rejection sequence");
            `uvm_info(suite_name,
                      $sformatf("Signature matched after %0d rejections (order %s), next nonce %0d",
                                e.rejections, rejection_order, e.nonce), UVM_NONE)
          end
        end
        // SG-R02 / SG-R03 END
        if (current.op == 2 && e.code == 0 && size_bytes(current.first) != 0) begin
          if (origins[position] != "NIST_Verify_2")
            require(frame == (size_bytes(current.body) ? 3 : 2) && offset == 0,
                    "Verify equation input frames");
          else
            require(frame >= 1 && (offset > 0 || frame >= 2),
                    "structural Verify consumed PK/signature prefix");
        end
        require(e.bank_ports == 0 && e.datapath_idle, "completion before physical retirement");
        // KG-A01 / KG-A02 BEGIN: A complete key alone cannot replace the internal checks.
        if (suite_name == "KG-A01" || suite_name == "KG-A02")
          require(seed_words == 5, "KG-A01 expected exactly five seed absorbs");
        if (suite_name == "KG-A02")
          require(seed_finished, "KG-A02 expected all 128 bytes checked in storage");
        // KG-A01 / KG-A02 END
        // KG-P02 / KG-P09 / KG-C08 BEGIN: Coverage requires observed behavior.
        if (suite_name == "KG-P02")
          require(key_switch_checked, "KG-P02 public-to-secret key switch was not observed");
        if (suite_name == "KG-P09")
          require(e.done_wait >= 6 && e.blocked_start_cycles >= 3,
                  "KG-P09 expected six held cycles and three blocked start cycles");
        if (suite_name == "KG-C08")
          require(e.command_changed, "KG-C08 command mutation was not observed");
        if (suite_name == "KG-P03")
          require(kg_field == kg_fields.size(), "KG-P03 incomplete field layout");
        if (suite_name == "KG-M03")
          require(kg_t1_writes == 40*kg_rows && kg_t1_reads == 40*kg_rows,
                  "KG-M03 incomplete t1 bank coverage");
        if (suite_name == "KG-A14")
          require(kg_add_inputs == 64*kg_rows && kg_add_results == 64*kg_rows,
                  "KG-A14 incomplete inverse/add coefficients");
        if (suite_name == "KG-A09")
          require(kg_pre_count == 64*kg_columns, "KG-A09 incomplete Pre-NTT coefficients");
        if (suite_name == "KG-P01") check_packed_coefficients();
        if (suite_name == "KG-A03")
          require(kg_matrix_count == 64*kg_rows*kg_columns, "KG-A03 incomplete A_hat stream");
        if (keygen_fork_test(suite_name))
          require(8*kg_hash_words == size_bytes(pks[position]), "Missing public-key hash bytes");
        // KG-C04 BEGIN: Each second job repeats the first seed under real backpressure.
        if (suite_name == "KG-C04") begin
          if ((position - cfg.suites[suite_index].first_case) % 2 == 0)
            require(e.output_wait == 0 && current.profile == 0, "KG-C04 first job must run unstalled");
          else begin
            dilithium_transaction previous = cfg.cases[position - 1];
            require(current.seed == previous.seed && current.p == previous.p &&
                    current.id != previous.id && current.profile != previous.profile &&
                    e.output_wait > 0, "KG-C04 missing real paired stall and ID change");
            require(pks[position] == pks[position - 1] && sks[position] == sks[position - 1],
                    "KG-C04 both jobs must check against identical keys");
          end
        end
        // KG-C04 END
        // KG-P02 / KG-P09 / KG-C08 END
        result = e;
      end
      RESET: begin
        require(current.abort_cycles != 0 && result == null, "unplanned reset");
        aborted++;
        pending_reset = current.op;
        current = null;
        position++;
        tails.delete();
        channels.delete();
      end
      // KG-C01 BEGIN (shared): Once the job is finished and idle, notify coverage and record the case.
      RETIRED: begin
        dilithium_config::suite_t suite = cfg.suites[suite_index];
        int local_case = position - suite.first_case;
        require(result != null && e.bank_ports == 0 && e.datapath_idle, "retirement/cleanup");
        result.op = current.op;
        result.p = current.p;
        result.id = current.id;
        result.ctx = current.ctx;
        result.mlen = current.mlen;
        result.checked_tail_bytes = tails;
        result.checked_tail_channels = channels;
        result.recovered_from_op = pending_reset;
        // KG-C02 BEGIN: Pass the seed pattern label to coverage after both keys pass.
        result.checked_origin = origins[position];
        result.checked_suite = suite.name;
        // KG-C09 BEGIN: A rejected command must exercise the held-error check.
        if (suite.name == "KG-C09" && result.code != 0)
          require(result.done_wait > 0, "KG-C09 error completion was not held");
        // KG-C09 END
        // KG-C02 END
        accepted.write(result);
        if (pending_reset >= 0 && result.code == 0) pending_reset = -1;
        $fdisplay(csv[suite_index], "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d", local_case, current.op,
                  current.p, current.id, result.latency, result.ack_latency, result.input_wait,
                  result.output_wait, result.done_wait, result.peak, result.hash_cycles,
                  result.ntt_cycles, result.process_cycles);
        $fdisplay(witness[suite_index], "%0d,%0d,%0d,%0d,%0d,%0d,%s,%s", local_case, current.op, current.p,
                  current.id, result.code, result.accept, origins[position], suite.token);
        $fdisplay(key_capture[suite_index], "D %0d", local_case);
        checked++;
        `uvm_info(
            "CHECKED", $sformatf("%s case%0d op%0d level-code%0d checked (%0d/%0d complete)",
                                  suite.name, local_case, current.op, current.p, local_case + 1,
                                  suite.count), UVM_NONE)
        current = null;
        result  = null;
        position++;
      end
      // KG-C01 END
      default: `uvm_fatal("EVENT", "Unknown observation")
    endcase
  endfunction
  // KG-C01 BEGIN (shared): Require the test to finish every scheduled case.
  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    require(current == null && result == null && position == cfg.cases.size() && pending_reset < 0,
            "incomplete campaign/recovery");
    foreach (csv[i]) begin
      $fclose(csv[i]);
      $fclose(witness[i]);
      $fclose(key_capture[i]);
    end
  endfunction
  // KG-C01 END
endclass
