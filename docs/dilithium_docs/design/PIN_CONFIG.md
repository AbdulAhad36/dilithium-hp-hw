# Dilithium pin configuration

The [live top-level module](../../../src/controller/dilithium.sv) has **52 named ports and 1,028 signal bits**. The [Quartus project](../../../FPGA/Quartus/dilithium/dilithium_full.qsf) assigns **1,027 bits to virtual pins**. A virtual pin represents one interface bit inside the fitted design. A 256-bit bus therefore counts as 256 virtual pins. Only `clk` uses a physical input pin in this fit.

## Where the 1,027 virtual pins come from

| Interface | Named ports | Virtual pins | Physical pins | Virtual pin breakdown |
| --- | ---: | ---: | ---: | --- |
| General | 18 | 78 | 1 | 46 command input bits, 3 reset and handshake input bits, 29 status output bits |
| KeyGen | 9 | 354 | 0 | 256 seed bits, 64 key-data bits, 34 key-stream control and tag bits |
| Sign | 17 | 491 | 0 | 256 randomness bits, 64 input data bits, 64 signature data bits, 56 stream control and tag bits, 51 signing status bits |
| Verify | 8 | 104 | 0 | 64 input data bits, 16 signature-length bits, 23 input stream control bits, 1 accept bit |
| **Total** | **52** | **1,027** | **1** | **1,028 bits including the clock** |

The seed and signing randomness account for **512 bits**. The four 64-bit data buses account for **256 bits**. The remaining **259 virtual bits** carry lengths, IDs, counters, and control signals. Board deployment requires a host interface with physical pin and I/O timing assignments.

## Port reference

### General

| Signal | Direction | Bits | Purpose |
| --- | --- | ---: | --- |
| `clk` | input | 1 | Rising-edge core clock, constrained to 100 MHz (10.000 ns). |
| `rst` | input | 1 | Active-high reset |
| `start_valid_i` | input | 1 | Host presents a new command |
| `start_ready_o` | output | 1 | DUT is ready to accept a command |
| `start_op_i` | input | 2 | `0` KeyGen, `1` Sign, `2` Verify, `3` invalid |
| `start_param_i` | input | 2 | `0`, `1`, and `2` select levels 2, 3, and 5 (ML-DSA-44, -65, and -87) |
| `start_id_i` | input | 16 | Command identity |
| `start_message_len_i` | input | 16 | Message length in bytes |
| `start_context_len_i` | input | 9 | Context length in bytes, from 0 to 255 |
| `start_internal_message_i` | input | 1 | `0` sends the original context and message. `1` sends an already formatted message with context length set to zero. |
| `busy_o` | output | 1 | Operation/control ownership active |
| `done_valid_o` | output | 1 | Completion status available |
| `done_ready_i` | input | 1 | Host acknowledges completion |
| `done_code_o` | output | 3 | Completion code. `0` means normal completion. |
| `done_id_o` | output | 16 | Completed command identity |
| `done_stage_o` | output | 3 | Completion stage code |
| `done_detail_o` | output | 3 | Extra completion detail |
| `fault_o` | output | 1 | Fatal controller/service fault |

### KeyGen

| Signal | Direction | Bits | Purpose |
| --- | --- | ---: | --- |
| `start_seed_i` | input | 256 | 32-byte KeyGen seed |
| `key_valid_o` | output | 1 | Encoded key word available |
| `key_ready_i` | input | 1 | Host accepts an encoded key word |
| `key_data_o` | output | 64 | Public/secret-key byte stream |
| `key_bytes_o` | output | 4 | Valid bytes in the current key word |
| `key_type_o` | output | 1 | `0` public key, `1` secret key |
| `key_last_o` | output | 1 | Last word of the current key frame |
| `key_index_o` | output | 10 | Word index within the current key frame |
| `key_id_o` | output | 16 | Operation ID on the key stream |

### Sign

| Signal | Direction | Bits | Purpose |
| --- | --- | ---: | --- |
| `start_rnd_i` | input | 256 | 32-byte signing randomness |
| `sign_input_valid_i` | input | 1 | Sign input word available |
| `sign_input_ready_o` | output | 1 | Controller accepts a Sign input word |
| `sign_input_data_i` | input | 64 | Expanded secret-key frame followed by the context and message frame |
| `sign_input_bytes_i` | input | 4 | Valid bytes in the Sign word |
| `sign_input_index_i` | input | 16 | Sign word index, starting at zero in each frame |
| `sign_input_last_i` | input | 1 | Last word of the current Sign frame |
| `signature_valid_o` | output | 1 | Signature output word available |
| `signature_ready_i` | input | 1 | Host accepts a signature word |
| `signature_data_o` | output | 64 | Encoded signature stream |
| `signature_bytes_o` | output | 4 | Valid bytes in the signature word |
| `signature_index_o` | output | 10 | Signature word index |
| `signature_last_o` | output | 1 | Last signature word |
| `signature_id_o` | output | 16 | Operation ID on the signature stream |
| `sign_attempts_o` | output | 17 | Signing attempt count |
| `sign_rejections_o` | output | 17 | Normal signing rejection count |
| `sign_next_nonce_o` | output | 17 | Next signing nonce value |

### Verify

| Signal | Direction | Bits | Purpose |
| --- | --- | ---: | --- |
| `start_signature_len_i` | input | 16 | Verify signature length in bytes |
| `verify_input_valid_i` | input | 1 | Verify input word available |
| `verify_input_ready_o` | output | 1 | Controller accepts a Verify input word |
| `verify_input_data_i` | input | 64 | Public-key frame, signature frame, then the context and message frame |
| `verify_input_bytes_i` | input | 4 | Valid bytes in the Verify word |
| `verify_input_index_i` | input | 16 | Verify word index, starting at zero in each frame |
| `verify_input_last_i` | input | 1 | Last word of the current Verify frame |
| `verify_accept_o` | output | 1 | High for a valid signature when Verify reports successful completion |

## How to operate the ports

Present the command fields until a rising edge with `start_valid_i && start_ready_o`. For Sign, send the expanded secret key, then the message body. For Verify, send the public key, signature, then the message body. Each frame starts at word index zero. Assert last on its final word and use the byte count to identify the meaningful low byte lanes.

In external mode, the message body is the context followed by the original message. In internal mode, send the already formatted message alone with a separate context length of zero.

Key and signature words transfer on rising edges with both valid and ready high. The key index restarts at zero when the secret key starts. Take the final status using `done_valid_o && done_ready_i`.

For `start_seed_i`, `start_rnd_i`, and the stream data buses, byte zero goes in bits `[7:0]`. Active-high reset clears operation and queue ownership.

See [the specification](SPECIFICATION.md) for command limits and completion codes and [the simulation guide](../verification/OUTPUT_SIM_COMAPRE.md) for run commands.
