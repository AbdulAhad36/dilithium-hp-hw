# Revision outline and duplication review

14 December 2026. The review inputs remain in the parent internal directory and in the original output folder. The revised copies have a separate build and output folder. No submission or approval is implied.

## Evidence before drafting

The two retained drafts were read in full and their prose checked against the Word copies. The author’s v4 reference and spacing amendments govern the review documents. The local mathematics proposal is for a different degree and document type. NED's postgraduate prospectus requires the department’s prescribed format. The published Physics MS guidelines and Electronic Engineering undergraduate project guidance do not establish the requirements for this degree. The exact departmental instructions on disclosure and any further formatting rule remain to be confirmed.

The project source list, controller selection, shared engines, sign scheduling, host limits, test environment, board and simulation records, synthesis and routed reports were inspected. The existing evidence register supplies the initial paper map. A working tree with uncommitted changes cannot be equated to a historical implementation run by branch name.

## Chapter 1 · Introduction and motivation

1. Application and performance context. Open with independent verification and the cost of a complete operation.
2. Security services and the quantum threat. Condense AES, hashes, MACs, public key signatures and key establishment. Separate Shor’s assumptions and Grover’s query complexity from practical demonstrations.
3. NIST standardisation. Separate approved standards from proposed work. Compare signatures at matching categories.
4. Why ML-DSA. Introduce computational dependencies and storage pressure without repeating Chapter 2.
5. Engineering problem and research gap. Compare the boundaries of PALS and LightHD, separate whole operation time from clock rate, restrict claims about prior verification.
6. Measurable objectives. Define the workload, baselines, timing interval and acceptance evidence.
7. Contributions. Distinguish the local controller, schedule and checking environment from established primitives.
8. Scope and limitations. Include operating modes, working limits, two platforms, measurement boundaries, functional versus physical assurance.
9. Organisation. Map to Chapters 2, 3 and 4.

## Chapter 2 · Theoretical background of ML-DSA

1. Notation and arithmetic. Define the ring, centred representatives, reduction, vector dimensions and negacyclic product.
2. Public relation and security assumptions. Separate recovery, forgery and conditional proof models.
3. Parameters and derived storage. Distinguish expanded data, packed keys and local interfaces.
4. Keccak and SHAKE. State, round, padding, rates, dependencies and diagram.
5. NTT. Ordered roots, forward and inverse transforms, matched butterflies, cost and access patterns.
6. Sampling. Define all six functions, byte consumption, fixed and variable cases.
7. Decomposition and hints. State tie rules, interval boundary and correction direction.
8. Encoding. Derive lengths, distinguish canonical input from valid arithmetic.
9. Key generation. Seed expansion through packing.
10. Signing. Formatting, rejection conditions, attempt boundaries and flow diagram.
11. Verification. Cancellation, hint recovery, rejection.
12. Computational consequences and transition to literature review.

## Material removed or moved

Keep one firmware application, remove the repeated version narrative, elementary number representation, clock definitions and insecure scalar analogue. Replace arithmetic analogies with a ring example and a transform check. Place the full parameter table, sponge and algorithms in Chapter 2 only. Defer detailed software history and comparative times to Chapter 3. Reserve controller diagrams, measured results and plan coverage tables for Chapter 4. Keep a shared reference numbering scheme across review copies.
