// Drive on falling edges;sample acceptance on rising edges.
class dilithium_driver extends uvm_driver #(dilithium_transaction);
  `uvm_component_utils(dilithium_driver)
  virtual dilithium_if vif;
  dilithium_config cfg;
  int tick = 0, profile = 0;
  bit running = 0;
  bit targeted_key_stalls = 0;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual dilithium_if)::get(this, "", "vif", vif))
      `uvm_fatal("VIF", "Missing interface")
    if (!uvm_config_db#(dilithium_config)::get(this, "", "cfg", cfg))
      `uvm_fatal("CFG", "Missing command fixtures")
  endfunction
  task defaults();
    vif.rst = 1;
    vif.start_valid_i = 0;
    vif.start_op_i = 0;
    vif.start_param_i = 0;
    vif.start_id_i = 0;
    vif.start_seed_i = 0;
    vif.start_message_len_i = 0;
    vif.start_context_len_i = 0;
    vif.start_internal_message_i = 0;
    vif.start_rnd_i = 0;
    vif.start_signature_len_i = 0;
    vif.sign_input_valid_i = 0;
    vif.sign_input_data_i = 0;
    vif.sign_input_bytes_i = 0;
    vif.sign_input_index_i = 0;
    vif.sign_input_last_i = 0;
    vif.verify_input_valid_i = 0;
    vif.verify_input_data_i = 0;
    vif.verify_input_bytes_i = 0;
    vif.verify_input_index_i = 0;
    vif.verify_input_last_i = 0;
    vif.done_ready_i = 0;
    vif.key_ready_i = 0;
    vif.signature_ready_i = 0;
  endtask
  task reset_dut();
    @(negedge vif.clk);
    vif.rst = 1;
    vif.start_valid_i = 0;
    vif.sign_input_valid_i = 0;
    vif.verify_input_valid_i = 0;
    vif.done_ready_i = 0;
    repeat (4) @(negedge vif.clk);
    vif.rst = 0;
    repeat (2) @(negedge vif.clk);
  endtask
  task send_frame(string bytestring, bit verify_stream);
    int n, w = 0;
    bit [63:0] word;
    while (w < size_bytes(
        bytestring
    ) && !vif.rst && !vif.done_valid_o && !vif.fault_o) begin
      n = size_bytes(bytestring) - w;
      if (n > 8) n = 8;
      word = '1;
      for (int b = 0; b < n; b++) word[8*b+:8] = octet(bytestring, w + b);
      if (profile && (w / 8) % 7 == 0) repeat (profile) @(negedge vif.clk);
      if (vif.rst || vif.done_valid_o) return;
      if (verify_stream) begin
        vif.verify_input_data_i  = word;
        vif.verify_input_bytes_i = 4'(n);
        vif.verify_input_index_i = 16'(w / 8);
        vif.verify_input_last_i  = w + n == size_bytes(bytestring);
        vif.verify_input_valid_i = 1;
      end else begin
        vif.sign_input_data_i  = word;
        vif.sign_input_bytes_i = 4'(n);
        vif.sign_input_index_i = 16'(w / 8);
        vif.sign_input_last_i  = w + n == size_bytes(bytestring);
        vif.sign_input_valid_i = 1;
      end
      do
      @(posedge vif.clk);
      while (!(verify_stream ? vif.verify_input_ready_o : vif.sign_input_ready_o) && !vif.rst &&
             !vif.done_valid_o);
      @(negedge vif.clk);
      vif.verify_input_valid_i = 0;
      vif.sign_input_valid_i   = 0;
      w += n;
    end
  endtask
  // KG-C10 BEGIN: Toggle both irrelevant input streams during KeyGen.
  task drive_unused_inputs();
    int word_index = 0;
    while (!vif.done_valid_o) begin
      vif.sign_input_valid_i = word_index % 2 == 0;
      vif.verify_input_valid_i = word_index % 3 != 0;
      vif.sign_input_data_i = {32'h13579bdf, 32'(word_index)};
      vif.verify_input_data_i = ~vif.sign_input_data_i;
      vif.sign_input_bytes_i = 4'(1 + word_index % 8);
      vif.verify_input_bytes_i = 4'(8 - word_index % 8);
      vif.sign_input_index_i = 16'(word_index);
      vif.verify_input_index_i = ~vif.sign_input_index_i;
      vif.sign_input_last_i = word_index % 5 == 0;
      vif.verify_input_last_i = word_index % 7 == 0;
      vif.start_message_len_i = 16'(word_index);
      vif.start_context_len_i = 9'(word_index);
      vif.start_signature_len_i = ~16'(word_index);
      vif.start_rnd_i = {8{32'(word_index)}};
      word_index++;
      @(negedge vif.clk);
    end
    vif.sign_input_valid_i = 0;
    vif.verify_input_valid_i = 0;
  endtask
  // KG-C10 END

  function void drive_command(dilithium_transaction command);
    vif.start_op_i = 2'(command.op);
    vif.start_param_i = 2'(command.p);
    vif.start_id_i = 16'(command.id);
    vif.start_seed_i = command.seed;
    vif.start_rnd_i = command.rnd;
    vif.start_context_len_i = 9'(command.ctx);
    vif.start_message_len_i = 16'(command.mlen);
    vif.start_signature_len_i = 16'(command.siglen);
    vif.start_internal_message_i = command.internal_message;
  endfunction

  // KG-P08 BEGIN: Block selected words before they can transfer.
  task stall_key_words(int level);
    for (int stream = 0; stream < 2; stream++) begin
      int words = keygen_key_words(level, bit'(stream));
      for (int word = 0; word < words; word++) begin
        if (word inside {0, words / 2, words - 1}) begin
          vif.key_ready_i = 0;
          do @(posedge vif.clk); while (!vif.key_valid_o);
          repeat (2) @(posedge vif.clk);
          @(negedge vif.clk);
        end
        vif.key_ready_i = 1;
        do @(posedge vif.clk); while (!vif.key_valid_o);
        @(negedge vif.clk);
      end
    end
  endtask
  // KG-P08 END

  // KG-P04 / KG-P05 / KG-P06 BEGIN: Stall three exact source slots.
  task stall_public_fork(string suite, int level);
    int words = keygen_key_words(level, 0);
    vif.key_ready_i = 0;
    vif.kg_block_hash = suite != "KG-P04";
    for (int word = 0; word < words; word++) begin
      bit selected_word = word inside {0, words / 2, words - 1};
      bit hash_first = suite == "KG-P04" ||
                       (suite == "KG-P06" && (word == 0 || (word == words-1 && level != 1)));
      bit host_seen = 0, hash_seen = 0, retired = 0;
      // Keep subsequent early words waiting until the matching fork word.
      vif.kg_block_hash = selected_word && suite != "KG-P04";
      while (!vif.kg_fork_valid) @(negedge vif.clk);
      if (selected_word && suite == "KG-P06") repeat (2) @(negedge vif.clk);
      do begin
        vif.key_ready_i = !host_seen && (!selected_word || !hash_first || hash_seen);
        vif.kg_block_hash = selected_word && !hash_first && !host_seen;
        @(posedge vif.clk);
        if (vif.key_valid_o && vif.key_ready_i) host_seen = 1;
        if (vif.kg_fork_hash_take) hash_seen = 1;
        retired = vif.kg_fork_retire;
        @(negedge vif.clk);
      end while (!retired);
      vif.key_ready_i = 0;
    end
    vif.key_ready_i = 1;
    vif.kg_block_hash = 0;
  endtask
  // KG-P04 / KG-P05 / KG-P06 END

  // KG-C07 BEGIN: Pulse a legal but unplanned request, then hold the real successor.
  task offer_busy_commands(dilithium_transaction successor);
    drive_command(successor);
    vif.start_id_i = ~16'(successor.id);
    vif.start_seed_i = ~successor.seed;
    vif.start_valid_i = 1;
    @(negedge vif.clk);
    vif.start_valid_i = 0;
    @(negedge vif.clk);
    drive_command(successor);
    vif.start_valid_i = 1;
  endtask
  // KG-C07 END

  task run_phase(uvm_phase phase);
    bit hold_busy_next;
    defaults();
    reset_dut();
    running = 1;
    fork
      forever begin
        @(negedge vif.clk);
        tick++;
        if (!targeted_key_stalls)
          vif.key_ready_i = !vif.rst && (profile == 0 || tick % 13 > profile * 3);
        vif.signature_ready_i = !vif.rst && (profile == 0 || tick % 17 > profile * 4);
      end
    join_none
    forever begin
      seq_item_port.get_next_item(req);
      profile = req.profile;
      targeted_key_stalls = req.plan_test == "KG-P08" || keygen_fork_test(req.plan_test);
      hold_busy_next = req.plan_test == "KG-C07" && !req.id[0];
      // KG-C11 BEGIN: Hold a stale request through reset; replace it before release.
      if (req.plan_test == "KG-C11") begin
        @(negedge vif.clk);
        vif.rst = 1;
        vif.start_op_i = 0;
        vif.start_param_i = 2'(req.p);
        vif.start_id_i = ~16'(req.id);
        vif.start_seed_i = ~req.seed;
        vif.start_valid_i = 1;
        repeat (4) @(negedge vif.clk);
      end
      // KG-C11 END
      // KG-C01 / KG-C05 BEGIN (shared): Send the planned seed and level until the DUT accepts them.
      while (!vif.rst && !vif.start_ready_o) @(negedge vif.clk);
      drive_command(req);
      vif.start_valid_i = 1;
      // KG-C11: The fresh request is already on the pins at reset release.
      if (req.plan_test == "KG-C11") vif.rst = 0;
      // KG-P10: Establish ready before any key data can become valid.
      if (req.plan_test == "KG-P10") vif.key_ready_i = 1;
      do @(posedge vif.clk); while (!vif.start_ready_o);
      @(negedge vif.clk);
      vif.start_valid_i = 0;
      // KG-C01 / KG-C05 END
      // Deliberately change the unaccepted command pins; accepted metadata owns work.
      vif.start_op_i = 3;
      vif.start_param_i = 3;
      vif.start_id_i = ~16'(req.id);
      vif.start_seed_i = '1;
      vif.start_rnd_i = '1;
      vif.start_message_len_i = 65535;
      vif.start_context_len_i = 511;
      vif.start_signature_len_i = 65535;
      // KG-C08 BEGIN: Invert every command field after the accepting edge.
      if (req.plan_test == "KG-C08") begin
        vif.start_op_i = ~2'(req.op);
        vif.start_param_i = ~2'(req.p);
        vif.start_seed_i = ~req.seed;
        vif.start_rnd_i = ~req.rnd;
        vif.start_message_len_i = ~16'(req.mlen);
        vif.start_context_len_i = ~9'(req.ctx);
        vif.start_signature_len_i = ~16'(req.siglen);
        vif.start_internal_message_i = 1;
      end
      // KG-C08 END
      fork
        begin
          if (req.op inside {1, 2}) begin
            send_frame(req.first, req.op == 2);
            if (req.op == 2) send_frame(req.second, 1);
            send_frame(req.body, req.op == 2);
          end else if (req.plan_test == "KG-C10") begin
            drive_unused_inputs();
          end else if (keygen_fork_test(req.plan_test)) begin
            stall_public_fork(req.plan_test, req.p);
          end else if (targeted_key_stalls) begin
            stall_key_words(req.p);
          end else if (hold_busy_next) begin
            offer_busy_commands(cfg.cases[req.serial + 1]);
          end
        end
        begin
          if (req.abort_cycles) begin
            repeat (req.abort_cycles) @(negedge vif.clk);
            reset_dut();
          end else begin
            while (!vif.done_valid_o) @(negedge vif.clk);
            repeat (3 + profile * 4) @(negedge vif.clk);
            // KG-P09 BEGIN: Change the offered command while completion is held.
            if (req.plan_test == "KG-P09") begin
              vif.start_seed_i = ~vif.start_seed_i;
              vif.start_id_i = ~vif.start_id_i;
            end
            if (!hold_busy_next) begin
              vif.start_valid_i = 1;
              repeat (3) @(negedge vif.clk);
              vif.start_valid_i = 0;
            end
            // KG-P09 END
            vif.done_ready_i  = 1;
            @(posedge vif.clk);
            @(negedge vif.clk);
            vif.done_ready_i = 0;
          end
        end
      join
      if (!hold_busy_next) begin
        while (!vif.start_ready_o) @(negedge vif.clk);
        repeat (3) @(negedge vif.clk);
      end
      seq_item_port.item_done();
    end
  endtask
endclass
