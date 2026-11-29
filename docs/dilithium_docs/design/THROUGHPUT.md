# Operation clocks and throughput at 100 MHz

## Measurement status

The saved seed-1 Cyclone V fit closed timing at **100 MHz (10.000 ns)**.
Its worst-corner Fmax was **100.23 MHz**, with **+0.023 ns** worst setup
slack, **0 ns** setup TNS, and **+0.121 ns** worst hold slack. The calculations
below use the timing-checked **100 MHz** operating point, which is also the
live project target. See the [timing specification](SPECIFICATION.md#physical-and-acceptance-constraints).

## Where the cycle counts come from

The full NIST run passed **345/345 cases** on the RTL from the saved fit.
It ran 25 KeyGen, 60 Sign and 30 Verify cases per level. Each Verify set
contains 6 valid and 24 invalid signatures. All 345 cycle counts match the
detailed completion records. [Cycle report](../../../sim/dilithium/results/NIST_full/cycles.txt) · [Detailed capture](../../../sim/dilithium/results/NIST_full/main_outputs.txt)

The bench records `cycles - start_cycle` at completion. The count includes
input and output pacing during the operation. [Start count](../../../tb/tb_dilithium/tb_main.sv#L623) · [Elapsed cycles](../../../tb/tb_dilithium/tb_main.sv#L764) · [Write cycle report](../../../tb/tb_dilithium/tb_main.sv#L782)

## Full calculation

```text
Clock frequency        = 100 MHz = 100,000,000 clocks/s
Clock period           = 1,000 ÷ 100 = 10 ns
Mean cycles            = total cycles ÷ cases
Best observed Sign     = minimum cycles across the 60 Sign cases
Latency (µs)           = cycles ÷ 100
Estimated rate (ops/s) = 100,000,000 ÷ cycles

Level 2 average Sign  = 3,642,419 ÷ 60 ≈ 60,706.98 cycles
Mean latency          = (3,642,419 ÷ 60) ÷ 100 ≈ 607.070 µs
Estimated rate        = 100,000,000 × 60 ÷ 3,642,419 ≈ 1,647.26 signatures/s
```

| Operation | Level | Cases | Total cycles or fastest case | Cycles per operation | Latency (µs) | Estimated ops/s |
| --- | ---: | ---: | --- | ---: | ---: | ---: |
| KeyGen average | 2 | 25 | 202,262 | 8,090.48 | 80.905 | 12,360.21 |
| Sign best observed | 2 | 60 | [sign_L2_tg8_tc110](../../../sim/dilithium/results/NIST_full/cycles.txt#L126) | 19,101.00 | 191.010 | 5,235.33 |
| Sign average | 2 | 60 | 3,642,419 | 60,706.98 | 607.070 | 1,647.26 |
| Verify average (valid only) | 2 | 6 | 65,059 | 10,843.17 | 108.432 | 9,222.40 |
| Verify average (all) | 2 | 30 | 261,376 | 8,712.53 | 87.125 | 11,477.72 |
| KeyGen average | 3 | 25 | 348,750 | 13,950.00 | 139.500 | 7,168.46 |
| Sign best observed | 3 | 60 | [sign_L3_tg3_tc41](../../../sim/dilithium/results/NIST_full/cycles.txt#L102) | 28,418.00 | 284.180 | 3,518.90 |
| Sign average | 3 | 60 | 5,196,326 | 86,605.43 | 866.054 | 1,154.66 |
| Verify average (valid only) | 3 | 6 | 97,106 | 16,184.33 | 161.843 | 6,178.81 |
| Verify average (all) | 3 | 30 | 375,533 | 12,517.77 | 125.178 | 7,988.65 |
| KeyGen average | 5 | 25 | 549,139 | 21,965.56 | 219.656 | 4,552.58 |
| Sign best observed | 5 | 60 | [sign_L5_tg5_tc71](../../../sim/dilithium/results/NIST_full/cycles.txt#L117) | 42,036.00 | 420.360 | 2,378.91 |
| Sign average | 5 | 60 | 7,589,391 | 126,489.85 | 1,264.899 | 790.58 |
| Verify average (valid only) | 5 | 6 | 135,811 | 22,635.17 | 226.352 | 4,417.90 |
| Verify average (all) | 5 | 30 | 580,057 | 19,335.23 | 193.352 | 5,171.91 |

All three fastest Sign cases passed on the first attempt. The Sign averages
include retries. The comparison table uses **valid-only Verify**. The
**all** rows show the full NIST mix, including early rejections. Calculations
use unrounded cycles. Board throughput also depends on host transfers and
any additional stalls.

[Comparison table](COMPARISION.md) · [Simulation commands](../verification/OUTPUT_SIM_COMAPRE.md)
