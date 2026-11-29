# KeyGen UVM verification plan

## 1. What we are testing

KeyGen takes a 32-byte input called a **seed** and produces two outputs: a public key and a secret key. This plan checks both the final keys and the steps the hardware takes to make them. We test the real FPGA top module, `dilithium`, using the main UVM testbench.

**Start here.** Read section 3 to see how to send one command and receive its keys. Then read the first test, `KG-C01`, in section 6.1. The [Dilithium verification walkthrough](DILITHIUM_VERIFICATION.md) explains the tests we have actually run, where the testbench checks them, and the results.

`KG-C01` is a label for a row in this plan. `KG` means KeyGen, `C` is the command and seed section, and `01` is the first row in that section. A plan row can contain many cases. Each case gives the hardware a particular set of inputs.

| Word | Meaning in this plan |
|---|---|
| DUT | The design under test, meaning our hardware in simulation. |
| UVM | The SystemVerilog testbench framework we use to send inputs, check outputs, and collect coverage. |
| Driver / monitor | The driver sets input signals. The monitor watches the pins and records what actually transfers. |
| Scoreboard / reference | The scoreboard compares the observed result with an expected result from published vectors or independent software. |
| Coverage bin / cross | A bin counts one condition. A cross counts a combination, such as KeyGen at level 5. |
| Stall / backpressure | The receiver lowers `ready` because it cannot take the next word yet. |
| Beat / frame | A beat is one transfer. A frame is a group of transfers, such as the entire public key. |
| Retirement | The job is finished, its completion has been accepted, and the shared hardware is free for the next job. |

For each required test, record the inputs, expected result, checker, coverage and outcome. Try every value in small ranges where practical. For large ranges, such as the 256-bit seed space, use carefully chosen values and random tests that can be repeated. Standalone tests help check individual blocks. Tests for shared hardware also need to run in the main UVM environment.

Companion plans are [Sign](SIGN_VERIFICATION_PLAN.md) and [Verify](VERIFIER_VERIFICATION_PLAN.md).

## 2. Where the expected results and code come from

[Final FIPS 204](https://csrc.nist.gov/pubs/fips/204/final) defines how ML-DSA KeyGen works. NIST supplies published input and output pairs for final keys. The independent C reference supplies expected results for custom seeds and intermediate steps. The RTL describes how this design passes commands, data and errors between blocks. Investigate any disagreement before accepting the test.

| Area | Files to study / monitor |
|---|---|
| Public boundary and operation ownership | `../src/controller/dilithium.sv` |
| KeyGen schedule | `../src/controller/keygen.sv` |
| Requests and fixed memory roles | `../src/controller/helpers/dilithium_pkg.sv` |
| Shared services | `../src/controller/datapath/{datapath,hash_sampler,keccak_sampler,sampler_writer,ntt_dma,process_dma}.sv` |
| Memory commitment and ownership | `../src/controller/memory/{memory,memory_banks}.sv` |
| Arithmetic / serialization | `../src/ntt/`, `../src/sampler/`, `../src/keccak/`, `../src/controller/process/{poly_process,bitpkg}.sv`, `../src/controller/datapath/sampler_writer.sv` |
| Independent golden interface | `../dilithium-sw-model/golden/{golden.py,bridge.c}`, `../dilithium-sw-model/ref/` |
| Published final-output cases | `../NIST/ML-DSA-keyGen-FIPS204/{prompt.json,expectedResults.json,provenance.json}` |
| Main UVM | `../tb_uvm/tb_uvm_dilithium/` |
| Existing capture and vector tooling | `../tb/tb_dilithium/tb_main.sv`, `../sim/dilithium/prepare_nist.py` |

Related design contracts: [specification](../design/SPECIFICATION.md),
[memory map](../design/MEMORY_MAP.md),
[Process blocks](../design/PROCESS_BLOCKS.md) and
[coverage rules](COVERAGE.md).

## 3. How to send a command and receive the keys

Levels 2, 3 and 5 refer to ML-DSA-44, ML-DSA-65 and ML-DSA-87. The table gives the code to put on `start_param_i` and the number of words to expect. `k` and `l` are the matrix row and column counts. `eta` is the size limit for small secret coefficients.

All levels use 256 coefficients per polynomial, modulus q = 8,380,417 and rounding shift d = 13. Bits [7:0] hold the first byte of each output word. Before comparing arithmetic, put the actual and expected values in the same form. Check signed versus unsigned residues, NTT order and Montgomery scaling.

| Quantity | Level 2 | Level 3 | Level 5 |
|---|---:|---:|---:|
| `start_param_i` | 0 | 1 | 2 |
| k / l | 4 / 4 | 6 / 5 | 8 / 7 |
| eta | 2 | 4 | 2 |
| Seed xi, bytes | 32 | 32 | 32 |
| rho / rhoprime / K, bytes | 32 / 64 / 32 | 32 / 64 / 32 | 32 / 64 / 32 |
| Public-key bytes / 64-bit beats | 1312 / 164 | 1952 / 244 | 2592 / 324 |
| Expanded secret-key bytes / beats | 2560 / 320 | 4032 / 504 | 4896 / 612 |
| Packed secret polynomial, bytes | 96 | 128 | 96 |
| Packed t1 / t0 polynomial, bytes | 320 / 416 | 320 / 416 | 320 / 416 |
| A polynomials / scalar MAC terms | 16 | 30 | 56 |

1. Put `0` on `start_op_i` to choose KeyGen. Set `start_param_i`, the 16-bit job ID `start_id_i` and the 32-byte `start_seed_i`. KeyGen receives its seed with the command. It has no separate input frame. Message length, context, randomness, signature length and message mode must have no effect on this command.
2. Raise `start_valid_i`. The command transfers on a rising clock edge when `start_valid_i` and `start_ready_o` are both high. The hardware must remember the accepted seed, ID and level when the input pins change later.
3. Read the public key first (`key_type_o=0`), then the secret key (`key_type_o=1`). A word transfers at a rising edge when `key_valid_o` and `key_ready_i` are both high. Each word has eight valid bytes. `key_index_o` starts at zero for each key, `key_last_o` marks its final word, and `key_id_o` identifies the command.
4. Accept completion on `done_valid_o && done_ready_i` after both keys have transferred and the shared hardware is idle. A valid word or completion held while ready is low must stay stable until transfer, reset, or the documented shutdown on a fatal fault.

Normal KeyGen completes with code 0 and stage/detail 0. At the top level, an invalid level returns code 1 and an invalid operation returns code 2. An internal KeyGen service fault also uses code 2 inside the controller. The top stops normal output and completion when that fatal fault occurs. Check the externally visible status against the top-level rules.

## 4. How the testbench checks the hardware

The sequence lists the cases. The driver sends a case through the interface. The monitor records the accepted command and output words. The scoreboard checks those observations against independent expected data. A checked result can then count toward coverage.

For checks inside the design, add a separate monitor or attach a checker with SystemVerilog `bind`. This gives the testbench access to internal signals without adding FPGA pins.

| Checkpoint | Independent expected result and required comparison |
|---|---|
| Command | Snapshot accepted fields; compare ID and operation on every publication. |
| Seed expansion | SHAKE256 over xi followed by the one-byte k and l encodings; compare all 128 bytes split into rho, rhoprime and K. |
| Matrix expansion | SHAKE128(rho \|\| column byte \|\| row byte), independent rejection sampling and coordinate order. Compare every accepted coefficient of each Ahat polynomial in the representation used by the reference. |
| Small secrets | SHAKE256 over rhoprime and the little-endian 16-bit nonce; s1 nonces 0..l-1, s2 nonces l..l+k-1. Check all coefficients, eta bounds and their compact nibble/group ordering. |
| Secret transforms | Compare every s1hat coefficient, with explicit ordering and scale conversion. Validate Pre-NTT against general NTT and the C reference. |
| Matrix product | Independently compute each row sum of Ahat*s1hat and the inverse-domain result. Confirm the first term initializes rather than accumulating stale RAM. |
| t | Compare t = A*s1+s2 modulo q after the defined transform/scaling conversions. |
| Power2Round | For every coefficient verify t = 8192*t1+t0 (mod q), 0<=t1<=1023 and -4095<=t0<=4096. Verify packed t0 encodes 4096-t0. |
| Encoded pk | Exact rho \|\| packed t1, full length and all bytes. |
| Public-key hash | Feed **observed accepted pk bytes** to an independent SHAKE256 checker; compare 64-byte tr. Its host and hash forks must each consume every byte exactly once. |
| Encoded sk | Exact rho \|\| K \|\| tr \|\| packed s1 \|\| packed s2 \|\| packed t0. Check offsets and each complete field. |
| Final outputs | Compare complete pk/sk against NIST expected results for published cases, and C-generated results for custom seeds. |
| Memory | Shadow writes on physical issue/commit, not upstream admission. Compare each owned read against its committed version. Track valid regions independently of payload contents. |

Use `golden.py` and `bridge.c` to call the C code in `ref/`. Generate expected values from the actual test seed before sending it to the DUT. These software traces provide the expected intermediate values. For published cases, use NIST's published final keys. Keep the original group ID (`tgId`), case ID (`tcId`) and level. Read the case list from the files so the run follows the corpus.

A KeyGen → Sign → Verify test checks that the blocks work together. The test still needs a direct comparison of both keys with an independent reference.

## 5. What the UVM testbench needs for the full plan

Extend the existing main UVM testbench. It already has files for test setup, inputs, driving, monitoring, checking and coverage. The [walkthrough](DILITHIUM_VERIFICATION.md) shows which requirements have been run so far. The table lists capabilities needed across the full plan.

| Required extension | Purpose |
|---|---|
| Per-operation corpus selection and case identity | Run all KeyGen cases and preserve tgId/tcId, source, seed and expected key identity. |
| Programmable ready/pause schedules | Independently stall key output, completion and selected internal service boundaries; control duration and phase. |
| Accepted-command and four-state observations | Catch X/Z controls and unknown valid payload before converting observations to two-state transaction fields. |
| Expected-error / expected-fatal classification | A planned fault needs a precise expected fault window, immediate quarantine checks and reset recovery; do not disable the monitor globally. |
| Semantic phase/reset trigger | Trigger by observed phase and occupancy, rather than assuming a fixed clock count after start. |
| Independent memory/service monitors | Observe two hash cores, descriptor IDs, actual memory issues, NTT/Process commands and their retirements. |
| Checked abort/event coverage | Count a verified reset abort separately from a successfully completed key pair. |
| End-of-test accounting | Require all scheduled cases and recovery jobs to finish; no unconsumed expectations, requests, responses or objections. |

The test IDs below name plan rows. When implementing each row, run the applicable levels, stages, lanes, IDs, stalls and boundary values it calls for. Record the actual UVM test or sequence used.

## 6. Required test families and checks

### 6.1 Command, seed and deterministic behavior

| ID | What to try | What must pass |
|---|---|---|
| KG-C01 | Run every supported NIST KeyGen case at all three levels. | Compare every public and secret key byte. Match the original NIST case IDs and confirm every case ran once. |
| KG-C02 | Try 32-byte seeds filled with zeros, ones, alternating AA/55, counting up or down, and uneven byte patterns. | Both keys match the C reference. This catches reversed bytes or swapped words. |
| KG-C03 | Try every seed bit as the only 1, then as the only 0. | Compare both keys for every case. Check that each bit reaches the right byte. |
| KG-C04 | Repeat the same seed and level with a different job ID and different stalls. | Both keys stay identical. The ID follows the command and the run can take a different number of clocks. |
| KG-C05 | Use the same seed at all three levels. | Each level matches its own reference keys, computed with that level's k and l. |
| KG-C06 | Use IDs 0, 1, 0x7fff, 0x8000, 0xfffe and 0xffff. Try values near internal ID wraparound. | The external ID is preserved and each internal completion goes to the right job, including at wraparound. |
| KG-C07 | Hold valid before ready. Pulse valid while busy, then try holding it until ready. | The busy pulse is ignored. A held command transfers once ready is high. |
| KG-C08 | Change every command field after the start handshake. | Keys match the accepted inputs. The monitor sees only one accepted command. |
| KG-C09 | Send level code 3 and operation code 3 in separate tests. | The top reports the correct error and holds it if stalled. No keys or engine work appear. A valid command works afterward. |
| KG-C10 | Change the message, randomness and input-stream fields during KeyGen. | KeyGen still matches the reference. Sign/Verify input is not accepted and no signature appears. |
| KG-C11 | Assert start valid during reset, then send a fresh seed at the first legal edge. | Nothing starts in reset. One new command transfers after reset and uses the fresh seed. |
| KG-C12 | Use repeatable random seeds, levels and IDs. Target coverage gaps. | All outputs match the independent model. |

### 6.2 Hashing, sampling, Pre-NTT and row arithmetic

KeyGen first uses SHAKE to expand the seed into more bytes. The sampler turns
those bytes into coefficients for the public matrix A and the secrets s1 and s2.
Pre-NTT prepares the small s1 coefficients for multiplication. The hardware
then multiplies and adds one matrix row at a time. The inverse NTT returns the
row to ordinary coefficient form, and Power2Round splits the final coefficients
into the high part t1 and the low part t0.

| ID | What to try or observe | What must pass |
|---|---|---|
| KG-A01 | Watch the first and last input words of seed expansion. | SHAKE receives exactly 34 bytes, ending in k and l. The unused upper bytes of the last word stay out of the hash. |
| KG-A02 | Watch all 128 bytes coming out of seed expansion. | Every 128-bit beat appears once, with the right bytes going into rho, rhoprime and K. |
| KG-A03 | Check every matrix row/column pair at every level. | The row and column select the right SHAKE input suffix. All Ahat coefficients match in order. |
| KG-A04 | Feed q−1, q, q+1, the largest 23-bit value and long rejection runs in a controlled sampler test. | The sampler accepts only legal values, groups bytes correctly and stops after 256 accepted coefficients. Record separately from NIST cases. |
| KG-A05 | Try every 4-bit candidate class for eta=2 and eta=4. Split inputs across hash words. | Decisions and values match the independent sampler. Each full packet holds 16 small secrets and leftover bytes are preserved. |
| KG-A06 | Run single and paired jobs. Delay or stall one of the two active cores. | Each core keeps its own leftover bytes, ID and count. One completion cannot replace another that is stalled. |
| KG-A07 | Overlap secret and matrix writes to the same bank and to different banks. | Writes follow the allowed order. No conflict, lost word or stale data occurs. |
| KG-A08 | Watch the last sampler packet and the last discarded SHAKE word. Stop during rounds and during output. | The stop, transfer cleanup, core idle and writer completion each occur once and in the required order. |
| KG-A09 | Watch each s1 polynomial use Pre-NTT. | The actual mode is Pre-NTT. Every coefficient matches the independent NTT after accounting for order and scaling. |
| KG-A10 | Try every compact value from −eta to eta, in every lane and regroup position. | Signed values expand correctly and all 256 positions match the layout in Figure 5. |
| KG-A11 | Use zero, a single nonzero coefficient at 0 or 255, all q−1, alternating signs and random legal values. | Compare NTT and row arithmetic with the reference in focused tests. Report separately from seed-based cases. |
| KG-A12 | Watch the first, middle and last multiply-add term for each row. | The first term starts a fresh sum. All l terms appear once and the next row starts clean. |
| KG-A13 | Make s2 arrive early and late while sampling overlaps secret transforms. | Each consumer waits for its required result. Arithmetic matches for each legal order. |
| KG-A14 | Watch inverse NTT followed by the s2 add. | Apply inverse scaling once and add modulo q. |
| KG-A15 | Try 0, q−1 and values below, at and above remainder 4096 around every 8192 boundary. | Check the rounding tie, carry into t1, signed t0 and 13-bit encoding. Sweep all legal coefficient values where practical. |
| KG-A16 | Try arithmetic boundaries in one lane at a time and all four together. | Lane values, tags, errors and result valid refer to the correct input word. |
| KG-A17 | Delay NTT completion after the source-release signal. | Only the released source can be reused. The destination cannot be read or overwritten early. |
| KG-A18 | Change which core finishes first. | Match each response by ID and give it credit once. Responses for other or unissued jobs are rejected. |

### 6.3 Memory, packing and output forks

The matrix entries move through nine reusable memory slots. Packing fits
coefficients into the byte layout used by the keys. During public-key output,
each word has two receivers: the caller and the hardware that hashes the
public key. Both must receive every word exactly once.

| ID | What to try or observe | What must pass |
|---|---|---|
| KG-M01 | Check every memory role at every level. | Check the bank, starting address and count against the map. Each full word has four 23-bit lanes. No access goes out of range. |
| KG-M02 | Fill and reuse the nine A slots (0–8). Wrap around more than once. | An occupied slot keeps its matrix entry until it is consumed. The next entry has the correct row and column. |
| KG-M03 | Watch the packed t1 region in bank 3. | It starts at word 576 and uses 40*k words. It stays clear of the A slots at 0–575 and the public key reads the correct locations. |
| KG-M04 | Use ports A and B together on conflicting and independent accesses. | Compare the physical access order and committed data against a testbench copy of memory. |
| KG-M05 | Fill and empty request queues and read-response buffers. | Stalled words remain stable. Count the responses and completions to catch lost or overwritten data. |
| KG-M06 | Finish one command as the same client asks to keep its port. Renew A and B on different clocks. | Each port stays reserved until it can safely change owners. Other banks can keep working. |
| KG-M07 | Start with old data in RAM and run levels 5, 2, then 5. | Only valid locations for the current job are used. RAM can retain data across reset. |
| KG-M08 | Try the first and last coefficients, polynomial word 63 and bank word 1023. | Check for missing bits, address wrap and swapped lanes. Invalid ranges are rejected by the memory interface. |
| KG-P01 | Exercise every byte or word boundary crossed by 10-bit t1 and 13-bit t0 fields. | Use an independent bit reader to recover the expected coefficients from the output. |
| KG-P02 | Watch the change from public to secret key. | The public key ends with last. The secret key starts with index 0 and type 1. IDs match and no extra key or signature word appears. |
| KG-P03 | Watch the boundaries of rho, K, tr, s1, s2 and t0, including the first and last polynomial and field word. | Fields have the right order and length. Bits left in the packer cannot leak into the next field. |
| KG-P04 | Pause the external public-key receiver while the hash is ready. | The external word stays stable. The hash takes each word once. tr and both keys still match. |
| KG-P05 | Pause the hash while the external receiver is ready. | Each receiver takes the word once. The source advances only when both have taken it. |
| KG-P06 | Pause both receivers, then release them in different orders, including at the last public-key word. | The transfer finishes when both become ready. No word is lost or repeated. |
| KG-P07 | Hash the public bytes that actually transferred, then check tr inside the secret key. | Match all 64 SHAKE256 output bytes using the entire encoded public key. |
| KG-P08 | Pause the first, middle and last words of both keys and at the frame change. | Valid, data, type, index, byte count, last and ID stay stable. Completion waits for the blocked output. |
| KG-P09 | Hold completion ready low and change unrelated inputs. | One stable completion stays available. A new command and engine reuse wait for retirement. |
| KG-P10 | Set ready before valid and try leaving ready high. | Transfers only happen with valid and ready together. Counts and last flags match exactly. |

### 6.4 Reset, faults, recovery and mixed operations

These tests interrupt work, create errors on purpose, or run different jobs
back to back. Each test checks what the hardware does at the interruption
and whether it handles the next legal job correctly.

| ID | What to try or observe | What must pass |
|---|---|---|
| KG-R01 | Reset in every phase listed below with zero, one or two queued words. | Reset clears control and ownership. The canceled job produces no later output or completion. |
| KG-R02 | Reset on command, key and completion transfer edges. | Check which action has priority. A canceled job gets no completion credit. |
| KG-R03 | Reset with a blocked output, two busy hash cores or a pending RAM response. | Old responses and held words cannot transfer after reset. Already written RAM may remain. |
| KG-R04 | After reset, retry the same ID with a new seed, the same seed at a new level, and a different operation. | Each fresh result matches the model, including the first legal command after reset. |
| KG-F01 | Inject a wrong, duplicate or stale sampler ID or core tag, or a nonzero sampler status. | The hardware blocks further public transfers and successful completion. Only reset recovers. |
| KG-F02 | Inject a wrong raw hash ID or byte count, or an early, late or duplicate completion. | The receiver detects the problem and the case earns no checked key pair. |
| KG-F03 | Inject NTT, Process, physical memory, ownership and collision faults. | The public key, signature, completion and command acceptance stop immediately. Internal work follows the documented cleanup rules. |
| KG-F04 | Inject a fault while the first or last word, or completion, is held. | The fault stops further output. Record any bytes already transferred as part of an aborted job. |
| KG-F05 | Force X or Z on valid controls, accepted data or service fields. | The checker catches unknown values on signals in use. Unused RAM contents are outside the check. |
| KG-X01 | Run all nine ordered pairs of KeyGen, Sign and Verify across all level pairs. | No owner, seed, key, hint, formatter state or response leaks into the next job. |
| KG-X02 | Run a long repeatable mix of legal jobs with old RAM data and varied pauses. | Compare every output and check that resources become free after every job. |
| KG-X03 | Generate keys, then use them to Sign and Verify. | The steps work together at every level and supported message mode. Independent output checks still apply. |
| KG-X04 | Corrupt an expected byte, observed ID, type, index, last flag, completion or memory expectation one at a time. | The checker fails for the intended reason and gives no coverage credit. |

Reset phase set: root admission, seed command/feed/permutation/output, first and
second sampler dispatch, compact regroup, Pre-NTT load/run/drain, matrix-ring
wrap, MAC, inverse, s2 add, P2R, packing, pk dual-sink fork, pk hash drain,
sk header/fields, final output, held completion and root retirement. Cross each
phase with all levels and a representative stalled/full boundary. For every
nonfatal error/reset, schedule a subsequent good job that checks recovery.

For missing input/readiness, distinguish a legal pause from a completed bad
frame. There is no assumed autonomous DUT timeout. A permanently stalled sink
is a safety test; a simulation watchdog must not invent a hardware error code.
Illegal source behavior such as changing a stalled offer is a driver/protocol
negative test, with an expected checker failure, not a required crypto result.

## 7. Functional coverage model

These groups are planned additions to the coverage code. A bin counts an event that actually happened. A cross counts events that happened together. For example, a cross of level and key type has a bin for “level 5 secret key.” Checking the bytes answers whether the key was correct. Counting that bin answers whether the test exercised that situation.

Count a completed job after the scoreboard checks it and the hardware retires it. For internal stages, count accepted events that an independent checker has verified. Keep checked resets and injected faults separate from completed key pairs.

| Group | Coverpoints and required crosses |
|---|---|
| `kg_command_cg` | Level, ID classes, accepted/rejected command, busy offer and held-valid acceptance; level x ID class x command outcome. |
| `kg_seed_cg` | Seed pattern class, changed byte/bit position, repeat/new seed and byte-asymmetry; level x pattern, each seed byte/lane. Do not create 2^256 seed bins. |
| `kg_expand_cg` | k/l suffix position, expansion field, output core, first/interior/last beat; level x field x core. |
| `kg_sample_cg` | A/s1/s2, eta, nonce first/middle/last/wrap neighborhood, row/column, accepted/rejected candidates, hash-block/byte carry; level x kind x core, kind x boundary. |
| `kg_context_cg` | Single/paired batch, active-core mask, completion order, bridge occupancy, stop/drain phase; kind x core mask x completion ordering. |
| `kg_regroup_cg` | Core, all 16 packet positions, nibble lane, sign/value class and group destination; level x core x quarter, every coefficient position checked. |
| `kg_pre_ntt_cg` | Actual NTT mode, compact/general source, polynomial index, lane/address boundary and release timing; level x mode x index. |
| `kg_row_cg` | Row/column, initialize/accumulate, source-ready ordering and inverse/add phase; all legal row x column pairs per level. |
| `kg_p2r_cg` | Four lanes; remainder below/equal/above4096; zero/q-1; t0 sign/extrema; level x lane x tie class. |
| `kg_memory_cg` | Role, bank, physical port/client owner, address boundary, command mode, queue occupancy and real commit event; role x bank and conflict x port. |
| `kg_ring_cg` | Slot0..8, empty/full, wrap count class and producer/consumer overlap; level x wrap x occupancy boundary. |
| `kg_pack_cg` | pk/sk field, polynomial first/middle/last, bit-boundary crossing and frame transition; level x field x boundary. |
| `kg_fork_cg` | Host/hash accepted mask, host/hash first consumer, held duration, final-beat condition; all legal sink-order combinations. |
| `kg_output_cg` | pk/sk type, index class, first/last, ID, output stall and completion hold; level x type x stall location. All legal key-tail bins are eight bytes. |
| `kg_reset_cg` | Checked abort phase, level, queue occupancy, active cores and recovery op/level; every required phase per level and same-ID recovery. |
| `kg_error_cg` | Root reject vs service fatal, cause, phase, checked quarantine and successful post-reset recovery; error cause x phase where reachable. |
| `kg_sequence_cg` | Previous/current operation and level, same/new ID, previous error/reset/success; all operation pairs and level pairs. |
| `kg_latency_cg` | Measured phase clocks, stalls, overlap and end-to-end latency buckets; compare identical seeds/traffic, not a fixed universal cycle count. |

Use targeted crosses for risk combinations, not an uncontrolled Cartesian
product. Exhaust legal small enum/row/column/lane spaces; use pairwise traffic
crosses plus directed multiway cases for reset, last-word and ownership hazards.
Unreachable bins need a written reason and review. Do not create impossible
key tails or force misses to hold overall coverage below a chosen percentage.

For each bin, record its test ID, where it is counted, the case and seed that hit it, the checker result and the hit count. For example, when the hash takes a public-key word first, check that the host later takes that same word exactly once. Check tr and the final keys before giving the case credit.

### How to link a requirement to its test result

For each case, record the requirement ID, the UVM sequence that ran it, the
checker or assertion, and the coverage bin. Record the version of the code,
what the test observed, and whether it passed. Mark the case **planned** until
it has been implemented and run. Use the table below to find the related tests.

| Requirement | Test families | Independent evidence | Coverage groups |
|---|---|---|---|
| KG-REQ01 command/seed ownership | KG-C01..C12 | Accepted-command snapshot and full key bytes | command, seed, sequence |
| KG-REQ02 seed expansion/domain separation | KG-A01..A02, KG-C05 | Exact SHAKE input and rho/rhoprime/K | expand, command |
| KG-REQ03 matrix/secret sampling | KG-A03..A08 | Candidate decisions, coefficients, context IDs and drain | sample, context, regroup |
| KG-REQ04 Pre-NTT and row arithmetic | KG-A09..A14, KG-A17..A18 | Full normalized polynomials and MAC term count | pre_ntt, row, context |
| KG-REQ05 Power2Round | KG-A15..A16 | Recomposition, tie, ranges and packed t0 | p2r, pack |
| KG-REQ06 memory lifetime/commit | KG-M01..M08 | Physical-issue shadow memory and owner versions | memory, ring |
| KG-REQ07 encoding and public-key hash fork | KG-P01..P07 | All bytes, independently decoded fields and tr | pack, fork, output |
| KG-REQ08 transport/completion | KG-P08..P10, KG-C07..C11 | Stable offers, exact beat/retirement counts | output, command, latency |
| KG-REQ09 abort/fatal containment | KG-R01..R04, KG-F01..F05 | Checked abort/quarantine and following good job | reset, error |
| KG-REQ10 composition/checker soundness | KG-X01..X04 | Independent round trip, mutation detection and clean accounting | sequence plus affected feature groups |

Group names above use the `kg_..._cg` prefix/suffix from the coverage table.
Sweep all 65,536 job IDs in a focused descriptor/ID arithmetic UVM check where
practical; expensive full KeyGen uses the directed ID neighborhoods and random
samples. Never confuse that focused exhaustive space with full-seed enumeration.

## 8. Rules the testbench must check while it runs

An assertion is a rule the simulator checks as the signals change. Add or bind
assertions for these rules:

- Accept commands only when ready. Only one operation owns the shared hardware.
  Keep the accepted command fields throughout the job. Accept no Sign or Verify
  input during KeyGen.
- Hold key and completion signals stable during a stall. Check key type, order,
  index, last flag and count. Complete once, after both keys and all physical work
  are finished.
- Keep each hash core's work with that core. Limit each raw hash to its requested
  byte count. Prevent queues from taking too many words or reading when empty.
- Read only results that have been produced and checked. Reuse a memory location
  only after its source is released. Keep port ownership consistent through
  completion and renewal.
- Stop publishing on fatal faults. Prevent old results after reset. Require
  eventual completion when the test guarantees services and receivers will
  become ready within stated bounds.

Use a cover to show that each rule's starting condition happened. For example,
observe an actual stall before claiming the stable-data rule was exercised.
Check the checkers by deliberately corrupting a byte, lane, ID, framing or memory
value, or by creating missing words, extra words or early completion. Keep these
expected failures out of the passing run's coverage.

## 9. Code coverage, campaigns and acceptance

Collect DUT statement, branch, condition, expression, toggle and inferred FSM
state/transition coverage with `run_uvm.do`. Include executable package logic;
exclude testbench/vendor primitives from the reported DUT denominator. Report
per-module and overall raw hit/eligible counts for each enabled metric, plus
the tool-defined aggregate. Do not average module percentages or mix helper
proof databases into main UVM without an explicit source-identical merge policy.

Review misses in every KeyGen FSM state/transition, producer states, first/final
loop decisions, batch-size1/2 paths, ring wraps, both cores, P2R ties, packer
refill/drain, fork sent flags, invalid commands, error/fatal/reset paths and
every active memory mode. Exclusions for constants, elaboration modes and
unreachable states need evidence; dormant fault paths need an injection test
or an approved explanation. Coverage is never artificially capped.

Campaign order: checker self-tests -> small directed UVM smoke -> full KeyGen
NIST corpus -> custom seed/reference campaign -> transport/phase stress ->
memory/dual-core overlap -> protocol/fault/reset recovery -> mixed-operation
soak -> coverage closure. Keep expected-failure runs separate. Change-aware
focused tests precede expensive full campaigns; synthesis/fit follows the
project workflow, with one expensive job at a time.

Use the [KG-C01 run commands](../../../sim/dilithium/README.md#uvm-keygen-nist-cases)
for the 75 published KeyGen cases and the
[KG-C02 run commands](../../../sim/dilithium/README.md#uvm-keygen-seed-patterns)
for the custom seed patterns. The default UVM launch runs both. See the
walkthrough for results by test ID.

Acceptance requires all mandatory test families expanded and passing or a
reviewed disposition; all supported NIST cases accounted for; exact pk/sk
and relevant intermediate comparisons; stable transport and clean retirement;
every reset/error recovery checked; checker-negative tests detected; no
unexplained UVM errors/fatals; and reviewed functional/code coverage gaps.
Every critical reachable bin must be hit or explicitly waived with evidence.
There is no claim that a percentage alone proves correctness.

Save source/reference/vector identities, tool/version/seed, test list, original
tgId/tcId, observed outputs, checked/aborted/error counts, phase/operation clocks,
UCDB, bin reports, code reports and reproducible failure traces. Use current
normal artifact names and existing evidence storage; do not create a new
script/archive for each test. Existing result numbers do not automatically
qualify this larger plan. Post-synthesis/post-fit/FPGA campaigns remain gated.
