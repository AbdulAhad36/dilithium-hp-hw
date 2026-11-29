class dilithium_sequence extends uvm_sequence #(dilithium_transaction);
  `uvm_object_utils(dilithium_sequence)
  `uvm_declare_p_sequencer(dilithium_sequencer)
  dilithium_config cfg;
  int first_case, end_case;
  function new(string name = "dilithium_sequence");
    super.new(name);
  endfunction
  // KG-C01 / KG-C02 / KG-C05 BEGIN (shared sequence)
  // Send one transaction per case in the selected verification-plan test.
  task body();
    if (cfg == null) cfg = p_sequencer.cfg;
    if (cfg == null) `uvm_fatal("CFG", "Missing sequence configuration")
    for (int i = first_case; i < end_case; i++) begin
      start_item(cfg.cases[i]);
      finish_item(cfg.cases[i]);
    end
  endtask
  // KG-C01 / KG-C02 / KG-C05 END
endclass
