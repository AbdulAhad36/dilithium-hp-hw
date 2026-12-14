# Thesis source register

**Initial inspection on 13 December 2026.** The [fingerprint list](EVIDENCE.sha256) gives repository paths and SHA256 hashes for 37 local PDF files and 18 project records. The 37 files include one duplicate pair. P numbers are stable working identifiers. Assign final citation numbers in order of first use.

## Chapter 1 source audit

Checked on 13 December 2026. Bracketed numbers refer to the [chapter review draft](CHAPTER_01.md#references). The links identify the standards, original texts or publisher records. PDF sheet numbers count from one.

| Draft reference | Source and locator | Where used and what it supports |
|---|---|---|
| [1] | [RFC 9124](https://www.rfc-editor.org/rfc/rfc9124.html), §§3.2, 3.13, 3.15, 4.3.1 and 4.3.4 | 1.1 and 1.4. Manifest signature, image digest, update authority and sequence number policy. Firmware serves as an illustration. |
| [2] | [FIPS 204](https://doi.org/10.6028/NIST.FIPS.204), printed pp. 1, 16–19, 24–27, Table 1 and Algorithm 7. [NIST planning note](https://csrc.nist.gov/pubs/fips/204/final), 31 July 2026. | 1.1, 1.2, 1.5 and 1.6. Signature purpose, supported parameter sets, SHAKE use and signing retries. The chapter uses no loop bound or expected retry count affected by the listed potential revisions. |
| [3] | [FIPS 197 update 1](https://doi.org/10.6028/NIST.FIPS.197-upd1), §§1 and 5 | 1.2. AES specifies a symmetric block cipher. |
| [4] | [NIST SP 800-38D](https://doi.org/10.6028/NIST.SP.800-38D), §5.2.1 | 1.2. GCM inputs, associated data, ciphertext and tag. |
| [5] | [FIPS 202](https://doi.org/10.6028/NIST.FIPS.202), §§1, 4 and 6, Appendix A | 1.2 and 1.5. Keccak permutation, absorption and squeezing, digest lengths, SHAKE and the dependence of effective security strength on output length. |
| [6] | [NIST SP 800-38B](https://doi.org/10.6028/NIST.SP.800-38B), §§1 and 6 | 1.2. CMAC generates and verifies a tag under a symmetric key. |
| [7] | [FIPS 203](https://doi.org/10.6028/NIST.FIPS.203), §§1, 3.2, 6–8, Algorithm 18 and Table 3 | 1.2 and 1.5. ML-KEM lineage, encapsulation and decapsulation, ciphertext recheck and fallback key, parameter sets and 32 byte shared key. |
| [8] | [FIPS 186-5](https://doi.org/10.6028/NIST.FIPS.186-5), §1 and §§5–7 | 1.3. Approved signature algorithms and restriction of legacy DSA to existing signature verification. |
| [9] | [RFC 5280](https://www.rfc-editor.org/rfc/rfc5280.html#section-6), §§4.1.2 and 6.1 | 1.3. Certificate details, signature, path validation and trust anchor. |
| [10] | [NIST SP 800-56A Rev. 3](https://doi.org/10.6028/NIST.SP.800-56Ar3), §5.7.1 | 1.3. Finite field and elliptic curve Diffie–Hellman primitives. |
| [11] | [Shor, SIAM J. Comput.](https://doi.org/10.1137/S0097539795293172), pp. 1484–1509. [Author version](https://arxiv.org/pdf/quant-ph/9508027), abstract and §§1, 5, 6. | 1.4. Quantum factoring and discrete logarithms with polynomial scaling. |
| [12] | [NIST IR 8105](https://doi.org/10.6028/NIST.IR.8105), printed pp. 1–3 | 1.4 and 1.5. Relevance to existing public key cryptography, migration rationale and confidentiality horizon. |
| [13] | [Grover, STOC](https://doi.org/10.1145/237814.237866), pp. 212–219. [Author version](https://arxiv.org/pdf/quant-ph/9605043), summary and search procedure. | 1.4. Square root query scaling in ideal unstructured search. |
| [14] | [NIST IR 8545](https://doi.org/10.6028/NIST.IR.8545), §1 and Table 1, printed pp. 1–2 | 1.5. December 2016 call, July 2022 selection, August 2023 drafts and August 2024 final standards. |
| [15] | [FIPS 205](https://doi.org/10.6028/NIST.FIPS.205), §§1, 2 and 11, Table 2 | 1.5. SLH-DSA lineage, hash functions, trees, stateless operation and parameter choices. |
| [16] | [NIST selected algorithms](https://csrc.nist.gov/projects/post-quantum-cryptography/post-quantum-cryptography-standardization/selected-algorithms), selected KEM and signature tables | 1.5. Submission to standard mapping and Falcon's forthcoming status. |
| [17] | [NIST IR 8413-upd1](https://doi.org/10.6028/NIST.IR.8413-upd1), §§4.1.1 and 4.4.1–4.4.3, printed pp. 27–29 and 43–48 | 1.5. Candidate problem families, operating principles, numerical demands of Falcon and diversification through SPHINCS+. |
| [18] | [NIST FIPS 206 status presentation](https://csrc.nist.gov/presentations/2025/fips-206-fn-dsa-falcon), Sept. 2025, slide 3 | 1.5. Planned FN-DSA name and role of the FFT in sampling. Current publication status comes from [16]. |
| [19] | P29, local original PALS PDF, sheet 1, §§I–II and Figs. 1–2. [Conference record](https://epapers2.org/icta2025/ESR/paper_details.php?paper_id=9301). | 1.6. Data reordering and pipeline interruptions. No comparative metric from the paper is quoted in Chapter 1. |
| [20] | P32, local original LightHD PDF, sheet 1, abstract and introduction, printed p. 2007. [IEEE record](https://xplorestaging.ieee.org/document/11405430). | 1.6. Coordination of Keccak, sampling and polynomial arithmetic as an existing architectural response. |

The thesis scope in §1.6 comes from the author's direction, the proposal and the live hardware. Checked [operation ownership and controller instances](../../../src/controller/dilithium.sv#L109), the [datapath](../../../src/controller/datapath/datapath.sv#L74), the [core specification](../../dilithium_docs/design/SPECIFICATION.md), and the [verification guide](../../dilithium_docs/verification/DILITHIUM_VERIFICATION.md). The [research gap notes](../research_gap.text) describe an earlier integration stage and inform the motivation. The chapter describes the present integrated core. Quantitative comparisons and coverage claims await their own evidence checks.

## Chapter 2 source audit

Checked on 14 December 2026. The numbers below belong to the [standalone Chapter 2 draft](CHAPTER_02.md#references). Use the section and table locators during final assembly.

| Draft reference | Source and locator | Supported material |
|---|---|---|
| [1] | Ducas et al., [original TCHES article](https://pq-crystals.org/dilithium/data/dilithium-20180114.pdf), pp. 238–268, §§1.2, 3 and 5.6, Table 1 on p. 242 | 2.1–2.3 and 2.5–2.6. Original scheme, masking and rejection, integer AVX2 and historical NTT performance. The roughly 1,500 and 3,200 cycles are the table's 1.5 and 3.2 thousand cycles on an Intel i7-4770. They describe transforms on the historical design and do not represent complete ML-DSA operation times. |
| [2] | [FIPS 204](https://doi.org/10.6028/NIST.FIPS.204), §§2.4–2.5, 3, 4–7, Tables 1–2, Algorithms 1–8, 29–40 and Appendix D | 2.1–2.4 and 2.6. Ring, parameter sets and sizes, version differences, operations, encodings, transform and sampling functions. Table 2 in the chapter transposes selected standard parameters. Matrix entries are calculated as k × ℓ. The six displayed equations cover the ring, the public key relation, its split, the signing response and both forms of the verification calculation. |
| [3] | P05, [Dilithium version 3.1](https://pq-crystals.org/dilithium/data/dilithium-specification-round3-20210208.pdf), cover, §§5.7 and 6, Table 1 | 2.1 and 2.5. February 2021 version, earlier parameter encodings and scalar versus vector implementation references. |
| [4] | [NIST workbook](fips-204-potential-updates.xlsx), sheet rows 16–17, 20 and 27, updated 31 July 2026. [Official publication record](https://csrc.nist.gov/pubs/fips/204/final) | 2.1 and 2.4. NTT evaluates the polynomial once at each root. Internal functions consume M′. The challenge hash places μ before encoded high coefficients. NIST's proposed corrected repetitions are 4.36, 5.14 and 3.91. The proposed 821 minimum for the optional iteration limit is separate from measured retries and is not asserted as a checked implementation property. |
| [5] | Jackson, Miller and Wang, [EUROCRYPT 2024](https://doi.org/10.1007/978-3-031-58751-1_15), [author version](https://arxiv.org/abs/2312.16619v2), abstract and security statement | 2.2. MLWE, MSIS, SelfTargetMSIS and conditional security reduction in the quantum random oracle model. The result describes particular conditions and parameter sets. |
| [6] | [FIPS 202](https://doi.org/10.6028/NIST.FIPS.202), §§3–6, printed pp. 9–21 | 2.3. Keccak state and rates, sponge absorption and squeezing, and SHAKE. |
| [7] | [CRYSTALS software repository](https://github.com/pq-crystals/dilithium) and the local [reference C](../../../dilithium-sw-model/ref/sign.c), [AVX2 Sign](../../../dilithium-sw-model/avx2/sign.c), [AVX2 polynomial sampling](../../../dilithium-sw-model/avx2/poly.c) and [adapter](../../../dilithium-sw-model/golden/bridge.c) | 2.5. Readable C reference, vectorised arithmetic, four SHAKE streams, matrix row generation and the local adapter's explicit inputs. No benchmark or upstream commit identity is inferred for the local copy. |
| [8] | Kannwischer, Rijneveld, Schwabe and Stoffelen, [pqm4 paper](https://csrc.nist.gov/CSRC/media/Events/Second-PQC-Standardization-Conference/documents/accepted-papers/kannwischer-pqm4.pdf), §§2 and 3.2, PDF sheets 3–6 | 2.5. Cortex-M4 measurement framework and earlier Dilithium versions evaluated in 2019. |
| [9] | [pqm4 benchmark tables](https://github.com/mupq/pqm4/blob/master/benchmarks.md), ML-DSA-44, 65 and 87 entries | 2.5. Current availability of ML-DSA measurements and speed or stack variants. Pin a benchmark revision and methodology before using the data for numerical comparison. |

The descriptions of supported inputs were checked against the [core specification](../../dilithium_docs/design/SPECIFICATION.md), [top level length and mode checks](../../../src/controller/dilithium.sv#L148), and the [operation flow](../../dilithium_docs/design/PROCESS_FLOW.md). The [diagram source](figures/operations.drawio) shows the conceptual dependencies from Algorithms 6–8. The detailed hardware schedule belongs to Chapter 4.

### Explanatory examples in the 14 December revision

The release numbers 11, 12 and 13 and the context “firmware” are illustrative. They are not test vectors or observations from a deployment. Chapter 1 [1] supports the distinction between an image digest and a manifest sequence number. The version edit in Chapter 2 changes the signed message, leaving the original signature intact.

| Location | Basis and checks |
|---|---|
| 1.2 | SHA3-256 illustration, using Chapter 1 [5]. Reproduce the first four bytes in Python with `hashlib.sha3_256(b"Version 12").hexdigest()[:8]` and the same expression with 13. Results are `8ce2ec0f` and `4a702535`. These are hashes of two ten byte strings, not signature measurements or the internal ML-DSA hash. |
| 1.3 and 1.4 | 17 × 23 = 391. The example for [13] uses the square root of 1,000,000 = 1,000 to illustrate scaling. It is not an exact query count or an estimate of practical attack time. |
| 2.1 and 2.2 | The eight ASCII bytes of “firmware” illustrate the context length [2], [4]. Table 1 is an original arithmetic example. With public multiplier 5, secret 3, temporary value 4 and assumed challenge 2, the response is 10 and the check gives 5 × 10 − 2 × 15 = 20. This illustrates cancellation only. Chapter 2 [2], Tables 1 and 2, and Algorithm 6 support the matrix sizes and public key calculation. The three matrix sizes are 4 × 4, 6 × 5 and 8 × 7. |
| 2.3 and 2.4 | 56 × 256 = 14,336 positions. A 23 bit candidate has maximum 8,388,607. The accepted maximum is q − 1 = 8,380,416. Evaluating the sample product at 1 gives 5 × 9 = 45. The public key split example uses 2 × 8,192 + 3 = 16,387. See Chapter 2 [2], Table 1 and Algorithms 6 to 8, 29 to 40. Table 4 in the draft indexes the operations after the walkthrough. |
| 2.3 | The decimal draw, polynomial product and rounding examples illustrate the ideas with small integers. Among 0 through 15, both 0 and 10 end in 0. The linear coefficient of the example product is 10 + 12 = 22. Rounding 44 and 46 to tens gives 40 and 50. These examples do not set ML-DSA parameters. |
| 2.4 | Chapter 2 [2], Table 1 and Algorithms 6 to 8, printed pp. 23–27, PDF sheets 33–37. The key split uses d = 13. The commitment is w₁, the high part of w. Substitution into the verification equation cancels c A s₁. Table 3 groups the four acceptance conditions from Algorithm 7. The illustrative mask interval shifted by +1 and −1 gives [−4, 6] and [−6, 4]. Their intersection is [−4, 4]. See [4] for the proposed attempt counts. |

| Sampled file | SHA256 at Chapter 2 review |
|---|---|
| NIST FIPS 204 potential updates workbook | `5bc93ce63bc647e6d1d456cb2d3a171426c15aca4a7a0e0edd40d08b7a34c793` |
| `dilithium-sw-model/ref/sign.c` | `22ba02a5bbae4f9a3e152b71394cd0ebbb838c6ab521debecec4a7a52a1008d0` |
| `dilithium-sw-model/avx2/sign.c` | `a5d0da7ab3737504965005394fe96b2127b8e7a868f6174e77287533933647d8` |
| `dilithium-sw-model/avx2/poly.c` | `c047b744826d67bad23669765c138067d376b8c99c3dbf8727228f922c9a7e48` |

## Local standards and research

Every PDF had its opening page inspected. Additional pages are listed where checked. These are PDF sheet numbers counted from 1. The brief titles below identify sources for screening. A DOI link records an identifier found in the source. Publication metadata and specific results still require a full check before citation. A named table to check is a research task.

| ID | Local source | Pages inspected or sampled | Section | Finding or outstanding check |
|---|---|---|---|---|
| P01 | [NIST FIPS 202](../../../docs/FIPS/nist.fips.202.pdf#page=9) · [DOI](https://doi.org/10.6028/NIST.FIPS.202) | 9, 28–29 | 1.2, 1.5, 2.3 | Introduction and SHAKE definitions, printed pp. 1 and 20–21. |
| P02 | [NIST FIPS 203](../../../docs/FIPS/NIST.FIPS.203.pdf#page=10) · [DOI](https://doi.org/10.6028/NIST.FIPS.203) | 10 | 1.2, 1.5 | Printed p. 1 defines the purpose of ML-KEM in key establishment. |
| P03 | [NIST FIPS 204](../../../docs/FIPS/NIST.FIPS.204.pdf#page=11) · [DOI](https://doi.org/10.6028/NIST.FIPS.204) | 11, 26–28, 34, 36, 38, 62 | 1.5, 2, 4 | Purpose, parameter and size tables, external interfaces, algorithm discussion, auxiliary functions and loop bounds. Check full Algorithms 1–3 and 6–8 before use. |
| P04 | [CRYSTALS submission presentation](../../../docs/refernce-paper-algo/CRYSTALS-Dilithium-April2018.pdf#page=1) | 1 | 1.5, 2.1 | The 2018 file is a slide deck introducing Kyber and Dilithium. Obtain the journal article separately. |
| P05 | [Bai et al., Dilithium v3.1](../../../docs/refernce-paper-algo/dilithium-specification-round3-20210208.pdf#page=1) | 1, 8, 22 | 2.1, 2.5, 3.2 | Section 5.7 discusses vectorised transforms and expansion. The performance table includes desktop Skylake measurements. |
| P06 | [Soni et al., evaluation of signature schemes](../../../docs/refernce-paper-hw/2019/NIST%20Post-Quantum%20Cryptography/A%20Hardware%20Evaluation%20Study%20of%20NIST%20Post-Quantum%20Cryptographic%20Signature%20schemes.pdf#page=1) | 1 | 3.3 | Screen the Dilithium subset for implementation scope. |
| P07 | [Duplicate of P08](../../../docs/refernce-paper-hw/2019/NIST%20Post-Quantum%20Cryptography/dilithium-specification-round3-20210208.pdf#page=1) | 1 | Excluded | Misleading filename. This is the Basu paper and the SHA256 matches P08. Use P05 for the Round 3 specification. |
| P08 | [Basu et al., NIST hardware evaluation](../../../docs/refernce-paper-hw/2019/NIST%20Post-Quantum%20Cryptography/NIST%20Post-Quantum%20Cryptography.pdf#page=1) | 1 | 3.3 | Evaluate whether whole operations were benchmarked. |
| P09 | [Zhou et al., software and hardware design](../../../docs/refernce-paper-hw/2021/A%20SofwareHardware%20Co-Design%20of%20Crystals-Dilithium%20Signature%20Scheme/A%20SofwareHardware%20Co-Design%20of%20Crystals-Dilithium%20Signature%20Scheme.pdf#page=1) · [DOI](https://doi.org/10.1145/3447812) | 1 | 3.3 | Identify the processor split before use. |
| P10 | [Beckwith et al., hardware implementation](../../../docs/refernce-paper-hw/2021/LukeBeckwith-High-Performance%20Hardware%20Implementation%20of%20CRYSTALS-Dilithium/LukeBeckwith-High-Performance%20Hardware%20Implementation%20of%20CRYSTALS-Dilithium.pdf#page=1) | 1 | 3.3, 3.4 | Candidate for the early FPGA timeline. Verify venue, version and mode coverage. |
| P11 | [Beckwith et al., presentation](../../../docs/refernce-paper-hw/2021/LukeBeckwith-High-Performance%20Hardware%20Implementation%20of%20CRYSTALS-Dilithium/session-4-beckwith-high-performance-hardware-pqc2022.pdf#page=1) | 1 | Background | Find the related primary article. Do not count this as a separate measured design. |
| P12 | [C. Zhao et al., compact architecture](../../../docs/refernce-paper-hw/2022/A%20Compact%20and%20High-Performance%20Hardware%20Architecture%20for%20CRYSTALS-Dilithium/A%20Compact%20and%20High-Performance%20Hardware%20Architecture%20for%20CRYSTALS-Dilithium.pdf#page=1) · [DOI](https://doi.org/10.46586/tches.v2022.i1.270-295) | 1 | 3.4, 4.4 | Required comparison. Check the exact FPGA and resource boundary in section 5. |
| P13 | [T. Wang et al., FPGA SoC](../../../docs/refernce-paper-hw/2022/Efficient_Implementation_of_Dilithium_Signature_Scheme_on_FPGA_SoC_Platform.pdf#page=1) · [DOI](https://doi.org/10.1109/TVLSI.2022.3179459) | 1 | 3.3, 4.4 | Required comparison. Verify FPGA versus processor responsibility in Table II. |
| P14 | [Mao et al., configurable design](../../../docs/refernce-paper-hw/2023/High-performance%20and%20Configurable%20SWHW%20Co-design%20of%20Post-quantum%20Signature%20CRYSTALS-Dilithium/3569456.pdf#page=1) · [DOI](https://doi.org/10.1145/3569456) | 1 | 3.3 | Check the processor and accelerator split. |
| P15 | [KiD](../../../docs/refernce-paper-hw/2023/KiD%20-%20Unified%20NTT%20Multiplication%20for%20Kyber%20and%20Dilithium%20on%20FPGA%20%28arXiv%202311.04581%29.pdf#page=1) | 1 | Excluded from 3 | Unified NTT design. |
| P16 | [Gupta et al., lightweight accelerator](../../../docs/refernce-paper-hw/2023/Lightweight_Hardware_Accelerator_for_Post-Quantum_Digital_Signature_CRYSTALS-Dilithium.pdf#page=1) · [DOI](https://doi.org/10.1109/TCSI.2023.3274599) | 1 | 3.4, 4.4 | Required comparison. Check the supported level and the meaning of the signing statistic. |
| P17 | [Li et al., crypto processor](../../../docs/refernce-paper-hw/2024/A_High_Speed_Post-Quantum_Crypto-Processor_for_Crystals-Dilithium.pdf#page=1) · [DOI](https://doi.org/10.1109/TCSII.2023.3304416) | 1 | 3.4, 4.4 | Required comparison. Check Table IV, publication year and device grade. |
| P18 | [Raj et al., masked implementation](../../../docs/refernce-paper-hw/2024/Improved%20ML-DSA%20Hardware%20Implementation%20With%20First%20Order%20Masking%20Countermeasure.pdf#page=1) | 1 | 3.4 screening | Check supported operations. Compare protection overhead separately if relevant. |
| P19 | [RISC-V Kyber and Dilithium](../../../docs/refernce-paper-hw/2024/Optimized%20HW-SW%20Co-Design%20for%20Kyber%20and%20Dilithium%20on%20RISC-V%20SoC%20FPGA%20%28TCHES%202024%29.pdf#page=1) | 1 | Excluded from 3 | Combined scheme implementation. |
| P20 | [Kundi, NTT accelerator](../../../docs/refernce-paper-hw/2024/PQShield-High-Performance%20NTT%20Hardware%20Accelerator%20to%20Support%20ML-KEM%20and%20ML-DSA.pdf#page=1) · [DOI](https://doi.org/10.1145/3689939.3695785) | 1 | 4.2 screening | Component only. Check supported transform, data movement and interval. |
| P21 | [H. Zhao et al., sparse multiplication](../../../docs/refernce-paper-hw/2024/Sparse_Polynomial_Multiplication-Based_High-Performance_Hardware_Implementation_for_CRYSTALS-Dilithium.pdf#page=1) · [DOI](https://doi.org/10.1109/HOST55342.2024.10545379) | 1 | 3.4, 4.4 | Required comparison. Check Table III and signing definitions. |
| P22 | [Unified FFT and NTT](../../../docs/refernce-paper-hw/2025/A%20Unified%20Hardware%20Accelerator%20for%20FFT%20and%20NTT%20%28arXiv%202504.11124%29.pdf#page=1) | 1 | Excluded from 3 | Multiple transforms and component scope. |
| P23 | [Nguyen et al., GPU implementation](../../../docs/refernce-paper-hw/2025/A_GPU-Accelerated_High-Performance_Design_for_CRYSTALS-Dilithium_Digital_Signature.pdf#page=1) · [DOI](https://doi.org/10.1109/ICCE63647.2025.10929968) | 1 | 3.2 screening | Separate batched graphics processor throughput from single operation CPU latency. |
| P24 | [Chen et al., GPU acceleration](../../../docs/refernce-paper-hw/2025/An_Optimized_GPU-based_Acceleration_of_CRYSTALS-Dilithium.pdf#page=1) · [DOI](https://doi.org/10.1109/ICASSP49660.2025.10890327) | 1 | 3.2 screening | Screen the API and batch size before citing. |
| P25 | [Nguyen and Nguyen, area and time](../../../docs/refernce-paper-hw/2025/Area-Time_Efficient_Hardware_Design_for_Crystals-Dilithium.pdf#page=1) · [DOI](https://doi.org/10.1109/MWSCAS53549.2025.11244431) | 1 | 3.4 screening | Check whether the work covers complete operations. |
| P26 | [EMINEM](../../../docs/refernce-paper-hw/2025/EMINEM%20Efficient%20FPGA%20Implementation%20of%20Mixed-RadIx%20NTT%20Hardware%20AccElerators%20for%20NIST%20Post-QuantuM%20Cryptography%20Falcon,%20Dilithium,%20and%20HAWK.pdf#page=1) | 1 | Excluded from 3 | Shared transform accelerator across several signatures. |
| P27 | [Cui et al., improved MDC-NTT](../../../docs/refernce-paper-hw/2025/High-Performance_Hardware_Implementation_of_Crystals-Dilithium_Based_on_Improved_MDC-NTT.pdf#page=1) · [DOI](https://doi.org/10.1109/TC.2025.3576934) | 1 | 3.4, 4.4 | Required comparison. Verify which full operations and resource totals are included. |
| P28 | [Norga et al., ML-DSA-OSH](../../../docs/refernce-paper-hw/2025/ML-DSA-OSH%20An%20Efficient,%20Open-Source%20Hardware%20Implementation%20of%20ML-DSA%20%28Full/ML-DSA-OSH%20An%20Efficient,%20Open-Source%20Hardware%20Implementation%20of%20ML-DSA%20%28Full.pdf#page=1) | 1, 6 | 3.5, 4.4 | Required separate comparison. Table III separates platforms. Reconcile local full version and conference publication. |
| P29 | [Sun et al., PALS](../../../docs/refernce-paper-hw/2025/PALS%20-%20A%20High-Speed%20ML-DSA%20Hardware%20Accelerator%20with%20Enhanced%20Pipeline%20on%20FPGA.pdf#page=1) · [DOI](https://doi.org/10.1109/ICTA68203.2025.11330133) | 1 | 3.5 screening | Review full mode coverage and measurement scope. Keep the comparison selection rule explicit. |
| P30 | [SHA-3 accelerator](../../../docs/refernce-paper-hw/2026/Design%20of%20an%20Energy-Efficient%20SHA-3%20Accelerator%20on%20Artix-7%20FPGA.pdf#page=1) · [DOI](https://doi.org/10.3390/computers15010003) | 1 | 4.2 screening | Confirm SHAKE support. Check online and issue dates. |
| P31 | [Ogawa et al., NTT with single port RAM](../../../docs/refernce-paper-hw/2026/Efficient%20Conflict-Free%20NTT%20Hardware%20Architecture%20%28eprint%202026-621%29.pdf#page=1) | 1 | 4.2 screening | Transform architecture only. |
| P32 | [Ni et al., LightHD](../../../docs/refernce-paper-hw/2026/LightHD_A_Lightweight_and_High-Performance_Hardware_Accelerator_of_CRYSTALS-Dilithium.pdf#page=1) · [DOI](https://doi.org/10.1109/TC.2026.3666457) | 1, 10 | 3.5, 4.1–4.4 | Required comparison. Printed p. 2016, Table II explicitly covers the signer side. Audit Table III and separate verifier scope before quoting. |
| P33 | [MSP430 optimised implementations](../../../docs/refernce-paper-hw/2026/Optimized%20Implementations%20of%20Keccak,%20Kyber,%20and%20Dilithium%20on%20the%20MSP430%20Microcontroller.pdf#page=1) | 1 | 2.5, 3.2 | Software lead only. The file shows placeholder publication metadata. Verify the version and processor conditions. |
| P34 | [ParaPM](../../../docs/refernce-paper-hw/2026/ParaPM_Efficient_Hardware_Accelerator_for_Postquantum_Signature_With_High-Performance_Polynomial_Multiplier.pdf#page=1) | 1 | 3.5 screening | Check full mode support and whether the reported accelerator is a multiplier or complete system. |
| P35 | [RISQrypt](../../../docs/refernce-paper-hw/2026/RISQrypt-%20Fast,%20Secure%20and%20Agile%20Hardware-Software%20Co-Design%20for%20Post-Quantum.pdf#page=1) | 1 | Excluded from full core table | Screen as platform context only. |
| P36 | [Threshold Dilithium from FHE](../../../docs/refernce-paper-hw/2026/THEDThreshold%20Dilithium%20from%20FHE.pdf#page=1) | 1 | Excluded from 3 | Different problem and threat model. |
| P37 | [Unified FPGA design for Kyber and Dilithium](../../../docs/refernce-paper-hw/2026/Unified%20FPGA%20Design%20of%20Kyber%20and%20Dilithium%20with%20Provable%20Fault%20Tolerance%20%28eprint%202026-1008%29.pdf#page=1) | 1 | Excluded from 3 | Combined design outside the requested scope. |

## External primary sources

Each link below was checked for scope. Complete the edition, page and claim checks when the corresponding section is drafted. Recheck standards status on the date of submission.

| Source | Sections | Inspected location and relevance |
|---|---|---|
| [FIPS 197](https://csrc.nist.gov/pubs/fips/197/final) and [FIPS 186-5](https://csrc.nist.gov/pubs/fips/186-5/final) | 1.2–1.3 | Publication records for AES and the Digital Signature Standard. Check the relevant normative text for each use. |
| [NIST IR 8413](https://csrc.nist.gov/pubs/ir/8413/final) and [NIST standardisation status](https://csrc.nist.gov/projects/post-quantum-cryptography/post-quantum-cryptography-standardization) | 1.5 | Selection and publication have different dates. Check the updated report and current FN-DSA status before citing. |
| [FIPS 202](https://csrc.nist.gov/pubs/fips/202/final), [203](https://csrc.nist.gov/pubs/fips/203/final), [204](https://csrc.nist.gov/pubs/fips/204/final) and [205](https://csrc.nist.gov/pubs/fips/205/final) | 1.2, 1.5, 2 | NIST publication records and abstracts. Distinguish SHA-3 and SHAKE, ML-KEM, ML-DSA and SLH-DSA. Check potential updates for 203 and 204. |
| [P. Shor](https://arxiv.org/abs/quant-ph/9508027) and [L. Grover](https://arxiv.org/abs/quant-ph/9605043) | 1.4 | Author records and abstracts. Inspect the arguments on factoring, discrete logarithms and search before giving complexity or security estimates. |
| [Cortex M artifact](https://artifacts.iacr.org/tches/2021/a1/readme.pdf#page=1) | 2.5, 3.2 | Historical software implementation lead, readme p. 1. Check the corresponding paper and exact Dilithium revision. |
| [pqm4 project](https://github.com/mupq/pqm4) and [benchmark tables](https://github.com/mupq/pqm4/blob/master/benchmarks.md) | 1.6, 3.2, 4.4 | Cortex M4 software candidate. The signature tables distinguish clean, m4f and m4fstack variants at all three ML-DSA levels. Pin the benchmark commit and check its execution conditions, signing and verification workloads before taking a ratio. |

## Author's evidence

These files describe different builds and experiments. File identity and experiment identity both matter. Check each raw artifact against the selected version before quoting it in the manuscript.

| ID | File | Locator and interpretation |
|---|---|---|
| E01 | [thesis-proposal.docx](../../../docs/Proposal/thesis-proposal.docx) | 1.6 · Research Problem, Objectives and Research Methodology. The author confirmed performance over software on general purpose processors or embedded systems as the primary motivation. |
| E02 | [post_route_timing.rpt](../../../sim/dilithium/work_guard/clock_460_screen/local_control_screen/timing_closure/post_route_timing.rpt) | 4.4 · Design Timing Summary, line 127. Setup +0.007 ns and hold +0.095 ns. Verify clock and constraints together with the routed checkpoint. |
| E03 | [post_route_utilization.rpt](../../../sim/dilithium/work_guard/clock_460_screen/local_control_screen/timing_closure/post_route_utilization.rpt) | 4.4 · Slice logic, memory and DSP totals. Use the same build for all resource columns. |
| E04 | [post_route_utilization_hierarchical.rpt](../../../sim/dilithium/work_guard/clock_460_screen/local_control_screen/timing_closure/post_route_utilization_hierarchical.rpt) | 4.2, 4.4 · Top row records 44,985 LUTs, 22,971 FFs, 15 RAMB36, 7 RAMB18 and 8 DSP48 blocks. Children are included in their parents. |
| E05 | [cycles.txt](../../../sim/dilithium/results/NIST_board_match/cycles.txt) | 4.4 · Simulated start to completion counts with board pacing. The 345 unique records total 11,054,817 clocks. Clock counts alone do not establish output correctness. |
| E06 | [main_outputs.txt](../../../sim/dilithium/results/NIST_board_match/main_outputs.txt) | 4.4, 4.5 · Capture header and actual result records. Check the token against the source and independently checked expectations before citing a pass. |
| E07 | [board_cycles_full.csv](../../../FPGA/Quartus/cyclone_v/output_files/board_cycles_full.csv) | 4.4 · Physical DE1-SoC board capture. Its 345 records total 11,423,683 core clocks. The USB column records a different interval. |
| E08 | [dilithium_jtag.fit.rpt](../../../FPGA/Quartus/cyclone_v/output_files/dilithium_jtag.fit.rpt) | 4.4 · Board fitter. Check placed ALMs and resource scope including the wrapper. |
| E09 | [dilithium_jtag.sta.summary](../../../FPGA/Quartus/cyclone_v/output_files/dilithium_jtag.sta.summary) | 4.4 · TimeQuest board timing. Compare all corners and include the clock and I/O caveats. |
| E10 | [dilithium_jtag.asm.rpt](../../../FPGA/Quartus/cyclone_v/output_files/dilithium_jtag.asm.rpt) | 4.4 · Board assembler identity. Check the programmed image against the benchmark record. |
| E11 | [uvm_functional.rpt](../../../sim/dilithium/results/uvm/current_coverage/uvm_functional.rpt) | 4.6 · Merged functional report, line 11. It records 445 of 491 bins for this campaign. |
| E12 | [COVERAGE.md](../../../docs/dilithium_docs/verification/COVERAGE.md) | 4.6 · Tracker at audit date. 47 of 61 KeyGen, 25 of 75 Sign and 4 of 83 Verify, or 76 of 219 plan tests. Audit each link before the chapter freeze. |
| E13 | [COMPARISION.md](../../../docs/dilithium_docs/design/COMPARISION.md) | 3, 4.4 · Current comparison and paper selection. Recalculate every number from primary evidence. |
| E14 | [THROUGHPUT.md](../../../docs/dilithium_docs/design/THROUGHPUT.md) | 4.4 · Mean case statistics and rates. Separate measured cycles from estimates using 5.880 ns. |
| E15 | [keccak_sampler.sv](../../../src/controller/datapath/keccak_sampler.sv) | 4.2.1–2 · Lines 209 and 375 configure the integrated path for 64 bits. Inspect the raw interface separately. |
| E16 | [dilithium.sv](../../../src/controller/dilithium.sv) | 4.1, 4.3 · Lines 109–135 and 170–253 show owner selection, operation controllers and shared datapath. |
| E17 | [datapath.sv](../../../src/controller/datapath/datapath.sv) | 4.1–4.3 · Lines 69, 74, 143 and 183 show the configured shared engines and bank fabric. |
| E18 | [reference_readonly.docx](../../../docs/report/internal/template/reference_readonly.docx) | All chapters · Verified original v4 template, before the requested chapter removal. |

**Cycle reconciliation.** Matching E05 and E07 by case identifier gave the same 345 labels. The 75 KeyGen and 90 Verify counts agreed. Each of the 180 Sign counts differed. The difference between the board total and the simulation total was 368,866 clocks. This is a comparison of saved datasets. Its cause requires version and timing evidence.

## Required record for a manuscript claim

For each accepted paper, add the exact title, authors in order, venue, proceedings or issue year, DOI or official URL, revision and inspected printed page or table. Record the supported claim in original words and name the thesis section. For a numerical result add the platform, configuration, sample population, interval, original value, unit and any calculation. Mark missing details explicitly. A paper is ready for citation only when the passage supports the exact claim.

## Chapter 3 · 14 December 2026

The numbered bibliography in [the chapter source](academic_revision/Chapter_03.md#references) holds the titles, author lists, venue and identifier for each entry. The same source retains the transcribed rows of Tables 6 to 12. The following locators supplement the initial screening above. Page numbers refer to PDF pages unless identified as printed pages.

| Section and citations | Evidence consulted | Measurement or interpretation |
|---|---|---|
| 3.1, 3.2 [2], [18] to [20] | FIPS 204, Algorithms 6 to 8. CRYSTALS reference and AVX2 sources. Ducas et al. P05 version 3.1, pp. 8 and 22, Table 1 and Sections 5.7 and 5.8. | Distinguish final ML-DSA from the submission. Same CPU, 32 byte signing, 1,000 executions. Mean ratio 1,355,434 / 333,013. Mean minus median 73,841 cycles. |
| 3.2 [23] | [pqm4 benchmark tables](https://github.com/mupq/pqm4/blob/master/benchmarks.md), digital signatures, speed and stack, ML-DSA-44, clean, m4f and m4fstack, consulted 14 December 2026. | Live data. 1,000 executions for speed. Signing difference 44,816 − 5,020 bytes. Ratio 8,927,957 / 3,943,121. No conversion to time. |
| 3.2 [24], [25] | P33 pp. 8, 20 to 21 and 25, Table 11. P24 pp. 3 to 4, Table III. | Specific MSP430 seeds and stack sizes. RTX 4090 median of ten batches. 1,000,000 / 644,632 gives the mean interval per completion at that rate. |
| 3.3 [26], [27] | P06 pp. 2 to 4. P09 pp. 19 to 20, Tables 4 and 5. | Early high level synthesis. Zynq signing partition. Differences from the FPGA polynomial case are 6,253 − 2,620 LUTs, 15.6 − 15.1 ms and 15.6 − 12.6 ms. |
| 3.3 [28], [29] | P13 printed pp. 1168 to 1169, Table II. P14 pp. 20, 21 and 25, Fig. 9 and Table 9. | Wang used a fixed key and valid signatures, 1,000 runs. Mao included the processor and transfer interface in the system evaluation. |
| 3.4 [30], [31] | P10 pp. 5 to 8, Table V. P12 printed pp. 287 to 291, Tables 3 and 4. | Overlap and combined area. C. Zhao used 10,000 simulations, excluding message input, valid verification only. Differences 55,321 − 48,996 and 48,996 − 15,790. |
| 3.4 [32], [33], [34] | P16 printed pp. 3238 to 3242. P17 printed pp. 438 to 439, Tables III and IV. P21 printed pp. 156 to 157, Table III and notes. | Gupta best case only. Li signing average of 1,000 simulations, 55,200 cycles divided by 130 or 300 MHz. H. Zhao distinguishes static and ephemeral keys. |
| 3.4 [35], [36], [37] | P27 printed pp. 2904 to 2906, Table IV and conclusion. P25 printed p. 910, Table I. P34 pp. 2 and 9, Tables V and VI. | Cui timings use 191 MHz. Versal Premium recorded separately. ParaPM full Level 2 circuit at 134 MHz versus transform at 151 MHz. Example uses rounded 4,400 cycles. |
| 3.5 [17] | P32 printed pp. 2009, 2011 to 2012 and 2014 to 2017, Figs. 4 to 7, Tables I to III. | Two jobs in 296 cycles under four squeezes. Secret transform and earlier start are separate savings. Area belongs to the signer. Grade 2 result separate from main table. |
| 3.5 [16] | P29 printed pp. 141 to 142, Fig. 2 and Table I. | One 42 cycle local reduction. Artix-7 mean of 50 tests. Preserve published times alongside rounded counts. |
| 3.5 [38], [39] | P28 pp. 4 to 6, Sections III and IV, Tables II and III. DATE bibliographic record. | Full version Table III for all cycle counts. Combined ZCU102 at 230 MHz constraint. Deterministic test vectors. Conference record used for publication details only. |
| 3.6 | P12 p. 22 and P27 p. 11 for future protection. Table 12 draws on the work above and the author's research_gap.text. | The shared core evaluation questions are thesis synthesis. They do not report experimental findings. |

## Chapter 4 · Hardware design · 14 December 2026

The evidence below supports the hardware part only. Paths starting with academic_revision are relative to this register. Source file identities are in academic_revision/measure/source.txt. Input, cycle, timing and utilisation file digests are in academic_revision/measure/data.sha256.

| Scope | Evidence | Use and limitations |
| --- | --- | --- |
| 4.1 and 4.3.2 | src/controller/dilithium.sv, keygen.sv, sign.sv and verify.sv, with src/controller/datapath and tb/tb_dilithium/tb_main.sv. FIPS 204 [2], Algorithms 6 to 8. | Ownership and completion, row overlap, key output, retry and decision. KeyGen group 3 case 51 transfers in timeline.txt. Sign group 5 case 65 and Verify group 5 cases 61, 62 and 64 in main_outputs.txt. |
| 4.2.1 and 4.2.2 | FIPS 202 [5], sections 3 and 6.2. src/keccak, src/sampler, keccak_sampler.sv and sampler_writer.sv. FIPS 204 [2], polynomial sampling algorithms. | Raw digest pairs and 64 bit sample transfers are distinct. Tables 15, 17 and 25 use profile.log, SCHEDULE_KEYGEN, COMPARE_SAMPLER_JOB, SCHEDULE_SAMPLER and SIGN_STALLS. Sampler duration includes status acceptance. |
| 4.2.3 and 4.2.4 | src/ntt and ntt_dma.sv, src/controller/process and process_dma.sv. P32 [17] pp. 2011 to 2012. | Table 18 counts scheduled arithmetic issues, excluding reads and completion. Check powers of two modulo q at exponents 23, 33 and 46. Process transfers and hint masks follow active paths. |
| 4.3 | src/controller/memory, keygen.sv, sign.sv and verify.sv. Use RTL over older placement notes for packed t₁ in bank 1. | Tables 20 and 21 use logical addresses. Tables 22 to 25 and Figure 11 use academic_revision/measure/profile.log and timeline.txt with metrics4.py. KeyGen states 1 to 3, 4 to 6, 7 to 9, 10 to 12, 13 to 17, 18 to 20. Sign group boundaries at state offsets 0, 7, 11, 14, 18, 24, 28, 34, 45, 51. Add the one clock completion boundary. Engine counts may overlap. |
| 4.4.1 | sim/dilithium/work_guard/clock_460_screen/local_control_screen/timing_closure, closure.log, route_status.rpt, post_route_timing.rpt and post_route_utilization*.rpt. FPGA/Quartus/cyclone_v/output_files/dilithium_jtag.fit.rpt and dilithium_jtag.sta.rpt. | Tables 26 to 29. Use the separate post optimisation checkpoint, not the initial route. Quartus placed ALMs are distinct from the fitter estimate. No equivalence of the timing checkpoint with the other source tokens assumed. |
| 4.4.2 | sim/dilithium/results/NIST_board_match/main_inputs.txt, main_outputs.txt, main_expected.json and cycles.txt. FPGA/Quartus/cyclone_v/output_files/board_cycles_full.csv. | Tables 30 and 31, Figures 12 and 13. metrics4.py reconciles unique case IDs, raw bytes, attempts, digest records, verdicts and total intervals. Operations per second use the unrounded mean and 5.880 ns. Board core time uses nominal 85 MHz. The host interval is the archived usb_ms. |
| 4.4.3 | Software [20], [23] as for 3.2. P32 [17] pp. 2016 to 2017 Tables II and III, P12 [31] Tables 3 and 4, P13 [28] p. 1169 Table II, P16 [32] p. 3241 Table II, P17 [33] p. 439 Table IV, P21 [34] Table III, P27 [35] Table IV and P28 [38] Table III. | Tables 32 to 37. Retain the original Gupta FF count 6,845 including packing. H. Zhao entries are static versus ephemeral keys, not minimum versus mean. Best figures for Li and Wang attributed to P32 as secondary data. C. Zhao and Wang times converted from integer counts. Speed comparisons depend on the measured interval and test set. |

## Chapter 4 · Revised hardware part · 14 December 2026

The following crosswalk supersedes the first review numbering. Paper identifiers and page locators in the previous entry still apply.

| Revised section | Evidence and use |
| --- | --- |
| 4.1 | Tables 13 and 14 and Figure 5. src/controller/dilithium.sv and controller interfaces. All 52 names, directions and widths checked against the module declaration. |
| 4.2 | Tables 15 to 20 and Figures 6 to 10. Earlier module sources, arithmetic counts and diagnostic traces. |
| 4.3 | Tables 21 to 26 and Figures 11 to 16. Controller address assignments and memory fabric, including the logical KeyGen map and bank reuse. Diagnostic intervals come from the saved profile and timeline. |
| 4.4.1 to 4.4.3 | Tables 27 to 30 and Figures 17 and 18. Artix-7 checkpoint and NIST_board_match results. Rates calculated using the unrounded mean cycles and 5.880 ns period. |
| 4.4.4 | Figure 19 and Tables 31 and 32. Cyclone V JTAG wrapper, Quartus reports and board_cycles_full.csv. |
| 4.4.5 to 4.4.8 | Tables 33 to 36. Software and FPGA sources as in the previous 4.4.3 register. Table 35 consolidates the comparison with the primary paper corrections. Table 36 separates ML-DSA-OSH. |

## Chapter 4 · Hardware additions, 14 December 2026

Figure 7 uses src/keccak/keccak_core.sv lines 243 to 250, 356 to 367 and 540 to 550, keccak_step_unit.sv lines 25 to 47 and the theta, rho, pi, chi and iota step modules. The path from lane (1,0) to (0,2) follows the offset and inverse coordinate mapping. Figure 15 uses src/controller/keygen.sv lines 301 to 325, 444 to 458, 783 to 791 and 829 to 912. Earlier Figures 7 to 13 move up one, Figures 14 to 19 move up two.

Section 4.4.5 and Table 33 use FPGA/Quartus/cyclone_v/output_files/board_cycles_full.csv lines 92 and 102, sim/dilithium/results/NIST_board_match/cycles.txt lines 93 and 103 and three logs in sim/dilithium/work_guard/sign_schedule. The case 1 profile around lines 853 to 876 records Level 3 group 3 case 41. metrics4.py checks all nine identities, simulation attempts, controller sums, case totals and the level differences using all 180 signing records. The other clocks include the single completion boundary. SHA256 hashes follow.

- board_paced_audit.log 998144B0539C8B78AFBE39DE26CA69FAD96BD2E174FB0BB35B423E035BFD52C4
- row_overlap_combined.log 3B61DAEE3D7B6B8C54EDD77A62569C9276822332CC36F82F30F7A0CA3C89E463
- packed_challenge_matrix_prefetch.log 9B14FB61A9C2DFA62D977DAD6A4A017555965DA4B59058D9C77510466DED3245

Tables 34 to 37 retain the earlier sources for Tables 33 to 36. Section 4.5 draws on Tables 19, 22 and 33, src/controller/sign.sv lines 1256 to 1267 and the KeyGen sources above. Treat contributions as implementation choices, without claims of first publication.

## Chapter 5 · Functional Verification · 14 December 2026

Page numbers refer to the individual Word export. The scripts and 127 evidence hashes are in academic_revision/metrics5.py, metrics4.py, fig5.py and evidence5.sha256.

- Sections 5.1 to 5.3, pp. 1 to 8, Table 38 and Figures 22 to 24. The integrated test, configuration, sequence, agent, driver, monitor, scoreboard, coverage and top in tb_uvm/tb_uvm_dilithium define the flow. See sim/dilithium/run_uvm.do, prepare_nist.py and dilithium-sw-model/golden/golden.py. Local C tree 91865ef1cd9d166effdbad6f0ba5f398e1b5103c [18]. The first 484 key transfers in results/uvm/KG-C01/uvm_outputs.txt were reconstructed and compared with uvm_expected.txt. Figure 24 uses academic_revision/measure/timeline.txt for a different replay of the same input. Its clock zero is relative to the accepted command.
- [40] NIST ACVP-Server, https://github.com/usnistgov/ACVP-Server/tree/2972def23bf9f3680c2c531561ed9bdd0f1086ad/gen-val/json-files and local NIST/ML-DSA-*-FIPS204 provenance, prompt and expected results. JSON data have no page numbers. Filter by signature interface, preHash and externalMu. [41] C. Celi, ACVP ML-DSA JSON Specification, draft-celi-acvp-ml-dsa-01, https://pages.nist.gov/ACVP/draft-celi-acvp-ml-dsa.html#section-6.1.2, §6.1.2 Tables 1 and 2. The assurance inputs and final signatures are distinct from the locally derived order of rejection reasons. Existing standards [2] and [5] retain the earlier register entries.
- Section 5.4, pp. 8 to 11, Tables 39 and 40. sim/keccak/import_uvm.log and import_nist_compare.log, sim/ntt/import_uvm.log and import_vector_compare.log, sim/sampler/vector.log lines 283 to 286, 1420 to 1423, 1634 to 1637 and compare.log. The monitor in tb_uvm/tb_uvm_dilithium/dilithium_monitor.sv lines 642 to 650 checks the held key. The unit coverage denominators are separate.
- Sections 5.5 to 5.7, pp. 11 to 18, Tables 41 to 44 and Figures 25 and 26. Match identifiers in docs/dilithium_docs/verification/COVERAGE.md and DILITHIUM_VERIFICATION.md with the individual runs listed in evidence5.sha256. Figure 25 decodes the R records in SG-R02 and SG-R03. Table 44 uses SG-P07/uvm_latency.csv. Figure 26 counts observed digest records and final decisions in the full capture.
- Section 5.8, pp. 18 to 22, Tables 45 to 47 and Figure 27. Read the 28 source directories from sim/dilithium/results/uvm/current_coverage/merge.log. Count completions and reset records separately. Sum each type once in uvm_functional.rpt. The shared groups contribute 124/170 and test specific groups 321/321. Plan completion uses the three plans and the evidence register. Diagnostic code counts come only from sim/dilithium/results/NIST_full/nist_diagnostic_batch.log.
- Sections 5.9 and 5.10, pp. 22 to 24, Table 48 and Figure 28. sim/dilithium/results/NIST_board_match/main_inputs.txt, main_expected.json, main_outputs.txt, compare_nist_outputs.py in sim/dilithium, and FPGA/Quartus/cyclone_v/benchmark.md, benchmark.py and output_files/board_cycles_full.csv. Use the existing Chapter 4 measurement and exception register for the nine signing replays.

## Chapter 5 · Revised qualitative exhibits

The preceding source register retains the quantitative checks behind the first draft. In the revised A4 export, Tables 38 to 44 cover scope, individual units, shared memory, key generation and signing. Table 45 links the observed behaviour to KG-C08, KG-P08, SG-P04, SG-R01 to SG-R03, SG-I07, SG-Z03 and VF-C02. Table 46 uses the full capture sources listed previously. The former progress and code count tables are absent. Sections 5.8 and 5.9 describe the merged coverage and published operations separately.

Figures 22 to 24 retain the measured input, byte order and handshake examples. Figure 25 on page 15 checks SG-R02 rejection codes against sim/dilithium/results/uvm/SG-R02/uvm_outputs.txt. Figure 26 on page 17 shows the decision paths from the NIST_board_match capture. Figure 27 on page 18 reads each seed pattern and level cross from sim/dilithium/results/uvm/current_coverage/uvm_functional.rpt. The plot requires each displayed cell to have a covered record. Figure 28 on page 21 follows the DE1-SoC host and board check. See the associated test headings in docs/dilithium_docs/verification/DILITHIUM_VERIFICATION.md and their linked plan entries. No new simulations.

## 15 December 2026 · Assembly sources

Cover details come from docs/Proposal/thesis-proposal.pdf, page 1, and the author's confirmation. The v4 title, logos and front matter follow docs/report/Dilithium_MidYear_Report_v4_keccak_comparison.docx and internal/template/reference_readonly.docx. The five Chapter documents under docs/report/output/Academic_revision supply the body, captions and bibliography. Reference 16 uses the fuller entry for the same DOI. The abstract draws on Chapter 4, Tables 27, 28 and 30 to 32, and Chapter 5, Table 46. Appendix A draws on sim/dilithium/README.md, sim/dilithium/run_uvm.do, FPGA/Quartus/cyclone_v/README.md, FPGA/Vivado/dilithium/dilithium_vivado.xpr and Section 4.4.2. Assembly script in docs/report/internal/academic_revision/assemble.py. No new measurements.

## 15 December 2026 · Captures in the combined edition

All paths below refer to docs/report/screenshots. The images are the author's records. Crops and orientation are stored in Word using internal/academic_revision/evidence_figures.py. The pre-midyear directory was excluded.

- Figures 19 to 21 use 03 and 02, 04, and the paired views 01 and 18. The clock and hierarchy agree with Tables 27 and 28 and the saved Vivado timing_closure reports. The legend follows the requested primitive cell selections.
- Figures 25 and 26 use 16_DE1_SOC_Setup.jpeg and quartus_programmer.png. For the benchmark image identity see FPGA/Quartus/cyclone_v/output_files/dilithium_jtag.asm.rpt, lines 109 to 110.
- Figures 28, 31, 33, 35 and 37 use captures 13, 10, 11, 12 and 14 respectively. See the existing KG-C02, SG-R02 and VF-C02 reports in sim/dilithium/results/uvm.
- Figure 38 uses 15_NIST_Full.png. The final comparison distinguishes output agreement from differences in the two timing records. Figure 40 uses the three 17_FPGA_Benchmark terminal captures. The first example matches keygen_L2_tg1_tc1 in FPGA/Quartus/cyclone_v/output_files/board_cycles_full.csv, with 4741 / 85 = 55.78 microseconds to two decimals.

## Board validation move · Combined edition

The physical request diagram and terminal excerpts are now Figures 27 and 28 in Section 4.4.4. In the 15 December capture register above, former Figures 28, 31, 33, 35, 37 and 38 now correspond to Figures 30, 33, 35, 37, 39 and 40. The underlying records are unchanged.
