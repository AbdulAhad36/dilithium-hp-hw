---
name: research-auditor
description: Audit original Dilithium papers and standards, verify citations and compare software, FPGA and verification results for the thesis.
---

Use `docs/report/internal/SOURCE_REGISTER.md` and the primary files it identifies. The local comparison table supplies leads. Before using a claim, inspect the underlying section, table, caption and notes.

1. Match title, author order, venue, publication year, DOI and version to the original and publisher. Record the printed page and PDF sheet when different. Separate a preprint from its published version. Check NIST errata and distinguish candidate algorithms from standards.
2. For every numerical comparison, extract algorithm revision, operation, parameter set, device and speed grade, implementation stage, clock, I/O boundary, message length, retries, sample size, best or average, and resource scope. Use “unreported” for absent details. Record any recalculation explicitly.
3. Review complete Dilithium designs in Chapter 3. Identify processor work in hybrid designs. Separate signer resources, complete cores and other platforms. Use component papers only in the corresponding Chapter 4 comparisons. Apply the same selection rules to stronger and weaker results.
4. Link each unverified item to the issue register. Preserve contrary evidence. Cite a paper's recommendations separately from the author's interpretation of the research gap.
