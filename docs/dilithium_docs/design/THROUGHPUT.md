# Operation clocks and throughput

## Latest measurement

The December 6, 2026 Vivado `impl_1` core fit on Artix-7 (XC7A200T-FBG484-3) met **5.880 ns (170.068 MHz)** after post-route optimization. Worst setup slack was **0.000 ns** at report precision, setup TNS was **0.000 ns**, and worst hold slack was **+0.088 ns**, with zero failing setup or hold endpoints. The placed design used **47,961 LUTs, 26,493 flip-flops, 8 DSPs and 19 BRAM36 tiles**. [Final timing](../../../FPGA/Vivado/dilithium/dilithium_vivado.runs/impl_1/dilithium_timing_summary_postroute_physopted.rpt#L127) · [Placed utilization](../../../FPGA/Vivado/dilithium/dilithium_vivado.runs/impl_1/dilithium_utilization_placed.rpt#L34)

The December 6 full NIST comparison passed **345/345 cases** across 75 KeyGen, 180 Sign and 90 Verify cases. It matched **1,054,960 key and signature bytes**, 70 Verify digests and all 18 valid / 72 invalid Verify verdicts. The verified run’s cycle file matches the linked copy byte for byte. [Per-case cycle records](../../../sim/dilithium/results/NIST_full/cycles.txt)

## How cycles and rates are calculated

At each operation's completion, the testbench records `end_cycle − start_cycle`. The count includes input and output pacing during the operation. [Start count](../../../tb/tb_dilithium/tb_main.sv#L738) · [Elapsed cycles](../../../tb/tb_dilithium/tb_main.sv#L879) · [Write cycle report](../../../tb/tb_dilithium/tb_main.sv#L898)

```text
Clock frequency (MHz)    = 1,000 ÷ 5.880 ≈ 170.068
Mean cycles              = total cycles ÷ cases
Best observed Sign       = minimum cycles among the 60 cases at that level
Latency estimate (µs)    = cycles × 5.880 ÷ 1,000
Operation-rate estimate  = 1,000,000,000 ÷ (5.880 × cycles)
```

Rates use the fitted core clock and simulated cycle counts. Board-level throughput will depend on the host interface and any additional stalls.

## Full NIST cycle results

| Operation | Level | Cases | Total cycles or fastest case | Cycles per operation | Estimated latency (µs) | Estimated operations/s |
| --- | ---: | ---: | --- | ---: | ---: | ---: |
| KeyGen average | 2 | 25 | 122,699 | 4,907.96 | 28.859 | 34,651.47 |
| Sign best observed | 2 | 60 | [sign_L2_tg8_tc116](../../../sim/dilithium/results/NIST_full/cycles.txt#L132) | 13,063 | 76.810 | 13,019.06 |
| Sign average | 2 | 60 | 2,473,146 | 41,219.10 | 242.368 | 4,125.95 |
| Verify average (valid only) | 2 | 6 | 43,959 | 7,326.50 | 43.080 | 23,212.72 |
| Verify average (all cases) | 2 | 30 | 177,422 | 5,914.07 | 34.775 | 28,756.53 |
| KeyGen average | 3 | 25 | 194,833 | 7,793.32 | 45.825 | 21,822.28 |
| Sign best observed | 3 | 60 | [sign_L3_tg15_tc219](../../../sim/dilithium/results/NIST_full/cycles.txt#L190) | 18,540 | 109.015 | 9,173.03 |
| Sign average | 3 | 60 | 3,254,982 | 54,249.70 | 318.988 | 3,134.91 |
| Verify average (valid only) | 3 | 6 | 63,271 | 10,545.17 | 62.006 | 16,127.58 |
| Verify average (all cases) | 3 | 30 | 246,228 | 8,207.60 | 48.261 | 20,720.80 |
| KeyGen average | 5 | 25 | 299,208 | 11,968.32 | 70.374 | 14,209.85 |
| Sign best observed | 5 | 60 | [sign_L5_tg12_tc168](../../../sim/dilithium/results/NIST_full/cycles.txt#L154) | 26,053 | 153.192 | 6,527.77 |
| Sign average | 5 | 60 | 4,366,223 | 72,770.38 | 427.890 | 2,337.05 |
| Verify average (valid only) | 5 | 6 | 84,038 | 14,006.33 | 82.357 | 12,142.22 |
| Verify average (all cases) | 5 | 30 | 357,336 | 11,911.20 | 70.038 | 14,277.99 |

Sign averages include retries. The comparison table uses valid-only Verify averages. Across all 90 Verify cases, the mixed average is **8,677.62 clocks**.

[Comparison table](COMPARISION.md) · [Simulation commands](../verification/OUTPUT_SIM_COMAPRE.md)
