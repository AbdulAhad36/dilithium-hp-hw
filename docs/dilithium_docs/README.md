# Dilithium integration

This folder describes the current integrated KeyGen, Sign and Verify design.
The production top is `src/controller/dilithium.sv`, containing the main
controller and one shared Keccak/sampler/NTT/Process/memory datapath. User level
names 2/3/5 select final FIPS 204 ML-DSA-44/65/87.

The current functional design supports external pure-message and internal-message
Sign/Verify inputs. The saved 100 MHz fit closed timing with 100.23 MHz
worst-corner Fmax and +0.023 ns worst setup slack. Its RTL passed the 15-case
NIST diagnostic comparison. The 345-case campaign belongs to a separate
build. Full current-source verification and board validation remain open.
The live target is 100 MHz, with 150+ MHz as the longer-term goal.

## Design

| Document | Read it for |
|---|---|
| [DILITHIUM_PLAN.md](design/DILITHIUM_PLAN.md) | Work order, gates, naming and evidence policy |
| [SPECIFICATION.md](design/SPECIFICATION.md) | Supported operations, parameters and interface contract |
| [ARCHITECTURE.md](design/ARCHITECTURE.md) | Current controller, shared engines and data paths |
| [PROCESS_FLOW.md](design/PROCESS_FLOW.md) | KeyGen, Sign and Verify execution steps |
| [MEMORY_MAP.md](design/MEMORY_MAP.md) | Four-bank geometry, addresses, lifetimes and diagram |
| [PROCESS_BLOCKS.md](design/PROCESS_BLOCKS.md) | Arithmetic, packing, hints and formatting |
| [PIN_CONFIG.md](design/PIN_CONFIG.md) | Current production ports and virtual-pin configuration |
| [THROUGHPUT.md](design/THROUGHPUT.md) | Current operation clocks and measurement rules |
| [COMPARISION.md](design/COMPARISION.md) | LightHD Table III with our measured results and a short table key |
| [PAST_BUILDS.md](design/PAST_BUILDS.md) | Historical experiment summaries and frozen evidence |

## Verification

| Document | Read it for |
|---|---|
| [REFERENCE_VERIFICATION.md](verification/REFERENCE_VERIFICATION.md) | Functional evidence and reference boundaries |
| [INTEGRATION_VERIFICATION_TESTPLAN.md](verification/INTEGRATION_VERIFICATION_TESTPLAN.md) | Tests and acceptance criteria |
| [COVERAGE.md](verification/COVERAGE.md) | Verification-plan progress, results and functional coverage bins |
| [OUTPUT_SIM_COMAPRE.md](verification/OUTPUT_SIM_COMAPRE.md) | Software, hardware and file-comparison commands |
| [DILITHIUM_VERIFICATION.md](verification/DILITHIUM_VERIFICATION.md) | Test results, linked checks and walkthroughs |
| [KEYGEN_VERIFICATION_PLAN.md](verification/KEYGEN_VERIFICATION_PLAN.md) | KeyGen tests and expected behavior |
| [SIGN_VERIFICATION_PLAN.md](verification/SIGN_VERIFICATION_PLAN.md) | Sign tests and expected behavior |
| [VERIFIER_VERIFICATION_PLAN.md](verification/VERIFIER_VERIFICATION_PLAN.md) | Verify tests and expected behavior |

Active simulation files have descriptive names in `sim/dilithium/`. Open
`FPGA/Quartus/dilithium/dilithium_full.qpf` for the production Quartus project.
Current source paths and reusable individual module packages remain unchanged.
Historical reports and source freezes are separate from the current build and
must not be presented as fresh measurements of it.
