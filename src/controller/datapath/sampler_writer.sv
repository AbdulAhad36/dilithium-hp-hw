// Figure1/2 sampler write port:B writes tagged words while NTT reads A.
// Two Keccak contexts reuse their slots independently. Sixteen-word RAM
// bursts let their compact/full words interleave on the same B bank.
`default_nettype none
module sampler_writer #(parameter bit SHORT_MASK_BURSTS = 0) (
    input wire logic clk,
    rst,
    job_valid_i,
    output logic job_ready_o,
    input wire logic job_core_i,
    job_batch_last_i,
    input tri0 [3:0] yield_banks_i,
    input wire logic [1:0] job_mode_i,
    job_bank_i,
    input wire logic [9:0] job_base_i,
    input wire logic [15:0] job_id_i,
    input wire logic packet_valid_i,
    output logic packet_ready_o,
    input wire logic packet_core_i,
    packet_last_i,
    input wire logic [15:0] packet_id_i,
    input wire logic [7:0] packet_index_i,
    input wire logic [91:0] packet_data_i,
    input wire logic [4:0] packet_count_i,
    input wire logic status_valid_i,
    status_core_i,
    input wire logic [15:0] status_id_i,
    input wire logic [2:0] status_code_i,
    output logic status_ready_o,
    output logic done_valid_o,
    input wire logic done_ready_i,
    output logic done_core_o,
    output logic [15:0] done_id_o,
    output logic [2:0] done_code_o,
    // Decoded polynomials use context zero and report a successful write.
    input tri0 manual_status_valid_i,
    input tri0 [15:0] manual_status_id_i,
    output logic manual_done_valid_o,
    input tri0 manual_done_ready_i,
    output logic fault_o,
    output logic [1:0] active_o,
    output logic idle_o,
    output logic [1:0] memory_command_valid_o,
    input wire logic [1:0] memory_command_ready_i,
    output logic [1:0][3:0] memory_command_mask_o,
    memory_command_write_o,
    output logic [1:0][3:0][9:0] memory_command_base_o,
    output logic [1:0][3:0][10:0] memory_command_words_o,
    output logic [1:0][3:0][1:0] memory_command_mode_o,
    output logic [1:0][3:0] memory_write_valid_o,
    input wire logic [1:0][3:0] memory_write_ready_i,
    output logic [1:0][3:0][91:0] memory_write_data_o,
    output logic [1:0][3:0][9:0] memory_write_address_o,
    input wire logic [1:0][3:0] memory_done_valid_i,
    memory_done_error_i,
    output logic [1:0][3:0] memory_done_ready_o
);
  logic [1:0] active_r, secret_r, regroup_start;
  logic [1:0] mask_r;
  logic [3:0] short_burst_r;
  logic [1:0] bank_r[2];
  logic [3:0] bank_select_r[2];
  logic [9:0] base_r[2];
  logic [15:0] id_r[2];
  logic [6:0] words_r[2];
  logic [8:0] coefficients_r[2];
  logic closed_r;
  logic [3:0] burst_command_r, burst_candidates;
  logic [3:0] started_r, held_normal_r;
  logic
      regroup_valid, regroup_ready, regroup_core, regroup_last, regroup_fault, regroup_input_ready;
  logic [ 3:0] regroup_word;
  logic [91:0] regroup_data;
  logic normal_offer, regroup_offer, normal_ready;
  logic job_fault_r, packet_fault_r, completion_fault_r, memory_fault_r;
  logic status_active, status_bad, manual_status_active, manual_status_bad;
  logic [1:0] words_complete, count_bad, context_written;
  // One shared normal-word handoff,not a per-bank/key/polynomial buffer.
  // Register occupancy drives admission;RAM collision/ready cannot feed back
  // through the live decoder packet or its address formatting.
  logic [1:0] normal_count_r;
  logic normal_push, normal_core;
  logic [1:0] normal_bank;
  logic [9:0] normal_address;
  logic [91:0] normal_data;
  (* ramstyle = "logic" *) logic [91:0] normal_data_r[2];
  logic [9:0] normal_address_r[2];
  logic [1:0] normal_bank_r[2];
  logic [3:0] normal_bank_select_r[2];
  logic normal_core_r[2];
  // The resolved packet is registered at its destination bank before the
  // shared memory router. A bank can drain and replace its packet together.
  logic [3:0] write_pending_r, write_core_r, normal_select, regroup_select;
  logic [3:0] write_room, normal_take, regroup_take;
  logic [1:0] pending_context;
  logic [91:0] write_data_r[4];
  logic [9:0] write_address_r[4];

  // Keep the next write in a fixed head. The bank router sees the same
  // oldest packet without going through a read-pointer mux.
  assign normal_core = normal_core_r[0];
  assign normal_bank = normal_bank_r[0];
  assign normal_address = normal_address_r[0];
  assign normal_data = normal_data_r[0];
  assign normal_push = packet_valid_i && packet_ready_o && !secret_r[packet_core_i];

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      normal_count_r <= 0;
    end else begin
      case ({
        normal_push, normal_ready
      })
        2'b10: normal_count_r <= normal_count_r + 1'b1;
        2'b01: normal_count_r <= normal_count_r - 1'b1;
        default: begin
        end
      endcase
    end
  end
  always @(posedge clk)
    if (normal_ready && normal_count_r == 2) begin
      normal_data_r[0] <= normal_data_r[1];
      normal_core_r[0] <= normal_core_r[1];
      normal_bank_r[0] <= normal_bank_r[1];
      normal_bank_select_r[0] <= normal_bank_select_r[1];
      normal_address_r[0] <= normal_address_r[1];
    end else if (normal_push && (normal_count_r == 0 || normal_ready)) begin
      normal_data_r[0] <= packet_data_i;
      normal_core_r[0] <= packet_core_i;
      normal_bank_r[0] <= bank_r[packet_core_i];
      normal_bank_select_r[0] <= bank_select_r[packet_core_i];
      normal_address_r[0] <= base_r[packet_core_i] + 10'(coefficients_r[packet_core_i][8:2]);
    end
  always_ff @(posedge clk)
    if (normal_push && normal_count_r == 1 && !normal_ready) begin
      normal_data_r[1] <= packet_data_i;
      normal_core_r[1] <= packet_core_i;
      normal_bank_r[1] <= bank_r[packet_core_i];
      normal_bank_select_r[1] <= bank_select_r[packet_core_i];
      normal_address_r[1] <= base_r[packet_core_i] + 10'(coefficients_r[packet_core_i][8:2]);
    end
  assign active_o = active_r;
  assign fault_o = job_fault_r || packet_fault_r || completion_fault_r || memory_fault_r;
  assign idle_o = !rst && active_r == 0 && !closed_r && started_r == 0 && burst_command_r == 0;
  assign job_ready_o = !rst && !fault_o && !active_r[job_core_i];
  assign regroup_start[0] = job_valid_i && job_ready_o && !job_core_i && job_mode_i == 1;
  assign regroup_start[1] = job_valid_i && job_ready_o && job_core_i && job_mode_i == 1;
  assign status_active = status_valid_i && active_r[status_core_i];
  assign status_bad = status_id_i != id_r[status_core_i] || status_code_i != 0;
  for (genvar core = 0; core < 2; core++) begin : completion
    assign words_complete[core] = words_r[core] == (secret_r[core] ? 7'd16 : 7'd64);
    assign count_bad[core] = coefficients_r[core] != 9'd256;
    assign context_written[core] = words_complete[core] && !count_bad[core] &&
                                   !pending_context[core];
  end
  assign done_valid_o = !rst && !fault_o && status_active && !status_bad &&
                        context_written[status_core_i];
  assign manual_status_active = manual_status_valid_i && active_r[0];
  assign manual_status_bad = manual_status_id_i != id_r[0];
  assign manual_done_valid_o = !rst && !fault_o && manual_status_active && !manual_status_bad &&
                               context_written[0];
  assign done_core_o = status_core_i;
  assign done_id_o = status_id_i;
  assign done_code_o = status_code_i;
  assign status_ready_o = done_valid_o && done_ready_i;
  assign normal_offer = !rst && !fault_o && normal_count_r != 0 &&
                        active_r[normal_core] && !secret_r[normal_core];
  assign regroup_offer = !rst && !fault_o && regroup_valid && active_r[regroup_core];
  assign normal_ready = |normal_take;
  assign regroup_ready = |regroup_take;
  assign packet_ready_o = !rst && !fault_o && active_r[packet_core_i] &&
      (secret_r[packet_core_i] ? regroup_input_ready :
       normal_count_r < 2);

  always_comb begin
    pending_context = 0;
    for (int b = 0; b < 4; b++)
      if (write_pending_r[b]) pending_context[write_core_r[b]] = 1;
  end

  genvar b;
  generate
  for (b = 0; b < 4; b++) begin : bank_write
    wire normal_here = normal_offer && normal_bank_select_r[0][b] && started_r[b];
    wire regroup_here = regroup_offer && bank_select_r[regroup_core][b] && started_r[b];

    // Once a stalled normal packet wins this bank, preserve its position.
    assign normal_select[b] = normal_here && (!regroup_here || held_normal_r[b]);
    assign regroup_select[b] = regroup_here && !(normal_here && held_normal_r[b]);
    assign write_room[b] = !write_pending_r[b] || memory_write_ready_i[1][b];
    assign normal_take[b] = normal_select[b] && write_room[b];
    assign regroup_take[b] = regroup_select[b] && write_room[b];

    always_ff @(posedge clk or posedge rst) begin
      if (rst) write_pending_r[b] <= 0;
      else if (write_room[b]) write_pending_r[b] <= normal_select[b] || regroup_select[b];
    end
    always_ff @(posedge clk) begin
      if (normal_take[b]) begin
        write_core_r[b] <= normal_core;
        write_data_r[b] <= normal_data;
        write_address_r[b] <= normal_address;
      end else if (regroup_take[b]) begin
        write_core_r[b] <= regroup_core;
        write_data_r[b] <= regroup_data;
        write_address_r[b] <= base_r[regroup_core] + 10'(words_r[regroup_core]);
      end
    end
  end
  endgenerate

  always_comb begin
    memory_command_valid_o = 0;
    memory_command_mask_o = 0;
    memory_command_write_o = 0;
    memory_command_base_o = 0;
    memory_command_words_o = 0;
    memory_command_mode_o = 0;
    memory_write_valid_o = 0;
    memory_write_data_o = 0;
    memory_write_address_o = 0;
    memory_done_ready_o = 0;
    // Reserve bounded bursts only when their first payload is queued.
    // Independent jobs can reuse a context without extending a live command.
    for (int b = 0; b < 4; b++)
      burst_candidates[b] = !started_r[b] &&
          !yield_banks_i[b] &&
          ((normal_offer && normal_bank_select_r[0][b]) ||
           (regroup_offer && bank_select_r[regroup_core][b]));
    memory_command_mask_o[1] = burst_command_r;
    memory_command_write_o[1] = memory_command_mask_o[1];
    memory_command_valid_o[1] = !rst && !fault_o && |memory_command_mask_o[1];
    for (int b = 0; b < 4; b++) begin
      memory_command_words_o[1][b] = short_burst_r[b] ? 11'd4 : 11'd16;
      memory_command_mode_o[1][b] = 2;  // producer-addressed write stream
      memory_done_ready_o[1][b] = !rst && !fault_o && started_r[b];
      memory_write_valid_o[1][b] = !rst && !fault_o && write_pending_r[b];
      memory_write_data_o[1][b] = write_data_r[b];
      memory_write_address_o[1][b] = write_address_r[b];
    end
  end

  // Hold the complete command stable through the router's input register.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) burst_command_r <= 0;
    else if (memory_command_valid_o[1] && memory_command_ready_i[1])
      burst_command_r <= 0;
    else if (burst_command_r == 0) begin
      burst_command_r <= burst_candidates;
      for (int b = 0; b < 4; b++)
        if (burst_candidates[b])
          short_burst_r[b] <= SHORT_MASK_BURSTS && normal_offer &&
              normal_bank_select_r[0][b] && mask_r[normal_core];
    end
  end

  secret_regroup regroup (
      .clk(clk),
      .rst(rst),
      .job_start_i(regroup_start),
      .input_valid_i(packet_valid_i && active_r[packet_core_i] && secret_r[packet_core_i] && !fault_o),  .input_ready_o(regroup_input_ready),
      .input_core_i(packet_core_i),
      .input_last_i(packet_last_i),
      .input_index_i(packet_index_i),
      .input_data_i(packet_data_i[63:0]),
      .output_valid_o(regroup_valid),  .output_ready_i(regroup_ready),
      .output_core_o(regroup_core),
      .output_last_o(regroup_last),
      .output_word_o(regroup_word),
      .output_data_o(regroup_data),
      .fault_o(regroup_fault)
  );

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      active_r <= 0;
      mask_r <= 0;
      secret_r <= 0;
      job_fault_r <= 0;  packet_fault_r <= 0;
      completion_fault_r <= 0;  memory_fault_r <= 0;
      closed_r <= 0;
      started_r <= 0;
      held_normal_r <= 0;
      for (int c = 0; c < 2; c++) begin
        bank_r[c] <= 0;
        bank_select_r[c] <= 0;
        base_r[c] <= 0;
        id_r[c] <= 0;
        words_r[c] <= 0;
        coefficients_r[c] <= 0;
      end
    end else begin
      if (regroup_fault) packet_fault_r <= 1;
      for (int b = 0; b < 4; b++)
        if (normal_select[b]) held_normal_r[b] <= !normal_take[b];
      if (job_valid_i && job_ready_o) begin
        active_r[job_core_i] <= 1;
        secret_r[job_core_i] <= job_mode_i == 1;
        mask_r[job_core_i] <= job_mode_i == 2;
        bank_r[job_core_i] <= job_bank_i;
        bank_select_r[job_core_i] <= 4'b0001 << job_bank_i;
        base_r[job_core_i] <= job_base_i;
        id_r[job_core_i] <= job_id_i;
        words_r[job_core_i] <= 0;
        coefficients_r[job_core_i] <= 0;
        if (job_batch_last_i) closed_r <= 1;
        if (job_base_i[5:0] != 0) job_fault_r <= 1;
        if(active_r[!job_core_i] && bank_r[!job_core_i]==job_bank_i && base_r[!job_core_i]==job_base_i)
          job_fault_r <= 1;
      end
      if (packet_valid_i && packet_ready_o) begin
        if(packet_id_i!=id_r[packet_core_i] || packet_index_i!=coefficients_r[packet_core_i][7:0] ||
          packet_count_i!=(secret_r[packet_core_i]?16:4) || packet_last_i!=(coefficients_r[packet_core_i]+9'(packet_count_i)==256))
          packet_fault_r <= 1;
        coefficients_r[packet_core_i] <= coefficients_r[packet_core_i] + 9'(packet_count_i);
      end
      if (normal_ready) words_r[normal_core] <= words_r[normal_core] + 1'b1;
      if (regroup_ready) begin
        words_r[regroup_core] <= words_r[regroup_core] + 1'b1;
        if (regroup_word != words_r[regroup_core] || regroup_last != (words_r[regroup_core] == 15))
          packet_fault_r <= 1;
      end
      if (memory_command_valid_o[1] && memory_command_ready_i[1]) begin
        started_r <= started_r | memory_command_mask_o[1];
      end
      for (int b = 0; b < 4; b++)
      if (memory_done_valid_i[1][b] && memory_done_ready_o[1][b]) begin
        started_r[b] <= 0;
        if (memory_done_error_i[1][b]) memory_fault_r <= 1;
      end
      if ((status_active && (status_bad || (words_complete[status_core_i] && count_bad[status_core_i]))) ||
          (manual_status_active && (manual_status_bad || (words_complete[0] && count_bad[0]))))
        completion_fault_r <= 1;
      if (status_ready_o) active_r[status_core_i] <= 0;
      if (manual_done_valid_o && manual_done_ready_i) active_r[0] <= 0;
      if (closed_r && active_r == 0 && started_r == 0 &&
          write_pending_r == 0 && normal_count_r == 0 && !regroup_valid) begin
        closed_r <= 0;
        started_r <= 0;
      end
    end
  end
  // synthesis translate_off
  always @(posedge clk)
    if (!rst) begin
      if (status_valid_i && manual_status_valid_i)
        $fatal(1, "Sampler and decoder offered status to the writer together");
      if (normal_count_r > 2) $fatal(1, "Normal writer queue overflow");
      if(normal_ready && (normal_bank!=bank_r[normal_core] ||
      normal_address!=base_r[normal_core]+10'(words_r[normal_core])))
        $fatal(1, "Normal writer queue changed the committed context/address");
      if (idle_o && (normal_count_r != 0 || write_pending_r != 0))
        $fatal(1, "Idle writer retained queued data");
    end
  // synthesis translate_on
endmodule
`default_nettype wire

// Figure5 regrouping for16 signed4-bit samples/packet. Four earlier packets
// of the SAME context are retained;interleaved contexts never share a delay.
// Word0=[0..7,64..71],word8=[128..135,192..199]. Each word uses64/92 bits.
`default_nettype none
module secret_regroup (
    input wire logic clk,
    rst,
    input wire logic [1:0] job_start_i,
    input wire logic input_valid_i,
    output logic input_ready_o,
    input wire logic input_core_i,
    input_last_i,
    input wire logic [7:0] input_index_i,
    input wire logic [63:0] input_data_i,
    output logic output_valid_o,
    input wire logic output_ready_i,
    output logic output_core_o,
    output_last_o,
    output logic [3:0] output_word_o,
    output logic [91:0] output_data_o,
    output logic fault_o
);
  (* ram_style = "distributed", ramstyle = "MLAB" *) logic [63:0] delay_r [0:7];
  wire [2:0] delay_address = {input_core_i, input_index_i[5:4]};
  wire [63:0] delay_word = delay_r[delay_address];
  logic [4:0] packets_r[2];
  logic [1:0] pending_r;
  logic pending_core_r;
  logic [3:0] base_r;
  logic [63:0] first_r, second_r;
  logic pop, push, high_quarter, bad;

  assign high_quarter = input_index_i[6];
  assign output_valid_o = !rst && pending_r != 0 && !fault_o;
  assign pop = output_valid_o && output_ready_i;
  assign input_ready_o=!rst && !fault_o && (!high_quarter || pending_r==0 || (pending_r==1 && pop));
  assign push = input_valid_i && input_ready_o;
  assign output_core_o = pending_core_r;
  assign output_word_o = base_r + 4'(pending_r == 1);
  assign output_data_o = {28'd0, (pending_r == 2 ? first_r : second_r)};
  assign output_last_o = output_word_o == 15;

  always_comb begin
    bad=input_index_i[3:0]!=0 || {1'b0,input_index_i[7:4]}!=packets_r[input_core_i] ||
      input_last_i!=(input_index_i==240);
    for (int lane = 0; lane < 16; lane++)
    bad |= input_data_i[4*lane+:4] > 4 && input_data_i[4*lane+:4] < 12;
  end
  // A bad packet still raises a fault on this edge and cannot be paired.
  // After reset, the valid low packets overwrite these private slots before
  // any high packet can read them. Keep validation off the RAM write enable.
  always_ff @(posedge clk)
    if (push && !high_quarter)
      delay_r[delay_address] <= input_data_i;

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      packets_r[0] <= 0;
      packets_r[1] <= 0;
      pending_r <= 0;
      pending_core_r <= 0;
      base_r <= 0;
      fault_o <= 0;
    end else begin
      if (pop) pending_r <= pending_r - 1'b1;
      for (int c = 0; c < 2; c++)
      if (job_start_i[c]) begin
        packets_r[c] <= 0;
        if (pending_r != 0 && pending_core_r == c) fault_o <= 1;
      end
      if (push) begin
        if (bad) fault_o <= 1;
        else begin
          packets_r[input_core_i] <= packets_r[input_core_i] + 1'b1;
          if (high_quarter) begin
            first_r <= {input_data_i[31:0], delay_word[31:0]};
            second_r <= {input_data_i[63:32], delay_word[63:32]};
            base_r <= {input_index_i[7], input_index_i[5:4], 1'b0};
            pending_core_r <= input_core_i;
            pending_r <= 2;
          end
        end
      end
    end
  end
endmodule
`default_nettype wire
