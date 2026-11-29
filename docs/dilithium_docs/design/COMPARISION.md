# Dilithium FPGA implementation comparison

This table follows LightHD’s Table III, including the original row order, security levels and area columns. The six prior designs and LightHD retain their published values. The final entry uses our saved seed-1 Cyclone V fit and the full NIST simulation on the matching RTL for commit `b96c4eb`. [LightHD paper, Table III and references](../../refernce-paper-hw/2026/LightHD_A_Lightweight_and_High-Performance_Hardware_Accelerator_of_CRYSTALS-Dilithium.pdf#page=11) · [Publisher record](https://doi.org/10.1109/TC.2026.3666457) · [Our baseline measurements](THROUGHPUT.md)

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
<tr><td rowspan="3"><strong>Our Dilithium accelerator</strong></td><td>2</td><td>8.1/19.1/60.7/10.8</td><td rowspan="3">100.23</td><td>80.9/191.0/607.1/108.4</td><td rowspan="3">33,251 ALMs</td><td rowspan="3">28,750</td><td rowspan="3">8</td><td rowspan="3">59 M10Ks<br>≈ 16.4 BRAM36 by capacity</td><td rowspan="3">–</td></tr>
<tr><td>3</td><td>14.0/28.4/86.6/16.2</td><td>139.5/284.2/866.1/161.8</td></tr>
<tr><td>5</td><td>22.0/42.0/126.5/22.6</td><td>219.7/420.4/1,264.9/226.4</td></tr>
</tbody>
</table>

**Table key**

- **Cycles and time** follow the order **KeyGen / Sign(B) / Sign(A) / Verify**. `k` means thousands of clocks. Time is in microseconds (`µs`).
- **¹ Sign(B)** is the fastest Sign case per level. **Sign(A)** averages all 60 Sign cases per level, including retries.
- **Our averages** use 25 KeyGen cases and 6 valid Verify cases per level. The throughput report also shows the mean across all 30 Verify cases per level. [Full NIST cycle report](../../../sim/dilithium/results/NIST_full/cycles.txt) · [Throughput report](THROUGHPUT.md#full-calculation)
- **F.** is the reported frequency in MHz. Our Fmax is **100.23 MHz**, and our times use the **100 MHz** operating clock.
- **Area** shows logic (LUTs or ALMs), registers (FFs), arithmetic blocks (DSPs), and memory blocks (BRAMs or M10Ks). **² ENS** is the paper’s weighted area score. A dash means unavailable or inapplicable.
- **Memory equivalent.** One Cyclone V M10K holds 10,240 bits and one full Artix-7 BRAM36 holds 36,864 bits. Our 59 M10Ks give `59 × 10,240 ÷ 36,864 ≈ 16.4 BRAM36` by raw capacity. The actual Artix-7 block count would depend on memory width, depth, and ports. [Intel Cyclone V handbook](https://www.intel.com/programmable/technical-pdfs/683375.pdf) · [AMD 7 Series memory guide](https://docs.amd.com/api/khub/documents/9gZGbqBxtlKXxBfkBt~lAg/content)
- **³** Wang et al. use Zynq-7000. **⁴** LightHD’s area covers its signer side. Our area covers KeyGen, Sign, and Verify together.

**Calculations**

```text
Case clocks = end count − start count
```

[Start count](../../../tb/tb_dilithium/tb_main.sv#L623) · [Calculate elapsed cycles](../../../tb/tb_dilithium/tb_main.sv#L764) · [Write cycles.txt](../../../tb/tb_dilithium/tb_main.sv#L782) · [Recorded clocks for all 345 cases](../../../sim/dilithium/results/NIST_full/cycles.txt)

**Level 2 example**

```text
KeyGen clocks  = 202,262 ÷ 25 = 8,090.48
Sign(B) clocks = minimum of 60 cases = 19,101
Sign(A) clocks = 3,642,419 ÷ 60 ≈ 60,706.98
Verify clocks  = 65,059 ÷ 6 ≈ 10,843.17 (valid signatures)

Cycle counts (k) = clocks ÷ 1,000
                 → 8.1/19.1/60.7/10.8

Operating clock (MHz) = 1,000 ÷ clock period (ns) = 1,000 ÷ 10 = 100
Time (µs)             = clocks ÷ 100
                      → 80.9/191.0/607.1/108.4
```

[Totals and averages for every level](THROUGHPUT.md#full-calculation) · [10 ns constraint](../../../sim/dilithium/reference_build/evidence/paired_datapath_100p23mhz_20261129/dilithium.sdc#L2) · [Reported Fmax of 100.23 MHz](../../../sim/dilithium/reference_build/evidence/paired_datapath_100p23mhz_20261129/dilithium_full.sta.rpt#L203)

Quartus fit counts **33,251 placed ALMs · 28,750 registers · 8 DSPs · 59 M10Ks**. [Placed ALMs](../../../sim/dilithium/reference_build/evidence/paired_datapath_100p23mhz_20261129/dilithium_full.fit.rpt#L5268) · [Registers, RAM and DSP counts](../../../sim/dilithium/reference_build/evidence/paired_datapath_100p23mhz_20261129/dilithium_full.fit.summary#L11)
