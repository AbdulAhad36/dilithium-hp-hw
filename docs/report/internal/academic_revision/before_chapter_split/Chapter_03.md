# Literature Review

A polynomial multiplier can finish early and still leave the signer waiting. Its next operand may still be emerging from a sampler, or the result of the previous multiplication may occupy the only available memory port. A similar problem arises in software when an intermediate array is too large to retain and has to be generated again. The development of Dilithium implementations reflects a succession of decisions about which values to keep, which operations to run together and when to move data.

## Scope and basis of comparison

This review follows the three operations developed in Chapter 2 from software implementations to complete FPGA systems. It includes designs that divide the work between a processor and programmable logic where the authors identify that division. An isolated transform or a multiplier shared between several cryptographic schemes cannot establish the cost of a Dilithium operation. Such results fall outside the comparison of complete systems.

The algorithm revision matters. The Round 3 submission and final ML-DSA retain much of the same polynomial arithmetic, but the message format, seed derivation and challenge processing changed [2], [20]. These changes affect the amount of data hashed and the sequence of values used during signing. The review retains each paper’s algorithm and parameter names. A reported result for Dilithium5 is evidence about that implementation. Reproducing the result for ML-DSA-87 would require a corresponding implementation of the final standard.

Three distinctions guide the interpretation of the measurements. The first concerns the work included in the timed interval. An accelerator may start with a decoded key in local memory or with a byte string that still requires conversion. The second is the workload. Signing time depends on the attempts made before acceptance, and verification can end at different checks. The third is the hardware included in the resource count. A circuit that checks signatures separately can have a different area and critical path from one that shares its multiplier with the signer.

## Software implementations

### From reference code to vector arithmetic

Ducas et al. developed Dilithium around integer polynomial arithmetic and a sampling procedure that avoided the need for a discrete Gaussian sampler [19]. The reference C implementation exposes the individual steps of the algorithm. The optimised implementation for processors supporting Advanced Vector Extensions 2 (AVX2) changes how many coefficients are processed together [18]. This distinction makes the C implementation useful for checking intermediate results even when another implementation provides a more appropriate performance baseline.

In the implementation described by Bai et al., vector registers hold several coefficients for the number theoretic transform. The processor applies a common arithmetic instruction to several butterfly operations. As the distance between butterfly partners changes, the implementation rearranges the coefficients so that subsequent instructions operate on the required pairs. Independent SHAKE streams can also advance together because a permutation applied to one state has no dependence on the contents of the others [20].

{ref:desktop} compares the two software paths on the same processor. The authors used an Intel Core i7-6600U with GCC 7.3.0 and reported 1,000 executions. The signed message was 32 bytes long. The table retains the distinction between the median and the arithmetic mean made in the original results.

{table:desktop} Round 3 Dilithium on Intel Skylake, processor cycles [20, Table 1]
| Parameter set | Code | Key generation, median | Signing, median | Signing, mean | Verification, median |
| Dilithium2 | C | 300,751 | 1,081,174 | 1,355,434 | 327,362 |
| Dilithium2 | AVX2 | 124,031 | 259,172 | 333,013 | 118,412 |
| Dilithium3 | C | 544,232 | 1,713,783 | 2,348,703 | 522,267 |
| Dilithium3 | AVX2 | 256,403 | 428,587 | 529,106 | 179,424 |
| Dilithium5 | C | 819,475 | 2,383,399 | 2,856,803 | 871,609 |
| Dilithium5 | AVX2 | 298,050 | 538,986 | 642,192 | 279,936 |

For Dilithium2, dividing the two mean signing counts gives 1,355,434 / 333,013 ≈ 4.07. At the same processor clock, a hardware accelerator would appear to offer a speedup about four times as large against C as against AVX2. The difference arises entirely from the choice of baseline. The original study also reports an AES variant. Its method of generating pseudorandom bytes differs from the SHAKE computation required here, so it is excluded from {ref:desktop}.

Within the AVX2 results, the Dilithium2 signing mean exceeds the median by 73,841 cycles. Long executions contribute to the mean even when more than half of the individual calls finish relatively quickly. This difference is important for a signing service that must keep up with a continuous stream of requests.

### Working memory on embedded processors

On a microcontroller, the lifetime of a polynomial can determine whether an implementation fits alongside the application. Retaining an expanded matrix can make subsequent attempts cheaper. Regenerating a row when it is needed releases space for other variables, but consumes processor time. The stack measurements published by the pqm4 project illustrate the size of this tradeoff for ML-DSA on Arm Cortex-M4 processors [23].

{table:embedded} ML-DSA-44 in the pqm4 benchmark tables [23]
| Implementation | Mean signing cycles | Signing stack (bytes) | Mean verification cycles | Verification stack (bytes) |
| clean | 7,925,955 | 51,976 | 2,063,096 | 36,308 |
| m4f | 3,943,121 | 44,816 | 1,421,623 | 8,912 |
| m4fstack | 8,927,957 | 5,020 | 2,873,608 | 2,584 |

The speed entries in {ref:embedded} cover 1,000 executions per implementation. Relative to m4f, the m4fstack variant uses 39,796 fewer bytes of signing stack and takes about 2.26 times as many signing cycles. The stack figure excludes application buffers held elsewhere in memory. The project updates its benchmark tables as the code changes, so these values refer to the entries consulted for this review. The comparison describes the two complete software variants. It cannot isolate the cost of regenerating any one polynomial.

The processor word length affects a different part of the calculation. Shin et al. [24] studied the 16 bit MSP430, where even a single reduced Dilithium coefficient occupies more than one register. A Keccak lane spans four processor words. The authors examined which rotations and data layouts reduced the number of instructions and temporary registers required. Their implementation generates the public matrix and mask as needed.

For Dilithium2 on the MSP430F67791, Shin et al. [24, Table 11] report approximately 105.4 million signing cycles in C and 63.9 million in assembly. The assembly version uses 18,172 bytes of signing stack against 17,148 bytes for C. The authors selected seeds that caused specific numbers of rejected attempts because repeated execution was expensive. The figures describe those selected cases. They cannot establish the distribution of signing times over random requests.

### Throughput across independent requests

Chen et al. used a graphics processor to expose parallelism both within a transform and across independent requests [25]. They arranged cooperating threads around shared memory for the transform and used low level integer instructions for modular multiplication. Their evaluation separates the transform benchmark from the complete key generation, signing and verification routines.

The authors report 644,632 Dilithium2 signatures per second on an NVIDIA RTX 4090. They took the median of ten executions, each containing multiple tasks. The reciprocal of this rate is approximately 1.55 µs per completion while the batch is being processed. Several signatures can be in progress at the same time. The reciprocal therefore gives no measurement of the delay experienced by a single isolated request. The distinction also applies to FPGA designs that begin work on another candidate before the current candidate has been accepted.

## Early hardware evaluation and processor support

### Choosing the hardware boundary

In the second round of the NIST process, Soni et al. [26] used high level synthesis to compare signature schemes under a common development flow. They considered key generation, signing and verification and checked outputs against known answers. Their Dilithium experiments compared the original loops with versions that replicated loop bodies or overlapped successive iterations in a pipeline.

Unrolling gave a small performance advantage over pipelining in their Dilithium experiments, with at least 10% additional area overhead according to the authors. The result illustrates a limitation of replication. If operations still share a dependency or an access to memory, adding arithmetic hardware leaves part of the execution time unchanged. Their early parameter sets also predate the Round 3 configuration used in much of the subsequent FPGA literature.

Zhou et al. [27] varied the division of labour on a Zynq-7000 XC7Z020. Starting from the Cortex-A9 software implementation, they moved polynomial arithmetic into programmable logic. They then compared two ways of accelerating Keccak. One used another hardware unit and the other used the processor’s NEON vector instructions.

{table:partition} Signing configurations on the same Zynq platform [27, Table 4]
| Polynomial arithmetic | Keccak | Reported time (ms) | Reported LUTs |
| Processor | Processor | 25.8 | 576 |
| FPGA | Processor | 15.6 | 2,620 |
| FPGA | FPGA | 15.1 | 6,253 |
| FPGA | Processor with NEON | 12.6 | 2,620 |

The most revealing change in {ref:partition} is the move from the second configuration to the third. Adding 3,633 lookup tables (LUTs) saved 0.5 ms in the reported signing time. Using NEON instead saved 3.0 ms relative to the second configuration. Here the processor could accelerate Keccak locally, avoiding the need to pass its inputs and outputs across the interface.

### Fixed keys and the cost of data conversion

Wang et al. [28] placed the main Dilithium computation in programmable logic while the Arm processor handled preparation and conversion of the results. They built individual modules for the three operations and a combined module for each security level. The combined module reached 159 MHz. The authors attributed the lower frequency relative to the individual modules mainly to increased interconnect delay.

Their Level 2 combined module used 18,558 LUTs. It required 7,757 cycles for key generation, 52,038 for signing and 7,675 for verification. The authors averaged 1,000 executions with random inputs. For signing and verification they retained the same key pair, allowing matrix expansion and the transforms of the secret polynomials to be performed in advance. Verification used valid signatures. Packing and unpacking on the processor fall outside the hardware counts.

These choices suit a processor repeatedly using the same key. A system serving several users may instead change keys between consecutive requests. Its performance depends on how often the prepared state can be reused, how long a replacement takes and whether that replacement can overlap another operation.

### Organising transfers around the calculation

Mao et al. [29] took a configurable approach. A Cortex-A9 controlled hardware for transforms, pointwise arithmetic and SHAKE. The layout of a matrix in external memory affected the order in which the hardware could receive it. Reading a column from a matrix stored by rows can require several short transfers. The authors used buffering and arranged the computation around direct memory access so that transfers could proceed while arithmetic was active.

For their XC7Z020 system, the processor and hardware ran at 666 and 150 MHz respectively. The authors report 1.1, 2.3 and 1.1 ms for Dilithium2 key generation, signing and verification. Their programmable logic count of 13,128 LUTs includes the accelerator, transfer circuitry and memory interface [29, Table 9]. The times and resources cover a different boundary from the hardware module measurements in Wang et al. Converting the system times to cycles using only the 150 MHz clock would incorrectly assign processor work to the FPGA.

The progression from these systems to complete hardware cores removes many transfers across the processor interface. It also moves responsibility for unpacking, intermediate storage, scheduling and the return of results into the fabric. The cost of coordinating those functions becomes part of the design.

## Complete FPGA architectures

### Overlapping successive signing attempts

After a signing attempt fails, the signer can reuse part of the work. The first attempt needs a prepared key and a digest of the message. If the candidate fails a check, both values remain useful. The signer draws a fresh mask and repeats only the work that depends on it. The time between successive attempts can therefore be much shorter than the time taken to produce the first candidate.

Beckwith, Nguyen and Gaj [30] went a step further. In their two stage signing pipeline, the first stage can start another candidate while the second stage is still checking its predecessor. If the earlier candidate succeeds, the later work is discarded. If it fails, part of the next attempt is already complete. This arrangement favours workloads in which several attempts are common. It requires storage for values that belong to different candidates at the same time.

Their combined Virtex UltraScale+ implementation at 256 MHz required 10,945 cycles in the best Level 2 signing case and 29,876 cycles on average. It used 53,907 LUTs, 16 digital signal processing (DSP) blocks and 29 block RAMs. The authors identified the interconnect around shared Keccak units as a limit on the clock frequency. Even with independent arithmetic units, the wires and selectors that connect them to a shared source can determine how fast the complete circuit runs.

### Reusing the key and scheduling the matrix

C. Zhao et al. [31] considered how much useful work a smaller set of units could perform. Each row of the public matrix supplies a sequence of products. Once a product has been added to the running sum, the corresponding matrix polynomial can be replaced. Generating the matrix as the calculation proceeds reduces the space needed to hold it. The risk is that the multiplier finishes one product before the sampler has supplied the next.

The authors divided the work of a signing attempt into parts that could proceed concurrently. At Level 5 they estimated about 24,500 cycles for the loop without this division and 15,800 with it. The implementation supported all three levels on an XC7Z020, using 29,998 LUTs, 10 DSP blocks and 11 block RAMs at 96.9 MHz. Keccak accounted for approximately 53% of the LUTs. In this design, reducing the storage for the matrix left the cost of generating it particularly visible.

{table:keys} Effect of retaining the signing key, in clock cycles [31, Table 4]
| Level | Key generation, mean | Signing, minimum with same key | Signing, mean with same key | Signing, mean with new key | Valid verification, mean |
| 2 | 4,172 | 8,361 | 28,091 | 31,600 | 4,422 |
| 3 | 5,851 | 11,399 | 44,706 | 49,496 | 6,181 |
| 5 | 8,765 | 15,790 | 48,996 | 55,321 | 9,039 |

The authors based {ref:keys} on 10,000 simulations, excluded message input time and included only valid signatures in the verification average. At Level 5, changing the key raised the reported signing mean by 6,325 cycles. With the key retained, the difference between the minimum and the mean was 33,206 cycles. The first difference concerns how the key is supplied. The second reflects the variability that remains even when the key stays in place. A single signing figure would conceal this distinction.

### Arithmetic resources and clock frequency

A small arithmetic unit is a reasonable choice when programmable logic is scarce. Gupta et al. [32] implemented the three operations for Dilithium5 with two butterfly units. They also reduced the work needed to separate a coefficient into its high and low parts. At this level the high part has only 16 possible values. Storing the corresponding multiples of the rounding interval allows a selection and subtraction to replace a general multiplication.

On the Artix-7 XC7A200T with speed grade 2, the circuit used four DSP blocks and 35 block RAMs. At 163 MHz the authors report 387 µs for key generation, 699 µs for a signature accepted on the first attempt and 416 µs for verification. The small multiplier count comes with substantial storage and a longer arithmetic schedule. The 699 µs result describes a successful first attempt, so it cannot be used as a mean over signing requests.

Li et al. [33] pursued a different balance. Their processor decodes instructions while earlier operations are in progress. A modular multiplier splits the operands into smaller parts and combines their partial products using the Karatsuba method. Dividing this calculation across three pipeline stages allows a new pair of operands to enter before the preceding result is ready.

Their results also isolate the effect of clock frequency. The authors report approximately 55,200 cycles for mean Level 5 signing on both Artix-7 and Zynq UltraScale+. The authors averaged 1,000 simulations. At 130 MHz those cycles take about 425 µs. At 300 MHz they take 184 µs. The algorithm follows the same schedule on the two devices. Attributing the time difference to an improvement in the signing algorithm would therefore be misleading.

### Choosing the multiplier to suit its operands

The matrix and the challenge have very different coefficient patterns. Most entries of a challenge polynomial are zero, and each remaining entry is either 1 or −1. Multiplication by one such entry amounts to shifting a copy of the other polynomial and either adding or subtracting it. Coefficients that wrap past the end change sign because the polynomial arithmetic uses x²⁵⁶ = −1. The zero entries contribute nothing.

H. Zhao et al. [34] used this property to build a separate multiplier for products involving the challenge. They retained the number theoretic transform (NTT) for the dense matrix products. This choice avoids transforming both operands of every challenge product and then transforming the result back. It also commits part of the device to a circuit that has little work during matrix multiplication.

For their Artix-7 implementation, the authors report 30,304 LUTs, 16 DSP blocks and 28 block RAMs at 119 MHz. At Level 5 the signing count rose from about 20,700 to 27,600 cycles when key preparation was included. Verification rose from 4,200 to 11,500 cycles. The lower verification count applies where the public key has already been prepared. It would be an unsuitable estimate for a device that receives a new public key with every signature.

### Keeping the transform supplied with data

At the start of one transform stage, a butterfly may need two coefficients stored far apart. At a later stage it needs neighbours. Even when each butterfly can accept a pair every clock, the memory system must present the right pairs together. Cui et al. [35] used several parallel paths with different delays and switches between them. A coefficient arriving early waits in a delay element until its partner reaches the appropriate path. This arrangement is known as a multipath delay commutator.

Their Artix-7 design used 52,888 LUTs, 38 DSP blocks and 11 block RAMs. At 191 MHz the reported Level 5 counts of 11,800, 54,700 and 12,500 cycles correspond to approximately 61.8, 286.4 and 65.4 µs for key generation, signing and verification. The high degree of arithmetic parallelism increases the demand for DSP blocks. The relatively small block RAM count illustrates how much the storage requirement depends on where coefficients wait between stages.

Nguyen and Nguyen [36] connected butterfly units in a two by two arrangement so that results could pass directly between adjacent stages. Their implementation on Versal Premium reached 328 MHz with eight DSP blocks and 29 block RAMs. The clock rate belongs to a different FPGA family. The transferable design idea is the reduction in intermediate memory traffic when the next stage consumes a result directly.

ParaPM, developed by Y. Zhao et al. [37], separates transform operations from multiplication of corresponding coefficient pairs. Several multipliers can then work on products of the same challenge with different secret vectors. For Level 2 on Artix-7, the authors report 151 MHz for the transform module and 134 MHz for the full design, which uses 44 DSP blocks. At 4,400 cycles, key generation takes approximately 32.8 µs at the system clock. Using the isolated transform frequency would incorrectly predict 29.1 µs. The difference illustrates why the timing of the integrated design is needed even when the arithmetic itself has been characterised separately.

## LightHD and recent ML-DSA designs

### Coordinating two Keccak cores in LightHD

A sampler needs a steady supply of bytes. Keccak produces these bytes in blocks, with an interval between blocks while it updates its internal state. A second core can fill part of this interval, provided the sampler knows which calculation each incoming word belongs to.

Ni et al. [17] staggered the work of two Keccak cores in LightHD. The two streams share the logic that extracts coefficients. For the public matrix, a 64 bit word holds two complete 24 bit candidates and leaves 16 bits towards the next candidate. The following word completes that candidate and supplies two more. A third word brings the total to eight. If a word from the other core intervenes, the extractor must retain the unused bits and the count of accepted coefficients for the first stream. Keeping those values separately lets the sampler alternate between streams without duplicating the whole extraction circuit.

For a calculation requiring four output blocks, the authors modelled 210 cycles for one sampling job in the earlier arrangement and 296 cycles for two interleaved jobs. The latter gives 148 cycles per job when both cores have work. A single job can still span more than 148 cycles. The advantage comes from using one core during an interval that the other leaves free.

The usefulness of this extra supply depends on the space available downstream. During key generation, LightHD interleaves the generation of matrix entries with the sampling of the second secret vector. A slot in matrix memory can then be reused after the arithmetic unit has consumed its previous contents. The authors also allow the first transform to start while other secret polynomials are still being sampled. At Level 5 they report a start about 380 cycles earlier than in a schedule that waits for all the secrets. The effect on completion time depends on which subsequent operations can also start earlier.

### Reducing the work of a secret transform

The small coefficients of a secret polynomial permit another saving. A butterfly in the first transform stage receives only a limited set of possible input pairs. LightHD stores the possible results and selects the appropriate pair during sampling. A regrouping circuit presents those results in the order required by the second stage. The ordinary butterfly pipeline can then start at that stage.

The authors report 235 cycles for this transform, a reduction of 11.7%. Regrouping costs 104 LUTs, with another 84 LUTs per butterfly for selection [17, Fig. 6]. The limited range of the secret coefficients makes the lookup practical. A mask used in signing has a much wider range, so the same saving cannot be assumed for every forward transform.

{table:light} LightHD results on Artix-7 at 212.8 MHz, in thousands of cycles [17, Table III]
| Level | Key generation | Signing, best | Signing, mean | Verification |
| 2 | 4.2 | 12.2 | 41.4 | 5.5 |
| 3 | 6.4 | 17.8 | 68.6 | 8.2 |
| 5 | 10.6 | 25.6 | 82.9 | 12.4 |

The architecture separates the signer, which also generates keys, from the verifier. The 20,623 LUTs, 13,854 flip flops, eight DSP blocks and 12 block RAMs reported for the signer cover the first two operations in {ref:light}. The verification column gives the cost in cycles of checking a signature on the verifier. The paper gives a separate frequency of 178.6 MHz for an XC7A200T of speed grade 2. The 212.8 MHz entry should therefore be kept distinct from that result.

At Level 5 the mean signing count is more than three times the best count. The authors identify additional polynomial units and overlap between two stages of the rejection loop as possible extensions. The first would increase arithmetic capacity. The second would let the signer start the next candidate while the checks on the current one are still in progress, as in the earlier scheduling work of Beckwith et al.

### Matching the sampler to the transform in PALS

Two units can produce and consume exactly the same number of coefficients per clock and still require a buffer between them. The sampler produces coefficients as they are accepted, whereas the transform requires particular pairs. Writing a polynomial into memory and reading it back in a different order solves the ordering problem at the cost of a delay before processing can resume.

Sun, Wang and Ikeda [16] used a circuit in PALS that changes the order while coefficients are moving between stages. In the key generation example in their Fig. 2, work on the second polynomial begins 42 cycles earlier. This is a local saving at one transfer. Counting it again at every transfer would assume that the same wait occurs each time and that none of it overlaps useful work.

The PALS implementation on Artix-7 uses 33,799 LUTs, 40 DSP blocks and 16 block RAMs at 103 MHz. Across 50 tests, their Level 5 signing result averages approximately 32,100 cycles, or 312.0 µs as reported. Cui et al. report more signing cycles at the same level, yet their 191 MHz implementation takes 286.4 µs [35]. The two studies use different designs and test conditions. Their figures illustrate how clock frequency can reverse the ordering suggested by cycle count alone.

### Scheduling a complete ML-DSA core

Norga, Kundu and Verbauwhede describe ML-DSA-OSH in a full technical report [38] and a conference publication [39]. The full version documents a combined implementation that selects the parameter set at run time. The authors checked the deterministic signing variant using test vectors from NIST’s Automated Cryptographic Validation Protocol. Deterministic signing fixes the additional randomness, so a given key and message can be checked against an exact expected signature.

In signing, the public matrix and the transformed mask arrive through different paths. Matrix sampling can finish first at one parameter set, while the mask transform takes longer at another. The controller starts multiplication as soon as the required operands are available. The arrangement removes a wait that the authors identified for the medium and high security parameter sets.

{table:osh} ML-DSA-OSH on ZCU102, clock cycles at a 230 MHz constraint [38, Table III]
| Parameter set | Key generation | Signing, mean | Verification |
| ML-DSA-44 | 4,872 | 24,283 | 6,637 |
| ML-DSA-65 | 8,291 | 32,800 | 9,730 |
| ML-DSA-87 | 14,033 | 37,592 | 14,642 |

The combined design in {ref:osh} uses 54,942 LUTs, 29,309 flip flops, 16 DSP blocks and 29 block RAMs. The authors specify a clock constraint of 230 MHz on Zynq UltraScale+. That constraint describes the conditions of the implementation. It does not establish the maximum frequency attainable on an Artix-7 device.

The most useful comparison with LightHD concerns when an operation may begin. LightHD brings forward the first secret transform by releasing data as it becomes available. ML-DSA-OSH applies the same principle where two different operations supply a multiplication. In both cases the controller needs to know which individual values are ready. A single signal announcing that an entire phase has finished would lose that opportunity.

## Research gap

A faster sampler can fill its available memory sooner. A faster multiplier can spend longer waiting for its next operands. The question left open by the studies in {ref:gap} is how much of the gain within each unit survives when all three operations share arithmetic and storage under the same input and output conditions.

{table:gap} Design choices and their consequences for the evaluation
| Published observation | Cost or limitation | Evidence needed for the shared core |
| Reusing a prepared key reduces signing time [31], [34]. | A new key may require decoding and additional transforms. | State the input format and when the cycle counter starts. |
| A second candidate can begin during checks on the first [30]. | Work may be discarded. Several attempts can still dominate latency. | Relate signing cycles to the attempt count and report both best and mean time. |
| Interleaving and reordering reduce waits [16], [17]. | A full buffer or a busy memory port can delay the next operation. | Trace when data become available and when the next unit actually consumes them. |
| Verification can finish early [31]. | The proportion of invalid inputs affects the mean. | Identify the workload and distinguish valid inputs from the complete test set. |
| Sharing changes the hardware boundary [17], [38]. | A signer and a combined core include different functions. | Report the operations included in each area figure and the device used for timing. |

The interval between producing a polynomial and consuming it is particularly important in signing, where the same delay can recur on each attempt. Starting the next calculation earlier also creates a verification problem. A discarded candidate must leave no partial response or hint in the signature eventually returned. Checking the order of transfers alongside the final signature helps locate such errors.

C. Zhao et al. [31] and Cui et al. [35] also consider protection against physical attacks. Functional tests cannot establish resistance to information leakage through power consumption or to deliberately injected faults. Both require separate experiments.

Chapter 4 examines the shared datapath, the time taken by each operation and the verification of their interactions. The software results in Section 3.2 support a numerical comparison where the algorithm, inputs and timing boundaries are comparable.

## References

[2] National Institute of Standards and Technology, “Module-Lattice-Based Digital Signature Standard,” FIPS 204, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.204

[16] P. Sun, Q. Wang, and M. Ikeda, “PALS: A High-Speed ML-DSA Hardware Accelerator with Enhanced Pipeline on FPGA,” in Proc. IEEE Int. Conf. Integrated Circuits, Technologies and Applications (ICTA), 2025, pp. 141–142. https://doi.org/10.1109/ICTA68203.2025.11330133

[17] Z. Ni, A. Khalid, Z. Zhang, Y. Cui, W. Liu, and M. O’Neill, “LightHD: A Lightweight and High-Performance Hardware Accelerator of CRYSTALS-Dilithium,” IEEE Trans. Comput., vol. 75, no. 5, pp. 2007–2019, May 2026. https://doi.org/10.1109/TC.2026.3666457

[18] CRYSTALS team, CRYSTALS-Dilithium, reference and AVX2 implementations. Local reference directory, Git tree 91865ef1cd9d166effdbad6f0ba5f398e1b5103c. Upstream repository accessed 14 Dec. 2026. https://github.com/pq-crystals/dilithium

[19] L. Ducas, E. Kiltz, T. Lepoint, V. Lyubashevsky, P. Schwabe, G. Seiler, and D. Stehlé, “CRYSTALS-Dilithium: A Lattice-Based Digital Signature Scheme,” IACR Trans. Cryptogr. Hardw. Embed. Syst., vol. 2018, no. 1, pp. 238–268, 2018. https://doi.org/10.13154/tches.v2018.i1.238-268

[20] S. Bai, L. Ducas, E. Kiltz, T. Lepoint, V. Lyubashevsky, P. Schwabe, G. Seiler, and D. Stehlé, “CRYSTALS-Dilithium: Algorithm Specifications and Supporting Documentation,” version 3.1, Feb. 2021. https://pq-crystals.org/dilithium/data/dilithium-specification-round3-20210208.pdf

[23] pqm4 contributors, “pqm4 benchmark results,” Speed Evaluation and Stack Usage, digital signature tables, accessed 14 Dec. 2026. https://github.com/mupq/pqm4/blob/master/benchmarks.md

[24] D. Shin, Y. Kim, A. Khalid, M. O’Neill, and S. C. Seo, “Optimized Implementations of Keccak, Kyber, and Dilithium on the MSP430 Microcontroller,” Cryptology ePrint Archive, Report 2026/235, 2026. https://eprint.iacr.org/2026/235

[25] Z. Chen, W. He, J. Wu, J. Liu, B. Xu, X. Bian, and Z. Liu, “An Optimized GPU-based Acceleration of CRYSTALS-Dilithium,” in Proc. IEEE ICASSP, 2025, pp. 1–5. https://doi.org/10.1109/ICASSP49660.2025.10890327

[26] D. Soni, K. Basu, M. Nabeel, and R. Karri, “A Hardware Evaluation Study of NIST Post-Quantum Cryptographic Signature Schemes,” Second NIST PQC Standardization Conference, 2019. https://csrc.nist.gov/presentations/2019/a-hardware-evaluation-study-of-nist-pqc-signature

[27] Z. Zhou, D. He, Z. Liu, M. Luo, and K.-K. R. Choo, “A Software/Hardware Co-Design of Crystals-Dilithium Signature Scheme,” ACM Trans. Reconfigurable Technol. Syst., vol. 14, no. 2, Art. 11, June 2021. https://doi.org/10.1145/3447812

[28] T. Wang, C. Zhang, P. Cao, and D. Gu, “Efficient Implementation of Dilithium Signature Scheme on FPGA SoC Platform,” IEEE Trans. VLSI Syst., vol. 30, no. 9, pp. 1158–1171, 2022. https://doi.org/10.1109/TVLSI.2022.3179459

[29] G. Mao, D. Chen, G. Li, W. Dai, A. I. Sanka, Ç. K. Koç, and R. C. C. Cheung, “High-performance and Configurable SW/HW Co-design of Post-quantum Signature CRYSTALS-Dilithium,” ACM Trans. Reconfigurable Technol. Syst., vol. 16, no. 3, Art. 44, June 2023. https://doi.org/10.1145/3569456

[30] L. Beckwith, D. T. Nguyen, and K. Gaj, “High-Performance Hardware Implementation of CRYSTALS-Dilithium,” in Proc. Int. Conf. Field-Programmable Technology (ICFPT), 2021, pp. 1–10. https://doi.org/10.1109/ICFPT52863.2021.9609917

[31] C. Zhao, N. Zhang, H. Wang, B. Yang, W. Zhu, Z. Li, M. Zhu, S. Yin, S. Wei, and L. Liu, “A Compact and High-Performance Hardware Architecture for CRYSTALS-Dilithium,” IACR Trans. Cryptogr. Hardw. Embed. Syst., vol. 2022, no. 1, pp. 270–295, 2022. https://doi.org/10.46586/tches.v2022.i1.270-295

[32] N. Gupta, A. Jati, A. Chattopadhyay, and G. Jha, “Lightweight Hardware Accelerator for Post-Quantum Digital Signature CRYSTALS-Dilithium,” IEEE Trans. Circuits Syst. I, vol. 70, no. 8, pp. 3234–3243, 2023. https://doi.org/10.1109/TCSI.2023.3274599

[33] X. Li, J. Lu, D. Liu, A. Li, S. Yang, and T. Huang, “A High Speed Post-Quantum Crypto-Processor for Crystals-Dilithium,” IEEE Trans. Circuits Syst. II, vol. 71, no. 1, pp. 435–439, Jan. 2024. https://doi.org/10.1109/TCSII.2023.3304416

[34] H. Zhao, C. Zhao, W. Zhu, B. Yang, S. Wei, and L. Liu, “Sparse Polynomial Multiplication-Based High-Performance Hardware Implementation for CRYSTALS-Dilithium,” in Proc. IEEE HOST, 2024, pp. 150–159. https://doi.org/10.1109/HOST55342.2024.10545379

[35] Y. Cui, J. Zhong, B. Wang, T. Xu, C. Wang, and W. Liu, “High-Performance Hardware Implementation of Crystals-Dilithium Based on Improved MDC-NTT,” IEEE Trans. Comput., vol. 74, no. 9, pp. 2896–2908, 2025. https://doi.org/10.1109/TC.2025.3576934

[36] H. Nguyen and T. T. Nguyen, “Area-Time Efficient Hardware Design for CRYSTALS-Dilithium,” in Proc. IEEE MWSCAS, 2025, pp. 907–911. https://doi.org/10.1109/MWSCAS53549.2025.11244431

[37] Y. Zhao, G. Du, X. Wang, Y. Yin, D. Zhang, and Z. Li, “ParaPM: Efficient Hardware Accelerator for Postquantum Signature With High-Performance Polynomial Multiplier,” IEEE Trans. VLSI Syst., vol. 34, no. 6, pp. 1857–1866, June 2026. https://doi.org/10.1109/TVLSI.2026.3678026

[38] Q. Norga, S. Kundu, and I. Verbauwhede, “ML-DSA-OSH: An Efficient, Open-Source Hardware Implementation of ML-DSA (Full Version),” Cryptology ePrint Archive, Report 2025/2337, 2025. https://eprint.iacr.org/2025/2337

[39] Q. Norga, S. Kundu, and I. Verbauwhede, “ML-DSA-OSH: An Efficient, Open-Source Hardware Implementation of ML-DSA,” in Proc. Design, Automation and Test in Europe (DATE), 2026. https://doi.org/10.23919/DATE69613.2026.11539720
