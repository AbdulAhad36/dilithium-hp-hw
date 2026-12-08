// Stage2 subsystem helper; the full dilithium controller/memory follow later.
// Commands supply the complete SHAKE absorption message on the64-bit stream.
`default_nettype none
module keccak_sampler #(
    parameter bit RAW_SERVICE = 0,
    parameter bit BANK_IO = 0,
    parameter bit PIPELINE_INPUT = 0,
    parameter bit CANCEL_UNUSED_OUTPUT = 0
) (
    input wire logic clk,
    rst,
    input wire logic job_valid_i,
    output logic job_ready_o,
    job_core_o,
    input wire logic [15:0] job_id_i,
    message_len_i,
    input wire logic [1:0] job_mode_i,
    job_param_i,
    input wire logic [63:0] input_data_i,
    input wire logic input_valid_i,
    output logic input_ready_o,
    output logic [22:0] output_data_o,
    output logic output_core_o,
    output_last_o,
    output_valid_o,
    output logic [15:0] output_id_o,
    output logic [7:0] output_index_o,
    input wire logic output_ready_i,
    output logic status_valid_o,
    status_core_o,
    output logic [15:0] status_id_o,
    output logic [2:0] status_code_o,
    input wire logic status_ready_i,
    output logic [1:0] active_o,
    // Optional finite raw-SHAKE client sharing the same two physical hash cores.
    // RAW_SERVICE=0 ties this route off for preserved sampling-only wrappers.
    input wire logic raw_valid_i,
    output logic raw_ready_o,
    raw_core_o,
    input wire logic raw_mode_i,
    input wire logic [15:0] raw_id_i,
    raw_message_len_i,
    raw_output_len_i,
    input wire logic [63:0] raw_input_data_i,
    input wire logic raw_input_valid_i,
    output logic raw_input_ready_o,
    output logic raw_output_valid_o,
    raw_output_core_o,
    output logic [15:0] raw_output_id_o,
    output logic [127:0] raw_output_data_o,
    output logic [4:0] raw_output_bytes_o,
    input wire logic raw_output_ready_i,
    output logic raw_done_valid_o,
    raw_done_core_o,
    output logic [15:0] raw_done_id_o,
    input wire logic raw_done_ready_i,
    output logic [91:0] output_bank_data_o,
    output logic [4:0] output_bank_count_o
);
  logic request_valid, request_ready, request_core, sampler_job_ready;
  logic hash_mode;
  logic [1:0] owned_r, drain_r, stop_r, hash_busy, hash_done;
  logic [63:0] hash_data;
  logic [ 3:0] hash_bytes;
  logic hash_valid, hash_ready, hash_core;
  logic [63:0] bridge_data_r;
  logic bridge_valid_r, bridge_core_r, bridge_cancel, bridge_room;
  logic [1:0] bridge_count_r;
  logic bridge_read_r, bridge_write_r, bridge_push, bridge_pop;
  logic bridge_slot;
  logic [1:0] bridge_limit, hash_output_allow;
  logic [1:0] bridge_used_r, bridge_admit;
  logic bridge_head_core;
  logic [1:0] bridge_can_advance;
  (* ramstyle = "logic" *) logic [63:0] bridge_data_mem[2];
  logic bridge_core_mem[2];
  logic bridge_pending_for_status;
  logic sampler_input_valid, sampler_input_ready;
  logic [1:0] sampler_active, sampler_stop;
  logic sampler_status_valid, sampler_status_ready, sampler_status_core;
  logic [15:0] sampler_status_id;
  logic [ 2:0] sampler_status_code;
  logic discard, quiesced, command_fire, hash_fire;
  logic raw_select, raw_fire, ingress_raw_r, hash_input_ready;
  logic [1:0] raw_r;
  logic [15:0] raw_ids_r[2], raw_remaining_r[2];
  logic [1:0] raw_last_word_r;
  logic native_request_ready, source_ready, staged_valid, hash_ingress_core;
  logic [63:0] staged_data;
  logic ingress_room, ingress_push, ingress_pop;
  logic [1:0] ingress_count_r;
  logic ingress_read_r, ingress_write_r;
  logic [15:0] ingress_left_r;
  logic [1:0][63:0] ingress_data_r;
  logic sampler_launch_valid, sampler_launch_core;
  logic [15:0] sampler_launch_id;
  logic [1:0] sampler_launch_mode, sampler_launch_param;
  logic raw_room, raw_offer;
  logic [1:0] raw_output_pending;
  // Two slots break external command/formatter data and ready paths. Finite
  // byte credit prevents accepting surplus words or crossing job boundaries.
  // A descriptor cannot switch cores while an old input word is queued.
  assign request_ready = native_request_ready && (!PIPELINE_INPUT || ingress_count_r == 0);

  generate
    if (PIPELINE_INPUT) begin : registered_ingress
      logic has_input_r;
      assign source_ready = !rst && has_input_r && ingress_count_r < 2;
      assign staged_valid = !rst && ingress_count_r != 0;
      assign staged_data  = ingress_data_r[ingress_read_r];
      assign ingress_push = source_ready && (ingress_raw_r ? raw_input_valid_i : input_valid_i);
      assign ingress_pop  = staged_valid && hash_input_ready;

      always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
          ingress_count_r <= 0;
          ingress_read_r  <= 0;  ingress_write_r <= 0;
          ingress_left_r  <= 0;
          has_input_r <= 0;
        end else begin
          case ({
            ingress_push, ingress_pop
          })
            2'b10: ingress_count_r <= ingress_count_r + 2'd1;
            2'b01: ingress_count_r <= ingress_count_r - 2'd1;
            default: begin
            end
          endcase
          if (ingress_push) ingress_write_r <= ~ingress_write_r;
          if (ingress_pop) ingress_read_r <= ~ingress_read_r;
          if (request_valid && request_ready) begin
            ingress_left_r <= raw_select ? raw_message_len_i : message_len_i;
            has_input_r <= raw_select ? raw_message_len_i != 0 : message_len_i != 0;
          end else if (ingress_push) begin
            ingress_left_r <= (ingress_left_r <= 16'd8) ? 16'd0 : ingress_left_r - 16'd8;
            has_input_r <= ingress_left_r > 16'd8;
          end
        end
      end
      always_ff @(posedge clk)
        if (ingress_push)
          ingress_data_r[ingress_write_r] <= ingress_raw_r ? raw_input_data_i : input_data_i;
      // synthesis translate_off
      always @(posedge clk)
        if (!rst && has_input_r !== (ingress_left_r != 0))
          $fatal(1, "SHAKE ingress byte credit lost synchronization");
      // synthesis translate_on
    end else begin : direct_ingress
      assign source_ready = hash_input_ready;
      assign staged_valid = !rst && (ingress_raw_r ? raw_input_valid_i : input_valid_i);
      assign staged_data = ingress_raw_r ? raw_input_data_i : input_data_i;
      assign ingress_push = 0;
      assign ingress_pop = 0;
      assign ingress_count_r = 0;
      assign ingress_read_r = 0;
      assign ingress_write_r = 0;
      assign ingress_left_r = 0;
      assign ingress_data_r = 0;
    end
  endgenerate


  assign job_core_o = request_core;
  // Ownership outlives sampler activity and clears on its external status
  // handshake. An unowned context is already sampler-ready;do not feed the
  // sampler's combinational ready mux back into Keccak's command launch.
  assign raw_select = RAW_SERVICE && raw_valid_i && raw_output_len_i != 0;
  assign raw_core_o = request_core;
  assign raw_ready_o = RAW_SERVICE && !rst && raw_output_len_i!=0 &&
                       request_ready && !owned_r[request_core];
  assign raw_fire = raw_valid_i && raw_ready_o;
  assign job_ready_o = !rst && request_ready && !owned_r[request_core] && !raw_select;
  assign command_fire = job_valid_i && job_ready_o;
  // One common handshake atomically starts both contexts.
  assign request_valid = (raw_select || job_valid_i) && !rst && !owned_r[request_core];
  assign active_o = owned_r;
  // Sampling mode0 is A/SHAKE128;all other modes use SHAKE256. Keep the
  // decode outside the port expression for consistent Quartus enum handling.
  assign hash_mode = raw_select ? raw_mode_i : (job_mode_i != 2'd0);
  assign input_ready_o = source_ready && !ingress_raw_r && !rst;
  assign raw_input_ready_o = RAW_SERVICE && source_ready && ingress_raw_r && !rst;

  // Reserve both contexts at command acceptance. The sampler opens its
  // context one clock later while Keccak begins receiving the message.
  generate
    if (PIPELINE_INPUT) begin : registered_sampler_launch
      always_ff @(posedge clk or posedge rst) begin
        if (rst) sampler_launch_valid <= 0;
        else sampler_launch_valid <= command_fire;
      end
      always_ff @(posedge clk) begin
        if (command_fire) begin
          sampler_launch_core <= request_core;
          sampler_launch_id <= job_id_i;
          sampler_launch_mode <= job_mode_i;
          sampler_launch_param <= job_param_i;
        end
      end
    end else begin : direct_sampler_launch
      assign sampler_launch_valid = command_fire;
      assign sampler_launch_core = request_core;
      assign sampler_launch_id = job_id_i;
      assign sampler_launch_mode = job_mode_i;
      assign sampler_launch_param = job_param_i;
    end
  endgenerate

  keccak_dual_interleaved #(
      .OUTPUT_DWIDTH(64), .CANCEL_UNUSED_OUTPUT(CANCEL_UNUSED_OUTPUT)
  ) hash (
      .clk(clk),
      .rst(rst),
      .request_valid_i(request_valid && (!PIPELINE_INPUT || ingress_count_r == 0)),  .request_ready_o(native_request_ready),
      .request_core_o(request_core),
      .keccak_mode_i(hash_mode),
      .message_len_i(raw_select ? raw_message_len_i : message_len_i),
      .output_len_i(raw_select ? raw_output_len_i : 16'd0),
      .input_data_i(staged_data),
      .input_valid_i(staged_valid),  .input_ready_o(hash_input_ready),
      .input_core_o(hash_ingress_core),
      .stop_i(CANCEL_UNUSED_OUTPUT ? drain_r : stop_r),
      .core_busy_o(hash_busy),
      .core_done_o(hash_done),
      .busy_o(),
      .output_data_o(hash_data),
      .output_valid_o(hash_valid),
      .output_bytes_o(hash_bytes),
      .output_core_o(hash_core),
      .output_ready_i(hash_ready), .output_allow_i(hash_output_allow)
  );

  // source_stop cancels surplus unaccepted input offers. They belong to the
  // old job and must never enter the next descriptor. Required bytes have
  // already been consumed before the sampler can assert successful stop.
  assign bridge_can_advance = bridge_admit | drain_r | sampler_stop;
  assign bridge_head_core = bridge_core_mem[bridge_read_r];
  assign bridge_slot = !bridge_room &&
      bridge_core_mem[0] != bridge_core_mem[1] &&
      !bridge_can_advance[bridge_head_core] &&
      bridge_can_advance[~bridge_head_core] ? ~bridge_read_r : bridge_read_r;
  assign bridge_cancel = bridge_valid_r && (drain_r[bridge_core_r] || sampler_stop[bridge_core_r]);
  assign sampler_input_valid = bridge_valid_r && bridge_admit[bridge_core_r] && !bridge_cancel && !rst;
  assign bridge_valid_r = |bridge_used_r;
  assign bridge_count_r = {1'b0, bridge_used_r[0]} + {1'b0, bridge_used_r[1]};
  assign bridge_write_r = bridge_used_r[0];
  assign bridge_data_r = bridge_data_mem[bridge_slot];
  assign bridge_core_r = bridge_core_mem[bridge_slot];
  assign bridge_room = !(&bridge_used_r);
  genvar k;
  generate for (k = 0; k < 2; k++) begin : g_hash_credit
    assign hash_output_allow[k] = raw_r[k] || drain_r[k] || !bridge_limit[k] ||
        !((bridge_used_r[0] && bridge_core_mem[0] == k) ||
          (bridge_used_r[1] && bridge_core_mem[1] == k));
  end
  endgenerate
  assign discard = drain_r[hash_core];
  assign hash_ready = !rst && (raw_r[hash_core] ? raw_room : (discard || bridge_room));
  assign hash_fire = hash_valid && hash_ready;
  assign bridge_push = hash_fire && !discard && !raw_r[hash_core];
  assign bridge_pop = bridge_cancel || (sampler_input_valid && sampler_input_ready);
  assign raw_offer = !rst && hash_valid && raw_r[hash_core];

  genvar raw_core_index;
  generate
    if (RAW_SERVICE) begin : registered_raw_output
      typedef struct packed {
        logic core;
        logic [15:0] id;
        logic [4:0] bytes;
        logic [127:0] data;
      } raw_beat_t;
      raw_beat_t beats[2];
      raw_beat_t assembled;
      logic [63:0] low_data_r[2];
      logic [1:0] low_valid_r;
      logic [1:0] count_r;
      logic push, pop, finish_word, raw_take;

      // Only raw digests are assembled for the controller's 128-bit storage.
      // Each core owns its first word until the second or final word arrives.
      assign finish_word = low_valid_r[hash_core] || raw_last_word_r[hash_core];
      assign raw_room = !finish_word || count_r < 2;
      assign raw_take = raw_offer && raw_room;
      assign push = raw_take && finish_word;
      assign assembled.core = hash_core;
      assign assembled.id = raw_ids_r[hash_core];
      assign assembled.bytes = 5'(hash_bytes) + (low_valid_r[hash_core] ? 5'd8 : 5'd0);
      assign assembled.data = low_valid_r[hash_core] ? {hash_data, low_data_r[hash_core]} :
                                                     {64'd0, hash_data};
      assign pop = raw_output_valid_o && raw_output_ready_i;
      assign raw_output_valid_o = !rst && count_r != 0;
      assign {raw_output_core_o, raw_output_id_o, raw_output_bytes_o, raw_output_data_o} = beats[0];
      for (raw_core_index = 0; raw_core_index < 2; raw_core_index = raw_core_index + 1) begin : pending
        assign raw_output_pending[raw_core_index] =
          low_valid_r[raw_core_index] ||
          (count_r != 0 && beats[0].core == raw_core_index) ||
          (count_r == 2 && beats[1].core == raw_core_index);
      end

      always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
          count_r <= 0;
          low_valid_r <= 0;
        end else begin
          if (raw_take) low_valid_r[hash_core] <= !finish_word;
          if (push && !pop) count_r <= count_r + 2'd1;
          if (pop && !push) count_r <= count_r - 2'd1;
        end
      end
      always_ff @(posedge clk) begin
        if (raw_take && !finish_word) low_data_r[hash_core] <= hash_data;
        // A fixed head keeps queue selection out of the controller's checks.
        if (pop && count_r == 2) beats[0] <= beats[1];
        else if (push && (count_r == 0 || pop))
          beats[0] <= assembled;
        if (push && count_r == 1 && !pop)
          beats[1] <= assembled;
      end
    end else begin : no_raw_output
      assign raw_room = 0;
      assign raw_output_pending = 0;
      assign raw_output_valid_o = 0;
      assign raw_output_data_o = 0;
      assign raw_output_bytes_o = 0;
      assign raw_output_core_o = 0;
      assign raw_output_id_o = 0;
    end
  endgenerate

  // Status is held inside the sampler until old SHAKE tokens are gone. A new
  // job cannot reuse an idle hash core while its old descriptor still owns it.
  assign bridge_pending_for_status =
    (bridge_used_r[0] && bridge_core_mem[0] == sampler_status_core) ||
    (bridge_used_r[1] && bridge_core_mem[1] == sampler_status_core);
  assign quiesced = owned_r[sampler_status_core] &&
                    !hash_busy[sampler_status_core] && !bridge_pending_for_status;
  generate
    if (PIPELINE_INPUT) begin : registered_sampler_status
      logic valid_r;
      logic core_r;
      logic [15:0] id_r;
      logic [2:0] code_r;
      logic capture;

      // Snapshot the quiesced offer. The sampler keeps its context and its
      // locked offer until the writer actually accepts this copy.
      assign capture = !valid_r && sampler_status_valid && quiesced;
      assign sampler_status_ready = !rst && valid_r && status_ready_i;
      assign status_valid_o = !rst && valid_r;
      assign status_core_o = core_r;
      assign status_id_o = id_r;
      assign status_code_o = code_r;

      always_ff @(posedge clk or posedge rst) begin
        if (rst) valid_r <= 0;
        else if (sampler_status_ready) valid_r <= 0;
        else if (capture) valid_r <= 1;
      end
      always_ff @(posedge clk) begin
        if (capture) begin
          core_r <= sampler_status_core;
          id_r <= sampler_status_id;
          code_r <= sampler_status_code;
        end
      end
    end else begin : direct_sampler_status
      assign status_valid_o = !rst && sampler_status_valid && quiesced;
      assign sampler_status_ready = !rst && status_ready_i && quiesced;
      assign status_core_o = sampler_status_core;
      assign status_id_o = sampler_status_id;
      assign status_code_o = sampler_status_code;
    end
  endgenerate

  sampler #(.BANK_IO(BANK_IO), .INPUT_DWIDTH(64)) sample (
      .clk(clk),
      .rst(rst),
      .job_valid_i(sampler_launch_valid),  .job_ready_o(sampler_job_ready),
      .job_core_i(sampler_launch_core),
      .job_id_i(sampler_launch_id),
      .job_mode_i(sampler_launch_mode),
      .job_param_i(sampler_launch_param),
      .input_data_i(bridge_data_r),
      // Sampling uses continuous SHAKE, with rates of 168 or 136 bytes.
      // Both rates divide evenly into eight-byte output words.
      .input_bytes_i(5'd8),
      .input_core_i(bridge_core_r),
      .input_last_i(1'b0),
      .input_valid_i(sampler_input_valid),  .input_ready_o(sampler_input_ready),
      .bridge_admit_o(bridge_admit), .bridge_limit_o(bridge_limit),
      .output_data_o(output_data_o),
      .output_core_o(output_core_o),
      .output_id_o(output_id_o),
      .output_index_o(output_index_o),
      .output_last_o(output_last_o),
      .output_valid_o(output_valid_o),  .output_ready_i(output_ready_i),
      .output_bank_data_o(output_bank_data_o),
      .output_bank_count_o(output_bank_count_o),
      .status_valid_o(sampler_status_valid),  .status_ready_i(sampler_status_ready),
      .status_core_o(sampler_status_core),
      .status_id_o(sampler_status_id),
      .status_code_o(sampler_status_code),
      .active_o(sampler_active),
      .source_stop_o(sampler_stop)
  );

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      owned_r <= 0;
      drain_r <= 0;
      stop_r <= 0;
      raw_r <= 0;
      raw_last_word_r <= 0;
      ingress_raw_r <= 0;
      raw_done_valid_o <= 0;
      raw_done_core_o <= 0;
      raw_done_id_o <= 0;
      for (int core = 0; core < 2; core++) begin
        raw_ids_r[core] <= 0;
        raw_remaining_r[core] <= 0;
      end
      bridge_used_r <= 0;
      bridge_read_r <= 0;
    end else begin
      if (request_valid && request_ready) ingress_raw_r <= raw_select;
      // Register completion selection: a newly finished peer cannot replace a
      // stalled completion offer. Ownership lasts through its handshake.
      if (raw_done_valid_o) begin
        if (raw_done_ready_i) raw_done_valid_o <= 0;
      end else if (RAW_SERVICE) begin
        if (raw_r[0] && owned_r[0] && raw_remaining_r[0] == 0 && !hash_busy[0] &&
            !raw_output_pending[0]) begin
          raw_done_valid_o <= 1;
          raw_done_core_o <= 0;
          raw_done_id_o <= raw_ids_r[0];
        end else if (raw_r[1] && owned_r[1] && raw_remaining_r[1] == 0 && !hash_busy[1] &&
                     !raw_output_pending[1]) begin
          raw_done_valid_o <= 1;
          raw_done_core_o <= 1;
          raw_done_id_o <= raw_ids_r[1];
        end
      end
      if (bridge_push) bridge_used_r[bridge_write_r] <= 1;
      if (bridge_pop) bridge_used_r[bridge_slot] <= 0;
      if (bridge_push && (!bridge_valid_r || (bridge_pop && bridge_room)))
        bridge_read_r <= bridge_write_r;
      else if (bridge_pop && !bridge_room && bridge_slot == bridge_read_r)
        bridge_read_r <= ~bridge_read_r;
      for (int core = 0; core < 2; core++) begin
        if (owned_r[core] && !raw_r[core] && sampler_stop[core]) drain_r[core] <= 1;
        // Register stop only AFTER a discarded transfer releases the wrapper
        // arbiter lock. Keep it high through any intervening permutation.
        if (hash_fire && hash_core == core && discard && !raw_r[core]) stop_r[core] <= 1;
        if (hash_fire && hash_core == core && raw_r[core]) begin
          // Native SHAKE rates are multiples of eight bytes. Every
          // nonfinal word advances by eight, even at a rate boundary.
          raw_remaining_r[core] <= raw_last_word_r[core] ? 16'd0 :
                                   raw_remaining_r[core] - 16'd8;
          raw_last_word_r[core] <= raw_remaining_r[core] <= 16'd16;
        end
        if (raw_done_valid_o && raw_done_ready_i && raw_done_core_o == core) begin
          owned_r[core] <= 0;
          raw_r[core]   <= 0;
        end
        if (status_valid_o && status_ready_i && status_core_o == core) begin
          owned_r[core] <= 0;
          drain_r[core] <= 0;
          stop_r[core]  <= 0;
        end
        // Sample retirement clears both flags before releasing ownership.
        // Raw jobs never set either flag.
        if (command_fire && request_core == core) begin
          owned_r[core] <= 1;
          raw_r[core]   <= 0;
        end
        if (raw_fire && request_core == core) begin
          owned_r[core] <= 1;
          raw_r[core] <= 1;
          raw_ids_r[core] <= raw_id_i;
          raw_remaining_r[core] <= raw_output_len_i;
          raw_last_word_r[core] <= raw_output_len_i <= 16'd8;
        end
      end
    end
  end

  // Occupancy/pointers own the payload; no bulk data reset is needed.
  always_ff @(posedge clk)
    if (bridge_push) begin
      bridge_data_mem[bridge_write_r]  <= hash_data;
      bridge_core_mem[bridge_write_r]  <= hash_core;
    end

`ifndef SYNTHESIS
  always @(posedge clk)
    if (!rst) begin
      if (bridge_push && hash_bytes !== 4'd8)
        $fatal(1, "Continuous SHAKE sampling must produce a full word");
      if (PIPELINE_INPUT) begin
        if (status_valid_o && (!sampler_status_valid || !quiesced ||
          {status_core_o, status_id_o, status_code_o} !== {sampler_status_core, sampler_status_id, sampler_status_code}))
          $fatal(1, "Registered sampler completion lost its locked offer");
        if(ingress_count_r>2 || (ingress_push && ingress_count_r==2) || (ingress_pop && ingress_count_r==0))
          $fatal(1, "SHAKE ingress occupancy violation");
        if (request_valid && request_ready && (ingress_count_r != 0 || ingress_left_r != 0))
          $fatal(1, "SHAKE descriptor crossed queued input");
        if(ingress_count_r!=0 && ((status_valid_o && status_core_o==hash_ingress_core) ||
          (raw_done_valid_o && raw_done_core_o==hash_ingress_core)))
          $fatal(1, "SHAKE completion before queued input drain");
      end
      if ((sampler_active & ~owned_r) != 0) $fatal(1, "Sampler activity without ownership");
      if (((drain_r | stop_r) & (~owned_r | raw_r)) != 0)
        $fatal(1, "SHAKE stop state outside a sampled context");
      if ((sampler_active & raw_r) != 0) $fatal(1, "Raw core also owns sampler state");
      if (raw_fire && command_fire) $fatal(1, "Two clients accepted one descriptor");
      if (raw_offer && (discard || !owned_r[hash_core])) $fatal(1, "Raw output ownership");
      if (raw_output_valid_o && (!owned_r[raw_output_core_o] || !raw_r[raw_output_core_o]))
        $fatal(1, "Raw output without ownership");
      if (hash_fire && raw_r[hash_core] && hash_bytes !=
          (raw_last_word_r[hash_core] ? 5'(raw_remaining_r[hash_core]) : 5'd8))
        $fatal(1, "Raw SHAKE beat length disagrees with tracked remainder");
      if (hash_fire && raw_r[hash_core] && raw_remaining_r[hash_core] < 16'(hash_bytes))
        $fatal(1, "Raw SHAKE output overrun");
      if (raw_done_valid_o && (!owned_r[raw_done_core_o] || !raw_r[raw_done_core_o] ||
        hash_busy[raw_done_core_o] || raw_remaining_r[raw_done_core_o]!=0 || raw_output_pending[raw_done_core_o]))
        $fatal(1, "Premature raw completion");
      if (sampler_launch_valid && !sampler_job_ready) $fatal(1, "Reserved context was not sampler-ready");
      if (hash_valid && !owned_r[hash_core]) $fatal(1, "SHAKE output without descriptor ownership");
      for (int i = 0; i < 2; i++)
        if (bridge_used_r[i] && !owned_r[bridge_core_mem[i]])
          $fatal(1, "Unowned bridge token");
      if (bridge_valid_r && !bridge_used_r[bridge_read_r])
        $fatal(1, "Oldest bridge pointer addresses an empty entry");
      if (bridge_count_r > 2 || (bridge_push && bridge_count_r == 2) ||
        (bridge_pop && bridge_count_r == 0))
        $fatal(1, "Bridge occupancy violation");
      if (status_valid_o && bridge_pending_for_status)
        $fatal(1, "Status before queued-token drain");
      if (command_fire && owned_r[request_core]) $fatal(1, "Premature context reuse");
      if (status_valid_o && status_ready_i && hash_busy[status_core_o])
        $fatal(1, "Status retired before SHAKE drain");
      if (hash_fire && (hash_bytes == 0 || hash_bytes > 16)) $fatal(1, "Invalid SHAKE byte count");
    end
`endif
endmodule
`default_nettype wire

