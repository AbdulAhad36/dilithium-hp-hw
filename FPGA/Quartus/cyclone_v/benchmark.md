# Dilithium FPGA benchmark

**9 December 2026 · DE1-SoC Rev G (G0) · 345/345 NIST cases passed**

## Board and timing

| Item | Result |
|---|---|
| FPGA | Intel Cyclone V SoC `5CSEMA5F31C6` |
| Board clock | 50 MHz oscillator |
| Core clock during test | 85 MHz nominal, 85.01 MHz PLL output in TimeQuest |
| Lowest reported core Fmax | 100.42 MHz at slow 1.10 V, 85 °C |
| Worst setup / hold slack | **+1.806 ns / +0.074 ns** across four corners |
| Final placed resources | 32,070 / 32,070 ALMs [A], 44,781 combinational ALUTs for logic, 28,454 registers, 88 M10Ks, 8 DSP blocks, 1 PLL |
| Host interface | Onboard USB-Blaster II → JTAG → Avalon-ST byte stream → FPGA packet handler |
| Programmed image | `dilithium_jtag.sof`, Quartus checksum `0x0683B0E8` |

TimeQuest reports the external TDI, TMS, and TDO paths as unconstrained I/O. The board, PLL, and JTAG clocks are constrained. [TimeQuest report](output_files/dilithium_jtag.sta.rpt#L124) · [Four-corner slack](output_files/dilithium_jtag.sta.summary) · [Fitter report](output_files/dilithium_jtag.fit.rpt#L2612) · [Assembler report](output_files/dilithium_jtag.asm.rpt#L110)

## Correctness and total run time

| Operation | Passed | Reference comparison |
|---|---:|---|
| KeyGen | 75/75 | 75 public keys and 75 secret keys, **433,600 bytes** matched exactly |
| Sign | 180/180 | 180 signatures, **621,360 bytes** matched exactly |
| Verify | 90/90 | **18 accepts and 72 rejects** matched the published verdicts |
| **Total** | **345/345** | **1,054,960 key and signature bytes**, plus 90 Verify verdicts |

- The runner sent the inputs in `main_inputs.txt` and compared FPGA replies with `main_expected.json`, prepared from the published NIST FIPS 204 vectors. Levels 2, 3, and 5 correspond to ML-DSA-44, ML-DSA-65, and ML-DSA-87. The suite covers supported external and internal-message cases. The FPGA interface exposes Verify verdicts. The RTL simulation also checks 70 internal Verify digests. [Input fixtures](../../../sim/dilithium/results/NIST_full/main_inputs.txt) · [Expected results](../../../sim/dilithium/results/NIST_full/main_expected.json) · [Board checker](benchmark.py#L105)
- **Full-run elapsed time was about 35–36 s**, measured from the sender process start (14:46:45 PKT, second precision) to the final CSV write (14:47:20.58 PKT). The sum of all 345 request/reply timings was **33.569 s**. The FPGA spent **11,423,683 clocks**, or **134.396 ms** in total, on core operations. [Saved FPGA capture](output_files/board_cycles_full.csv)

## Measured DE1-SoC performance and historical simulation comparison

| Operation | Level | Cases | FPGA cycles min / mean / max | FPGA core latency µs min / mean / max | Mean JTAG round trip ms | Mean simulation cycles | Mean FPGA − sim cycles |
|---|---:|---:|---:|---:|---:|---:|---:|
| KeyGen | 2 | 25 | 4,610 / 4,743.84 / 4,808 | 54.24 / 55.81 / 56.56 | 55.68 | 4,907.96 | −164.12 |
| KeyGen | 3 | 25 | 7,441 / 7,488.64 / 7,516 | 87.54 / 88.10 / 88.42 | 59.64 | 7,793.32 | −304.68 |
| KeyGen | 5 | 25 | 11,524 / 11,652.88 / 11,856 | 135.58 / 137.09 / 139.48 | 59.78 | 11,968.32 | −315.44 |
| Sign | 2 | 60 | 12,940 / 41,088.82 / 155,703 | 152.24 / 483.40 / 1,831.80 | 99.93 | 41,219.10 | −130.28 |
| Sign | 3 | 60 | 18,384 / 54,085.45 / 222,926 | 216.28 / 636.30 / 2,622.66 | 104.75 | 54,249.70 | −164.25 |
| Sign | 5 | 60 | 25,826 / 72,546.70 / 174,125 | 303.84 / 853.49 / 2,048.53 | 124.15 | 72,770.38 | −223.68 |
| Verify | 2 | 30 | 1,068 / 5,723.63 / 8,666 | 12.56 / 67.34 / 101.95 | 87.70 | 5,914.07 | −190.43 |
| Verify | 3 | 30 | 1,596 / 8,051.27 / 11,289 | 18.78 / 94.72 / 132.81 | 111.25 | 8,207.60 | −156.33 |
| Verify | 5 | 30 | 2,121 / 11,668.13 / 15,154 | 24.95 / 137.27 / 178.28 | 116.42 | 11,911.20 | −243.07 |

- **Functional results matched.** The board and the saved Questa run both passed all 345 cases against the same reference bytes and verdicts. [Simulation result and measurement method](../../../docs/dilithium_docs/design/THROUGHPUT.md#full-nist-cycle-results)
- **Cycle counts differed on 345/345 matched case labels.** The board recorded **62–397 fewer clocks per case**, or **68,394 fewer clocks overall (0.60%)**. The FPGA wrapper buffers inputs before issuing the core command and captures outputs before sending the JTAG reply. The simulation testbench includes its own input and output pacing in the operation count. These are measured differences between the two test harnesses. [FPGA CSV](output_files/board_cycles_full.csv) · [Simulation cycles](../../../sim/dilithium/results/NIST_full/cycles.txt)
- **Core latency** is FPGA cycles ÷ 85 MHz. **JTAG round trip** measures the host sending the request and reading the reply, including the operation. Verify averages include both accepts and rejects.

## Latest simulation and historical offset calculation

The December 11 simulation with board pacing passed all 345 cases. Compared with the December 9 board capture, all 75 KeyGen and 90 Verify cycle counts match exactly. The 180 Sign cases take 364 to 12,380 fewer clocks in the current simulation. The latest RTL has no matching DE1-SoC measurement in this benchmark. [Latest simulation cycles](../../../sim/dilithium/results/NIST_board_match/cycles.txt) · [Direct per-case comparison](../../../sim/dilithium/results/NIST_board_match/board_cycle_comparison.csv)

The following calculation carries forward the historical FPGA minus simulation difference for each matching NIST case. It is an arithmetic scenario. Since the latest simulation already uses board pacing, this adjustment can count a pacing effect twice and should not be used to infer board performance for this RTL.

```text
Historical offset   = December 9 board clocks − earlier simulation clocks
Adjusted scenario   = December 11 simulation clocks + historical offset
```

| Operation | Level | Cases | Latest simulation mean cycles | Historical mean offset | Adjusted scenario cycles min / mean / max |
|---|---:|---:|---:|---:|---:|
| KeyGen | 2 | 25 | 4,743.84 | −164.12 | 4,442 / 4,579.72 / 4,643 |
| Sign | 2 | 60 | 39,152.88 | −130.28 | 12,430 / 39,022.60 / 146,955 |
| Verify | 2 | 30 | 5,723.63 | −190.43 | 726 / 5,533.20 / 8,475 |
| KeyGen | 3 | 25 | 7,488.64 | −304.68 | 7,140 / 7,183.96 / 7,212 |
| Sign | 3 | 60 | 51,460.32 | −164.25 | 17,689 / 51,296.07 / 210,387 |
| Verify | 3 | 30 | 8,051.27 | −156.33 | 1,225 / 7,894.93 / 11,198 |
| KeyGen | 5 | 25 | 11,652.88 | −315.44 | 11,211 / 11,337.44 / 11,543 |
| Sign | 5 | 60 | 70,960.00 | −223.68 | 24,778 / 70,736.32 / 170,504 |
| Verify | 5 | 30 | 11,668.13 | −243.07 | 1,724 / 11,425.07 / 14,862 |

The offsets were matched by case label before aggregation. Verify includes accepts and rejects. [Measured board capture](output_files/board_cycles_full.csv) · [Earlier simulation cycles](../../../sim/dilithium/results/NIST_full/cycles.txt) · [Current simulation summary](../../../docs/dilithium_docs/design/THROUGHPUT.md#full-nist-cycle-results)
