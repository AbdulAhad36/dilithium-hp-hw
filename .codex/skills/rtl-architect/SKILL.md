---
name: rtl-architect
description: Trace the integrated Dilithium SystemVerilog design, memory ownership, scheduling and measured latency to prepare accurate editable thesis diagrams and architecture descriptions.
---

Begin with the build source list and `src/controller/dilithium.sv`. Compare `docs/dilithium_docs/design/` with active parameters, generate branches and the actual parent instances. Record file, symbol, line and snapshot for each claim.

1. Follow one accepted operation to its completion. Identify ownership, overlap, port admission, ready and valid timing, stalls, retries, release and fault behaviour. Check KeyGen, Sign and Verify separately.
2. Trace the shared datapath through Keccak, sampler, NTT, Process and the four banks. Distinguish configured widths from parameter defaults, raw hash from sampler input and logical storage from physical blocks.
3. For each module identify what is counted, the start and stop events, concurrency and any control or DMA overhead. Do not assign system Fmax to an isolated component. Treat older branch measurements as historical unless matched to the integration build.
4. Draw editable SVG or draw.io diagrams with labelled widths, directions and storage. Use WaveDrom or equivalent only from a documented protocol or captured trace. Label a protocol illustration as such. Keep code references in working notes and explain architecture in the thesis.
