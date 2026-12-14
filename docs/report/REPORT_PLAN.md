# Master's thesis plan

**Hardware Design and Verification of Dilithium, A Post-Quantum Digital Signature Algorithm**

**Chapter 5 · Functional Verification · 14 December 2026**

[Chapter 5 Word draft](output/Academic_revision/Chapter_05.docx) · [Chapter 5 PDF](output/Academic_revision/Chapter_05.pdf)

[Chapter 1 Word draft](output/Academic_revision/Chapter_01.docx) · [Chapter 1 PDF](output/Academic_revision/Chapter_01.pdf)

[Chapter 2 Word draft](output/Academic_revision/Chapter_02.docx) · [Chapter 2 PDF](output/Academic_revision/Chapter_02.pdf)

[Chapter 3 Word draft](output/Academic_revision/Chapter_03.docx) · [Chapter 3 PDF](output/Academic_revision/Chapter_03.pdf)

[Chapter 4 hardware Word draft](output/Academic_revision/Chapter_04_Hardware.docx) · [Chapter 4 hardware PDF](output/Academic_revision/Chapter_04_Hardware.pdf)

[Word outline](output/Thesis_Outline_v2.docx) · [PDF outline](output/Thesis_Outline_v2.pdf) · [Source register](internal/SOURCE_REGISTER.md) · [Open questions](internal/ISSUES.md) · [Progress and contributions](internal/PROGRESS.md) · [Word format](internal/template/artifact.md) · [Project skills](../../.codex/SKILLS.md)

## Research direction

Write for an engineering reader with no previous study of cryptography. Introduce the problem and the calculation in plain language before naming either. Use a small example before formal notation. Keep the names used by the standards available for reference after the explanation. Use neutral prose without first person.

The author’s primary objective is **high performance relative to software running on general purpose processors or embedded systems**. The title stays as supplied. The thesis will assess how parallel execution, scheduling and memory access affect latency and throughput. FPGA resources describe the cost of achieving that performance. Correctness is a requirement for every result.

**Research question.** How do the latency and throughput of a shared FPGA accelerator compare with software implementations of ML-DSA key generation, signing and verification at each security level, and which architectural decisions account for the difference?

Answer separately for each operation. Establish the processor, software, input set, clock and timing boundaries before claiming a speedup. If a comparable software result is unavailable, report the hardware performance and identify the missing comparison. The [proposal](../Proposal/thesis-proposal.docx) supplies the motivation. The integrated design now includes KeyGen alongside Sign and Verify.

| Chapter | What the reader should understand by the end | Review state |
|---|---|---|
| 1. Introduction and Motivation | Why digital signatures are needed, why the standards evolved and why software performance matters | Revised after author review |
| 2. Dilithium and the ML-DSA Standard | What the three algorithms do, why they work and what makes them expensive in software | Draft ready for author review |
| 3. Literature Review | What prior implementations achieved, how they were measured and which questions remain open | Draft ready for author review |
| 4. Hardware Architecture and Implementation | How the implemented core performs and what it costs | Hardware draft |
| 5. Functional Verification | What the tests establish, achieved coverage and remaining limitations | Author review |

Each chapter is a separate review. After the author reviews a chapter, record corrections and resolve the outstanding technical questions before starting the next. The hardware design and verification are presented in separate chapters.

## Chapter 1. Introduction and Motivation

Open the chapter with the security role of digital signatures, the reason for the post quantum transition and the resulting performance question. Section 1.1 gives the firmware update example, and Section 1.6 connects it to the performance of the signature core.

| Section | Content and proposed exhibit | Available evidence and next check |
|---|---|---|
| 1.1 Security requirements | Explain unauthorised reading, alteration, impersonation and replay. Map each threat to the protection needed. Show what a signature alone leaves unresolved. | Proposal background and FIPS 204 introduction. Add a primary secure update specification for trust anchors and freshness. |
| 1.2 Cryptographic mechanisms | Compare symmetric encryption, authenticated encryption, hashes, message authentication codes, key establishment and signatures. Use a table of inputs, key ownership, output and guarantee. | FIPS 197, 202, 203, 204 and 205. Check an authenticated encryption standard and the current MAC specification. Explain the distinct roles of the SHA and SHAKE families. |
| 1.3 Public key cryptography | Explain why a shared secret is awkward for public verification. Introduce RSA, finite field and elliptic curve signatures and key agreement, plus the role of certificates. | FIPS 186-5. Check dates, original sources and which algorithms are historical or restricted. |
| 1.4 The quantum threat | Explain factoring, discrete logarithms and generic search at a conceptual level. Distinguish future forgery from the later decryption of recorded traffic. | Shor and Grover records in the register. Read the original arguments and check their assumptions before quoting complexity. Avoid a forecast for a practical quantum computer. |
| 1.5 Evolution of the standards | Introduce the NIST timeline. Give each pairing of a standard and its underlying design a single subsection. Explain its purpose, operation and implementation implications in two or three paragraphs, then summarise the standards in a table. | NIST selection report and primary standards. Refresh the status of FN-DSA at final assembly. |
| 1.6 Research motivation and scope | Explain why application timing, signing retries and polynomial arithmetic motivate a study of FPGA acceleration. Define latency and throughput, and establish the comparison conditions. | Proposal objectives, author clarification and software benchmarks on general purpose processors and embedded systems. Confirm a comparable software baseline before stating any numerical advantage. |

**Review focus.** The reader should understand why this thesis studies signatures and why Dilithium is the chosen subject. Reserve algorithm equations, transform details and architecture results for later chapters.

## Chapter 2. Dilithium and the ML-DSA Standard

| Section | Content and proposed exhibit | Available evidence and next check |
|---|---|---|
| 2.1 From CRYSTALS-Dilithium to FIPS 204 | Explain revisions and supported message modes. Tabulate ML-DSA-44, ML-DSA-65 and ML-DSA-87 against levels 2, 3 and 5, parameters and encoded sizes. | Compare [Round 3 v3.1](../refernce-paper-algo/dilithium-specification-round3-20210208.pdf) with [FIPS 204](../FIPS/NIST.FIPS.204.pdf) and the [core specification](../dilithium_docs/design/SPECIFICATION.md). Check errata and which interfaces are actually implemented. |
| 2.2 Mathematical basis and security | Define the ring, modulus, vectors and matrices before the key equation. Explain short secrets, module learning with errors, short integer solutions, rejection sampling and the security limits of the argument. | FIPS 204 and the original security analysis. Verify exact assumptions and reductions by version. Separate mathematical security from implementation leakage and fault resistance. |
| 2.3 Hashing, sampling and polynomial arithmetic | Relate Keccak, SHA-3, SHAKE128 and SHAKE256. Map matrix expansion, secret and mask sampling, sparse challenge, NTT, inverse NTT, multiplication, rounding, hints, norms and encoding to their consumers. | [FIPS 202](../FIPS/nist.fips.202.pdf) and FIPS 204 auxiliary algorithms. Prepare a function to operation table and an editable data flow figure. |
| 2.4 Key generation, signing and verification | Use three subheadings and a common notation. Follow seed expansion to the key pair, message and nonce to a signature, and public data to the verification decision. Show exactly where signing repeats and why verification may exit early. | FIPS 204 external and internal algorithms, [reference C](../../dilithium-sw-model/ref/sign.c) and [operation notes](../dilithium_docs/design/PROCESS_FLOW.md). Reconcile notation, context handling, byte order and all rejection conditions. |
| 2.5 Software implementation | Explain who implemented the reference software and how scalar, vector and embedded routines organise data. Show how arithmetic, hashing and memory access are handled. | Inspect [reference code](../../dilithium-sw-model/ref/), [AVX2 code](../../dilithium-sw-model/avx2/) and original papers. Establish exact revisions and distinguish desktop from embedded results. |
| 2.6 Motivation for hardware | Explain which dependencies allow concurrent execution, what still runs serially and how transfer costs affect potential benefits. Discuss secure updates, authentication and other relevant applications. | Use measured software breakdowns when available. Keep proposed applications separate from actual board experiments. |

**Review focus.** Chapter 2 explains the algorithm and its implementation costs. Chapter 3 compares published measurements. The security argument must never rely on the FPGA being faster.

## Chapter 3. Literature Review

Start with the [algorithm sources](../refernce-paper-algo/) and screen the [hardware library](../refernce-paper-hw/) by actual contents. Use publication dates verified against the original records. Folder years and filenames can be misleading.

| Section | Evidence to develop | Remaining work |
|---|---|---|
| 3.1 Scope and method | Select studies that implement Dilithium as a system. Identify the revision, operations, platform and test conditions. | Exclude unified accelerators and isolated blocks from the complete core comparison. Use a component paper only for a matching module in Chapter 4. |
| 3.2 Software implementations | Compare reference C, optimised implementations on general purpose processors and software for embedded systems. Assess execution time and memory requirements. | Inspect x86 AVX2 and Cortex M sources and the MSP430 manuscript. Verify raw benchmark definitions and distinguish older Dilithium from final ML-DSA. |
| 3.3 Early hardware designs and processor support | Start with the early evaluation papers and examine how full implementations and processor assisted designs divide work. Include Wang et al. | Establish which functions run on the processor, where transfers are counted and whether the reported area excludes software. |
| 3.4 Complete FPGA architectures | Include C. Zhao, Gupta, Li, H. Zhao and Cui. Screen Beckwith and further eligible designs. Explain how scheduling, arithmetic and storage evolved. | Verify original tables and text for each metric. Identify missing levels, single mode results and changes to signing or verification workloads. |
| 3.5 LightHD and recent ML-DSA designs | Examine Ni et al. in depth. Cover Norga et al. separately for the cross platform comparison. Screen PALS and other complete designs by the same criteria. | Distinguish LightHD signer resources from verifier latency. Check the full version against the published record for ML-DSA-OSH. Do not rank FPGA families by a shared clock assumption. |
| 3.6 Research gap | Build an evidence table linking a recurring limitation, an architectural response, its measurable cost and a remaining question. | Separate limitations identified by each paper from conclusions drawn in this thesis. Identify credible alternatives and report results that favour them. |

Every study used in [COMPARISION.md](../dilithium_docs/design/COMPARISION.md), including its cross platform table, has an entry in the [source register](internal/SOURCE_REGISTER.md). For each study record the research question, method, measured result, limitation and proposed next step. Explain changes between studies without assuming one inspired another.

**Review focus.** The chapter should establish which questions the author can answer experimentally. Avoid claims of priority or universal superiority.

## Chapter 4. Hardware Architecture and Implementation

### Part I. Hardware design and performance

| Section | Content and exhibits | Available evidence and next check |
|---|---|---|
| 4.1 Design objectives and system architecture | Show the complete command path and shared datapath. Identify computation that overlaps within a job. Explain the design choices that target latency and sustained performance. | Start from [architecture notes](../dilithium_docs/design/ARCHITECTURE.md), [top](../../src/controller/dilithium.sv) and [datapath](../../src/controller/datapath/datapath.sv). Compare the integrated arrangement to LightHD without implying access to its RTL. |
| 4.2.1 Keccak | Illustrate absorb, permutation and output, two core scheduling, arbitration, job identity and the interface to sampling. Separate a permutation, a SHAKE job and concurrent jobs. | [Keccak](../../src/keccak/) and [bridge](../../src/controller/datapath/keccak_sampler.sv). Resolve the width discrepancy in the older notes. Verify a current trace before reporting job latency. |
| 4.2.2 Sampler | Show uniform, bounded secret, masking and challenge paths. Explain accepted coefficients, rejection, regrouping, buffer space and final RAM commitment. | [Sampler](../../src/sampler/) and [writer](../../src/controller/datapath/sampler_writer.sv). Separate time waiting for data from arithmetic and memory stalls. |
| 4.2.3 to 4.2.5 NTT and modular arithmetic | Explain the butterfly organisation, twiddle schedule, memory traffic, modular reduction, forward and inverse transforms, compact secret path and accumulated products. | [NTT](../../src/ntt/) and [DMA](../../src/controller/datapath/ntt_dma.sv). Verify active device branches, issue counts, completion events and controller overhead. |
| 4.2.6 Process | Follow arithmetic, decomposition, bounds, hints and packing. Explain where results feed another operation directly and where storage is necessary. | [Process notes](../dilithium_docs/design/PROCESS_BLOCKS.md), [arithmetic](../../src/controller/process/) and [DMA](../../src/controller/datapath/process_dma.sv). Check the integrated options. |
| 4.3.1 to 4.3.2 Memory organisation and arbitration | Draw the logical banks, ports, widths and layout. Give a phase table of live values, address ranges, reuse and arbitration. | [Memory map](../dilithium_docs/design/MEMORY_MAP.md) and [memory RTL](../../src/controller/memory/). Trace simultaneous customers, conflicting requests and release conditions. |
| 4.3.3 to 4.3.6 Operation controllers and overlap | Follow one KeyGen, one Sign with a retry and one Verify with both possible outcomes. Show the order of accepted jobs, data transfers, completion and recovery. | [KeyGen](../../src/controller/keygen.sv), [Sign](../../src/controller/sign.sv) and [Verify](../../src/controller/verify.sv). Use selected trace intervals or timing diagrams instead of code listings. |
| 4.4.1 to 4.4.2 Measurement and Artix-7 implementation | Define FPGA part, speed grade, clocks, tools, constraints and result stage. Describe all timing boundaries. | Inspect implementation reports, the testbench counter and the physical board capture. Reconcile source identities and the extra physical optimisation step. |
| 4.4.3 to 4.4.4 Performance and FPGA deployment | Show per level mean KeyGen, fastest observed and mean Sign including retries, and all case Verify. Also show valid only Verify for comparable studies. | Recompute from the per case logs. Preserve the separate board and simulation records. Report core latency and host transfer time separately. |
| 4.4.5 Signing cycle comparison | Reconcile the simulations with the dated board record. | Show the matched request and the unexplained difference separately. |
| 4.4.6 to 4.4.8 Comparisons | Compare suitable software implementations first, then the full FPGA studies, LightHD and the separate platform table. Explain the largest differences, resource costs and weaknesses. | Recover raw paper metrics. Keep the main performance and resource comparison in one editable landscape table. Define any weighted area formula. Never equate LUTs with ALMs. |
| 4.5 Architectural contributions | Explain the compact transform input, storage reuse, row overlap and remaining limits. | Distinguish arithmetic issue counts from time saved on a complete request. |

For each engine, prepare an editable architecture diagram and tables of cycles and resources. Include comparable published blocks only when the input width, operation, scope and timing boundaries are clear. Preserve distinctions between a single core, both cores and a parent containing DMA. Avoid summing overlapping busy clocks or adding child resources to the parent total. Use screenshots only when they demonstrate a result that a table cannot convey.

## Chapter 5. Functional Verification

| Section | Content and exhibits | Available evidence and next check |
|---|---|---|
| 5.1 to 5.4 Verification method and module checks | Show how a prepared reference case becomes a transaction. Trace the driver, monitor, scoreboard and coverage handoff. Distinguish published NIST data from custom reference outputs. | [UVM environment](../../tb_uvm/tb_uvm_dilithium/), [launcher](../../sim/dilithium/run_uvm.do), [NIST preparation](../../sim/dilithium/prepare_nist.py) and [golden model](../../dilithium-sw-model/golden/golden.py). Trace one checked case end to end. |
| 5.5 KeyGen | Group tests by seed and command, arithmetic, storage, output and recovery. Show exactly which checks passed. | [KeyGen plan](../dilithium_docs/verification/KEYGEN_VERIFICATION_PLAN.md). Separate integrated and focused UVM results. Check each credited test against its linked evidence. |
| 5.6 Sign | Document supported inputs, malformed cases, message handling, retries and output checks where tested. | [Sign plan](../dilithium_docs/verification/SIGN_VERIFICATION_PLAN.md). Keep prepared fixtures separate from completed tests. |
| 5.7 Verify | Distinguish correct acceptance, expected rejection, malformed inputs and internal errors. Identify untested boundaries. | [Verify plan](../dilithium_docs/verification/VERIFIER_VERIFICATION_PLAN.md). Record partial checks explicitly, including VF-A02. |
| 5.8 to 5.9 Combined evidence | Give independent tables for completed plan tests, unique functional bins, instrumented code coverage and the separate NIST benchmark. | [Tracker](../dilithium_docs/verification/COVERAGE.md), [guide](../dilithium_docs/verification/DILITHIUM_VERIFICATION.md) and [results](../../sim/dilithium/results/uvm/). Verify the compatible database set, denominator and build for each percentage. |
| 5.10 Conclusions and further work | Answer the performance question by operation, identify the dominant costs and state what remains unverified. | Limit conclusions to demonstrated results. Prioritise future work by measured impact and outstanding verification risk. |

## How results will be reported

| Quantity | Rule |
|---|---|
| Operation latency | For a clock in MHz, time in µs equals cycles divided by frequency. If the period is in ns, multiply cycles by the period and divide by 1,000. |
| Operation rate | For serial jobs, divide completed jobs by total elapsed seconds. A rate derived from the mean core latency excludes host transfers and is labelled accordingly. |
| Software speedup | Divide software time by FPGA time at comparable boundaries. Use elapsed time across devices. Report clock cycles separately. Compare average with average and valid verification with valid verification. |
| Clock and area | Report the met clock alongside worst setup and hold slack. Identify any estimated Fmax separately. Give device specific resources, including registers, DSP and memory units. |
| Verification | Count each completed plan item once. Compute functional coverage from distinct bins in compatible runs. Give code coverage its own scope. Never add these percentages. |

## Chapter review process

1. Read the approved scope and open questions. Inspect originals and record exact evidence locations before writing.
2. Draft one chapter in original prose. Attribute the standard, prior authors, this project and derived calculations separately. Request the author's explanation whenever motivation or interpretation is uncertain.
3. Check equations, numbers, versions and technical terms. Retain source data, figure scripts and editable diagrams. Use native Word tables, automatic numbering and linked references.
4. Render the review document and inspect each page. Check the Word format, captions, lists, citations and page breaks. Submit it in [output](output/) and record assistance and unresolved issues in [internal](internal/).
5. Wait for author review. Resolve feedback and record explicit approval. Support every factual claim and numerical result before closing a chapter.

After Chapter 5 approval, assemble the chapters and refresh the abstract, symbols, abbreviations, contents, captions and references. Confirm the final cover data, declaration and applicable rules for assistance with the author. Use only genuine approval and similarity documents. No screening outcome is assumed.
