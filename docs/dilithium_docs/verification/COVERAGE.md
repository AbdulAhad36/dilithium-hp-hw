# Dilithium coverage

## Verification-plan progress

| Plan | Total tests | Passed in UVM | Pending | Completion |
|---|---:|---:|---:|---:|
| [KeyGen](KEYGEN_VERIFICATION_PLAN.md) | 61 | 47 / 61 | 14 | 77.05% |
| [Sign](SIGN_VERIFICATION_PLAN.md) | 75 | 25 / 75 | 50 | 33.33% |
| [Verify](VERIFIER_VERIFICATION_PLAN.md) | 83 | 4 / 83 | 79 | 4.82% |
| **Total** | **219** | **76 / 219** | **143** | **34.70%** |

Each verification-plan test counts once, even if it runs many input cases. Mark a test as passed when its checks pass and its result is linked in the [verification guide](DILITHIUM_VERIFICATION.md).

**Functional coverage** is the number of distinct bins hit divided by the number of bins defined for the reported scope. The results below show each completed test’s main bins. For overall functional coverage, merge successful Questa `uvm.ucdb` files from the same RTL and coverage model, then read the merged bin counts.

The table tracks verification-plan completion from UVM runs. The [standalone NIST_full run](DILITHIUM_VERIFICATION.md#nist_full--standalone-nist-test) passed 345 cases as a separate benchmark.

## Merged UVM functional coverage

Through December 13, 2026, **KG-C02 (21 cases), KG-C12 (6 cases), SG-R01 (3 cases), SG-C03 (6 cases), SG-C04 (3 cases), SG-C06 (9 cases), SG-C10 (6 cases), SG-C11 (6 cases), SG-C12 (2,311 cases), SG-C14 (6 cases), SG-C15 (3 cases), SG-I04 (21 cases), SG-I05 (57 cases), SG-I06 (75 cases), SG-I07 (12 cases), SG-I08 (3 cases), SG-I09 (12 cases), SG-P01 (3 cases), SG-P04 (3 cases), SG-P06 (3 cases), SG-P07 (12 cases), SG-Z03 (18 cases), VF-C01 (90 cases), VF-C02 (6 cases), VF-C09 (9 cases), VF-C12 (6 cases), KG-R03 (18 cases), and KG-R04 (18 cases)** passed on the same RTL in Questa 2024.1. The merge counts each distinct covered bin once.

| Coverage scope | Hit | Defined | Coverage |
|---|---:|---:|---:|
| Shared functional bins | 124 | 170 | **72.94%** |
| Shared plus test-specific bins enabled in this campaign | 445 | 491 | **90.63%** |

All 321 test-specific bins were hit. KG-R03 and KG-R04 added 18 recovery bins and hit six previously unhit shared bins. The merge uses Questa's totals mode because two older databases have the same default test name. [Merged report](../../../sim/dilithium/results/uvm/current_coverage/uvm_functional.rpt) · [Coverage database](../../../sim/dilithium/results/uvm/current_coverage/uvm.ucdb) · [Merge log](../../../sim/dilithium/results/uvm/current_coverage/merge.log) · [KG-C02 rerun](../../../sim/dilithium/results/uvm/current_coverage/KG-C02.log) · [SG-R01 rerun](../../../sim/dilithium/results/uvm/current_coverage/SG-R01.log) · [VF-C01 run](../../../sim/dilithium/results/uvm/VF-C01/uvm_batch.log)

## KeyGen

The focused sampler bench passed 18 jobs and hit all 3,621 bins across KG-A04, KG-A05, and KG-A10 on December 13, 2026. Its reports use the sampler and regroup hierarchy outside the integrated DUT, so their totals are reported here separately from the merged UVM campaign above.

The focused KeyGen suites have per-test UVM coverage databases and reports in their result folders. Their module-level bins are reported in the rows below. The integrated campaign above uses the top-level DUT covergroups.

| Verification-plan test | What it checks | UVM result and main bins |
|---|---|---|
| [KG-C01](KEYGEN_VERIFICATION_PLAN.md#L123) | Run every supported NIST KeyGen case at all three levels. | **Passed.** 75/75 cases, 433,600 key bytes matched. `operation_cg.op_level` hit all **3/3 KeyGen-level bins (100% of that set)**, with 25 hits at each level. [Details](DILITHIUM_VERIFICATION.md#kg-c01--all-supported-nist-keygen-cases) |
| [KG-C02](KEYGEN_VERIFICATION_PLAN.md#L124) | Try 32-byte seeds filled with zeros, ones, alternating AA/55, counting up or down, and uneven byte patterns. | **Passed.** 21/21 cases, 121,408 key bytes matched. `seed_pattern_cg.pattern_level` hit **21/21 bins (100%)**. [Details](DILITHIUM_VERIFICATION.md#kg-c02--keygen-seed-patterns) |
| [KG-C03](KEYGEN_VERIFICATION_PLAN.md#L125) | Try every seed bit as the only 1, then as the only 0. | Pending. |
| [KG-C04](KEYGEN_VERIFICATION_PLAN.md#L126) | Repeat the same seed and level with a different job ID and different stalls. | **Passed.** 6/6 jobs, three matching pairs with different IDs and stalls, and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-c04--repeat-keygen-with-a-different-id-and-stalls) |
| [KG-C05](KEYGEN_VERIFICATION_PLAN.md#L127) | Use the same seed at all three levels. | **Passed.** 3/3 cases, 17,344 key bytes matched. `same_seed_level_cg.cp_level` hit **3/3 bins (100%)**, once per level. [Details](DILITHIUM_VERIFICATION.md#kg-c05--same-seed-at-all-three-levels) |
| [KG-C06](KEYGEN_VERIFICATION_PLAN.md#L128) | Use six job IDs and check internal wraparound. | **Passed.** 6/6 jobs and 6/6 ID bins. [Details](DILITHIUM_VERIFICATION.md#kg-c06--job-ids-and-wraparound) |
| [KG-C07](KEYGEN_VERIFICATION_PLAN.md#L129) | Hold valid before ready. Pulse valid while busy, then try holding it until ready. | **Passed.** 6/6 jobs, three blocked pulses and three held successors, with 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-c07--busy-command-pulse-and-held-successor) |
| [KG-C08](KEYGEN_VERIFICATION_PLAN.md#L130) | Change every command field after the start handshake. | **Passed.** 3/3 cases, 17,344 key bytes matched. `KG-C08_command_latch_levels.cp_level` hit **3/3 bins (100%)**. [Details](DILITHIUM_VERIFICATION.md#kg-c08--change-the-command-fields-after-acceptance) |
| [KG-C09](KEYGEN_VERIFICATION_PLAN.md#L131) | Send level code 3 and operation code 3 in separate cases, then run a legal command. | **Passed.** 3/3 cases. `invalid_command_cg.cp_outcome` covered **3/3 bins (100%)** for the two error codes and recovery. [Details](DILITHIUM_VERIFICATION.md#kg-c09--invalid-commands-and-recovery) |
| [KG-C10](KEYGEN_VERIFICATION_PLAN.md#L132) | Toggle Sign and Verify inputs during KeyGen. | **Passed.** 3/3 jobs and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-c10--ignore-unrelated-inputs-during-keygen) |
| [KG-C11](KEYGEN_VERIFICATION_PLAN.md#L133) | Assert start valid during reset, then send a fresh seed at the first legal edge. | **Passed.** 3/3 fresh jobs accepted on the first edge after reset, 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-c11--fresh-command-on-reset-release) |
| [KG-C12](KEYGEN_VERIFICATION_PLAN.md#L134) | Use repeatable random seeds, level order and IDs, with and without output stalls. | **Passed.** 6/6 jobs, 34,688 key bytes matched, and 3/3 stalled level bins hit. [Details](DILITHIUM_VERIFICATION.md#kg-c12--repeatable-random-keygen-inputs) |
| [KG-A01](KEYGEN_VERIFICATION_PLAN.md#L147) | Check the 34 seed and dimension bytes absorbed by SHAKE256. | **Passed.** 3/3 cases, 102 absorbed bytes checked. `seed_input_levels.cp_level` hit **3/3 bins (100%)**. [Details](DILITHIUM_VERIFICATION.md#kg-a01--seed-bytes-absorbed-by-shake256) |
| [KG-A02](KEYGEN_VERIFICATION_PLAN.md#L148) | Check all 128 bytes returned by SHAKE256 and stored by KeyGen. | **Passed.** 3/3 cases, 384 bytes checked at the output and again in storage. `seed_expansion_levels.cp_level` hit **3/3 bins (100%)**. [Details](DILITHIUM_VERIFICATION.md#kg-a02--seed-expansion-output-and-storage) |
| [KG-A03](KEYGEN_VERIFICATION_PLAN.md#L149) | Check every matrix row/column pair at every level. | 3/3 jobs, 26,112 coefficients matched and 3/3 level bins. |
| [KG-A04](KEYGEN_VERIFICATION_PLAN.md#L150) | Feed q−1, q, q+1, the largest 23-bit value and long rejection runs in a controlled sampler test. | **Passed.** 2 jobs, 512 coefficients, and 5/5 boundary bins. [Details](DILITHIUM_VERIFICATION.md#kg-a04--matrix-sampler-rejection-boundaries) |
| [KG-A05](KEYGEN_VERIFICATION_PLAN.md#L151) | Try every 4-bit candidate class for eta=2 and eta=4. Split inputs across hash words. | **Passed.** 2 jobs, 512 coefficients, and 32/32 eta-and-input bins. [Details](DILITHIUM_VERIFICATION.md#kg-a05--secret-sampler-nibble-decisions) |
| [KG-A06](KEYGEN_VERIFICATION_PLAN.md#L152) | Run single and paired jobs. Delay or stall one of the two active cores. | **Passed.** 6 jobs passed and all 4 bins hit. [Details](DILITHIUM_VERIFICATION.md#kg-a06--sampler-contexts-under-uneven-input) |
| [KG-A07](KEYGEN_VERIFICATION_PLAN.md#L153) | Overlap secret and matrix writes to the same bank and to different banks. | **Passed.** 112 exact readbacks per layout with integrated memory settings and 5/5 bins. [Details](DILITHIUM_VERIFICATION.md#kg-a07--overlapping-sampler-writes) |
| [KG-A08](KEYGEN_VERIFICATION_PLAN.md#L154) | Watch the last sampler packet and the last discarded SHAKE word. Stop during rounds and during output. | Pending. |
| [KG-A09](KEYGEN_VERIFICATION_PLAN.md#L155) | Watch each s1 polynomial use Pre-NTT. | **Passed.** 3/3 jobs, 4,096 coefficients matched and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-a09--pre-ntt-mode-and-coefficients) |
| [KG-A10](KEYGEN_VERIFICATION_PLAN.md#L156) | Try every compact value from −eta to eta, in every lane and regroup position. | **Passed.** 224 regroup words matched. Pre-NTT matched 3,584 coefficients from those captured words. All 3,584 regroup bins and 14 Pre-NTT bins hit. [Details](DILITHIUM_VERIFICATION.md#kg-a10--signed-secret-values-in-regrouped-words) |
| [KG-A11](KEYGEN_VERIFICATION_PLAN.md#L157) | Use zero, a single nonzero coefficient at 0 or 255, all q−1, alternating signs and random legal values. | **Passed.** 30 jobs, 7,680 matching coefficients, and 30/30 bins. [Details](DILITHIUM_VERIFICATION.md#kg-a11--ntt-polynomial-boundaries) |
| [KG-A12](KEYGEN_VERIFICATION_PLAN.md#L158) | Watch NTT command order and accumulation for each row. | **Passed.** 3/3 jobs and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-a12--ntt-multiply-add-schedule) |
| [KG-A13](KEYGEN_VERIFICATION_PLAN.md#L159) | Make s2 arrive early and late while sampling overlaps secret transforms. | Pending. |
| [KG-A14](KEYGEN_VERIFICATION_PLAN.md#L160) | Watch inverse NTT followed by the s2 add. | **Passed.** 3/3 jobs, 4,608 coefficient positions checked and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-a14--inverse-ntt-and-modular-secret-addition) |
| [KG-A15](KEYGEN_VERIFICATION_PLAN.md#L161) | Try 0, q−1 and values below, at and above remainder 4096 around every 8192 boundary. | 8,380,417 rounding values matched, plus 3/3 integration jobs and 3/3 level bins. |
| [KG-A16](KEYGEN_VERIFICATION_PLAN.md#L162) | Try arithmetic boundaries in one lane at a time and all four together. | **Passed.** 240 directed words matched and 240/240 bins hit. [Details](DILITHIUM_VERIFICATION.md#kg-a16--arithmetic-boundary-values-in-each-lane) |
| [KG-A17](KEYGEN_VERIFICATION_PLAN.md#L163) | Delay NTT completion after the source-release signal. | **Passed.** 48 source-reuse cases passed in the 160-job sweep. All 3 transform bins hit. [Details](DILITHIUM_VERIFICATION.md#kg-a17--ntt-source-reuse-before-destination-release) |
| [KG-A18](KEYGEN_VERIFICATION_PLAN.md#L164) | Change which core finishes first. | **Passed.** Both completion orders passed. The controller rejected foreign, unissued, and duplicate replies without adding credit. All 5 bins hit. [Details](DILITHIUM_VERIFICATION.md#kg-a18--sampler-completion-in-either-core-order) |
| [KG-M01](KEYGEN_VERIFICATION_PLAN.md#L175) | Check every memory role at every level. | 3/3 jobs, four banks and 3/3 level bins. |
| [KG-M02](KEYGEN_VERIFICATION_PLAN.md#L176) | Fill and reuse the nine A slots (0–8). Wrap around more than once. | **Passed.** 3/3 jobs, 102 matrix entries and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-m02--matrix-slot-lifetime-and-wraparound) |
| [KG-M03](KEYGEN_VERIFICATION_PLAN.md#L177) | Watch the packed t1 region in bank 3. | **Passed.** 3/3 jobs, 720 writes and 720 reads matched, 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-m03--packed-t1-bank-writes-and-reads) |
| [KG-M04](KEYGEN_VERIFICATION_PLAN.md#L178) | Use ports A and B together on conflicting and independent accesses. | **Passed.** 11 serialized conflicts, 10,651 matching reads, and 2/2 bins. [Details](DILITHIUM_VERIFICATION.md#kg-m04--dual-port-ram-conflict-ordering) |
| [KG-M05](KEYGEN_VERIFICATION_PLAN.md#L179) | Fill and empty request queues and read-response buffers. | **Passed.** 20,708 replies, 24 reset discards, 8,947 held-read checks, and 6/6 bins. [Details](DILITHIUM_VERIFICATION.md#kg-m05--full-request-queues-and-response-buffers) |
| [KG-M06](KEYGEN_VERIFICATION_PLAN.md#L180) | Finish one command as the same client asks to keep its port. Renew A and B on different clocks. | **Passed.** 48 split renewals, 48 reservation checks, and 3/3 bins. [Details](DILITHIUM_VERIFICATION.md#kg-m06--split-a-and-b-port-renewal) |
| [KG-M07](KEYGEN_VERIFICATION_PLAN.md#L181) | Start with old data in RAM and run levels 5, 2, then 5. | **Passed.** 3/3 jobs in 5 → 2 → 5 order, with 3/3 sequence-position bins. [Details](DILITHIUM_VERIFICATION.md#kg-m07--reuse-ram-across-levels) |
| [KG-M08](KEYGEN_VERIFICATION_PLAN.md#L182) | Try the first and last coefficients, polynomial word 63 and bank word 1023. | **Passed.** All 24 boundary read cases and invalid range rejection passed. All 25 bins hit. [Details](DILITHIUM_VERIFICATION.md#kg-m08--ram-boundary-addresses-and-lanes) |
| [KG-P01](KEYGEN_VERIFICATION_PLAN.md#L183) | Exercise every byte or word boundary crossed by 10-bit t1 and 13-bit t0 fields. | **Passed.** 3/3 jobs and 9,216 decoded coefficients matched, with 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-p01--packed-coefficient-bit-boundaries) |
| [KG-P02](KEYGEN_VERIFICATION_PLAN.md#L184) | Watch the change from public to secret key. | **Passed.** 3/3 cases, 17,344 key bytes matched. `KG-P02_key_switch_levels.cp_level` hit **3/3 bins (100%)**. [Details](DILITHIUM_VERIFICATION.md#kg-p02--public-to-secret-key-switch) |
| [KG-P03](KEYGEN_VERIFICATION_PLAN.md#L185) | Watch the boundaries of rho, K, tr, s1, s2 and t0, including the first and last polynomial and field word. | **Passed.** 3/3 jobs, 82 boundaries and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-p03--encoded-key-field-boundaries) |
| [KG-P04](KEYGEN_VERIFICATION_PLAN.md#L186) | Pause the external public-key receiver while the hash is ready. | 3/3 jobs, nine caller-side stalls and 3/3 level bins. |
| [KG-P05](KEYGEN_VERIFICATION_PLAN.md#L187) | Pause the hash while the external receiver is ready. | 3/3 jobs, nine hash-side stalls and 3/3 level bins. |
| [KG-P06](KEYGEN_VERIFICATION_PLAN.md#L188) | Pause both receivers, then release them in different orders, including at the last public-key word. | 3/3 jobs, nine dual stalls and both release orders, with 3/3 level bins. |
| [KG-P07](KEYGEN_VERIFICATION_PLAN.md#L189) | Hash the public bytes that actually transferred, then check tr inside the secret key. | **Passed.** 3/3 public-key digests and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-p07--public-key-hash-in-the-secret-key) |
| [KG-P08](KEYGEN_VERIFICATION_PLAN.md#L190) | Pause the first, middle and last words of both keys and at the frame change. | **Passed.** 3/3 jobs, 18 stall points and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-p08--stall-selected-key-words) |
| [KG-P09](KEYGEN_VERIFICATION_PLAN.md#L191) | Hold completion ready low and change unrelated inputs. | **Passed.** 3/3 cases, six held completion clocks per case. `KG-P09_completion_stall_levels.cp_level` hit **3/3 bins (100%)**. [Details](DILITHIUM_VERIFICATION.md#kg-p09--hold-completion) |
| [KG-P10](KEYGEN_VERIFICATION_PLAN.md#L192) | Set ready before valid and try leaving ready high. | **Passed.** 3/3 jobs with ready high before and throughout output, 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-p10--ready-high-before-key-valid) |
| [KG-R01](KEYGEN_VERIFICATION_PLAN.md#L202) | Reset in every phase listed below with zero, one or two queued words. | Pending. |
| [KG-R02](KEYGEN_VERIFICATION_PLAN.md#L203) | Reset on command, key and completion transfer edges. | Pending. |
| [KG-R03](KEYGEN_VERIFICATION_PLAN.md#L204) | Reset with a blocked output, two busy hash cores or a pending RAM response. | **Passed.** Nine live resets and nine matching KeyGen recoveries across all levels. [Details](DILITHIUM_VERIFICATION.md#kg-r03--reset-while-keygen-work-is-live) |
| [KG-R04](KEYGEN_VERIFICATION_PLAN.md#L205) | After reset, retry the same ID with a new seed, the same seed at a new level, and a different operation. | **Passed.** Nine resets, six matching key pairs, and three accepted Verify recoveries. [Details](DILITHIUM_VERIFICATION.md#kg-r04--reuse-a-keygen-job-id-after-reset) |
| [KG-F01](KEYGEN_VERIFICATION_PLAN.md#L206) | Inject a wrong, duplicate or stale sampler ID or core tag, or a nonzero sampler status. | Pending. |
| [KG-F02](KEYGEN_VERIFICATION_PLAN.md#L207) | Inject a wrong raw hash ID or byte count, or an early, late or duplicate completion. | Pending. |
| [KG-F03](KEYGEN_VERIFICATION_PLAN.md#L208) | Inject NTT, Process, physical memory, ownership and collision faults. | Pending. |
| [KG-F04](KEYGEN_VERIFICATION_PLAN.md#L209) | Inject a fault while the first or last word, or completion, is held. | Pending. |
| [KG-F05](KEYGEN_VERIFICATION_PLAN.md#L210) | Force X or Z on valid controls, accepted data or service fields. | Pending. |
| [KG-X01](KEYGEN_VERIFICATION_PLAN.md#L211) | Run all nine ordered pairs of KeyGen, Sign and Verify across all level pairs. | Pending. |
| [KG-X02](KEYGEN_VERIFICATION_PLAN.md#L212) | Run a long repeatable mix of legal jobs with old RAM data and varied pauses. | Pending. |
| [KG-X03](KEYGEN_VERIFICATION_PLAN.md#L213) | Generate keys, then use them to Sign and Verify. | Pending. |
| [KG-X04](KEYGEN_VERIFICATION_PLAN.md#L214) | Corrupt an expected byte, observed ID, type, index, last flag, completion or memory expectation one at a time. | Pending. |

## Sign

| Verification-plan test | What it checks | UVM result and main bins |
|---|---|---|
| [SG-C01](SIGN_VERIFICATION_PLAN.md#L191) | All supported NIST sigGen cases, all levels and both message interfaces | UVM fixture preparation completed for all 180 cases. Full UVM result pending. [Details](DILITHIUM_VERIFICATION.md#sg-c01--all-supported-nist-signing-cases). |
| [SG-C02](SIGN_VERIFICATION_PLAN.md#L192) | Zero/random/repeated rnd, walking bit/byte and asymmetric rnd patterns | Pending. |
| [SG-C03](SIGN_VERIFICATION_PLAN.md#L193) | Repeat identical signing inputs under different stalls and IDs. | **Passed.** 6/6 jobs, 20,712 signature bytes matched, and 3/3 stalled level bins hit. Both runs in each pair produced the same signature and rejection sequence. [Details](DILITHIUM_VERIFICATION.md#sg-c03--repeat-sign-with-different-ids-and-stalls) |
| [SG-C04](SIGN_VERIFICATION_PLAN.md#L194) | Sign distinct custom keys and messages at all three levels. | **Passed.** 3/3 jobs, 10,356 signature bytes matched, and Python accepted all three captured signatures. Hit all three level bins and the shared one-byte-context bin. [Details](DILITHIUM_VERIFICATION.md#sg-c04--sign-independently-generated-keys-and-messages) |
| [SG-C05](SIGN_VERIFICATION_PLAN.md#L195) | Message lengths 0,1..9,15..17,31..33,63..65,135..137,167..169 and multi-rate lengths | Pending. |
| [SG-C06](SIGN_VERIFICATION_PLAN.md#L196) | Check formatted message lengths just below, at, and above 136, 272, and 408 bytes. | **Passed.** All 9 length bins hit. All formatted bytes, 64-byte digests, and signatures matched. [Details](DILITHIUM_VERIFICATION.md#sg-c06--hash-across-shake256-block-boundaries) |
| [SG-C07](SIGN_VERIFICATION_PLAN.md#L197) | Context lengths 0..255, varied content including zero and high-bit bytes | Pending. |
| [SG-C08](SIGN_VERIFICATION_PLAN.md#L198) | External maximum legal mlen for ctx0/1/255, maximum-1 and maximum+1 | Pending. |
| [SG-C09](SIGN_VERIFICATION_PLAN.md#L199) | Internal Mprime empty, arbitrary bytes, all tails, 136-byte boundaries and maximum length | Pending. |
| [SG-C10](SIGN_VERIFICATION_PLAN.md#L200) | Sign the same formatted message through both interfaces at each level. | **Passed.** 6/6 jobs, 384 digest bytes and 20,712 signature bytes matched, and 3/3 level-pair bins hit. Both Level 5 jobs rejected once for the same reason. [Details](DILITHIUM_VERIFICATION.md#sg-c10--sign-the-same-message-through-both-interfaces) |
| [SG-C11](SIGN_VERIFICATION_PLAN.md#L201) | Use external mode for a formatted message, then change the first format byte in internal mode. | **Passed.** 6/6 jobs, 384 digest bytes and 20,712 signature bytes matched, and 6/6 variant-and-level combinations hit. [Details](DILITHIUM_VERIFICATION.md#sg-c11--follow-the-selected-message-mode-and-format-bytes) |
| [SG-C12](SIGN_VERIFICATION_PLAN.md#L202) | Reject the reserved level code, invalid contexts, and formatted message length overflow. | **Passed.** 2,308 invalid commands returned code 1 without starting work. Three recovery jobs matched 10,356 signature bytes. All 6 test bins and the shared bad-command bin were hit. [Details](DILITHIUM_VERIFICATION.md#sg-c12--reject-invalid-sign-commands-and-recover) |
| [SG-C13](SIGN_VERIFICATION_PLAN.md#L203) | Boundary IDs and internal offset wrap neighborhoods | Pending. |
| [SG-C14](SIGN_VERIFICATION_PLAN.md#L204) | Invert accepted command fields, pulse a start while busy, and hold a valid successor. | **Passed.** 6/6 jobs, three blocked pulses, 384 digest bytes and 20,712 signature bytes matched, and all three level bins hit. [Details](DILITHIUM_VERIFICATION.md#sg-c14--latch-command-fields-and-block-busy-starts) |
| [SG-C15](SIGN_VERIFICATION_PLAN.md#L205) | Vary Verify input, the KeyGen seed, and the Verify signature length during Sign. | **Passed.** 3/3 jobs, 10,356 signature bytes matched, and 3/3 level bins hit. Verify input stayed blocked and no key word appeared. [Details](DILITHIUM_VERIFICATION.md#sg-c15--ignore-unrelated-inputs-while-signing) |
| [SG-I01](SIGN_VERIFICATION_PLAN.md#L206) | Each sk field and polynomial boundary, nonuniform data patterns | Pending. |
| [SG-I02](SIGN_VERIFICATION_PLAN.md#L207) | Every invalid eta=2 value5..7 and eta=4 value9..15, each lane/bit/field location | Pending. |
| [SG-I03](SIGN_VERIFICATION_PLAN.md#L208) | t0 extrema -4095/4096 and every 13-bit packing boundary | Pending. |
| [SG-I04](SIGN_VERIFICATION_PLAN.md#L209) | Change the first, middle, or last secret-key word index. | **Passed.** 18 malformed jobs reported the key error and three recovery signatures matched. All 21 scenario-and-level bins hit. [Details](DILITHIUM_VERIFICATION.md#sg-i04--reject-incorrect-secret-key-word-indices) |
| [SG-I05](SIGN_VERIFICATION_PLAN.md#L210) | Check all key byte counts, misplaced last flags, and an extra offered key word. | **Passed.** 54 malformed jobs returned the expected key error and three valid signatures matched. All 57 scenario-and-level bins hit. [Details](DILITHIUM_VERIFICATION.md#sg-i05--check-secret-key-byte-counts-and-last-flags) |
| [SG-I06](SIGN_VERIFICATION_PLAN.md#L211) | Alter the count, index, or last flag at each message tail width. | **Passed.** 72 malformed jobs returned the expected message error after 324 checked zero-fill bytes across all jobs. Three recovery signatures matched and all 75 scenario-and-level bins hit. [Details](DILITHIUM_VERIFICATION.md#sg-i06--reject-bad-message-metadata-and-drain-shake) |
| [SG-I07](SIGN_VERIFICATION_PLAN.md#L212) | Restart an index inside a frame or carry the key index into the message. | **Passed.** Three key errors and six message errors reported the expected statuses, then three recovery signatures matched. All 12 scenario-and-level bins hit. [Details](DILITHIUM_VERIFICATION.md#sg-i07--restart-word-indexing-at-sign-frame-boundaries) |
| [SG-I08](SIGN_VERIFICATION_PLAN.md#L213) | Vary unused input bytes and drive data during gaps before, inside, and between the Sign input frames. | **Passed.** 3/3 jobs, 10,356 signature bytes matched, and all three level bins hit. Each job exercised all four monitored gaps, a short final input word, and stalled input transfers. [Details](DILITHIUM_VERIFICATION.md#sg-i08--ignore-unused-input-bytes-and-data-during-gaps) |
| [SG-I09](SIGN_VERIFICATION_PLAN.md#L214) | Truncate the key or message frame, wait 129 clocks, reset, and retry with the same ID. | **Passed.** Six checked reset aborts, six matching recovery signatures, and 6/6 frame-and-level bins hit. [Details](DILITHIUM_VERIFICATION.md#sg-i09--wait-on-incomplete-sign-frames-and-recover-after-reset) |
| [SG-I10](SIGN_VERIFICATION_PLAN.md#L215) | Source violates held-valid stability or presents X/Z in qualified fields | Pending. |
| [SG-A01](SIGN_VERIFICATION_PLAN.md#L221) | Every s1/s2/t0 preparation polynomial at every level | Pending. |
| [SG-A02](SIGN_VERIFICATION_PLAN.md#L222) | Mask seed K/rnd/mu boundaries and finite SHAKE completion | Pending. |
| [SG-A03](SIGN_VERIFICATION_PLAN.md#L223) | ExpandMask at first, interior and final nonce; all y lanes/positions | Pending. |
| [SG-A04](SIGN_VERIFICATION_PLAN.md#L224) | Both Keccak cores active, mixed A/y jobs, one stalled core and paired/single batches | Pending. |
| [SG-A05](SIGN_VERIFICATION_PLAN.md#L225) | Every Sign matrix row and column, with RAM slot reuse | **Passed.** 3/3 cases, 26,112 coefficients matched, and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#sg-a05--sign-matrix-values-and-ram-reuse) |
| [SG-A06](SIGN_VERIFICATION_PLAN.md#L226) | Row multiply-add, inverse and Decompose with adjacent rows overlapping | **Passed.** 3/3 cases, 39,936 coefficients matched, and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#sg-a06--sign-row-arithmetic) |
| [SG-A07](SIGN_VERIFICATION_PLAN.md#L227) | Decompose around +/-gamma2, multiples of 2*gamma2, q-1, zero and wrap | Pending. |
| [SG-A08](SIGN_VERIFICATION_PLAN.md#L228) | Challenge hash consumes every packed w1 byte and correct ctilde length | Pending. |
| [SG-A09](SIGN_VERIFICATION_PLAN.md#L229) | SampleInBall bytes, rejected candidates, and challenge coefficients before and after NTT | **Passed.** 3/3 cases, 185 SHAKE bytes, 1,536 coefficients, and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#sg-a09--sign-challenge-sampling-and-ntt) |
| [SG-A10](SIGN_VERIFICATION_PLAN.md#L230) | z fused yhat+c_hat*s1hat and inverse, all l polynomials | Pending. |
| [SG-A11](SIGN_VERIFICATION_PLAN.md#L231) | z norms at B-1,B,B+1 for both signs and each of four lanes | Pending. |
| [SG-A12](SIGN_VERIFICATION_PLAN.md#L232) | Corrected low w0-c*s2 at its signed boundary | Pending. |
| [SG-A13](SIGN_VERIFICATION_PLAN.md#L233) | c*t0 norms around +/-gamma2 | Pending. |
| [SG-A14](SIGN_VERIFICATION_PLAN.md#L234) | MHint low at +/-gamma2, high=0/nonzero, high extremes and wrap cases | Pending. |
| [SG-A15](SIGN_VERIFICATION_PLAN.md#L235) | Hint weights0,1,omega-1,omega,omega+1; overflow early/late row | Pending. |
| [SG-R01](SIGN_VERIFICATION_PLAN.md#L236) | Sign succeeds on the first attempt with the expected next nonce | **Passed.** 3/3 cases, 10,356 signature bytes matched, and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#sg-r01--sign-succeeds-on-the-first-attempt) |
| [SG-R02](SIGN_VERIFICATION_PLAN.md#L237) | Natural NIST/C cases rejecting individually at z, corrected-low, ct0 and hint-weight gates | **Passed.** 1/1 NIST case, all four rejection reasons in order, and 2,420 signature bytes matched. [Details](DILITHIUM_VERIFICATION.md#sg-r02--all-four-signing-rejection-reasons) |
| [SG-R03](SIGN_VERIFICATION_PLAN.md#L238) | Multiple consecutive rejections, alternating rejection reasons, followed by acceptance | **Passed.** 1/1 NIST case, all 64 rejection events in order, and 3,309 signature bytes matched. [Details](DILITHIUM_VERIFICATION.md#sg-r03--sign-after-64-consecutive-rejections) |
| [SG-R04](SIGN_VERIFICATION_PLAN.md#L239) | Controlled response injection to force a rare retry branch | Pending. |
| [SG-R05](SIGN_VERIFICATION_PLAN.md#L240) | Fault-free retry while the shared hint encoder is active | Pending. |
| [SG-R06](SIGN_VERIFICATION_PLAN.md#L241) | Rejection on first/last polynomial or row and simultaneous service retirement | Pending. |
| [SG-R07](SIGN_VERIFICATION_PLAN.md#L242) | Nonce guard at last legal group and next illegal group | Pending. |
| [SG-R08](SIGN_VERIFICATION_PLAN.md#L243) | Attempts-counter and rejection-counter terminal boundaries | Pending. |
| [SG-R09](SIGN_VERIFICATION_PLAN.md#L244) | Stall/reset during each rejection gate and during RETRY | Pending. |
| [SG-M01](SIGN_VERIFICATION_PLAN.md#L255) | Every role/bank/base/count used by the actual schedule | Pending. |
| [SG-M02](SIGN_VERIFICATION_PLAN.md#L256) | A ring full/wrap and producer faster/slower than arithmetic | Pending. |
| [SG-M03](SIGN_VERIFICATION_PLAN.md#L257) | A lifetime ends and bank3 becomes z/chat/r0 storage | Pending. |
| [SG-M04](SIGN_VERIFICATION_PLAN.md#L258) | Level5 final w0 uses the reused accumulator slot | Pending. |
| [SG-M05](SIGN_VERIFICATION_PLAN.md#L259) | Cached secret transforms across many attempts | Pending. |
| [SG-M06](SIGN_VERIFICATION_PLAN.md#L260) | Host/load/NTT/Process contention, A/B same-address conflict, full queues and split renewals | Pending. |
| [SG-M07](SIGN_VERIFICATION_PLAN.md#L261) | Delayed source-release/done, independent bank release and concurrent final writes | Pending. |
| [SG-M08](SIGN_VERIFICATION_PLAN.md#L262) | Dirty RAM, repeated IDs, previous malformed job and level transitions | Pending. |
| [SG-P01](SIGN_VERIFICATION_PLAN.md#L263) | Decode each captured signature's challenge digest, z polynomials, and hint rows. | **Passed.** 3/3 jobs, 10,356 bytes matched, and 3/3 level bins hit. [Details](DILITHIUM_VERIFICATION.md#sg-p01--decode-the-signature-and-check-its-word-order) |
| [SG-P02](SIGN_VERIFICATION_PLAN.md#L264) | Signed z extrema, byte/64-bit crossings and final signature tails4/5/3 | Pending. |
| [SG-P03](SIGN_VERIFICATION_PLAN.md#L265) | Hint suffix empty/full rows, positions0/255, all row boundaries and sparse extremes | Pending. |
| [SG-P04](SIGN_VERIFICATION_PLAN.md#L266) | Stall the first, boundary, interior, and final signature words. | **Passed.** 3/3 jobs and 23 held words checked, 10,356 signature bytes matched, and all three level bins hit. [Details](DILITHIUM_VERIFICATION.md#sg-p04--hold-signature-words-at-output-boundaries) |
| [SG-P05](SIGN_VERIFICATION_PLAN.md#L267) | Independent Process pack sink, hint sink and memory readiness stalls | Pending. |
| [SG-P06](SIGN_VERIFICATION_PLAN.md#L268) | Hold Sign completion and offer a new command with a different ID and randomness. | **Passed.** 3/3 jobs, 10,356 signature bytes matched, and 3/3 level bins hit. Each completion held for six clocks and blocked the new start for three. [Details](DILITHIUM_VERIFICATION.md#sg-p06--hold-sign-completion-and-block-a-new-command) |
| [SG-P07](SIGN_VERIFICATION_PLAN.md#L269) | Repeat Sign with early, continuous, periodic, and delayed output readiness. | **Passed.** 12/12 jobs, 41,424 signature bytes matched, and 12/12 pattern-and-level bins hit. Measured added latency matched the output stall counts. [Details](DILITHIUM_VERIFICATION.md#sg-p07--vary-when-the-host-accepts-a-signature) |
| [SG-Z01](SIGN_VERIFICATION_PLAN.md#L270) | Reset at every phase listed below | Pending. |
| [SG-Z02](SIGN_VERIFICATION_PLAN.md#L271) | Reset on start, input, service response, signature or completion handshake edge | Pending. |
| [SG-Z03](SIGN_VERIFICATION_PLAN.md#L272) | Reuse the aborted job ID with new signing inputs, a different level, or KeyGen. | **Passed.** Nine aborts and nine matching recoveries, including 20,712 signature bytes and 17,344 key bytes. All 9 recovery bins hit. [Details](DILITHIUM_VERIFICATION.md#sg-z03--use-a-different-job-after-a-sign-reset) |
| [SG-F01](SIGN_VERIFICATION_PLAN.md#L273) | Stale/duplicate/wrong core or ID on sample/raw/load responses | Pending. |
| [SG-F02](SIGN_VERIFICATION_PLAN.md#L274) | NTT/Process failure, bank error/collision or internal invalid descriptor | Pending. |
| [SG-F03](SIGN_VERIFICATION_PLAN.md#L275) | Fatal injection while a signature word or completion is stalled | Pending. |
| [SG-F04](SIGN_VERIFICATION_PLAN.md#L276) | Stuck service/host readiness followed by bounded release; truly missing response | Pending. |
| [SG-X01](SIGN_VERIFICATION_PLAN.md#L277) | All ordered operation/level/message-mode transitions, success/error/reset predecessors | Pending. |
| [SG-X02](SIGN_VERIFICATION_PLAN.md#L278) | Long reproducible randomized campaigns and repeated same-ID commands | Pending. |
| [SG-X03](SIGN_VERIFICATION_PLAN.md#L279) | Independently Verify every successful signature; KeyGen-generated and NIST keys | Pending. |
| [SG-X04](SIGN_VERIFICATION_PLAN.md#L280) | Corrupt expected/observed signature bytes, status, nonce/counters, mode, input framing or memory witness separately | Pending. |

## Verify

| Verification-plan test | What it checks | UVM result and main bins |
|---|---|---|
| [VF-C01](VERIFIER_VERIFICATION_PLAN.md#L172) | Every supported NIST sigVer case, all levels and both message interfaces | **Passed.** 90/90 cases, 18 accepts and 72 rejects. All three Verify-level bins and both verdict bins hit. [Details](DILITHIUM_VERIFICATION.md#vf-c01--all-supported-nist-verification-cases). |
| [VF-C02](VERIFIER_VERIFICATION_PLAN.md#L173) | Verify C-generated signatures with original and changed messages. | **Passed.** 3 accepted, 3 rejected, and all 6 level-and-verdict bins hit. [Details](DILITHIUM_VERIFICATION.md#vf-c02--check-verdicts-against-the-c-reference) |
| [VF-C03](VERIFIER_VERIFICATION_PLAN.md#L174) | RTL-generated keys/signatures checked by C and RTL Verify | Pending. |
| [VF-C04](VERIFIER_VERIFICATION_PLAN.md#L175) | Same case under varied stalls, repeated IDs and alternating levels | Pending. |
| [VF-C05](VERIFIER_VERIFICATION_PLAN.md#L176) | IDs0/1/0x7fff/0x8000/0xfffe/0xffff and child-offset wrap neighborhoods | Pending. |
| [VF-C06](VERIFIER_VERIFICATION_PLAN.md#L177) | Busy start pulses, held start and field mutation after acceptance | Pending. |
| [VF-C07](VERIFIER_VERIFICATION_PLAN.md#L178) | Invalid level3, root opcode3, invalid context or formatted-length overflow | Pending. |
| [VF-C08](VERIFIER_VERIFICATION_PLAN.md#L179) | Context0..255 and message0,1..9,15..17,31..33,63..65,135..137,167..169 | Pending. |
| [VF-C09](VERIFIER_VERIFICATION_PLAN.md#L180) | Check the Verify digest just below, at, and above 136, 272, and 408 formatted bytes. | **Passed.** 9 digests matched, all signatures were accepted, and all 9 length bins hit. [Details](DILITHIUM_VERIFICATION.md#vf-c09--hash-across-shake256-block-boundaries) |
| [VF-C10](VERIFIER_VERIFICATION_PLAN.md#L181) | Maximum external mlen65469-ctxlen and internal mlen65471, plus +/-1 | Pending. |
| [VF-C11](VERIFIER_VERIFICATION_PLAN.md#L182) | Internal empty/arbitrary Mprime, all tails and nonzero separate context | Pending. |
| [VF-C12](VERIFIER_VERIFICATION_PLAN.md#L183) | Verify the same message through the external and preformatted interfaces. | **Passed.** All 3 pairs matched the same digest and verdict, and all 6 level-and-mode bins hit. [Details](DILITHIUM_VERIFICATION.md#vf-c12--verify-the-same-message-in-both-modes) |
| [VF-C13](VERIFIER_VERIFICATION_PLAN.md#L184) | Changed mode/body/context with reference-selected expected false cases | Pending. |
| [VF-C14](VERIFIER_VERIFICATION_PLAN.md#L185) | Toggle seed/rnd/key-ready/signature-ready and inactive Sign input | Pending. |
| [VF-P01](VERIFIER_VERIFICATION_PLAN.md#L191) | First/last rho byte and each t1 polynomial boundary | Pending. |
| [VF-P02](VERIFIER_VERIFICATION_PLAN.md#L192) | t1 values0/1/1022/1023 and all10-bit packing crossings in focused UVM input tests | Pending. |
| [VF-P03](VERIFIER_VERIFICATION_PLAN.md#L193) | Incorrect pk frame last/index/count at first/interior/final beat | Pending. |
| [VF-P04](VERIFIER_VERIFICATION_PLAN.md#L194) | Wrong-level pk length or extra offered words | Pending. |
| [VF-P05](VERIFIER_VERIFICATION_PLAN.md#L195) | Hash sink ready/load stalled; load ready/hash stalled; both stalled | Pending. |
| [VF-P06](VERIFIER_VERIFICATION_PLAN.md#L196) | Fork release order reversed on final pk word | Pending. |
| [VF-P07](VERIFIER_VERIFICATION_PLAN.md#L197) | Raw tr result arrives before/after final load retirement | Pending. |
| [VF-P08](VERIFIER_VERIFICATION_PLAN.md#L198) | Public-key byte mutations and bit changes in every header/t1 field class | Pending. |
| [VF-P09](VERIFIER_VERIFICATION_PLAN.md#L199) | Missing pk data then resume/reset | Pending. |
| [VF-S01](VERIFIER_VERIFICATION_PLAN.md#L205) | Declared signature length0,1,exact-1,exact,exact+1,65535 | Pending. |
| [VF-S02](VERIFIER_VERIFICATION_PLAN.md#L206) | ctilde/z/hint boundaries, first/last z polynomial and full-frame index continuity | Pending. |
| [VF-S03](VERIFIER_VERIFICATION_PLAN.md#L207) | Final signature tails4/5/3 with poisoned high unused input bytes | Pending. |
| [VF-S04](VERIFIER_VERIFICATION_PLAN.md#L208) | Wrong count0..15, early/missing/late last, repeated/skipped/swapped index | Pending. |
| [VF-S05](VERIFIER_VERIFICATION_PLAN.md#L209) | Truncated signature, trailing offered words and absent body after early rejection | Pending. |
| [VF-Z01](VERIFIER_VERIFICATION_PLAN.md#L210) | z=0, +/-1, signed extrema and all 18/20-bit field crossings | Pending. |
| [VF-Z02](VERIFIER_VERIFICATION_PLAN.md#L211) | abs(z)=B-1,B,B+1, both signs, all lanes and polynomial boundaries | Pending. |
| [VF-Z03](VERIFIER_VERIFICATION_PLAN.md#L212) | One offending coefficient in first/middle/last word and first/last polynomial | Pending. |
| [VF-Z04](VERIFIER_VERIFICATION_PLAN.md#L213) | Multiple offending z coefficients with later malformed hints | Pending. |
| [VF-H01](VERIFIER_VERIFICATION_PLAN.md#L214) | Valid empty hints, one hint, omega-1 and omega hints | Pending. |
| [VF-H02](VERIFIER_VERIFICATION_PLAN.md#L215) | Hint index0 and255, first/last row, each of256 coefficient coordinates | Pending. |
| [VF-H03](VERIFIER_VERIFICATION_PLAN.md#L216) | Repeated row counts and empty interior/first/final rows | Pending. |
| [VF-H04](VERIFIER_VERIFICATION_PLAN.md#L217) | Identical coefficient index in different rows | Pending. |
| [VF-H05](VERIFIER_VERIFICATION_PLAN.md#L218) | Descending or duplicate indices within a row, including initial zero | Pending. |
| [VF-H06](VERIFIER_VERIFICATION_PLAN.md#L219) | Decreasing cumulative count, count>omega, invalid final count | Pending. |
| [VF-H07](VERIFIER_VERIFICATION_PLAN.md#L220) | Total count omega+1 and high count-byte values up to255 | Pending. |
| [VF-H08](VERIFIER_VERIFICATION_PLAN.md#L221) | One nonzero byte anywhere in unused index padding | Pending. |
| [VF-H09](VERIFIER_VERIFICATION_PLAN.md#L222) | Canonical fault at first/middle/last row or final padding byte | Pending. |
| [VF-H10](VERIFIER_VERIFICATION_PLAN.md#L223) | All four-bit lane masks0..15 and all row/word boundaries in focused codec UVM | Pending. |
| [VF-H11](VERIFIER_VERIFICATION_PLAN.md#L224) | Maximum-density suffix and repeated decode jobs across levels5->2->5 | Pending. |
| [VF-H12](VERIFIER_VERIFICATION_PLAN.md#L225) | Reset/stall during count/order/padding/cache insert/mask emission | Pending. |
| [VF-A01](VERIFIER_VERIFICATION_PLAN.md#L236) | Full pk hash and both message modes | Pending. |
| [VF-A02](VERIFIER_VERIFICATION_PLAN.md#L237) | SampleInBall bytes, rejected candidates, and challenge coefficients before and after NTT | **Partial.** 3/3 cases, 183 SHAKE bytes, 1,536 coefficients, and 3/3 level bins. A second SHAKE256 output block remains untested. [Details](DILITHIUM_VERIFICATION.md#vf-a02--verify-challenge-sampling-and-ntt) |
| [VF-A03](VERIFIER_VERIFICATION_PLAN.md#L238) | Each z and shifted-t1 transform at every level | Pending. |
| [VF-A04](VERIFIER_VERIFICATION_PLAN.md#L239) | Every Ahat row/column, first/final sampled coefficient and all ring wraps | Pending. |
| [VF-A05](VERIFIER_VERIFICATION_PLAN.md#L240) | First/intermediate/final matrix MAC term for each row | Pending. |
| [VF-A06](VERIFIER_VERIFICATION_PLAN.md#L241) | Challenge*t1 term and subtraction with zero/wrap/equal operands | Pending. |
| [VF-A07](VERIFIER_VERIFICATION_PLAN.md#L242) | Inverse transform and row reconstruction | Pending. |
| [VF-A08](VERIFIER_VERIFICATION_PLAN.md#L243) | UseHint with h0/h1, low<0/0/>0, high0/max and wrap neighbors | Pending. |
| [VF-A09](VERIFIER_VERIFICATION_PLAN.md#L244) | Decompose/UseHint at +/-gamma2, multiples of2*gamma2,0,q-1 and exceptional wrap | Pending. |
| [VF-A10](VERIFIER_VERIFICATION_PLAN.md#L245) | Reconstructed w1 at every row/word boundary | Pending. |
| [VF-A11](VERIFIER_VERIFICATION_PLAN.md#L246) | Challenge hash mu/w1 boundary, rate crossings, first/final output beats | Pending. |
| [VF-D01](VERIFIER_VERIFICATION_PLAN.md#L247) | Digest equal in every meaningful byte | Pending. |
| [VF-D02](VERIFIER_VERIFICATION_PLAN.md#L248) | Mismatch in each ctilde byte individually, across all32/48/64 positions | Pending. |
| [VF-D03](VERIFIER_VERIFICATION_PLAN.md#L249) | Matching prefix with mismatch in last meaningful byte/word/128-bit beat | Pending. |
| [VF-D04](VERIFIER_VERIFICATION_PLAN.md#L250) | Multiple separated mismatches and all-zero/all-one comparison operands in focused comparison UVM | Pending. |
| [VF-D05](VERIFIER_VERIFICATION_PLAN.md#L251) | Distinct wrong key/message/context/signature, each field's single-bit/burst mutation | Pending. |
| [VF-D06](VERIFIER_VERIFICATION_PLAN.md#L252) | Normal invalid after completing the equation versus early structural/norm rejection | Pending. |
| [VF-M01](VERIFIER_VERIFICATION_PLAN.md#L258) | Every role/bank/base/count and all four coefficient lanes | Pending. |
| [VF-M02](VERIFIER_VERIFICATION_PLAN.md#L259) | Bank0 shifted t1, bank2 z/zhat and cached challenge, bank1 decoded hints/reconstructed w1 | Pending. |
| [VF-M03](VERIFIER_VERIFICATION_PLAN.md#L260) | A ring producer/consumer imbalance, full/wrap, one/two active hash contexts | Pending. |
| [VF-M04](VERIFIER_VERIFICATION_PLAN.md#L261) | A/B conflicts, independent banks, full queues, stalled read skid and split same-owner renewals | Pending. |
| [VF-M05](VERIFIER_VERIFICATION_PLAN.md#L262) | Dirty memory/hint cache, repeated ID and level changes after invalid signature | Pending. |
| [VF-T01](VERIFIER_VERIFICATION_PLAN.md#L263) | Input gaps at every frame/component boundary; independent hash/load/memory stalls | Pending. |
| [VF-T02](VERIFIER_VERIFICATION_PLAN.md#L264) | Hold done ready low for valid, invalid and command/input errors | Pending. |
| [VF-T03](VERIFIER_VERIFICATION_PLAN.md#L265) | Missing input/service response or indefinitely stalled sink | Pending. |
| [VF-T04](VERIFIER_VERIFICATION_PLAN.md#L266) | Garbage/unqualified X on inactive inputs versus X/Z in accepted controls/data | Pending. |
| [VF-T05](VERIFIER_VERIFICATION_PLAN.md#L267) | Completion and next start offered on adjacent legal edges | Pending. |
| [VF-R01](VERIFIER_VERIFICATION_PLAN.md#L268) | Reset at every phase listed below, all levels/modes | Pending. |
| [VF-R02](VERIFIER_VERIFICATION_PLAN.md#L269) | Reset on start/input/response/completion handshake, while one/both cores busy | Pending. |
| [VF-R03](VERIFIER_VERIFICATION_PLAN.md#L270) | Reset after partial signature parse, early invalid result or held completion | Pending. |
| [VF-R04](VERIFIER_VERIFICATION_PLAN.md#L271) | Good case following every malformed/invalid/reset case | Pending. |
| [VF-F01](VERIFIER_VERIFICATION_PLAN.md#L272) | Wrong/stale/duplicate raw/sample/load/hint IDs or core tags | Pending. |
| [VF-F02](VERIFIER_VERIFICATION_PLAN.md#L273) | NTT/Process nonzero status, noncanonical service coefficient, memory error/collision | Pending. |
| [VF-F03](VERIFIER_VERIFICATION_PLAN.md#L274) | Fault concurrent with a would-be valid comparison or held normal completion | Pending. |
| [VF-F04](VERIFIER_VERIFICATION_PLAN.md#L275) | Unexpected extra hash byte/beat, missing/early done or mismatched read address/last | Pending. |
| [VF-X01](VERIFIER_VERIFICATION_PLAN.md#L276) | All nine ordered KeyGen/Sign/Verify pairs and all level/mode pairs | Pending. |
| [VF-X02](VERIFIER_VERIFICATION_PLAN.md#L277) | Valid -> invalid -> valid, invalid -> invalid -> valid and reset/fault -> recovery | Pending. |
| [VF-X03](VERIFIER_VERIFICATION_PLAN.md#L278) | Long reproducible mixed-case/random-stall campaign | Pending. |
| [VF-X04](VERIFIER_VERIFICATION_PLAN.md#L279) | Inject wrong expected/observed verdict, ID/status, digest byte, hint bit, consumed-prefix or memory witness | Pending. |

## NIST diagnostic code coverage

Questa measured **76.39% overall DUT code coverage** (**142,667 of 186,769** instrumented code items hit) for the standalone diagnostic run. All **15 cases passed** across ML-DSA-44, ML-DSA-65, and ML-DSA-87 (3 KeyGen, 6 Sign, and 6 Verify). The total includes the DUT modules and executable service package. [Transcript](../../../sim/dilithium/results/NIST_full/nist_diagnostic_batch.log) · [Detailed code report](../../../sim/dilithium/results/NIST_full/nist_diagnostic_code.rpt) · [Questa coverage database](../../../sim/dilithium/results/NIST_full/nist_diagnostic.ucdb)
