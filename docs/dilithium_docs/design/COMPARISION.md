# Dilithium FPGA implementation comparison

This table follows LightHD’s Table III, including the original row order, security levels and area columns. The six prior designs and LightHD retain their published values. Our entry uses the December 3, 2026 Vivado `impl_quick` run on Artix-7 (XC7A200T-FBG484-3) and the 345-case NIST simulation capture. Both runs started before the Verify subtraction was fused into the NTT accumulator. [LightHD paper, Table III and references](../../refernce-paper-hw/2026/LightHD_A_Lightweight_and_High-Performance_Hardware_Accelerator_of_CRYSTALS-Dilithium.pdf#page=11) · [Publisher record](https://doi.org/10.1109/TC.2026.3666457)

## Post-place-and-route comparison

<table>
<thead>
<tr><th rowspan="2">Design</th><th rowspan="2">Security<br>level</th><th rowspan="2">Cycle counts<br>(k)</th><th rowspan="2">F.<br>(MHz)</th><th rowspan="2">Time (µs)<br>Key/Sign(B)<sup>1</sup>/Sign(A)<sup>1</sup>/Verify</th><th colspan="5">Area</th></tr>
<tr><th>LUTs</th><th>FFs</th><th>DSPs</th><th>BRAMs</th><th>ENS<sup>2</sup></th></tr>
</thead>
<tbody>
<tr><td rowspan="3">C. Zhao et al. [14]</td><td>2</td><td>4.2/8.3/31.6/4.4</td><td rowspan="3">96.9</td><td>43.3/85.6/326.1/45.4</td><td rowspan="3">29,998</td><td rowspan="3">10,366</td><td rowspan="3">10</td><td rowspan="3">11</td><td rowspan="3">11,995</td></tr>
<tr><td>3</td><td>5.9/11.4/49.5/6.1</td><td>60.9/117.5/510.8/63.0</td></tr>
<tr><td>5</td><td>8.8/15.8/55.3/9.0</td><td>90.1/163.0/570.7/92.6</td></tr>
<tr><td rowspan="3">T. Wang et al. [25]<sup>3</sup></td><td>2</td><td>7.8/12.2/52.0/7.7</td><td rowspan="3">159</td><td>49/76.7/327/48</td><td>18,558</td><td>7,342</td><td>10</td><td>17</td><td>9,957</td></tr>
<tr><td>3</td><td>13.0/17.5/89.2/11.2</td><td>82/110.1/561/71</td><td>19,614</td><td>8,466</td><td>10</td><td>21</td><td>11,162</td></tr>
<tr><td>5</td><td>20.2/24.3/93.7/15.9</td><td>127/152.8/589.3/100</td><td>20,973</td><td>9,677</td><td>10</td><td>28</td><td>13,053</td></tr>
<tr><td rowspan="3">X. Li et al. [22]</td><td>2</td><td>4.4/9.8/30.1/5.0</td><td rowspan="3">130</td><td>33.9/75.4/231.5/38.5</td><td rowspan="3">32,320</td><td rowspan="3">9,734</td><td rowspan="3">24</td><td rowspan="3">14</td><td rowspan="3">14,497</td></tr>
<tr><td>3</td><td>7.3/14.8/49.5/8.0</td><td>56.1/113.8/380.7/61.6</td></tr>
<tr><td>5</td><td>10.9/20.2/55.2/12.7</td><td>83.8/155.4/424.6/97.6</td></tr>
<tr><td>N. Gupta et al. [24]</td><td>5</td><td>63.2/113.9/–/67.9</td><td>163</td><td>387.7/698.8/–/416.6</td><td>13,975</td><td>6,875</td><td>4</td><td>35</td><td>11,753</td></tr>
<tr><td rowspan="3">H. Zhao et al. [21]</td><td>2</td><td>3.9/–/12.8/4.2</td><td rowspan="3">119</td><td>32.8/–/107.6/35.3</td><td rowspan="3">30,304</td><td rowspan="3">13,559</td><td rowspan="3">16</td><td rowspan="3">28</td><td rowspan="3">16,470</td></tr>
<tr><td>3</td><td>6.5/–/21.4/6.9</td><td>54.6/–/179.8/58.0</td></tr>
<tr><td>5</td><td>10.9/14.9/27.6/11.5</td><td>91.6/126.0/231.9/96.6</td></tr>
<tr><td rowspan="3">Y. Cui et al. [23]</td><td>2</td><td>4.8/–/28.8/5.2</td><td rowspan="3">191</td><td>25.1/–/150.1/27.2</td><td rowspan="3">52,888</td><td rowspan="3">31,213</td><td rowspan="3">38</td><td rowspan="3">11</td><td rowspan="3">23,124</td></tr>
<tr><td>3</td><td>7.9/–/48.6/8.5</td><td>41.4/–/254.5/44.5</td></tr>
<tr><td>5</td><td>11.8/–/54.7/12.5</td><td>61.8/–/286.4/65.4</td></tr>
<tr><td rowspan="3"><strong>LightHD (Z. Ni et al.)</strong><sup>4</sup></td><td>2</td><td>4.2/12.2/41.4/5.5</td><td rowspan="3">212.8</td><td>19.7/57.3/194.5/25.8</td><td rowspan="3">20,623</td><td rowspan="3">13,854</td><td rowspan="3">8</td><td rowspan="3">12</td><td rowspan="3">10,088</td></tr>
<tr><td>3</td><td>6.4/17.8/68.6/8.2</td><td>30.1/83.6/322.4/38.5</td></tr>
<tr><td>5</td><td>10.6/25.6/82.9/12.4</td><td>49.8/120.3/389.3/58.3</td></tr>
<tr><td rowspan="3"><strong>Our Dilithium accelerator</strong></td><td>2</td><td>4.9/15.6/47.1/9.8</td><td rowspan="3">150.53 (est.)</td><td>32.6/103.8/312.7/65.4</td><td rowspan="3">48,003</td><td rowspan="3">26,454</td><td rowspan="3">8</td><td rowspan="3">19</td><td rowspan="3">19,907.5</td></tr>
<tr><td>3</td><td>7.8/21.9/61.7/14.1</td><td>51.8/145.7/409.9/93.6</td></tr>
<tr><td>5</td><td>12.0/30.5/82.2/17.9</td><td>79.5/202.4/546.3/119.0</td></tr>
</tbody>
</table>

**Table key**

- **Cycles and time** follow the order **KeyGen / Sign(B) / Sign(A) / Verify**. `k` means thousands of clocks. Time is in microseconds (`µs`).
- **¹ Sign(B)** is the fastest Sign case per level. **Sign(A)** averages all 60 Sign cases per level, including retries.
- **Our averages** use 25 KeyGen cases and 6 valid Verify cases per level. The mixed Verify averages are 7,874.87 / 10,822.63 / 15,462.73 clocks for levels 2 / 3 / 5, or 11,386.74 clocks across all 90 Verify cases. The full capture completed, and the comparison script flagged stale expectations against the current RTL. [Full NIST cycle report](../../../sim/dilithium/results/NIST_full/cycles.txt) · [Hardware verdicts](../../../sim/dilithium/results/NIST_full/main_outputs.txt)
- **F.** is clock frequency in MHz. Our times use the estimated **150.53 MHz** from routed setup slack. The **6.667 ns** target passed with **+0.024 ns** setup slack, **+0.096 ns** hold slack, zero TNS and zero failing endpoints. Retiming was off. [Routed timing](../../../FPGA/Vivado/dilithium/dilithium_vivado.runs/impl_quick/dilithium_timing_summary_routed.rpt#L152)
- **Area** uses placed LUTs, flip-flops, DSPs and BRAM36 tiles. Vivado counts `15 RAMB36 + 8 RAMB18 ÷ 2 = 19 tiles`. **² ENS** is LightHD’s weighted area score. [Placed utilization](../../../FPGA/Vivado/dilithium/dilithium_vivado.runs/impl_quick/dilithium_utilization_placed.rpt)
- **³** Wang et al. use Zynq-7000. **⁴** LightHD’s area covers its signer side. Our area covers KeyGen, Sign, and Verify together.

**Calculations**

```text
Case clocks = end count − start count
```

[Start count](../../../tb/tb_dilithium/tb_main.sv#L736) · [Calculate elapsed cycles](../../../tb/tb_dilithium/tb_main.sv#L877) · [Write cycles.txt](../../../tb/tb_dilithium/tb_main.sv#L896) · [Recorded clocks for all 345 cases](../../../sim/dilithium/results/NIST_full/cycles.txt)

**Level 2 example**

```text
KeyGen clocks  = 122,699 ÷ 25 = 4,907.96
Sign(B) clocks = minimum of 60 cases = 15,625
Sign(A) clocks = 2,824,137 ÷ 60 = 47,068.95
Verify clocks  = 59,070 ÷ 6 = 9,845.00 (valid signatures)

Cycle counts (k) = clocks ÷ 1,000
                 → 4.9/15.6/47.1/9.8

Estimated minimum period = 6.667 − 0.024 = 6.643 ns
Estimated Fmax (MHz)     = 1,000 ÷ 6.643 ≈ 150.53
Time (µs)                = clocks × 6.643 ÷ 1,000
                         → 32.6/103.8/312.7/65.4

ENS = LUTs/4 + FFs/8 + DSPs × 100 + BRAM36 tiles × 200
    = 48,003/4 + 26,454/8 + 8 × 100 + 19 × 200
    = 19,907.5
```

## Previous Level 5 results

The November 30, 2026 Cyclone V entry previously shown in the table used the following Level 5 results.

| Cycle counts (k) | Fmax (MHz) | Time (µs) | Placed ALMs | FFs | DSPs | Memory |
|---|---:|---|---:|---:|---:|---|
| 13.2/34.4/92.1/19.8 | 97.14 | 135.7/354.0/948.0/204.0 | 34,004 | 28,191 | 8 | 61 M10Ks (≈16.9 BRAM36 by capacity) |

An earlier Vivado build estimated **132.71 MHz** and used **47,537 LUTs, 26,380 FFs, 8 DSPs and 19 BRAM tiles** (ENS **19,781.75**). Its Level 5 best and average Sign counts were **31,102** and **83,492.62** clocks. [Previous Vivado cycle capture](../../../reference_build/evidence/before_sign_norm_and_timing/sim/dilithium/results/NIST_full/cycles.txt)
