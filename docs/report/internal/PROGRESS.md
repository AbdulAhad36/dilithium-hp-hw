# Progress and contribution log

## 13 December 2026 · Planning and template preparation

| Contributor | Work and decision |
|---|---|
| Author | Provided the supervisor's four chapter pattern, named v4 as the format and font reference, requested removal of outdated chapters and specified chapter review before advancing. |
| Author | Selected improved performance over software on general purpose processors or embedded systems as the central motivation. Confirmed that high performance is the design goal. Resource use is a secondary cost. |
| Author | Supplied ten skill categories and five custom skill names. Requested separate internal and review folders. |
| AI assistant | Inspected the proposal, v4 Word structure and layout, local PDF collection, design summaries, selected RTL connections, raw records and coverage tracker. Checked selected official NIST and processor benchmark sources. Prepared the [source register](SOURCE_REGISTER.md) and [issue register](ISSUES.md). |
| AI assistant | Prepared the [plan](../REPORT_PLAN.md), editable [Word outline](../output/Thesis_Outline_v2.docx) and [PDF outline](../output/Thesis_Outline_v2.pdf). Set up and validated five project skills. No substantive chapter draft or final submission was prepared. |
| AI assistant | Saved the original [Word document](template/reference_readonly.docx) before clearing chapters 1 through 5 in [v4](../Dilithium_MidYear_Report_v4_keccak_comparison.docx). Removed the associated cached entries, old figures and chapter tables. Preserved the front matter, appendix and references. Inspected all 15 pages of the edited v4 and the four outline pages in Word renders. |

The working tree was on `integration` at `fd6df36b486f119ae4635a0f7bec223559d1ba58` with pre-existing local changes. Use the [file hashes](EVIDENCE.sha256) to identify the evidence sampled. The commit alone cannot identify every build.

Source screening is preliminary. No simulations, hardware trials, synthesis, timing runs or new measurement campaigns were performed. The original author work, results and RTL remain separate from the planning materials generated with AI assistance.

## 13 December 2026 · Chapter 1 draft

| Contributor | Work and decision |
|---|---|
| Author | Authorised execution of the plan. The software comparison can cover general purpose as well as embedded processors. |
| AI assistant | Drafted all six sections from the planned structure and primary sources. Used the firmware manifest as an illustrative application and framed the research gap around the existing integrated core. Checked the operation controllers and shared datapath against the current RTL. |
| AI assistant | Recorded the evidence and locators in the [Chapter 1 source audit](SOURCE_REGISTER.md#chapter-1-source-audit). Retained bracketed citations from v4. Generated an [editable chapter](../output/Thesis_Chapter_01.docx) and [PDF](../output/Thesis_Chapter_01.pdf) with two editable tables and linked references. Inspected the Word render and corrected the last body page break. |

Chapter 1 is a separate review copy of the main text and its references. It uses the existing v4 body layout and numbering. The [draft text](CHAPTER_01.md) and [Word builder](build_chapter_01.py) are in the internal workspace. The references will be renumbered as needed at thesis assembly. No new measurements were collected.

**Next review.** Author review of Chapter 1. Confirm the framing of performance and the research question before advancing to Chapter 2.

## Chapter 1 revision after author feedback

The author asked for an opening paragraph and a clearer statement of motivation. The assistant added a firmware update example before Section 1.1 and revised Section 1.6 to state why verification latency and signing throughput motivate an FPGA comparison with software. The Word and PDF review copies were regenerated for this revision.

The author selected the opening that starts with the security problem. The assistant inserted the approved text before Section 1.1 and kept the firmware example in that section.

The author requested separate subheadings for the algorithms and FIPS standards. The assistant added the four submission profiles and five standards subsections under Section 1.5, and gave FIPS 197 and FIPS 186-5 their own subsections earlier in the chapter. The [source audit](SOURCE_REGISTER.md#chapter-1-source-audit) records the additional NIST evidence.

The author clarified that each heading should pair the FIPS number, standard name and underlying design. The assistant consolidated Section 1.5 into five subsections and expanded each one to explain the cryptographic role, main steps and implementation implications.

## 14 December 2026 · Chapter 2 draft

The author authorised proceeding after the Chapter 1 revisions. The assistant drafted six sections explaining FIPS 204, the polynomial ring and security assumptions, Keccak and sampling, the three operations, software implementation and hardware motivation. The [chapter evidence](SOURCE_REGISTER.md#chapter-2-source-audit) records relevant parts of the standard, errata, original papers and project source. The 2018 NTT measurements are published component measurements. No new benchmarks were run.

The [Word draft](../output/Thesis_Chapter_02.docx) and [PDF](../output/Thesis_Chapter_02.pdf) apply the Chapter 1 spacing settings. Native tables, equations and cross references were generated from the [draft source](CHAPTER_02.md). The conceptual operation diagram has [editable Draw.io source](figures/operations.drawio), [SVG](figures/operations.svg) and [vector PDF](figures/operations.pdf). The review excerpt has its own page and reference numbering. Continuous numbering will be checked when assembling the thesis.

**Next review.** Author review of Chapter 2 before the literature review.

## 14 December 2026 · Readability revision for Chapters 1 and 2

The author requested a style closer to how they would explain the work. The assistant rewrote the prose in both chapters, using shorter explanations, concrete examples and first person for project decisions. The revision retains the FIPS headings, citations, parameter values, equations and data flow figure. The references still identify the standards and published findings.

The author clarified that the thesis should use no first person. Both chapters now use direct, neutral prose. This preference applies to subsequent chapters.

## 14 December 2026 · Second review of Chapters 1 and 2

The author asked for explanations accessible to a reader new to cryptography, with fewer interruptions from citations. The assistant rewrote the body of both chapters around one hypothetical firmware release, introduced the signature before the algebra and added small arithmetic examples. The signing conditions now have their own editable table. The assistant also revised the diagram, regenerated the Word and PDF copies, inspected the rendered pages and checked citation order and first person wording. All 20 and 9 bibliography entries remain in their respective review copies. The author has yet to approve these drafts.

## 14 December 2026 · Revision for readers without a security background

The author clarified that the reader cannot be assumed to know security terminology. The assistant rewrote both chapters and recorded the audience in the plan. The new examples cover a substituted file, two calculated SHA3-256 prefixes, a deliberately insecure example of cancellation, and the full signing and verification sequence. The standard’s function names and bounds follow the explanation in Section 2.4.4. The assistant checked the arithmetic, citation order, first person wording and rendered layout of 11 and 15 A4 pages respectively. The examples are teaching material. No new hardware results are claimed. Both chapters await review.

## 14 December 2026 · Chapter 3 review draft

The author requested the next chapter after the academic revision of Chapters 1 and 2. The assistant prepared the literature review, checked the original measurements, calculated the comparisons in the text and typeset Tables 6 to 12. The Word and PDF copies are in output/Academic_revision. The previous chapter files were preserved. All 15 rendered A4 pages were inspected. The 23 reference entries match the citations and the document links. Section 3.6 develops the scheduling question in research_gap.text for the integrated implementation. The earlier note describes integration as future work and predates the current design. No new experiment was performed. Chapter 3 awaits author review.

## 14 December 2026 · Chapter 4 hardware part for review

The author requested the hardware design first. The assistant traced the existing RTL and reports, instrumented a private copy of the main simulation for a 15 request diagnostic replay, reconciled the earlier 345 request capture, prepared diagrams and plots, calculated performance comparisons and drafted Sections 4.1 to 4.4.3. Questa reported zero errors and 40 warnings. The short comparison passed and all 15 recorded intervals matched. The previous full regression and FPGA implementation were not rerun. The hardware draft contains Figures 5 to 13 and Tables 13 to 37, with all 32 A4 pages rendered through Word and inspected. The citation and cross reference checks passed. The Word and PDF copies are in output/Academic_revision. No changes to the production design, testbench, historical results or preceding chapter files. The verification part awaits author review of the hardware part.

## 14 December 2026 · Revised Chapter 4 hardware part

The author requested a direct opening, separate operation and port tables, more detailed diagrams, a memory map, a deployment section and the complete comparison. The assistant revised the hardware part, checked all 52 names, widths and directions against dilithium.sv, and inspected the Word export. The revised copy has 45 A4 pages, Figures 5 to 19 and Tables 13 to 36. The comparison and key share the landscape page 41. The first review files remain under academic_revision/first_hardware_review. This revision reused the saved measurements. No new simulation or fit was performed.

## 14 December 2026 · Chapter 4 hardware additions

Added both technical drawings, the signing cycle reconciliation and the architectural contributions section requested by the author. The assistant reviewed the integrated source, reconciled archived observations, drew the figures and prepared the text. The prior review files remain in academic_revision/hardware_before_additions. Checked the 48 page A4 export, Figures 5 to 21, Tables 13 to 37, cross references and 12 reference links. No new hardware run or simulation. Await author review before verification.

## 14 December 2026 · Independent verification chapter

The author requested separate hardware and verification chapters. The assistant preserved the earlier review files under academic_revision/before_chapter_split, updated the organisation in Chapters 1 to 3, retitled Chapter 4 and prepared Chapter 5 from the saved verification material. The work included review of the RTL and UVM flow, matching plan IDs to archived reports, reconstructing outputs and coverage counts, preparation of seven figures and eleven editable tables, drafting and a Word print review. No simulation or board run was added. The reviewed Chapter 5 export has 25 A4 pages, Tables 38 to 48, Figures 22 to 28 and five linked references. The coverage diagram was respaced after rendering. Word and PDF are in output/Academic_revision for author review.

## 14 December 2026 · Verification chapter review

The author requested an account of exercised behaviour in place of coverage statistics. The assistant revised Chapter 5 and the one sentence describing it in Chapter 1. The revision follows the recorded inputs, observations and checks. The original review files and scripts are preserved under academic_revision/before_qualitative_review. Test IDs, waveform clocks, signal names and arithmetic examples remain where they help explain the checks. Results are qualitative. No test suite, coverage database, RTL or board evidence changed. Word and PDF versions are ready for author review.

## 15 December 2026 · Combined thesis for review

The author requested a single thesis and confirmed the proposal details, v4 title, December 2026 submission and sole supervisor. The assistant assembled the five current Word chapters, prepared the preliminary pages, abstract, lists and reproduction appendix, and consolidated the bibliography. The individual chapters remain unchanged. Word refreshed the fields and exported 128 A4 pages including 15 preliminary pages. Review covered rendered pages, continuous numbering, the 28 figure and 46 table page references, 41 bibliography entries and bookmark targets. Table 36 retains its landscape page. The combined Word and PDF files are in output/Academic_revision.

## 15 December 2026 · Illustrated thesis

The author supplied 16 current captures and requested placement in the combined edition. The assistant prepared 12 numbered figures with reversible crops, a colour legend, captions and in-text references in Chapters 4 and 5. The 135-page Word and PDF edition has 40 figures and 46 numbered tables. Word updated the fields and the rendered pages were reviewed. Each figure and table list entry was checked against the PDF, and hashes confirmed that the Word file retained all 16 original images. The prior combined edition is preserved in internal/academic_revision/before_screenshots. No source chapter, simulation or board data was changed.

## 15 December 2026 · Board validation under deployment

The author requested that the physical checks accompany deployment. The combined edition now places the validation discussion in Section 4.4.4 on pages 81 to 83, both figures on page 82. Section 5.9 retains the published vector simulation. The refreshed Word and PDF editions contain 135 pages. Checked the numbering, references, lists and the transition to Section 4.4.5.
