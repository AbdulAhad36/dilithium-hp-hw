// Direct Figure1/2 memory boundary:two independently scheduled bank ports.
// Exactly one four-bank payload array. Phase controllers own fixed addresses.
`default_nettype none
module memory #(
    parameter bit COHERENT_ADMISSION = 0,
    parameter bit LOCAL_DESCRIPTOR   = 0,
    parameter bit EARLY_REPORT = 0
) (
    input wire logic clk,
    rst,
    input wire logic [1:0] command_valid_i,
    output logic [1:0] command_ready_o,
    output logic [1:0][3:0] busy_o,
    input wire logic [1:0][3:0] command_mask_i,
    command_write_i,
    input wire logic [1:0][3:0][9:0] command_base_i,
    input wire logic [1:0][3:0][10:0] command_words_i,
    input wire logic [1:0][3:0][1:0] command_mode_i,
    input wire logic [1:0][3:0] write_valid_i,
    output logic [1:0][3:0] write_ready_o,
    input wire logic [1:0][3:0][91:0] write_data_i,
    input wire logic [1:0][3:0][9:0] write_address_i,
    output logic [1:0][3:0] read_valid_o,
    input wire logic [1:0][3:0] read_ready_i,
    output logic [1:0][3:0][91:0] read_data_o,
    output logic [1:0][3:0][9:0] read_address_o,
    output logic [1:0][3:0] read_last_o,
    output logic [1:0][3:0] done_valid_o,
    input wire logic [1:0][3:0] done_ready_i,
    output logic [1:0][3:0] done_error_o,
    output logic [3:0] collision_o
);
  logic [1:0][3:0] request_valid, request_write, request_ready;
  logic [1:0][3:0] response_valid, response_write, response_ready;
  logic [1:0][3:0][9:0] request_address, response_address;
  logic [1:0][3:0][91:0] request_data, response_data;
  genvar p;
  generate
    for (p = 0; p < 2; p = p + 1) begin : port_fsm

      memory_port #(.COHERENT_ADMISSION(COHERENT_ADMISSION), .LOCAL_DESCRIPTOR (LOCAL_DESCRIPTOR), .EARLY_REPORT(EARLY_REPORT)) scheduler (
          .clk(clk),
          .rst(rst),
          .command_valid_i(command_valid_i[p]),  .command_ready_o(command_ready_o[p]),
          .busy_o(busy_o[p]),
          .command_mask_i(command_mask_i[p]),
          .command_write_i(command_write_i[p]),
          .command_base_i(command_base_i[p]),
          .command_words_i(command_words_i[p]),
          .command_mode_i(command_mode_i[p]),
          .write_valid_i(write_valid_i[p]),  .write_ready_o(write_ready_o[p]),
          .write_data_i(write_data_i[p]),
          .write_address_i(write_address_i[p]),
          .read_valid_o(read_valid_o[p]),  .read_ready_i(read_ready_i[p]),
          .read_data_o(read_data_o[p]),
          .read_address_o(read_address_o[p]),
          .read_last_o(read_last_o[p]),
          .done_valid_o(done_valid_o[p]),  .done_ready_i(done_ready_i[p]),
          .done_error_o(done_error_o[p]),
          .request_valid_o(request_valid[p]),
          .request_write_o(request_write[p]),
          .request_address_o(request_address[p]),
          .request_data_o(request_data[p]),
          .request_ready_i(request_ready[p]),
          .response_valid_i(response_valid[p]),
          .response_write_i(response_write[p]),
          .response_address_i(response_address[p]),
          .response_data_i(response_data[p]),
          .response_ready_o(response_ready[p])
      );

    end
  endgenerate

  memory_banks banks (
      .clk(clk),
      .rst(rst),
      .request_valid_i(request_valid),
      .request_write_i(request_write),
      .request_address_i(request_address),
      .request_data_i(request_data),
      .request_ready_o(request_ready),
      .response_valid_o(response_valid),
      .response_write_o(response_write),
      .response_address_o(response_address),
      .response_data_o(response_data),
      .response_ready_i(response_ready),
      .collision_o(collision_o)
  );

endmodule
`default_nettype wire

// Sole coefficient storage for the compact controller. The three clients are
// NTT,sampling and shared Process/host scheduling. No second payload array.
`default_nettype none
module bank_fabric #(
    parameter bit TIMING_PIPELINE = 0,
    parameter bit REGISTER_RETIREMENT = 0
) (
    input wire logic clk,
    rst,
    input wire logic [2:0][1:0] client_command_valid_i,
    output logic [2:0][1:0] client_command_ready_o,
    input wire logic [2:0][1:0][3:0] client_command_mask_i,
    client_command_write_i,
    input wire logic [2:0][1:0][3:0][9:0] client_command_base_i,
    input wire logic [2:0][1:0][3:0][10:0] client_command_words_i,
    input wire logic [2:0][1:0][3:0][1:0] client_command_mode_i,
    input wire logic [2:0][1:0][3:0] client_write_valid_i,
    output logic [2:0][1:0][3:0] client_write_ready_o,
    input wire logic [2:0][1:0][3:0][91:0] client_write_data_i,
    input wire logic [2:0][1:0][3:0][9:0] client_write_address_i,
    output logic [2:0][1:0][3:0] client_read_valid_o,
    input wire logic [2:0][1:0][3:0] client_read_ready_i,
    output logic [2:0][1:0][3:0][91:0] client_read_data_o,
    output logic [2:0][1:0][3:0][9:0] client_read_address_o,
    output logic [2:0][1:0][3:0] client_read_last_o,
    client_done_valid_o,
    client_done_error_o,
    input wire logic [2:0][1:0][3:0] client_done_ready_i,
    output logic [3:0] collision_o,
    output logic idle_o
);
  logic [1:0] memory_command_valid_o, memory_command_ready_i;
  logic [1:0][3:0] memory_command_mask_o, memory_command_write_o;
  logic [1:0][3:0][9:0] memory_command_base_o, memory_read_address_i;
  logic [1:0][3:0][10:0] memory_command_words_o;
  logic [1:0][3:0][ 1:0] memory_command_mode_o;
  logic [1:0][3:0]
      memory_write_valid_o, memory_write_ready_i, memory_read_valid_i, memory_read_ready_o;
  logic [1:0][3:0][91:0] memory_write_data_o, memory_read_data_i;
  logic [1:0][3:0][9:0] memory_write_address_o;
  logic [1:0][3:0]
      memory_read_last_i, memory_done_valid_i, memory_done_error_i, memory_done_ready_o;
  logic [1:0][3:0] storage_busy;

  memory_router #(.COHERENT_PORTS(1), .REGISTER_COMMANDS(TIMING_PIPELINE), .ONEHOT_OWNERS(TIMING_PIPELINE), .REGISTER_RETIREMENT(REGISTER_RETIREMENT)) router (
      .*
  );

  memory #(.COHERENT_ADMISSION(1), .LOCAL_DESCRIPTOR (TIMING_PIPELINE), .EARLY_REPORT(TIMING_PIPELINE)) storage (
      .clk(clk),
      .rst(rst),
      .command_valid_i(memory_command_valid_o),  .command_ready_o(memory_command_ready_i),
      .busy_o(storage_busy),
      .command_mask_i(memory_command_mask_o),
      .command_write_i(memory_command_write_o),
      .command_base_i(memory_command_base_o),
      .command_words_i(memory_command_words_o),
      .command_mode_i(memory_command_mode_o),
      .write_valid_i(memory_write_valid_o),  .write_ready_o(memory_write_ready_i),
      .write_data_i(memory_write_data_o),
      .write_address_i(memory_write_address_o),
      .read_valid_o(memory_read_valid_i),  .read_ready_i(memory_read_ready_o),
      .read_data_o(memory_read_data_i),
      .read_address_o(memory_read_address_i),
      .read_last_o(memory_read_last_i),
      .done_valid_o(memory_done_valid_i),  .done_ready_i(memory_done_ready_o),
      .done_error_o(memory_done_error_i),
      .collision_o(collision_o)
  );

  // synthesis translate_off
  always @(posedge clk)
    if (!rst)
      for (int p = 0; p < 2; p++)
        for (int b = 0; b < 4; b++)
          if ((router.owner_r[p][b] == 3) !== !storage_busy[p][b])
            $fatal(1, "Physical scheduler IDLE and router ownership disagree");
  // synthesis translate_on
endmodule
`default_nettype wire

// One bank-port scheduler. A and B instantiate independent copies of this FSM.
// Each selected bank advances independently:irregular packing writes do not
// stall reads on another bank. No polynomial IDs,leases or copied contexts.
`default_nettype none
module memory_port #(
    parameter bit COHERENT_ADMISSION = 0,
    parameter bit LOCAL_DESCRIPTOR   = 0,
    parameter bit EARLY_REPORT = 0
) (
    input wire logic clk,
    rst,
    command_valid_i,
    output logic command_ready_o,
    output logic [3:0] busy_o,
    input wire logic [3:0] command_mask_i,
    command_write_i,
    input wire logic [3:0][9:0] command_base_i,
    input wire logic [3:0][10:0] command_words_i,
    // 0:sequential,1:even/odd transform words,2:Pre-NTT repeated
    // regrouped words,3:natural-order secret decode from compact storage.
    input wire logic [3:0][1:0] command_mode_i,
    input wire logic [3:0] write_valid_i,
    output logic [3:0] write_ready_o,
    input wire logic [3:0][91:0] write_data_i,
    // Write mode2 uses producer-tagged word addresses,allowing two sampled
    // polynomials to share one physical B-port burst without copied buffers.
    input wire logic [3:0][9:0] write_address_i,
    output logic [3:0] read_valid_o,
    input wire logic [3:0] read_ready_i,
    output logic [3:0][91:0] read_data_o,
    output logic [3:0][9:0] read_address_o,
    output logic [3:0] read_last_o,
    output logic [3:0] done_valid_o,
    input wire logic [3:0] done_ready_i,
    output logic [3:0] done_error_o,
    output logic [3:0] request_valid_o,
    request_write_o,
    output logic [3:0][9:0] request_address_o,
    output logic [3:0][91:0] request_data_o,
    input wire logic [3:0] request_ready_i,
    response_valid_i,
    response_write_i,
    input wire logic [3:0][9:0] response_address_i,
    input wire logic [3:0][91:0] response_data_i,
    output logic [3:0] response_ready_o
);
  typedef enum logic [1:0] {
    IDLE,
    RUN,
    REPORT,
    ADMIT
  } state_e;
  state_e state[4];
  logic [3:0] write_r, effective_mask;
  logic [3:0][1:0] mode_r;
  logic [3:0][9:0] base_r;
  logic [3:0][10:0] words_r, issued_r, retired_r;
  logic [3:0] issue_open_r;
  logic [3:0] admit_mask_r;
  logic mask_bad_r, admission_bad;
  function automatic logic [11:0] offset(input logic [10:0] index, input logic [1:0] mode);
    case (mode)
      1: return {index, 1'b0};
      2: return {9'd0, index[3:1]};
      3: return {8'd0, index[5], index[3:1]};
      default: return {1'b0, index};
    endcase
  endfunction
  function automatic logic span_bad(input logic [9:0] base, input logic [10:0] words,
                                    input logic [1:0] mode, input logic write_command);
    // Compare the exclusive end without a subtract/add carry chain. For
    // stride two, base+2*(words-1)+1 <= 1024 is equivalent (for the
    // independently checked nonzero/in-range words) to words+floor(base/2)
    // <= 512. Tagged mode-two writes use the producer's checked addresses.
    case (mode)
      1: return ({1'b0, words} + {3'b0, base[9:1]}) > 12'd512;
      2: return !write_command && base > 10'd1016;
      3: return base > 10'd1008;
      default: return ({2'b0, base} + {1'b0, words}) > 12'd1024;
    endcase
  endfunction
  function automatic logic bank_bad(input logic [9:0] base, input logic [10:0] words,
                                    input logic [1:0] mode, input logic write_command);
    return words==0 || words>1024 ||
      (mode==2 && !write_command && words!=32) ||
      (mode==3 && words!=64) || span_bad(base, words, mode, write_command);
  endfunction
  always_comb begin
    effective_mask  = command_mask_i == 0 ? 4'b0001 : command_mask_i;
    command_ready_o = !rst;
    for (int b = 0; b < 4; b++)
    if (effective_mask[b] && state[b] != IDLE && !(state[b] == REPORT && done_ready_i[b]))
      command_ready_o = 0;
    // The command descriptor was captured at the preceding edge. Validate
    // before issuing any RAM request,independent of arbitration/live inputs.
    admission_bad = mask_bad_r;
    for (int b = 0; b < 4; b++)
    if (admit_mask_r[b]) admission_bad |= bank_bad(base_r[b], words_r[b], mode_r[b], write_r[b]);
  end
  always_comb begin
    request_valid_o = 0;
    request_write_o = write_r;
    request_data_o = write_data_i;
    write_ready_o = 0;
    read_valid_o = 0;
    read_data_o = response_data_i;
    read_address_o = response_address_i;
    read_last_o = 0;
    response_ready_o = 0;
    for (int b = 0; b < 4; b++) begin
      busy_o[b] = state[b] != IDLE;
      done_valid_o[b] = !rst && state[b] == REPORT;
      request_address_o[b] = base_r[b] + 10'(offset(issued_r[b], mode_r[b]));
      if (write_r[b] && mode_r[b] == 2) request_address_o[b] = write_address_i[b];
      if (!rst && state[b] == RUN) begin
        request_valid_o[b] = issue_open_r[b] && (!write_r[b] || write_valid_i[b]);
        write_ready_o[b] = write_r[b] && issue_open_r[b] && request_ready_i[b];
        read_valid_o[b] = !write_r[b] && response_valid_i[b];
        read_last_o[b] = retired_r[b] + 11'd1 == words_r[b];
        response_ready_o[b] = write_r[b] || read_ready_i[b];
      end
    end
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      for (int b = 0; b < 4; b++) state[b] <= IDLE;
      write_r <= 0;
      mode_r <= 0;
      base_r <= 0;
      words_r <= 0;
      issued_r <= 0;
      retired_r <= 0;
      done_error_o <= 0;
      admit_mask_r <= 0;
      mask_bad_r <= 0;
      issue_open_r <= 0;
    end else begin
      if (command_valid_i && (COHERENT_ADMISSION || command_ready_o)) begin
        admit_mask_r <= effective_mask;
        mask_bad_r   <= command_mask_i == 0 || (command_write_i & ~command_mask_i) != 0;
      end
      for (int b = 0; b < 4; b++) begin
        // The paired router grants only IDLE/retiring REPORT lanes. Capture
        // base locally in those inactive states,including the acceptance edge;
        // keep it frozen throughout ADMIT/RUN. This removes the router's late
        // grant/mask cone from the40 base-register enables without a new cycle.
        // Ungranted base values are private invalid metadata,never RAM requests.
        // Standalone admission keeps the original handshake-qualified capture.
        if (COHERENT_ADMISSION && (state[b] == IDLE || state[b] == REPORT))
          base_r[b] <= command_base_i[b];
        // The paired router reserves and starts the selected lanes atomically.
        // Inactive metadata may track the staged descriptor locally; only the
        // state/error bits require its late grant. Never alter active bursts.
        if(COHERENT_ADMISSION && LOCAL_DESCRIPTOR && (state[b]==IDLE || state[b]==REPORT))begin
          write_r[b] <= command_write_i[b];
          mode_r[b] <= command_mode_i[b];
          words_r[b] <= command_words_i[b];
          issued_r[b] <= 0;
          retired_r[b] <= 0;
          issue_open_r[b] <= command_words_i[b] != 0;
        end
        // A retired read burst can turn directly into a write burst for the
        // SAME owner. There is no idle cycle in which another writer can steal
        // the lane before an in-place NTT's non-stallable result phase.
        if (command_valid_i && (COHERENT_ADMISSION || command_ready_o) && effective_mask[b]) begin
          if (!LOCAL_DESCRIPTOR || !COHERENT_ADMISSION) begin
            write_r[b] <= command_write_i[b];
            mode_r[b] <= command_mode_i[b];
            words_r[b] <= command_words_i[b];
            issued_r[b] <= 0;
            retired_r[b] <= 0;
            issue_open_r[b] <= command_words_i[b] != 0;
          end
          if (!COHERENT_ADMISSION) base_r[b] <= command_base_i[b];
          done_error_o[b] <= 0;
          state[b] <= ADMIT;
        end else
          case (state[b])
            ADMIT: begin
              done_error_o[b] <= admission_bad;
              state[b] <= admission_bad ? REPORT : RUN;
            end
            RUN: begin
              if (request_valid_o[b] && request_ready_i[b]) begin
                issued_r[b] <= issued_r[b] + 1'b1;
                // Advance the capacity predicate at the issue edge. Downstream
                // write-ready no longer traverses an eleven-bit comparison.
                issue_open_r[b] <= issued_r[b] + 11'd1 < words_r[b];
              end
              if (response_valid_i[b] && response_ready_o[b]) retired_r[b] <= retired_r[b] + 1'b1;
              // The last acknowledged response already proves that every
              // request retired. Keep REPORT/owner acknowledgement intact,
              // but avoid a further empty RUN clock before reporting it.
              if (retired_r[b] == words_r[b] ||
                  (EARLY_REPORT && response_valid_i[b] && response_ready_o[b] &&
                   retired_r[b] + 11'd1 == words_r[b])) state[b] <= REPORT;
            end
            REPORT:  if (done_ready_i[b]) state[b] <= IDLE;
            default: state[b] <= IDLE;
          endcase
      end
    end
  end
`ifndef SYNTHESIS
  always @(posedge clk)
    if (!rst)
      for (int b = 0; b < 4; b++)
        if (state[b] == RUN) begin
          if (issue_open_r[b] !== (issued_r[b] < words_r[b]))
            $fatal(1, "Bank-port cached issue capacity mismatch bank %0d", b);
          if (response_valid_i[b] && response_write_i[b] !== write_r[b])
            $fatal(1, "Bank-port response kind mismatch bank %0d", b);
          if (response_valid_i[b] && retired_r[b] >= words_r[b])
            $fatal(1, "Bank-port unexpected response bank %0d", b);
        end
`endif
  // synthesis translate_off
  always @(posedge clk)
    if (!rst && COHERENT_ADMISSION && command_valid_i && !command_ready_o)
      $fatal(1, "Coherent scheduler received a non-admissible command");
  // synthesis translate_on
endmodule
`default_nettype wire

// Three clients (NTT,sampling,Process/controller) share eight physical lanes.
// Sixteen ownership and eight deferred-completion bits;no polynomial tags.
// Commands reserve a selected set atomically per A/B port;other banks keep
// running independently. Owners retire on the real memory-done handshake.
`default_nettype none
module memory_router #(
    parameter bit COHERENT_PORTS = 0,
    parameter bit REGISTER_COMMANDS = 0,
    parameter bit ONEHOT_OWNERS = 0,
    parameter bit REGISTER_RETIREMENT = 0
) (
    input wire logic clk,
    rst,
    output logic idle_o,
    input wire logic [2:0][1:0] client_command_valid_i,
    output logic [2:0][1:0] client_command_ready_o,
    input wire logic [2:0][1:0][3:0] client_command_mask_i,
    client_command_write_i,
    input wire logic [2:0][1:0][3:0][9:0] client_command_base_i,
    input wire logic [2:0][1:0][3:0][10:0] client_command_words_i,
    input wire logic [2:0][1:0][3:0][1:0] client_command_mode_i,
    input wire logic [2:0][1:0][3:0] client_write_valid_i,
    output logic [2:0][1:0][3:0] client_write_ready_o,
    input wire logic [2:0][1:0][3:0][91:0] client_write_data_i,
    input wire logic [2:0][1:0][3:0][9:0] client_write_address_i,
    output logic [2:0][1:0][3:0] client_read_valid_o,
    input wire logic [2:0][1:0][3:0] client_read_ready_i,
    output logic [2:0][1:0][3:0][91:0] client_read_data_o,
    output logic [2:0][1:0][3:0][9:0] client_read_address_o,
    output logic [2:0][1:0][3:0] client_read_last_o,
    client_done_valid_o,
    client_done_error_o,
    input wire logic [2:0][1:0][3:0] client_done_ready_i,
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
    input wire logic [1:0][3:0] memory_read_valid_i,
    output logic [1:0][3:0] memory_read_ready_o,
    input wire logic [1:0][3:0][91:0] memory_read_data_i,
    input wire logic [1:0][3:0][9:0] memory_read_address_i,
    input wire logic [1:0][3:0] memory_read_last_i,
    memory_done_valid_i,
    memory_done_error_i,
    output logic [1:0][3:0] memory_done_ready_o
);
  logic [1:0][3:0][1:0] owner_r;
  (* preserve *) logic [1:0][3:0][2:0] owner_hot_r;
  logic [1:0][2:0] chosen_hot;
  logic [2:0][1:0] staged_valid_r, command_valid;
  logic [2:0][1:0][99:0] staged_payload_r;
  logic [2:0][1:0][3:0] staged_lane_mask_r, request_lane_mask;
  logic [2:0][1:0][3:0] command_mask, command_write;
  logic [2:0][1:0][3:0][ 9:0] command_base;
  logic [2:0][1:0][3:0][10:0] command_words;
  logic [2:0][1:0][3:0][ 1:0] command_mode;
  // Capture an offered descriptor before arbitration. READY still denotes
  // actual grant/reservation, so no client sees speculative acceptance.
  // Withdrawal (including fatal quarantine) cancels an unaccepted offer.
  always_comb begin
    command_valid = client_command_valid_i;
    command_mask  = client_command_mask_i;
    command_write = client_command_write_i;
    command_base  = client_command_base_i;
    command_words = client_command_words_i;
    command_mode  = client_command_mode_i;
    if (REGISTER_COMMANDS) begin
      command_valid=REGISTER_RETIREMENT?staged_valid_r:
        client_command_valid_i & staged_valid_r;
      for (int c = 0; c < 3; c++)
      for (int p = 0; p < 2; p++)
      {command_mask[c][p],command_write[c][p],command_base[c][p],
         command_words[c][p],command_mode[c][p]}=staged_payload_r[c][p];
    end
    for (int c = 0; c < 3; c++)
    for (int p = 0; p < 2; p++)
    request_lane_mask[c][p]=REGISTER_RETIREMENT?staged_lane_mask_r[c][p]:
        command_mask[c][p]==0?4'b0001:command_mask[c][p];
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) staged_valid_r <= 0;
    else if (REGISTER_COMMANDS)
      for (int c = 0; c < 3; c++)
      for (int p = 0; p < 2; p++) begin
        if (!client_command_valid_i[c][p] || client_command_ready_o[c][p])
          staged_valid_r[c][p] <= 0;
        else if (!staged_valid_r[c][p]) staged_valid_r[c][p] <= 1;
      end
  end
  always_ff @(posedge clk)
    if (!rst && REGISTER_COMMANDS)
      for (int c = 0; c < 3; c++)
        for (int p = 0; p < 2; p++)
          if (client_command_valid_i[c][p] && !staged_valid_r[c][p]) begin
            staged_payload_r[c][p] <= {
              client_command_mask_i[c][p],
              client_command_write_i[c][p],
              client_command_base_i[c][p],
              client_command_words_i[c][p],
              client_command_mode_i[c][p]
            };
            staged_lane_mask_r[c][p]<=client_command_mask_i[c][p]==0?4'b0001:client_command_mask_i[c][p];
          end
  // A client can consume its completion while a same-lane renewal waits for
  // arbitration. Retain the physical REPORT/owner until that renewal wins.
  logic [1:0][3:0] retire_pending_r;
  logic [1:0][3:0] legacy_retire_r, completion_ack_r;
  logic [1:0][1:0] turn_r, selected;
  logic [1:0][3:0] effective_mask;

  assign retire_pending_r=REGISTER_RETIREMENT?
    (completion_ack_r & memory_done_valid_i):legacy_retire_r;
  // Each lane records the client acknowledgement independently of grant
  // selection. The physical scheduler leaves REPORT for at least one
  // clock on release or renewal, which clears the old acknowledgement.
  always_ff @(posedge clk or posedge rst) begin
    if (rst) completion_ack_r <= 0;
    else if (REGISTER_RETIREMENT)
      for (int p = 0; p < 2; p++)
      for (int b = 0; b < 4; b++) begin
        if (!memory_done_valid_i[p][b]) completion_ack_r[p][b] <= 0;
        else
          for (int c = 0; c < 3; c++)
          if (owner_hot_r[p][b][c] && client_done_ready_i[c][p][b]) completion_ack_r[p][b] <= 1;
      end
  end
  assign idle_o = (&owner_r) && (!REGISTER_COMMANDS || staged_valid_r == 0);

  always_comb begin
    client_command_ready_o = 0;
    client_write_ready_o = 0;
    client_read_valid_o = 0;
    client_read_address_o = 0;
    client_read_last_o = 0;
    // Physical RAM data is common wiring. Ownership qualifies VALID, not
    // the payload value when no transfer is offered. Consumers may only
    // accept a read word while their read_valid is asserted.
    for (int c = 0; c < 3; c++)
    for (int p = 0; p < 2; p++)
    for (int b = 0; b < 4; b++) client_read_data_o[c][p][b] = memory_read_data_i[p][b];
    client_done_valid_o = 0;
    client_done_error_o = 0;
    memory_command_valid_o = 0;
    memory_command_mask_o = 0;
    memory_command_write_o = 0;
    memory_command_base_o = 0;
    memory_command_words_o = 0;
    memory_command_mode_o = 0;
    memory_write_valid_o = 0;
    memory_write_data_o = client_write_data_i[2];
    memory_write_address_o = 0;
    memory_read_ready_o = 0;
    memory_done_ready_o = 0;
    selected = '1;
    effective_mask = 0;
    chosen_hot = 0;
    for (int p = 0; p < 2; p++) begin
      logic [2:0] eligible, grant, grant_live;
      eligible = 0;
      grant = 0;
      for (int c = 0; c < 3; c++) begin
        logic available;
        logic [3:0] mask;
        mask = request_lane_mask[c][p];
        available = !rst;
        for (int b = 0; b < 4; b++)
        if (mask[b]) begin
          if (REGISTER_RETIREMENT) begin
            if ((|owner_hot_r[p][b]) && !(owner_hot_r[p][b][c] && retire_pending_r[p][b]))
              available = 0;
          end else if(owner_r[p][b]!=3 && !(owner_r[p][b]==c && memory_done_valid_i[p][b] &&
            (client_done_ready_i[c][p][b] || retire_pending_r[p][b])))
            available = 0;
        end
        eligible[c] = command_valid[c][p] && available;
      end
      case (turn_r[p])
        1:
        if (eligible[1]) grant[1] = 1;
        else if (eligible[2]) grant[2] = 1;
        else if (eligible[0]) grant[0] = 1;
        2:
        if (eligible[2]) grant[2] = 1;
        else if (eligible[0]) grant[0] = 1;
        else if (eligible[1]) grant[1] = 1;
        default:
        if (eligible[0]) grant[0] = 1;
        else if (eligible[1]) grant[1] = 1;
        else if (eligible[2]) grant[2] = 1;
      endcase
      selected[p]   = grant[0] ? 2'd0 : grant[1] ? 2'd1 : grant[2] ? 2'd2 : 2'd3;
      chosen_hot[p] = grant;
      for (int c = 0; c < 3; c++)
      grant_live[c] = grant[c] && (!REGISTER_RETIREMENT || client_command_valid_i[c][p]);
      memory_command_valid_o[p] = |grant_live;
      for (int c = 0; c < 3; c++) begin
        effective_mask[p] |= request_lane_mask[c][p] & {4{grant[c]}};
        memory_command_mask_o[p] |= command_mask[c][p] & {4{grant[c]}};
        memory_command_write_o[p] |= command_write[c][p] & {4{grant[c]}};
        memory_command_base_o[p] |= command_base[c][p] & {40{grant[c]}};
        memory_command_words_o[p] |= command_words[c][p] & {44{grant[c]}};
        memory_command_mode_o[p] |= command_mode[c][p] & {8{grant[c]}};
        client_command_ready_o[c][p]=grant_live[c] && (COHERENT_PORTS || memory_command_ready_i[p]);
      end
      for (int b = 0; b < 4; b++)
      if (!rst && !ONEHOT_OWNERS && owner_r[p][b] != 3) begin
        memory_write_valid_o[p][b] = client_write_valid_i[owner_r[p][b]][p][b];
        memory_write_data_o[p][b] = client_write_data_i[owner_r[p][b]][p][b];
        memory_write_address_o[p][b] = client_write_address_i[owner_r[p][b]][p][b];
        memory_read_ready_o[p][b] = client_read_ready_i[owner_r[p][b]][p][b];
        memory_done_ready_o[p][b]=client_done_ready_i[owner_r[p][b]][p][b] || retire_pending_r[p][b];
        // A pending same-lane renewal must win arbitration before retiring
        // the old burst. Otherwise a different free-bank command could win
        // this clock and leave an idle/unowned gap in the reserved lane.
        if(client_command_valid_i[owner_r[p][b]][p] &&
          (client_command_mask_i[owner_r[p][b]][p][b] ||
           (client_command_mask_i[owner_r[p][b]][p]==0 && b==0)) &&
          selected[p]!=owner_r[p][b])
          memory_done_ready_o[p][b] = 0;
        client_write_ready_o[owner_r[p][b]][p][b] = memory_write_ready_i[p][b];
        client_read_valid_o[owner_r[p][b]][p][b] = memory_read_valid_i[p][b];
        client_read_address_o[owner_r[p][b]][p][b] = memory_read_address_i[p][b];
        client_read_last_o[owner_r[p][b]][p][b] = memory_read_last_i[p][b];
        client_done_valid_o[owner_r[p][b]][p][b]=memory_done_valid_i[p][b] && !retire_pending_r[p][b];
        client_done_error_o[owner_r[p][b]][p][b] = memory_done_error_i[p][b];
      end
      if (ONEHOT_OWNERS)
        for (int b = 0; b < 4; b++)
        for (int c = 0; c < 3; c++)
        if (!rst && owner_hot_r[p][b][c]) begin
          memory_write_valid_o[p][b] = client_write_valid_i[c][p][b];
          memory_write_data_o[p][b] = client_write_data_i[c][p][b];
          memory_write_address_o[p][b] = client_write_address_i[c][p][b];
          memory_read_ready_o[p][b] = client_read_ready_i[c][p][b];
          if (REGISTER_RETIREMENT) begin
            // An offer present on the acknowledgement edge is staged
            // before retirement. Hold an in-place renewal until it wins.
            memory_done_ready_o[p][b]=retire_pending_r[p][b] &&
              (!(staged_valid_r[c][p] && request_lane_mask[c][p][b]) || grant_live[c]);
          end else begin
            memory_done_ready_o[p][b] = client_done_ready_i[c][p][b] || retire_pending_r[p][b];
            if(client_command_valid_i[c][p] &&
              (client_command_mask_i[c][p][b] || (client_command_mask_i[c][p]==0 && b==0)) &&
              !grant[c])
              memory_done_ready_o[p][b] = 0;
          end
          client_write_ready_o[c][p][b] = memory_write_ready_i[p][b];
          client_read_valid_o[c][p][b] = memory_read_valid_i[p][b];
          client_read_address_o[c][p][b] = memory_read_address_i[p][b];
          client_read_last_o[c][p][b] = memory_read_last_i[p][b];
          client_done_valid_o[c][p][b] = memory_done_valid_i[p][b] && !retire_pending_r[p][b];
          client_done_error_o[c][p][b] = memory_done_error_i[p][b];
        end
    end
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      owner_r <= '1;
      owner_hot_r <= 0;
      turn_r <= 0;
      legacy_retire_r <= 0;
    end else
      for (int p = 0; p < 2; p++) begin
        for (int b = 0; b < 4; b++) begin
          if(!REGISTER_RETIREMENT && owner_r[p][b]!=3 && memory_done_valid_i[p][b] &&
          client_done_ready_i[owner_r[p][b]][p][b] && !memory_done_ready_o[p][b])
            legacy_retire_r[p][b] <= 1;
          if (memory_done_valid_i[p][b] && memory_done_ready_o[p][b]) begin
            owner_r[p][b] <= 3;
            owner_hot_r[p][b] <= 0;
            legacy_retire_r[p][b] <= 0;
          end
          if(memory_command_valid_o[p] && (COHERENT_PORTS || memory_command_ready_i[p]) && effective_mask[p][b])begin
            owner_r[p][b] <= selected[p];
            owner_hot_r[p][b] <= chosen_hot[p];
            legacy_retire_r[p][b] <= 0;
          end
        end
        if (memory_command_valid_o[p] && (COHERENT_PORTS || memory_command_ready_i[p]))
          turn_r[p] <= selected[p] == 2 ? 2'd0 : selected[p] + 1'b1;
      end
  end
`ifndef SYNTHESIS
  initial
    if (REGISTER_RETIREMENT && !(REGISTER_COMMANDS && ONEHOT_OWNERS && COHERENT_PORTS))
      $fatal(1, "Registered retirement needs staged commands and a coherent one-hot router");
  always @(posedge clk)
    if (!rst && ONEHOT_OWNERS)
      for (int p = 0; p < 2; p++)
        for (int b = 0; b < 4; b++)
          if (owner_hot_r[p][b] !== (owner_r[p][b] == 3 ? 3'b000 : (3'b001 << owner_r[p][b])))
            $fatal(1, "Registered one-hot memory owner disagrees with binary owner");
  always @(posedge clk)
    if (!rst)
      for (int p = 0; p < 2; p++)
        for (int b = 0; b < 4; b++)
          if (retire_pending_r[p][b] && (owner_r[p][b] == 3 || !memory_done_valid_i[p][b]))
            $fatal(1, "Deferred bank retirement lost its physical REPORT/owner");
`endif
  // synthesis translate_off
  always @(posedge clk)
    if (!rst && COHERENT_PORTS)
      for (int p = 0; p < 2; p++)
        if (memory_command_valid_o[p] && !memory_command_ready_i[p])
          $fatal(1, "Paired router granted a non-admissible physical command");
  // synthesis translate_on
endmodule
`default_nettype wire
