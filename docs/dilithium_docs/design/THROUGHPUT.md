# Operation clocks and throughput

## Latest measurement

The December 11, 2026 Vivado `impl_1` core fit on Artix-7 (XC7A200T-FBG484-3) met **5.880 ns (170.068 MHz)** after an extra `AggressiveExplore` pass on the routed checkpoint. Worst setup slack was **+0.007 ns**, worst hold slack was **+0.095 ns**, and TNS and THS were both **0.000 ns**, with zero failing setup or hold endpoints. Worst pulse-width slack was **+1.890 ns**, with zero failures. Estimated Fmax from setup slack is **170.27 MHz**. The final checkpoint uses **44,985 LUTs, 22,971 flip-flops, 8 DSPs and 18.5 BRAM36 tiles**. [Final timing](../../../sim/dilithium/work_guard/clock_460_screen/local_control_screen/timing_closure/post_route_timing.rpt#L127) · [Final utilization](../../../sim/dilithium/work_guard/clock_460_screen/local_control_screen/timing_closure/post_route_utilization.rpt#L34)

The December 11 NIST comparison with DE1-SoC pacing passed **345/345 cases** across 75 KeyGen, 180 Sign and 90 Verify cases. It matched **1,054,960 key and signature bytes**, 70 Verify digests and all 18 valid / 72 invalid verdicts. The extra implementation pass used the same RTL. [Per-case cycle records](../../../sim/dilithium/results/NIST_board_match/cycles.txt)

## How cycles and rates are calculated

The testbench counts from the accepted start command through accepted completion. It feeds inputs when the core is ready and takes outputs using the same interface pacing as the board wrapper. [Start count](../../../tb/tb_dilithium/tb_main.sv#L785) · [Elapsed cycles](../../../tb/tb_dilithium/tb_main.sv#L924) · [Write cycle report](../../../tb/tb_dilithium/tb_main.sv#L949)

```text
Clock frequency (MHz)    = 1,000 ÷ 5.880 ≈ 170.068
Mean cycles              = total cycles ÷ cases
Best observed Sign       = minimum cycles among the 60 cases at that level
Latency estimate (µs)    = cycles × 5.880 ÷ 1,000
Operation-rate estimate  = 1,000,000,000 ÷ (5.880 × cycles)
```

Rates use the closed Artix-7 clock target and simulated cycle counts. Board throughput also depends on the host interface and any additional stalls.

## Full NIST cycle results

| Operation | Level | Cases | Total cycles or fastest case | Cycles per operation | Estimated latency (µs) | Estimated operations/s |
| --- | ---: | ---: | --- | ---: | ---: | ---: |
| KeyGen average | 2 | 25 | 118,596 | 4,743.84 | 27.894 | 35,850.29 |
| Sign best observed | 2 | 60 | [sign_L2_tg8_tc116](../../../sim/dilithium/results/NIST_board_match/cycles.txt#L133) | 12,561 | 73.859 | 13,539.37 |
| Sign average | 2 | 60 | 2,349,173 | 39,152.88 | 230.219 | 4,343.69 |
| Verify average (valid only) | 2 | 6 | 43,114 | 7,185.67 | 42.252 | 23,667.68 |
| Verify average (all cases) | 2 | 30 | 171,709 | 5,723.63 | 33.655 | 29,713.30 |
| KeyGen average | 3 | 25 | 187,216 | 7,488.64 | 44.033 | 22,710.14 |
| Sign best observed | 3 | 60 | [sign_L3_tg15_tc219](../../../sim/dilithium/results/NIST_board_match/cycles.txt#L191) | 17,846 | 104.934 | 9,529.76 |
| Sign average | 3 | 60 | 3,087,619 | 51,460.32 | 302.587 | 3,304.84 |
| Verify average (valid only) | 3 | 6 | 62,725 | 10,454.17 | 61.470 | 16,267.97 |
| Verify average (all cases) | 3 | 30 | 241,538 | 8,051.27 | 47.341 | 21,123.14 |
| KeyGen average | 5 | 25 | 291,322 | 11,652.88 | 68.519 | 14,594.51 |
| Sign best observed | 5 | 60 | [sign_L5_tg5_tc64](../../../sim/dilithium/results/NIST_board_match/cycles.txt#L111) | 25,002 | 147.012 | 6,802.18 |
| Sign average | 5 | 60 | 4,257,600 | 70,960.00 | 417.245 | 2,396.67 |
| Verify average (valid only) | 5 | 6 | 83,055 | 13,842.50 | 81.394 | 12,285.93 |
| Verify average (all cases) | 5 | 30 | 350,044 | 11,668.13 | 68.609 | 14,575.43 |

Sign averages include retries. The comparison table uses all 30 Verify cases at each level. Across all 90 Verify cases, the average is **8,481.01 clocks**.

[Comparison table](COMPARISION.md) · [Simulation commands](../verification/OUTPUT_SIM_COMAPRE.md)
