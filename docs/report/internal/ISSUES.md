# Unresolved questions

The author confirmed the v4 template, the four chapter structure and high performance over software on general purpose processors or embedded systems as the main objective. The original title stays in place. Use this list to determine which claims can be made at each review.

| ID | When needed | Question and next step |
|---|---|---|
| I01 | Chapter 1 and final submission | Confirm any department rule on AI assistance, permitted use and disclosure. The midyear certificate and proposal similarity reports do not establish policy for this thesis. Keep the contribution record and use the author's actual approval documents. |
| I02 | Chapters 3 and 4 | Select comparable software baselines. Consider general purpose CPU benchmarks such as AVX2 alongside embedded results. Check the [pqm4 benchmark](https://github.com/mupq/pqm4/blob/master/benchmarks.md) and the local MSP430 manuscript. Record the software revision, clock, device, compiler, message size, randomness, retries, verification outcome, timing boundary and sample size. Ask the author about any separate measurement before describing a local CPU benchmark. Chapter 1 states the research question without a numerical speedup. |
| I03 | Chapters 1 and 2, final assembly | Checked the [FIPS 204 potential updates](fips-204-potential-updates.xlsx) on 14 December 2026 against the Chapter 2 descriptions. The draft uses the formatted message, the correct commitment hash input order, a single NTT evaluation and the proposed retry estimates. A full conformance audit of optional limits and implementation behaviour belongs with verification. Refresh FN-DSA publication status at final assembly. |
| I04 | Chapters 2 and 3 | The 2018 local presentation is distinct from the [original peer reviewed article](https://doi.org/10.13154/tches.v2018.i1.238-268), now checked for Chapter 2. The historical NTT measurement comes from the article's Table 1. P07 is mislabeled and duplicates P08. P05 supplies the 2021 specification. P33 has placeholder publication metadata and still requires screening. |
| I05 | Chapter 3 | Finish primary table and publication checks for all eight comparison studies and determine eligibility for additional papers. Some FPGA parts, speed grades and averages remain uncertain. Use an explicit missing value where unresolved. |
| I06 | Chapter 4 | The architecture overview describes a 128 bit transfer. The integrated Keccak and sampler parameters select 64 bits. Distinguish the 128 bit raw port and the active sampling connection in the diagram. Recheck all other branch notes against the live instances. |
| I07 | Chapter 4 | Every saved Sign case differs between the physical board CSV and the later simulation. Identify the source snapshots and timing boundaries before explaining why. Keep the December 9 board run distinct from the December 11 core results. |
| I08 | Chapter 4 | The 15 case block activity table uses earlier pacing. Verify the version and interval for each number. Obtain a compatible trace or label it as historical and omit it from current comparisons. |
| I09 | Chapter 4 | The proposal includes power. Vivado run directories contain power reports. Check their checkpoint, clock, switching assumptions and design scope before use. Ask the author whether power remains an assessed objective. An estimate cannot establish measured energy savings. |
| I10 | Chapter 4 | Confirm the coverage snapshot and build. SG-C01 has prepared inputs and VF-A02 is partial in the tracker. Four KeyGen reports are linked under timing_focus. Inspect those evidence files as well as the normal UVM folders. Do not infer UVM completion from NIST results. |
| I11 | Final assembly | Confirm seat number, supervisors, submission date, precise degree line, SDG text, citation requirements and approved declarations. Keep the old abstract, certificate, commands and references out of the new manuscript until independently rebuilt or authorised. |

The 14 December revision assumes no previous study of cryptography. Both chapters remain open for author review. The firmware release is hypothetical. The arithmetic in Section 2.2.1 demonstrates cancellation only and is explicitly insecure. The existing questions on assistance policy, final source checks and the choice of software baseline remain open.

Close each item with a dated source or author decision. An omitted comparison should carry an explanation where it affects the conclusion.

## Chapter 3 · 14 December 2026

Author review pending. The Skylake results are for Round 3. The live pqm4 data give cycle and stack counts for ML-DSA but do not by themselves provide matched end to end latency for the thesis workload. A numerical software speedup in Chapter 4 needs a comparable clock, input distribution and measurement interval. The device speed grade for the main LightHD frequency is left unspecified. The grade 2 frequency is a separate result. The ML-DSA-OSH measurements come from the full version. The DATE publication is cited for identification only.

## Chapter 4 · Hardware part · 14 December 2026

Author review pending before the verification part. The December 9 board recording, December 11 full simulation and December 14 diagnostic replay are distinct records. The 180 signing intervals differ between board and simulation. Do not infer a causal speedup from this difference. Reproducing it requires the same identified bitstream and RTL with the same requests and handshakes. The timing checkpoint describes internal paths. End to end desktop or embedded software speedup remains unmeasured.

## Chapter 4 · Revised hardware part

The hardware section awaits author review before the UVM section. The comparison preserves the distinction between timings for different key preparation conditions and area for different operation sets. The reason for the difference between the archived signing intervals remains unresolved. The revised deployment section reports the board results independently.

## Chapter 4 · Signing trace reconciliation

Table 33 accounts for the 533 clock difference in Level 3 group 3 case 41. The earlier simulation differs from the board by 444 clocks for group 3 case 31. Eight of the nine earlier totals match the board. The three traces do not establish the attribution of the entire 368,866 clock difference. Retain the distinction between FPGA totals and simulated states.

## Chapter 5 · Evidence limits · 14 December 2026

The register credits 76 of 219 plan entries. SG-C01 has prepared inputs but no recorded passing UVM run. VF-A02 lacks a second challenge output block. Long retries have separate evidence outside the 28 database merge. No assertion coverage percentage or common source revision has been established for all archives. Do not combine historical module coverage, merged functional bins or diagnostic code coverage. The KG-M03 description in the older notes names bank 3 for packed t1 while the current map uses bank 1. The text reports the verified transfer counts without assigning the old test to the current bank. The signing cycle exception remains open as documented in Chapter 4.

## Chapter 5 · Interpretation of verification evidence

A whole core figure of 40% was suggested. Neither the plan register nor the compatible database merge measures that quantity. Keep the two measures distinct in the internal record. The author facing revision describes observed behaviour and makes no claim about the fraction of all possible core behaviour verified. Previous evidence limits remain applicable.

## Combined thesis · Author and supervisor review

The author confirmed the v4 title, EL-25B5008, the proposal degree details, Dr. Fahim Ul Haq as sole supervisor and December 2026. Review the declaration, acknowledgments and mapping to Goals 9 and 16 before submission. The signature, date and similarity fields remain blank. Insert the official Turnitin report when available. No supervisor approval or similarity score has been assumed.

## 15 December 2026 · Scope of the photographs and captures

The Programmer capture shows 067B216D. The assembler report associated with the benchmark records 0683B0E8. Figure 26 illustrates device selection and successful configuration only. It cannot identify the image used to collect the timing data. Figure 33 ends at the start of signing attempt five. The evidence for the signature transfer comes from the recorded SG-R02 output. Figure 37 is scoped to the KG-C02 cross. No new experiments were run.
