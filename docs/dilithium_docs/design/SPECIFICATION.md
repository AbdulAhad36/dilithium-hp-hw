# Current Dilithium specification

## Algorithm and parameters

The core implements final FIPS 204 ML-DSA using level names 2/3/5. Both
external pure-message and internal already-formatted message APIs are supported.
The core computes mu internally in either case. HashML-DSA prehash and
externally supplied mu are outside the implemented interface.

| Quantity | Level 2 / ML-DSA-44 | Level 3 / ML-DSA-65 | Level 5 / ML-DSA-87 |
|---|---:|---:|---:|
| Polynomial degree N | 256 | 256 | 256 |
| Modulus q | 8,380,417 | 8,380,417 | 8,380,417 |
| Matrix rows k | 4 | 6 | 8 |
| Matrix columns l | 4 | 5 | 7 |
| eta | 2 | 4 | 2 |
| Challenge weight tau | 39 | 49 | 60 |
| Hint bound omega | 80 | 55 | 75 |
| Public-key bytes | 1,312 | 1,952 | 2,592 |
| Secret-key bytes | 2,560 | 4,032 | 4,896 |
| Signature bytes | 2,420 | 3,309 | 4,627 |

## Command interface

Production top: `src/controller/dilithium.sv`. A command is accepted on a
rising clock edge with `start_valid_i && start_ready_o`. Hold command fields
stable until acceptance. Only one public operation runs at a time.

| Field | Meaning |
|---|---|
| `start_op_i` | 0 KeyGen; 1 Sign; 2 Verify; 3 invalid |
| `start_param_i` | 0 level 2; 1 level 3; 2 level 5; 3 invalid |
| `start_id_i` | 16-bit caller job identity, returned with output/completion |
| `start_seed_i` | 32-byte KeyGen seed |
| `start_rnd_i` | 32-byte signing randomness; zeros for deterministic signing |
| `start_context_len_i` | Separate context bytes, 0..255 in external mode |
| `start_message_len_i` | Message byte count within the implemented length bounds |
| `start_internal_message_i` | 0 original message/context; 1 already formatted message |
| `start_signature_len_i` | Signature frame length supplied for Verify |

The message formatting length must fit 65,535 bytes. Internal mode requires
separate context length zero and hashes `tr || Mprime`. External mode hashes
`tr || 0x00 || context_length_byte || context || message`. The 64-byte tr
is included in the internal length check; external formatting includes its
two-byte prefix as well. Changing public fields after acceptance must not
alter the active command.

## Input and output frames

| Operation | Inputs after command | Result |
|---|---|---|
| KeyGen | Seed is in the command; no streamed input frame | Public-key frame then secret-key frame |
| Sign | Expanded secret-key frame, then context followed by message | Encoded signature frame |
| Verify | Public-key frame, signature frame, then context followed by message | Normal valid/invalid completion or input/error completion |

Input streams carry 64-bit data, valid, ready, byte count, word index and last.
Each frame starts at word index zero. The lower byte lanes contain the earliest
bytes, and byte count selects the meaningful lanes. Internal-mode final frames
contain Mprime alone. Empty bodies use the command's zero length; no fabricated
payload word is required. Frame lengths, IDs where applicable, indexes and last
markers are checked by the receiving path.

Key/signature output streams use the same 64-bit byte packing. Key type zero
means public key; one means secret key. Index restarts for each key frame.
On stalled valid output, data and metadata must remain stable until accepted.

## Completion, errors and reset

Consume completion with `done_valid_o && done_ready_i`. `done_code_o == 0`
means normal completion. For Verify, inspect `verify_accept_o` only with that
successful completion: false can be a normal invalid signature, not a hardware
failure. Nonzero code plus stage/detail identifies the selected controller's
command, input, arithmetic or publication failure. These encodings are defined
by the current child controller RTL; they are not one interchangeable enum.

Sign exposes attempts, rejections and next nonce for the active operation.
Reset is active high. It flushes control/queue validity and ownership; coefficient
RAM payload is not bulk-cleared. Consumers may use only newly qualified data.
Fatal physical/control faults suppress publication and new commands until reset.

## Physical and acceptance constraints

The current design was fitted on Cyclone V 5CGXFC7C7F23C8 with seed 1. The
fitted SDC requests **8.500 ns (117.65 MHz)**. Place and route completed, but
the design does **not** meet that setup target. Hold passes at all four
analyzed corners.

| Fitted metric | Result |
| --- | ---: |
| Worst-corner Fmax (Slow 1100 mV, 85 °C) | 97.14 MHz |
| Other Slow-corner Fmax (0 °C) | 97.67 MHz |
| Worst setup slack (Slow 1100 mV, 85 °C) | −1.794 ns |
| Setup TNS (Slow 1100 mV, 85 °C) | −3,954.794 ns |
| Other Slow-corner setup slack / TNS (0 °C) | −1.739 ns / −2,304.554 ns |
| Worst hold slack (Fast 1100 mV, 0 °C) | +0.088 ns |
| Hold TNS | 0 ns |
| ALMs used in final placement | 34,004 |
| Quartus logic utilization after packing estimate | 31,315 ALMs (55%) |
| Registers | 28,191 |
| M10K blocks | 61 |
| Block memory bits | 409,958 |
| DSP blocks | 8 |
| Virtual pins | 1,027 |

“ALMs used in final placement” is the placed count. Quartus separately reports
31,315 as logic utilization after its dense-packing estimate; that is not the
placed count. The [TimeQuest report](../../../FPGA/Quartus/dilithium/output_full/dilithium_full.sta.rpt)
and [Fitter report](../../../FPGA/Quartus/dilithium/output_full/dilithium_full.fit.rpt)
contain the full results.

The active SDC has an 8.500 ns clock and excludes reset, nonclock input, and
output paths from timing analysis. Production nonclock ports are virtual, and
board pin assignments and I/O timing still need board-level validation.
See [PIN_CONFIG.md](PIN_CONFIG.md), [THROUGHPUT.md](THROUGHPUT.md), and
[REFERENCE_VERIFICATION.md](../verification/REFERENCE_VERIFICATION.md).
