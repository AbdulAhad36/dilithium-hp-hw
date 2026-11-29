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
  int seed_core, seed_words, seed_beats;
  bit seed_finished, key_switch_checked;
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
    string token, pk, sk, sig, origin, seed_expansion;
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
      if (suite.name == "KG-A02" &&
          ($fscanf(f, "%s", seed_expansion) != 1 || size_bytes(seed_expansion) != 128 ||
           seed_expansion.len() != 256))
        `uvm_fatal("KG-A02", "Expected 128 seed-expansion bytes")
      codes.push_back(code);
      stages.push_back(stage);
      details.push_back(detail);
      accepts.push_back(accept);
      pks.push_back(pk);
      sks.push_back(sk);
      sigs.push_back(sig);
      origins.push_back(origin);
      seed_expansions.push_back(seed_expansion);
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
                           input bit input_data = 0);
    int n = size_bytes(golden) - pos;
    if (n > 8) n = 8;
    require(n > 0 && e.index == pos / 8 && e.nbytes == n && e.last == (pos + n == size_bytes(golden
            )), "word order/size/last");
    for (int b = 0; b < n; b++)
      require(e.data[8*b+:8] == octet(golden, pos + b),
              $sformatf("byte mismatch index%0d", pos + b));
    if (!input_data)
      for (int b = n; b < 8; b++) require(e.data[8*b+:8] == 0, "nonzero output tail");
    pos += n;
    tails.push_back(n);
    channels.push_back(input_data ? 0 : (e.kind == KEY_WORD ? 1 : 2));
  endfunction
  // KG-C01 / KG-C02 / KG-C05 END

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
          {e.op,e.p,e.id,e.ctx,e.mlen,e.siglen,e.seed,e.rnd}=={current.op,current.p,current.id,current.ctx,current.mlen,current.siglen,current.seed,current.rnd},
          "accepted metadata");
      frame  = 0;
      offset = 0;
      pkpos  = 0;
      skpos  = 0;
      sigpos = 0;
      seed_core = -1;
      seed_words = 0;
      seed_beats = 0;
      seed_finished = 0;
      key_switch_checked = 0;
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
        require(current.op == 0 && e.id == current.id && result == null, "key owner/id");
        if (e.key_type) begin
          require(pkpos == size_bytes(pks[position]), "secret before public key");
          // KG-P02 BEGIN: The previous word check required last on the final public word.
          if (suite_name == "KG-P02" && skpos == 0) begin
            require(e.index == 0, "KG-P02 secret key did not start at index zero");
            key_switch_checked = 1;
          end
          // KG-P02 END
          check_word(e, sks[position], skpos);
        end else check_word(e, pks[position], pkpos);
        $fdisplay(key_capture[suite_index], "K %0d %0d %0d %016h %0d",
                  position - cfg.suites[suite_index].first_case,
                  e.key_type, e.index, e.data, e.nbytes);
      end
      // KG-C01 / KG-C02 / KG-C05 END
      SIG_WORD: begin
        require(current.op == 1 && e.id == current.id && result == null, "signature owner/id");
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
        end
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
