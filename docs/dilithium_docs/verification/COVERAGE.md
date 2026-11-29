# Dilithium coverage

## Verification-plan progress

| Plan | Total tests | Passed in UVM | Pending | Completion |
|---|---:|---:|---:|---:|
| [KeyGen](KEYGEN_VERIFICATION_PLAN.md) | 61 | 31 / 61 | 30 | 50.82% |
| [Sign](SIGN_VERIFICATION_PLAN.md) | 75 | 2 / 75 | 73 | 2.67% |
| [Verify](VERIFIER_VERIFICATION_PLAN.md) | 83 | 0 / 83 | 83 | 0.00% |
| **Total** | **219** | **33 / 219** | **186** | **15.07%** |

Each verification-plan test counts once, even if it runs many input cases. Mark a test as passed when its checks pass and its result is linked in the [verification guide](DILITHIUM_VERIFICATION.md).

**Functional coverage** is the number of distinct bins hit divided by the number of bins defined for the reported scope. The results below show each completed test’s main bins. For overall functional coverage, merge successful Questa `uvm.ucdb` files from the same RTL and coverage model, then read the merged bin counts.

The [standalone NIST_full run](DILITHIUM_VERIFICATION.md#nist_full--standalone-nist-test) passed 345 cases. Its Sign and Verify results are available as evidence for SG-C01 and VF-C01. The table tracks completion in UVM.

## KeyGen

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
| [KG-C12](KEYGEN_VERIFICATION_PLAN.md#L134) | Use repeatable random seeds, levels and IDs. Target coverage gaps. | Pending. |
| [KG-A01](KEYGEN_VERIFICATION_PLAN.md#L147) | Check the 34 seed and dimension bytes absorbed by SHAKE256. | **Passed.** 3/3 cases, 102 absorbed bytes checked. `seed_input_levels.cp_level` hit **3/3 bins (100%)**. [Details](DILITHIUM_VERIFICATION.md#kg-a01--seed-bytes-absorbed-by-shake256) |
| [KG-A02](KEYGEN_VERIFICATION_PLAN.md#L148) | Check all 128 bytes returned by SHAKE256 and stored by KeyGen. | **Passed.** 3/3 cases, 384 bytes checked at the output and again in storage. `seed_expansion_levels.cp_level` hit **3/3 bins (100%)**. [Details](DILITHIUM_VERIFICATION.md#kg-a02--seed-expansion-output-and-storage) |
| [KG-A03](KEYGEN_VERIFICATION_PLAN.md#L149) | Check every matrix row/column pair at every level. | 3/3 jobs, 26,112 coefficients matched and 3/3 level bins. |
| [KG-A04](KEYGEN_VERIFICATION_PLAN.md#L150) | Feed q−1, q, q+1, the largest 23-bit value and long rejection runs in a controlled sampler test. | Pending. |
| [KG-A05](KEYGEN_VERIFICATION_PLAN.md#L151) | Try every 4-bit candidate class for eta=2 and eta=4. Split inputs across hash words. | Pending. |
| [KG-A06](KEYGEN_VERIFICATION_PLAN.md#L152) | Run single and paired jobs. Delay or stall one of the two active cores. | Pending. |
| [KG-A07](KEYGEN_VERIFICATION_PLAN.md#L153) | Overlap secret and matrix writes to the same bank and to different banks. | Pending. |
| [KG-A08](KEYGEN_VERIFICATION_PLAN.md#L154) | Watch the last sampler packet and the last discarded SHAKE word. Stop during rounds and during output. | Pending. |
| [KG-A09](KEYGEN_VERIFICATION_PLAN.md#L155) | Watch each s1 polynomial use Pre-NTT. | **Passed.** 3/3 jobs, 4,096 coefficients matched and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-a09--pre-ntt-mode-and-coefficients) |
| [KG-A10](KEYGEN_VERIFICATION_PLAN.md#L156) | Try every compact value from −eta to eta, in every lane and regroup position. | Pending. |
| [KG-A11](KEYGEN_VERIFICATION_PLAN.md#L157) | Use zero, a single nonzero coefficient at 0 or 255, all q−1, alternating signs and random legal values. | Pending. |
| [KG-A12](KEYGEN_VERIFICATION_PLAN.md#L158) | Watch NTT command order and accumulation for each row. | **Passed.** 3/3 jobs and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-a12--ntt-multiply-add-schedule) |
| [KG-A13](KEYGEN_VERIFICATION_PLAN.md#L159) | Make s2 arrive early and late while sampling overlaps secret transforms. | Pending. |
| [KG-A14](KEYGEN_VERIFICATION_PLAN.md#L160) | Watch inverse NTT followed by the s2 add. | **Passed.** 3/3 jobs, 4,608 coefficient positions checked and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-a14--inverse-ntt-and-modular-secret-addition) |
| [KG-A15](KEYGEN_VERIFICATION_PLAN.md#L161) | Try 0, q−1 and values below, at and above remainder 4096 around every 8192 boundary. | 8,380,417 rounding values matched, plus 3/3 integration jobs and 3/3 level bins. |
| [KG-A16](KEYGEN_VERIFICATION_PLAN.md#L162) | Try arithmetic boundaries in one lane at a time and all four together. | Pending. |
| [KG-A17](KEYGEN_VERIFICATION_PLAN.md#L163) | Delay NTT completion after the source-release signal. | Pending. |
| [KG-A18](KEYGEN_VERIFICATION_PLAN.md#L164) | Change which core finishes first. | Pending. |
| [KG-M01](KEYGEN_VERIFICATION_PLAN.md#L175) | Check every memory role at every level. | 3/3 jobs, four banks and 3/3 level bins. |
| [KG-M02](KEYGEN_VERIFICATION_PLAN.md#L176) | Fill and reuse the nine A slots (0–8). Wrap around more than once. | **Passed.** 3/3 jobs, 102 matrix entries and 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-m02--matrix-slot-lifetime-and-wraparound) |
| [KG-M03](KEYGEN_VERIFICATION_PLAN.md#L177) | Watch the packed t1 region in bank 3. | **Passed.** 3/3 jobs, 720 writes and 720 reads matched, 3/3 level bins. [Details](DILITHIUM_VERIFICATION.md#kg-m03--packed-t1-bank-writes-and-reads) |
| [KG-M04](KEYGEN_VERIFICATION_PLAN.md#L178) | Use ports A and B together on conflicting and independent accesses. | Pending. |
| [KG-M05](KEYGEN_VERIFICATION_PLAN.md#L179) | Fill and empty request queues and read-response buffers. | Pending. |
| [KG-M06](KEYGEN_VERIFICATION_PLAN.md#L180) | Finish one command as the same client asks to keep its port. Renew A and B on different clocks. | Pending. |
| [KG-M07](KEYGEN_VERIFICATION_PLAN.md#L181) | Start with old data in RAM and run levels 5, 2, then 5. | **Passed.** 3/3 jobs in 5 → 2 → 5 order, with 3/3 sequence-position bins. [Details](DILITHIUM_VERIFICATION.md#kg-m07--reuse-ram-across-levels) |
| [KG-M08](KEYGEN_VERIFICATION_PLAN.md#L182) | Try the first and last coefficients, polynomial word 63 and bank word 1023. | Pending. |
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
| [KG-R03](KEYGEN_VERIFICATION_PLAN.md#L204) | Reset with a blocked output, two busy hash cores or a pending RAM response. | Pending. |
| [KG-R04](KEYGEN_VERIFICATION_PLAN.md#L205) | After reset, retry the same ID with a new seed, the same seed at a new level, and a different operation. | Pending. |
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
| [SG-C01](SIGN_VERIFICATION_PLAN.md#L191) | All supported NIST sigGen cases, all levels and both message interfaces | Pending in UVM. [Standalone evidence](DILITHIUM_VERIFICATION.md#nist_full--standalone-nist-test). |
| [SG-C02](SIGN_VERIFICATION_PLAN.md#L192) | Zero/random/repeated rnd, walking bit/byte and asymmetric rnd patterns | Pending. |
| [SG-C03](SIGN_VERIFICATION_PLAN.md#L193) | Repeat identical sk/rnd/body under different stalls and IDs | Pending. |
| [SG-C04](SIGN_VERIFICATION_PLAN.md#L194) | Distinct valid keys, messages and rnd from independent reference | Pending. |
| [SG-C05](SIGN_VERIFICATION_PLAN.md#L195) | Message lengths 0,1..9,15..17,31..33,63..65,135..137,167..169 and multi-rate lengths | Pending. |
| [SG-C06](SIGN_VERIFICATION_PLAN.md#L196) | Formatted mu-message totals 135/136/137, 271/272/273 and further SHAKE256 block boundaries | Pending. |
| [SG-C07](SIGN_VERIFICATION_PLAN.md#L197) | Context lengths 0..255, varied content including zero and high-bit bytes | Pending. |
| [SG-C08](SIGN_VERIFICATION_PLAN.md#L198) | External maximum legal mlen for ctx0/1/255, maximum-1 and maximum+1 | Pending. |
| [SG-C09](SIGN_VERIFICATION_PLAN.md#L199) | Internal Mprime empty, arbitrary bytes, all tails, 136-byte boundaries and maximum length | Pending. |
| [SG-C10](SIGN_VERIFICATION_PLAN.md#L200) | Paired external(ctx,M) and internal(0x00\ | Pending. |
| [SG-C11](SIGN_VERIFICATION_PLAN.md#L201) | Wrong internal-mode flag or changed Mprime prefix | Pending. |
| [SG-C12](SIGN_VERIFICATION_PLAN.md#L202) | Level3, context256..511, internal nonzero context, total length overflow | Pending. |
| [SG-C13](SIGN_VERIFICATION_PLAN.md#L203) | Boundary IDs and internal offset wrap neighborhoods | Pending. |
| [SG-C14](SIGN_VERIFICATION_PLAN.md#L204) | Busy/held/pulsed starts and mutation after accepted command | Pending. |
| [SG-C15](SIGN_VERIFICATION_PLAN.md#L205) | Noise on Verify input and irrelevant KeyGen/signature-length fields | Pending. |
| [SG-I01](SIGN_VERIFICATION_PLAN.md#L206) | Each sk field and polynomial boundary, nonuniform data patterns | Pending. |
| [SG-I02](SIGN_VERIFICATION_PLAN.md#L207) | Every invalid eta=2 value5..7 and eta=4 value9..15, each lane/bit/field location | Pending. |
| [SG-I03](SIGN_VERIFICATION_PLAN.md#L208) | t0 extrema -4095/4096 and every 13-bit packing boundary | Pending. |
| [SG-I04](SIGN_VERIFICATION_PLAN.md#L209) | First/middle/last sk beat index wrong, duplicate, skipped or out of order | Pending. |
| [SG-I05](SIGN_VERIFICATION_PLAN.md#L210) | Byte counts0..15, early/missing/late last, surplus offered sk word | Pending. |
| [SG-I06](SIGN_VERIFICATION_PLAN.md#L211) | Message-frame malformed count/index/last at every tail width | Pending. |
| [SG-I07](SIGN_VERIFICATION_PLAN.md#L212) | Sk/message index reset missing or applied within a frame | Pending. |
| [SG-I08](SIGN_VERIFICATION_PLAN.md#L213) | Poison unused high input bytes, gaps before/inside/between frames | Pending. |
| [SG-I09](SIGN_VERIFICATION_PLAN.md#L214) | Truncated frame held forever, then reset/recovery | Pending. |
| [SG-I10](SIGN_VERIFICATION_PLAN.md#L215) | Source violates held-valid stability or presents X/Z in qualified fields | Pending. |
| [SG-A01](SIGN_VERIFICATION_PLAN.md#L221) | Every s1/s2/t0 preparation polynomial at every level | Pending. |
| [SG-A02](SIGN_VERIFICATION_PLAN.md#L222) | Mask seed K/rnd/mu boundaries and finite SHAKE completion | Pending. |
| [SG-A03](SIGN_VERIFICATION_PLAN.md#L223) | ExpandMask at first, interior and final nonce; all y lanes/positions | Pending. |
| [SG-A04](SIGN_VERIFICATION_PLAN.md#L224) | Both Keccak cores active, mixed A/y jobs, one stalled core and paired/single batches | Pending. |
| [SG-A05](SIGN_VERIFICATION_PLAN.md#L225) | Every matrix row/column and ring wrap | Pending. |
| [SG-A06](SIGN_VERIFICATION_PLAN.md#L226) | First/intermediate/final row MAC, inverse and Decompose | Pending. |
| [SG-A07](SIGN_VERIFICATION_PLAN.md#L227) | Decompose around +/-gamma2, multiples of 2*gamma2, q-1, zero and wrap | Pending. |
| [SG-A08](SIGN_VERIFICATION_PLAN.md#L228) | Challenge hash consumes every packed w1 byte and correct ctilde length | Pending. |
| [SG-A09](SIGN_VERIFICATION_PLAN.md#L229) | SampleInBall sign-byte use, rejected candidate positions and byte-block crossing | Pending. |
| [SG-A10](SIGN_VERIFICATION_PLAN.md#L230) | z fused yhat+c_hat*s1hat and inverse, all l polynomials | Pending. |
| [SG-A11](SIGN_VERIFICATION_PLAN.md#L231) | z norms at B-1,B,B+1 for both signs and each of four lanes | Pending. |
| [SG-A12](SIGN_VERIFICATION_PLAN.md#L232) | Corrected low w0-c*s2 at its signed boundary | Pending. |
| [SG-A13](SIGN_VERIFICATION_PLAN.md#L233) | c*t0 norms around +/-gamma2 | Pending. |
| [SG-A14](SIGN_VERIFICATION_PLAN.md#L234) | MHint low at +/-gamma2, high=0/nonzero, high extremes and wrap cases | Pending. |
| [SG-A15](SIGN_VERIFICATION_PLAN.md#L235) | Hint weights0,1,omega-1,omega,omega+1; overflow early/late row | Pending. |
| [SG-R01](SIGN_VERIFICATION_PLAN.md#L236) | Reference-selected first-attempt acceptance | Pending. |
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
| [SG-P01](SIGN_VERIFICATION_PLAN.md#L263) | ctilde/z/hint component and polynomial boundaries | Pending. |
| [SG-P02](SIGN_VERIFICATION_PLAN.md#L264) | Signed z extrema, byte/64-bit crossings and final signature tails4/5/3 | Pending. |
| [SG-P03](SIGN_VERIFICATION_PLAN.md#L265) | Hint suffix empty/full rows, positions0/255, all row boundaries and sparse extremes | Pending. |
| [SG-P04](SIGN_VERIFICATION_PLAN.md#L266) | Stall first, every component boundary, interior and final signature beat | Pending. |
| [SG-P05](SIGN_VERIFICATION_PLAN.md#L267) | Independent Process pack sink, hint sink and memory readiness stalls | Pending. |
| [SG-P06](SIGN_VERIFICATION_PLAN.md#L268) | Completion held while toggling host fields and offering a new start | Pending. |
| [SG-P07](SIGN_VERIFICATION_PLAN.md#L269) | Ready asserted early, continuously, periodically and after long pauses | Pending. |
| [SG-Z01](SIGN_VERIFICATION_PLAN.md#L270) | Reset at every phase listed below | Pending. |
| [SG-Z02](SIGN_VERIFICATION_PLAN.md#L271) | Reset on start, input, service response, signature or completion handshake edge | Pending. |
| [SG-Z03](SIGN_VERIFICATION_PLAN.md#L272) | Recovery same ID/new key or message, different level and different operation | Pending. |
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
| [VF-C01](VERIFIER_VERIFICATION_PLAN.md#L172) | Every supported NIST sigVer case, all levels/modes | Pending in UVM. [Standalone evidence](DILITHIUM_VERIFICATION.md#nist_full--standalone-nist-test). |
| [VF-C02](VERIFIER_VERIFICATION_PLAN.md#L173) | Independent C-generated key/signature/message/context/rnd cases | Pending. |
| [VF-C03](VERIFIER_VERIFICATION_PLAN.md#L174) | RTL-generated keys/signatures checked by C and RTL Verify | Pending. |
| [VF-C04](VERIFIER_VERIFICATION_PLAN.md#L175) | Same case under varied stalls, repeated IDs and alternating levels | Pending. |
| [VF-C05](VERIFIER_VERIFICATION_PLAN.md#L176) | IDs0/1/0x7fff/0x8000/0xfffe/0xffff and child-offset wrap neighborhoods | Pending. |
| [VF-C06](VERIFIER_VERIFICATION_PLAN.md#L177) | Busy start pulses, held start and field mutation after acceptance | Pending. |
| [VF-C07](VERIFIER_VERIFICATION_PLAN.md#L178) | Invalid level3, root opcode3, invalid context or formatted-length overflow | Pending. |
| [VF-C08](VERIFIER_VERIFICATION_PLAN.md#L179) | Context0..255 and message0,1..9,15..17,31..33,63..65,135..137,167..169 | Pending. |
| [VF-C09](VERIFIER_VERIFICATION_PLAN.md#L180) | Formatted SHAKE256 total lengths135/136/137,271/272/273 and multiblock messages | Pending. |
| [VF-C10](VERIFIER_VERIFICATION_PLAN.md#L181) | Maximum external mlen65469-ctxlen and internal mlen65471, plus +/-1 | Pending. |
| [VF-C11](VERIFIER_VERIFICATION_PLAN.md#L182) | Internal empty/arbitrary Mprime, all tails and nonzero separate context | Pending. |
| [VF-C12](VERIFIER_VERIFICATION_PLAN.md#L183) | Paired external(ctx,M) and internal(0x00\ | Pending. |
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
| [VF-A02](VERIFIER_VERIFICATION_PLAN.md#L237) | Challenge SampleInBall with first/last sign and position bytes, rejected candidates and SHAKE boundaries | Pending. |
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
