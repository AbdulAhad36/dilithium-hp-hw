# Dilithium FPGA implementation comparison

This table follows LightHD’s Table III. Our entry uses the December 7, 2026 timing-optimized Vivado `impl_1` core fit on Artix-7 (XC7A200T-FBG484-3), with synthesis retiming off, and the matching 345-case NIST simulation. [LightHD paper, Table III and references](../../refernce-paper-hw/2026/LightHD_A_Lightweight_and_High-Performance_Hardware_Accelerator_of_CRYSTALS-Dilithium.pdf#page=11) · [Publisher record](https://doi.org/10.1109/TC.2026.3666457)

## Post-place-and-route comparison

<table>
<thead>
<tr><th rowspan="2">Design and publication</th><th rowspan="2">FPGA</th><th rowspan="2">Area scope</th><th rowspan="2">Security<br>level</th><th rowspan="2">Cycle counts<br>(k)</th><th rowspan="2">F.<br>(MHz)</th><th rowspan="2">Time (µs)<br>Key/Sign(B)<sup>1</sup>/Sign(A)<sup>1</sup>/Verify</th><th rowspan="2">Throughput<br>(ops/s)</th><th colspan="5">Area</th></tr>
<tr><th>LUTs</th><th>FFs</th><th>DSPs</th><th>BRAMs</th><th>ENS<sup>2</sup></th></tr>
</thead>
<tbody>
<tr><td rowspan="3">C. Zhao et al. [14]<br><a href="https://doi.org/10.46586/tches.v2022.i1.270-295">A Compact and High-Performance Hardware Architecture for CRYSTALS-Dilithium</a><br><em>IACR TCHES, 2022</em></td><td rowspan="3">Zynq-7000<br>XC7Z020</td><td rowspan="3">KeyGen, Sign, Verify</td><td>2</td><td>4.2/8.3/31.6/4.4</td><td rowspan="3">96.9</td><td>43.3/85.6/326.1/45.4</td><td>23,095 / 11,682 / 3,067 / 22,026</td><td rowspan="3">29,998</td><td rowspan="3">10,366</td><td rowspan="3">10</td><td rowspan="3">11</td><td rowspan="3">11,995</td></tr>
<tr><td>3</td><td>5.9/11.4/49.5/6.1</td><td>60.9/117.5/510.8/63.0</td><td>16,420 / 8,511 / 1,958 / 15,873</td></tr>
<tr><td>5</td><td>8.8/15.8/55.3/9.0</td><td>90.1/163.0/570.7/92.6</td><td>11,099 / 6,135 / 1,752 / 10,799</td></tr>
<tr><td rowspan="3">T. Wang et al. [25]<br><a href="https://doi.org/10.1109/TVLSI.2022.3179459">Efficient Implementation of Dilithium Signature Scheme on FPGA SoC Platform</a><br><em>IEEE Transactions on VLSI Systems, 2022</em></td><td rowspan="3">Zynq-7000<br>Exact part unconfirmed</td><td rowspan="3">FPGA logic for all three operations<br>CPU handles pre- and postprocessing</td><td>2</td><td>7.8/12.2/52.0/7.7</td><td rowspan="3">159</td><td>49/76.7/327/48</td><td>20,408 / 13,038 / 3,058 / 20,833</td><td>18,558</td><td>7,342</td><td>10</td><td>17</td><td>9,957</td></tr>
<tr><td>3</td><td>13.0/17.5/89.2/11.2</td><td>82/110.1/561/71</td><td>12,195 / 9,083 / 1,783 / 14,085</td><td>19,614</td><td>8,466</td><td>10</td><td>21</td><td>11,162</td></tr>
<tr><td>5</td><td>20.2/24.3/93.7/15.9</td><td>127/152.8/589.3/100</td><td>7,874 / 6,545 / 1,697 / 10,000</td><td>20,973</td><td>9,677</td><td>10</td><td>28</td><td>13,053</td></tr>
<tr><td rowspan="3">X. Li et al. [22]<br><a href="https://doi.org/10.1109/TCSII.2023.3304416">A High Speed Post-Quantum Crypto-Processor for Crystals-Dilithium</a><br><em>IEEE Transactions on Circuits and Systems II: Express Briefs, 2024</em></td><td rowspan="3">Artix-7<br>Exact part unconfirmed</td><td rowspan="3">Scope unconfirmed</td><td>2</td><td>4.4/9.8/30.1/5.0</td><td rowspan="3">130</td><td>33.9/75.4/231.5/38.5</td><td>29,499 / 13,263 / 4,320 / 25,974</td><td rowspan="3">32,320</td><td rowspan="3">9,734</td><td rowspan="3">24</td><td rowspan="3">14</td><td rowspan="3">14,497</td></tr>
<tr><td>3</td><td>7.3/14.8/49.5/8.0</td><td>56.1/113.8/380.7/61.6</td><td>17,825 / 8,787 / 2,627 / 16,234</td></tr>
<tr><td>5</td><td>10.9/20.2/55.2/12.7</td><td>83.8/155.4/424.6/97.6</td><td>11,933 / 6,435 / 2,355 / 10,246</td></tr>
<tr><td>N. Gupta et al. [24]<br><a href="https://doi.org/10.1109/TCSI.2023.3274599">Lightweight Hardware Accelerator for Post-Quantum Digital Signature CRYSTALS-Dilithium</a><br><em>IEEE Transactions on Circuits and Systems I: Regular Papers, 2023</em></td><td>Artix-7<br>XC7A200T-2</td><td>KeyGen, Sign, Verify<br>Level 5</td><td>5</td><td>63.2/113.9/–/67.9</td><td>163</td><td>387.7/698.8/–/416.6</td><td>2,579 / 1,431 / – / 2,400</td><td>13,975</td><td>6,875</td><td>4</td><td>35</td><td>11,753</td></tr>
<tr><td rowspan="3">H. Zhao et al. [21]<br><a href="https://doi.org/10.1109/HOST55342.2024.10545379">Sparse Polynomial Multiplication-Based High-Performance Hardware Implementation for CRYSTALS-Dilithium</a><br><em>IEEE HOST, 2024</em></td><td rowspan="3">Artix-7<br>Exact part unconfirmed</td><td rowspan="3">Scope unconfirmed</td><td>2</td><td>3.9/–/12.8/4.2</td><td rowspan="3">119</td><td>32.8/–/107.6/35.3</td><td>30,488 / – / 9,294 / 28,329</td><td rowspan="3">30,304</td><td rowspan="3">13,559</td><td rowspan="3">16</td><td rowspan="3">28</td><td rowspan="3">16,470</td></tr>
<tr><td>3</td><td>6.5/–/21.4/6.9</td><td>54.6/–/179.8/58.0</td><td>18,315 / – / 5,562 / 17,241</td></tr>
<tr><td>5</td><td>10.9/14.9/27.6/11.5</td><td>91.6/126.0/231.9/96.6</td><td>10,917 / 7,937 / 4,312 / 10,352</td></tr>
<tr><td rowspan="3">Y. Cui et al. [23]<br><a href="https://doi.org/10.1109/TC.2025.3576934">High-Performance Hardware Implementation of Crystals-Dilithium Based on Improved MDC-NTT</a><br><em>IEEE Transactions on Computers, 2025</em></td><td rowspan="3">Artix-7<br>Exact part unconfirmed</td><td rowspan="3">KeyGen, Sign, Verify</td><td>2</td><td>4.8/–/28.8/5.2</td><td rowspan="3">191</td><td>25.1/–/150.1/27.2</td><td>39,841 / – / 6,662 / 36,765</td><td rowspan="3">52,888</td><td rowspan="3">31,213</td><td rowspan="3">38</td><td rowspan="3">11</td><td rowspan="3">23,124</td></tr>
<tr><td>3</td><td>7.9/–/48.6/8.5</td><td>41.4/–/254.5/44.5</td><td>24,155 / – / 3,929 / 22,472</td></tr>
<tr><td>5</td><td>11.8/–/54.7/12.5</td><td>61.8/–/286.4/65.4</td><td>16,181 / – / 3,492 / 15,291</td></tr>
<tr><td rowspan="3"><strong>LightHD (Z. Ni et al.)</strong><br><a href="https://doi.org/10.1109/TC.2026.3666457">LightHD: A Lightweight and High-Performance Hardware Accelerator of CRYSTALS-Dilithium</a><br><em>IEEE Transactions on Computers, 2026</em></td><td rowspan="3">Artix-7<br>XC7A200T</td><td rowspan="3"><strong>Signer side only</strong><br>KeyGen and Sign</td><td>2</td><td>4.2/12.2/41.4/5.5</td><td rowspan="3">212.8</td><td>19.7/57.3/194.5/25.8</td><td>50,761 / 17,452 / 5,141 / 38,760</td><td rowspan="3">20,623</td><td rowspan="3">13,854</td><td rowspan="3">8</td><td rowspan="3">12</td><td rowspan="3">10,088</td></tr>
<tr><td>3</td><td>6.4/17.8/68.6/8.2</td><td>30.1/83.6/322.4/38.5</td><td>33,223 / 11,962 / 3,102 / 25,974</td></tr>
<tr><td>5</td><td>10.6/25.6/82.9/12.4</td><td>49.8/120.3/389.3/58.3</td><td>20,080 / 8,313 / 2,569 / 17,153</td></tr>
<tr><td rowspan="3"><strong>My Dilithium accelerator</strong></td><td rowspan="3">Artix-7<br>XC7A200T-FBG484-3</td><td rowspan="3">KeyGen, Sign, Verify</td><td>2</td><td>4.9/13.1/41.2/7.3</td><td rowspan="3">170.068</td><td>28.9/76.8/242.4/43.1</td><td>34,602 / 13,021 / 4,125 / 23,202</td><td rowspan="3">45,680</td><td rowspan="3">22,992</td><td rowspan="3">8</td><td rowspan="3">18.5</td><td rowspan="3">18,794</td></tr>
<tr><td>3</td><td>7.8/18.5/54.2/10.5</td><td>45.8/109.0/319.0/62.0</td><td>21,834 / 9,174 / 3,135 / 16,129</td></tr>
<tr><td>5</td><td>12.0/26.1/72.8/14.0</td><td>70.4/153.2/427.9/82.4</td><td>14,205 / 6,527 / 2,337 / 12,136</td></tr>
</tbody>
</table>

**Table key**

- **Cycles, time and throughput** follow the order **KeyGen / Sign(B) / Sign(A) / Verify**. `k` means thousands of clocks. `–` means the source table gives no value.
- **¹ Sign(B)** uses best-case signing latency. **Sign(A)** uses average signing latency. Our Sign(A) averages 60 cases per level, including retries.
- **Our averages** use 25 KeyGen cases and 6 valid Verify cases per level. Across all Verify cases the averages are 5,914.07 / 8,207.60 / 11,911.20 clocks at levels 2 / 3 / 5, or 8,677.62 clocks across all 90. The full NIST comparison passed 345/345 cases with all per-case cycles unchanged. [Full NIST cycle report](../../../sim/dilithium/results/NIST_full/cycles.txt)
- **F.** is clock frequency in MHz. Our times use the timing-closed **170.068 MHz** constraint (**5.880 ns**). Final setup slack was **+0.002 ns**, hold slack was **+0.080 ns**, and both TNS and THS were **0.000 ns**, with zero failing setup or hold endpoints. Worst pulse-width slack was **+1.890 ns**, with zero failing endpoints. The setup-slack estimate is about **170.13 MHz**. This is an out-of-context core fit. [Final timing](../../../FPGA/Vivado/dilithium/dilithium_vivado.runs/impl_1/dilithium_timing_summary_postroute_physopted.rpt#L127)
- **Our area** uses the final post-route optimized checkpoint for LUTs, flip-flops, DSPs and BRAM36 tiles. Vivado counts `15 RAMB36 + 7 RAMB18 ÷ 2 = 18.5 tiles`. **² ENS** is LightHD’s weighted area score. [Final utilization](../../../FPGA/Vivado/dilithium/dilithium_vivado.runs/impl_1/dilithium_utilization_postroute_physopted.rpt)
- **FPGA and area scope.** C. Zhao et al. identify the XC7Z020, a Zynq-7000 device with Artix-7-class programmable logic. The Li and H. Zhao rows follow the Artix-7 results cited by LightHD and Cui et al. Their original resource-table scope could not be confirmed. LightHD includes Verify timings from its verifier side. [C. Zhao et al., §5](https://pdfs.semanticscholar.org/f0a8/a66313c41a0b06659e2413fb8b185fe98998.pdf#page=18) · [AMD Zynq-7000 datasheet](https://www.amd.com/content/dam/xilinx/support/documents/data_sheets/ds190-Zynq-7000-Overview.pdf#page=3) · [Cui et al., Table IV](https://doi.org/10.1109/TC.2025.3576934)

**Throughput calculation**

```text
Throughput (operations/s) = 1,000,000 ÷ latency (µs)
                         = clock frequency (MHz) × 1,000,000 ÷ cycles per operation

LightHD Level 2 KeyGen    = 1,000,000 ÷ 19.7 ≈ 50,761 operations/s
```

The table uses the displayed latency and rounds to the nearest whole operation per second. These rates describe one operation at a time under the timing conditions in each row.

**Calculations**

```text
Case clocks = end count − start count
```

[Start count](../../../tb/tb_dilithium/tb_main.sv#L738) · [Calculate elapsed cycles](../../../tb/tb_dilithium/tb_main.sv#L879) · [Write cycles.txt](../../../tb/tb_dilithium/tb_main.sv#L898) · [Recorded clocks for all 345 cases](../../../sim/dilithium/results/NIST_full/cycles.txt)

**Level 2 example**

```text
KeyGen clocks  = 122,699 ÷ 25 = 4,907.96
Sign(B) clocks = minimum of 60 cases = 13,063
Sign(A) clocks = 2,473,146 ÷ 60 = 41,219.10
Verify clocks  = 43,959 ÷ 6 = 7,326.50 (valid signatures)

Cycle counts (k) = clocks ÷ 1,000
                 → 4.9/13.1/41.2/7.3

Clock frequency (MHz) = 1,000 ÷ 5.880 ≈ 170.068
Time (µs)            = clocks × 5.880 ÷ 1,000
                     → 28.9/76.8/242.4/43.1

ENS = LUTs/4 + FFs/8 + DSPs × 100 + BRAM36 tiles × 200
    = 45,680/4 + 22,992/8 + 8 × 100 + 18.5 × 200
    = 18,794
```

## Previous Level 5 results

The November 30, 2026 Cyclone V entry previously shown in the table used the following Level 5 results.

| Cycle counts (k) | Fmax (MHz) | Time (µs) | Placed ALMs | FFs | DSPs | Memory |
|---|---:|---|---:|---:|---:|---|
| 13.2/34.4/92.1/19.8 | 97.14 | 135.7/354.0/948.0/204.0 | 34,004 | 28,191 | 8 | 61 M10Ks (≈16.9 BRAM36 by capacity) |

An earlier Vivado build estimated **132.71 MHz** and used **47,537 LUTs, 26,380 FFs, 8 DSPs and 19 BRAM tiles** (ENS **19,781.75**). Its Level 5 best and average Sign counts were **31,102** and **83,492.62** clocks. [Previous Vivado cycle capture](../../../reference_build/evidence/before_sign_norm_and_timing/sim/dilithium/results/NIST_full/cycles.txt)

## Area by block

All counts come from the final `impl_1` checkpoint above. Parent rows include indented child rows. The full accelerator also contains controllers, shared polynomial RAM, and routing logic outside these four blocks. [Hierarchical utilization](../../../FPGA/Vivado/dilithium/dilithium_vivado.runs/impl_1/dilithium_utilization_hierarchical_postroute_physopted.rpt#L22)

| Block and scope | LUTs | FFs | RAMB36 | RAMB18 | BRAM36 equivalents | DSPs |
|---|---:|---:|---:|---:|---:|---:|
| **Keccak** — dual-core engine and arbiter | **11,794** | **3,561** | 0 | 0 | 0 | 0 |
| ↳ Keccak core 0 | 5,990 | 1,694 | 0 | 0 | 0 | 0 |
| ↳ Keccak core 1 | 5,754 | 1,686 | 0 | 0 | 0 | 0 |
| **NTT** — transform core and DMA | **6,675** | **2,658** | 3 | 6 | 6 | 8 |
| ↳ NTT core | 6,180 | 2,507 | 3 | 6 | 6 | 8 |
| **Sampler** — coefficient generation and SampleInBall | **3,280** | **3,277** | 0 | 1 | 0.5 | 0 |
| Sampler writer — separate RAM-write adapter | 680 | 888 | 0 | 0 | 0 | 0 |
| **Process** — DMA, arithmetic, packer and shared hint codec | **7,526** | **3,361** | 0 | 0 | 0 | 0 |
| ↳ Four-lane arithmetic | 2,252 | 591 | 0 | 0 | 0 | 0 |
| ↳ Bit packer | 1,185 | 183 | 0 | 0 | 0 | 0 |
| ↳ Shared hint codec | 2,967 | 1,542 | 0 | 0 | 0 | 0 |
| Bit unpacker — separate hash/sampler decode path | 1,234 | 360 | 0 | 0 | 0 | 0 |

## Clock cycles by block

The 15-case NIST diagnostic measures active clocks inside the full core. A clock counts once per block, even when both Keccak cores or both sampler contexts are active. Blocks overlap, so the four active-clock columns cannot be added to get total job latency. The counters include in-flight waits and backpressure. [Diagnostic trace](../../../sim/dilithium/work_guard/core_area/comparison/block_cycles.log)

| NIST diagnostic case | Total clocks | Keccak | NTT DMA | Sampler | Process |
|---|---:|---:|---:|---:|---:|
| `keygen_L2_tg1_tc1` | 4,907 | 3,884 | 3,469 | 3,318 | 1,703 |
| `keygen_L3_tg2_tc26` | 7,790 | 6,346 | 5,743 | 5,576 | 2,301 |
| `keygen_L5_tg3_tc51` | 12,104 | 10,318 | 9,473 | 9,346 | 3,004 |
| `sign_L2_tg13_tc191` | 13,319 | 5,597 | 11,121 | 4,506 | 3,255 |
| `sign_L2_tg8_tc110` | 13,096 | 5,380 | 11,122 | 4,340 | 3,249 |
| `sign_L3_tg3_tc41` | 18,798 | 7,947 | 16,069 | 6,974 | 4,597 |
| `sign_L3_tg10_tc136` | 18,572 | 7,736 | 16,051 | 6,257 | 4,606 |
| `sign_L5_tg5_tc71` | 26,103 | 11,572 | 22,883 | 11,053 | 6,203 |
| `sign_L5_tg24_tc347` | 26,098 | 11,569 | 22,883 | 11,149 | 6,201 |
| `verify_L2_tg1_tc4` | 7,493 | 5,138 | 5,251 | 2,648 | 1,021 |
| `verify_L2_tg8_tc107` | 6,452 | 3,460 | 5,122 | 2,791 | 1,021 |
| `verify_L3_tg3_tc34` | 10,166 | 7,528 | 7,687 | 4,777 | 1,286 |
| `verify_L3_tg10_tc136` | 10,551 | 7,913 | 7,687 | 4,774 | 1,286 |
| `verify_L5_tg5_tc62` | 15,237 | 12,392 | 11,544 | 8,123 | 1,714 |
| `verify_L5_tg12_tc169` | 13,845 | 11,001 | 11,475 | 8,120 | 1,714 |

- **Keccak** counts clocks with either core busy. One Keccak-f[1600] permutation takes **24 round clocks**. A whole SHAKE job also absorbs input and emits output. [Keccak cycle definition](../../keccak_docs/post_midyear/THROUGHPUT.md)
- **NTT DMA** counts clocks while the DMA is executing before completion is available. The separate bank-connected NTT bench measured **266 / 266 / 74 / 234 clocks** from start to done-valid for **forward / inverse / pointwise multiply / Pre-NTT**. The integrated counts above also include DMA transfers, waits, and multiple commands. [NTT bench](../../../tb/tb_dilithium/unit/tb_ntt_bank.sv#L115) · [160-case NTT result](../../../sim/dilithium/work_guard/core_area/lut_pass/focused.log#L677)
- **Sampler** counts clocks with either context active. In these cases the observed job intervals from accepted sampler command to accepted sampler status were **237–486** clocks for matrix A, **155–411** for secret, **308–2,069** for mask, and **425–679** for challenge. These include waits for hash input and downstream readiness. [Sampler job trace](../../../sim/dilithium/work_guard/core_area/comparison/block_cycles.log)
- **Process** counts clocks while the arithmetic DMA is executing or the shared hint codec is active. The arithmetic unit has **four elastic stages** and can accept **four coefficients per clock** when unstalled. A 256-coefficient polynomial therefore needs **64 accepted groups**, plus pipeline fill and any memory, packing or hint work. [Process pipeline](PROCESS_BLOCKS.md)
