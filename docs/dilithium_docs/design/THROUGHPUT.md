# Operation clocks and throughput

## Latest measurement

The seed-1 Cyclone V fit completed successfully on November 30, 2026. TimeQuest reports **97.14 MHz worst-corner Fmax**. The requested clock in the fitted SDC is **8.500 ns (117.65 MHz)**, so timing is **not closed** at that constraint: worst setup slack is **−1.794 ns** and setup TNS is **−3,954.794 ns**. Hold slack is positive at **+0.088 ns** worst corner.

The full NIST simulation capture passed **345/345 cases**: 75 KeyGen, 180 Sign and 90 Verify. The independent capture checker matched **1,054,960 key/signature bytes**, 70 Verify digests, and 18 valid / 72 invalid Verify results. The per-case cycle records are in [cycles.txt](../../../sim/dilithium/results/NIST_full/cycles.txt); the detailed DUT output is in [main_outputs.txt](../../../sim/dilithium/results/NIST_full/main_outputs.txt).

## How cycles and rates are calculated

At each operation's completion, the testbench records `end_cycle − start_cycle`. The count includes input and output pacing during the operation. [Start count](../../../tb/tb_dilithium/tb_main.sv#L623) · [Elapsed cycles](../../../tb/tb_dilithium/tb_main.sv#L764) · [Write cycle report](../../../tb/tb_dilithium/tb_main.sv#L782)

```text
Clock period at reported Fmax = 1,000 ÷ 97.14 MHz = 10.294 ns
Mean cycles                   = total cycles ÷ cases
Best observed Sign            = minimum cycles among the 60 cases at that level
Latency estimate (µs)         = mean cycles ÷ 97.14
Operation-rate estimate       = 97.14 × 1,000,000 ÷ mean cycles
```

The latency and operation-rate columns are **estimates at the reported Fmax**, not a separately measured board clock. The fit does not meet its 8.500 ns SDC target, and the SDC excludes external I/O paths, so these numbers do not claim a timing-closed board operating point.

## Full NIST cycle results

| Operation | Level | Cases | Total cycles or fastest case | Mean cycles | Estimated latency (µs) | Estimated operations/s |
| --- | ---: | ---: | --- | ---: | ---: | ---: |
| KeyGen average | 2 | 25 | 132,816 | 5,312.64 | 54.691 | 18,284.69 |
| Sign best observed | 2 | 60 | [sign_L2_tg8_tc110](../../../sim/dilithium/results/NIST_full/cycles.txt#L126) | 17,583 | 181.007 | 5,524.65 |
| Sign average | 2 | 60 | 3,156,352 | 52,605.87 | 541.547 | 1,846.56 |
| Verify average (valid only) | 2 | 6 | 65,154 | 10,859.00 | 111.787 | 8,945.58 |
| Verify average (all cases) | 2 | 30 | 261,801 | 8,726.70 | 89.836 | 11,131.36 |
| KeyGen average | 3 | 25 | 228,747 | 9,149.88 | 94.193 | 10,616.53 |
| Sign best observed | 3 | 60 | [sign_L3_tg3_tc41](../../../sim/dilithium/results/NIST_full/cycles.txt#L102) | 24,821 | 255.518 | 3,913.62 |
| Sign average | 3 | 60 | 4,153,462 | 69,224.37 | 712.625 | 1,403.26 |
| Verify average (valid only) | 3 | 6 | 92,434 | 15,405.67 | 158.592 | 6,305.47 |
| Verify average (all cases) | 3 | 30 | 357,646 | 11,921.53 | 122.725 | 8,148.28 |
| KeyGen average | 5 | 25 | 329,433 | 13,177.32 | 135.653 | 7,371.76 |
| Sign best observed | 5 | 60 | [sign_L5_tg24_tc347](../../../sim/dilithium/results/NIST_full/cycles.txt#L243) | 34,392 | 354.046 | 2,824.49 |
| Sign average | 5 | 60 | 5,525,181 | 92,086.35 | 947.976 | 1,054.88 |
| Verify average (valid only) | 5 | 6 | 118,913 | 19,818.83 | 204.023 | 4,901.40 |
| Verify average (all cases) | 5 | 30 | 512,878 | 17,095.93 | 175.993 | 5,682.05 |

Sign averages include all NIST signing cases and their retries. The best Sign row is only the fastest observed case; it does not represent typical signing time. Valid-only Verify is used for paper comparison; all-case Verify also includes the early-invalid cases. The measured cycle counts include the testbench's pacing, so real system throughput will also depend on the host interface and any additional stalls.

[Comparison table](COMPARISION.md) · [Simulation commands](../verification/OUTPUT_SIM_COMAPRE.md)
