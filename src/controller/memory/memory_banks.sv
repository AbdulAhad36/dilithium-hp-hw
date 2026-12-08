// Logical storage geometry. [port][bank], port 0 = A, port 1 = B.
// bank0..3 correspond to the paper's BRAM1..4. One registered pair queue
// per physical bank breaks collision-ready feedback;payload RAM is unchanged.
`default_nettype none
module memory_banks (
    input wire logic clk,
    rst,
    input wire logic [1:0][3:0] request_valid_i,
    request_write_i,
    input wire logic [1:0][3:0][9:0] request_address_i,
    input wire logic [1:0][3:0][91:0] request_data_i,
    output logic [1:0][3:0] request_ready_o,
    response_valid_o,
    response_write_o,
    output logic [1:0][3:0][9:0] response_address_o,
    output logic [1:0][3:0][91:0] response_data_o,
    input wire logic [1:0][3:0] response_ready_i,
    output logic [3:0] collision_o
);
  genvar b;
  generate
    for (b = 0; b < 4; b = b + 1) begin : bank
      logic [1:0] queued_valid, queued_write, queued_ready;
      logic [1:0][ 9:0] queued_address;
      logic [1:0][91:0] queued_data;

      bank_request_pipe request_pipe (
          .clk(clk),
          .rst(rst),
          .input_valid_i({request_valid_i[1][b], request_valid_i[0][b]}),
          .input_write_i({request_write_i[1][b], request_write_i[0][b]}),
          .input_address_i({request_address_i[1][b], request_address_i[0][b]}),
          .input_data_i({request_data_i[1][b], request_data_i[0][b]}),
          .input_ready_o({request_ready_o[1][b], request_ready_o[0][b]}),
          .output_valid_o(queued_valid),
          .output_write_o(queued_write),
          .output_address_o(queued_address),
          .output_data_o(queued_data),
          .output_ready_i(queued_ready)
      );

      poly_bram storage (
          .clk(clk),
          .rst(rst),
          .a_valid_i(queued_valid[0]),
          .a_write_i(queued_write[0]),
          .a_address_i(queued_address[0]),
          .a_data_i(queued_data[0]),
          .a_ready_o(queued_ready[0]),
          .a_response_valid_o(response_valid_o[0][b]),
          .a_response_write_o(response_write_o[0][b]),
          .a_response_address_o(response_address_o[0][b]),
          .a_response_data_o(response_data_o[0][b]),
          .a_response_ready_i(response_ready_i[0][b]),
          .b_valid_i(queued_valid[1]),
          .b_write_i(queued_write[1]),
          .b_address_i(queued_address[1]),
          .b_data_i(queued_data[1]),
          .b_ready_o(queued_ready[1]),
          .b_response_valid_o(response_valid_o[1][b]),
          .b_response_write_o(response_write_o[1][b]),
          .b_response_address_o(response_address_o[1][b]),
          .b_response_data_o(response_data_o[1][b]),
          .b_response_ready_i(response_ready_i[1][b]),
          .collision_o(collision_o[b])
      );

    end
  endgenerate
endmodule
`default_nettype wire

// One logical bank holds 1,024 words of four 23-bit coefficients each.
// Full-word writes;coefficient packing belongs to the producer adapter.
// Each port has two response slots (one RAM read register plus one skid slot).
// Registered occupancy cuts ready feedback while retaining unstalled word rate.
`default_nettype none
module poly_bram (
    input wire logic clk,
    rst,
    input wire logic a_valid_i,
    a_write_i,
    input wire logic [9:0] a_address_i,
    input wire logic [91:0] a_data_i,
    output logic a_ready_o,
    a_response_valid_o,
    a_response_write_o,
    output logic [9:0] a_response_address_o,
    output logic [91:0] a_response_data_o,
    input wire logic a_response_ready_i,
    input wire logic b_valid_i,
    b_write_i,
    input wire logic [9:0] b_address_i,
    input wire logic [91:0] b_data_i,
    output logic b_ready_o,
    b_response_valid_o,
    b_response_write_o,
    output logic [9:0] b_response_address_o,
    output logic [91:0] b_response_data_o,
    input wire logic b_response_ready_i,
    output logic collision_o
);
  logic [91:0] words_r[1024];
  logic a_fire, b_fire;
  logic a_pending_valid, a_skid_valid, a_pending_write, a_skid_write;
  logic [9:0] a_pending_address, a_skid_address;
  logic [91:0] a_ram_data, a_skid_data;

  assign a_response_valid_o = a_pending_valid || a_skid_valid;
  assign a_response_write_o = a_skid_valid ? a_skid_write : a_pending_write;
  assign a_response_address_o = a_skid_valid ? a_skid_address : a_pending_address;
  assign a_response_data_o = a_skid_valid ? a_skid_data : a_ram_data;
  logic b_pending_valid, b_skid_valid, b_pending_write, b_skid_write;
  logic [9:0] b_pending_address, b_skid_address;
  logic [91:0] b_ram_data, b_skid_data;

  assign b_response_valid_o = b_pending_valid || b_skid_valid;
  assign b_response_write_o = b_skid_valid ? b_skid_write : b_pending_write;
  assign b_response_address_o = b_skid_valid ? b_skid_address : b_pending_address;
  assign b_response_data_o = b_skid_valid ? b_skid_data : b_ram_data;
  // Registered occupancy cuts ready-to-ready feedback. Two response slots
  // sustain one request per clock until actual downstream congestion fills both.
  assign a_ready_o = !rst && !(a_pending_valid && a_skid_valid);
  assign collision_o=!rst && a_valid_i && a_ready_o && b_valid_i &&
                     a_address_i==b_address_i && (a_write_i || b_write_i);
  assign b_ready_o = !rst && !(b_pending_valid && b_skid_valid) && !collision_o;
  assign a_fire = a_valid_i && a_ready_o;
  assign b_fire = b_valid_i && b_ready_o;
  // One synchronous RAM read register and one skid register per port.
  // Payload has no reset;only response validity is invalidated.
  always @(posedge clk) begin
    if (a_fire) begin
      if (a_write_i) words_r[a_address_i] <= a_data_i;
      else a_ram_data <= words_r[a_address_i];
    end
    // Only skid_valid owns the captured payload. A direct transfer may
    // also copy the word here without marking the slot occupied.
    if (a_pending_valid && !a_skid_valid && a_fire)
      a_skid_data <= a_ram_data;
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      a_pending_valid <= 0;
      a_skid_valid <= 0;
      a_pending_write <= 0;
      a_skid_write <= 0;
      a_pending_address <= 0;
      a_skid_address <= 0;
    end else begin
      if (a_skid_valid && a_response_ready_i) a_skid_valid <= 0;
      if (a_pending_valid && !a_skid_valid && !a_response_ready_i && a_fire) begin
        a_skid_valid   <= 1;
        a_skid_write   <= a_pending_write;
        a_skid_address <= a_pending_address;
      end
      if (a_fire) begin
        a_pending_valid   <= 1;
        a_pending_write   <= a_write_i;
        a_pending_address <= a_address_i;
      end else if (!a_skid_valid && a_response_ready_i) a_pending_valid <= 0;
    end
  end
  // One synchronous RAM read register and one skid register per port.
  // Payload has no reset;only response validity is invalidated.
  always @(posedge clk) begin
    if (b_fire) begin
      if (b_write_i) words_r[b_address_i] <= b_data_i;
      else b_ram_data <= words_r[b_address_i];
    end
    if (b_pending_valid && !b_skid_valid && b_fire)
      b_skid_data <= b_ram_data;
  end
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      b_pending_valid <= 0;
      b_skid_valid <= 0;
      b_pending_write <= 0;
      b_skid_write <= 0;
      b_pending_address <= 0;
      b_skid_address <= 0;
    end else begin
      if (b_skid_valid && b_response_ready_i) b_skid_valid <= 0;
      if (b_pending_valid && !b_skid_valid && !b_response_ready_i && b_fire) begin
        b_skid_valid   <= 1;
        b_skid_write   <= b_pending_write;
        b_skid_address <= b_pending_address;
      end
      if (b_fire) begin
        b_pending_valid   <= 1;
        b_pending_write   <= b_write_i;
        b_pending_address <= b_address_i;
      end else if (!b_skid_valid && b_response_ready_i) b_pending_valid <= 0;
    end
  end
`ifndef SYNTHESIS
  always @(posedge clk)
    if (!rst && a_fire && b_fire && a_address_i == b_address_i && (a_write_i || b_write_i))
      $fatal(1, "Unserialized dual-port RAM collision");
`endif
endmodule
`default_nettype wire

// Independent registered A/B request queues,one per PHYSICAL bank port.
// A four-bit relation records the age of each live A/B slot pair. A younger
// conflicting request waits for every older opposite-port request;unrelated
// traffic bypasses a stalled opposite port. Same-edge acceptance orders A,B.
// Ready depends only on each port's registered occupancy,not RAM arbitration.
`default_nettype none
module bank_request_pipe (
    input wire logic clk,
    rst,
    input wire logic [1:0] input_valid_i,
    input_write_i,
    input wire logic [1:0][9:0] input_address_i,
    input wire logic [1:0][91:0] input_data_i,
    output logic [1:0] input_ready_o,
    output logic [1:0] output_valid_o,
    output_write_o,
    output logic [1:0][9:0] output_address_o,
    output logic [1:0][91:0] output_data_o,
    input wire logic [1:0] output_ready_i
);
  logic [1:0][1:0][10:0] metadata_r;
  logic [1:0][1:0] count_r, live;
  logic [1:0] read_r, write_r, push, pop, blocked;
  logic [1:0][1:0] a_older_r;
  logic [1:0][1:0] conflicts;
  genvar p, slot;
  generate
    for (p = 0; p < 2; p = p + 1) begin : port_fields
      // Collision checks use metadata only. Keep the wide payload in a
      // separate asynchronous-read array so RAM inference adds no clock.
      (* ram_style = "distributed" *) logic [91:0] payload [0:1];
      assign {output_write_o[p], output_address_o[p]} = metadata_r[p][read_r[p]];
      assign output_data_o[p] = payload[read_r[p]];
      assign input_ready_o[p] = !rst && count_r[p] < 2;
      assign push[p] = input_valid_i[p] && input_ready_o[p];
      assign output_valid_o[p] = !rst && count_r[p] != 0 && !blocked[p];
      assign pop[p] = output_valid_o[p] && output_ready_i[p];
      for (slot = 0; slot < 2; slot = slot + 1) begin : valid_slot
        assign live[p][slot] = count_r[p] == 2 || (count_r[p] == 1 && read_r[p] == 1'(slot));
      end
      always_ff @(posedge clk)
        if (push[p])
          metadata_r[p][write_r[p]] <= {input_write_i[p], input_address_i[p]};
      always_ff @(posedge clk)
        if (push[p])
          payload[write_r[p]] <= input_data_i[p];
      always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
          count_r[p] <= 0;
          read_r[p]  <= 0;
          write_r[p] <= 0;
        end else begin
          case ({
            push[p], pop[p]
          })
            2'b10: count_r[p] <= count_r[p] + 1'b1;
            2'b01: count_r[p] <= count_r[p] - 1'b1;
            default: begin
            end
          endcase
          if (push[p]) write_r[p] <= !write_r[p];
          if (pop[p]) read_r[p] <= !read_r[p];
        end
      end
    end
  endgenerate
  // Compare fixed queue slots before selecting the head. Both ports share
  // the same comparison and keep the original age rule.
  genvar a, b;
  generate for (a = 0; a < 2; a++) begin : g_a_conflict
    for (b = 0; b < 2; b++) begin : g_b_conflict
      assign conflicts[a][b] = metadata_r[0][a][9:0] == metadata_r[1][b][9:0] &&
                              (metadata_r[0][a][10] || metadata_r[1][b][10]);
    end
  end
  endgenerate
  assign blocked[0] = |(conflicts[read_r[0]] & live[1] & ~a_older_r[read_r[0]]);
  assign blocked[1] = (conflicts[0][read_r[1]] && live[0][0] && a_older_r[0][read_r[1]]) ||
                      (conflicts[1][read_r[1]] && live[0][1] && a_older_r[1][read_r[1]]);
  always_ff @(posedge clk or posedge rst) begin
    if (rst) a_older_r <= 0;
    else
      for (int a = 0; a < 2; a++)
      for (int b = 0; b < 2; b++) begin
        // New A is younger than all already-live B entries.
        if (push[0] && write_r[0] == 1'(a)) a_older_r[a][b] <= 0;
        // New B is younger than all live A,including a simultaneous new A.
        if (push[1] && write_r[1] == 1'(b)) a_older_r[a][b] <= 1;
      end
  end
  // synthesis translate_off
  always @(posedge clk)
    if (!rst) begin
      for (int p = 0; p < 2; p++) if (count_r[p] > 2) $fatal(1, "Bank request queue overflow");
      if ((output_valid_o == 3) && output_address_o[0] == output_address_o[1] && (|output_write_o))
        $fatal(1, "Request ordering allowed a same-address write collision");
    end
  // synthesis translate_on
endmodule
`default_nettype wire
