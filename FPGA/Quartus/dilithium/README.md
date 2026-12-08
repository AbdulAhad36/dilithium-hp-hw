# Dilithium synthesis

Open `dilithium_full.qpf` in Quartus and choose Processing > Start Compilation.
The production top is `dilithium` in `src/controller/dilithium.sv`. The project source list includes all three
operations and the shared Keccak, NTT, sampler, Process and memory resources.

The device is Cyclone V 5CGXFC7C7F23C8. The live SDC targets 100 MHz
(10.000 ns). `report_full.tcl` checks retained hardware and reports all
timing corners. The alternate `dilithium.qpf` uses the same production
source list.

The saved seed-1 fit closed at **100 MHz (10.000 ns)** and reached
**100.23 MHz** worst-corner Fmax. Worst setup slack was **+0.023 ns**,
setup TNS was **0 ns**, and worst hold slack was **+0.121 ns**. It used
**33,251 placed ALMs**, 59 M10Ks, and eight DSPs. See the
[design specification](../../../docs/dilithium_docs/design/SPECIFICATION.md#physical-and-acceptance-constraints).

Match the report to its RTL and SDC before quoting timing. The generated
output folder shows the last compilation and can still contain a trial fit.
