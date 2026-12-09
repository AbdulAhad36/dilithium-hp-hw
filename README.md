# Dilithium FPGA accelerator

SystemVerilog implementation of ML-DSA-44, ML-DSA-65, and ML-DSA-87 (levels 2, 3, and 5). The [core top](src/controller/dilithium.sv) supports KeyGen, Sign, and Verify using shared Keccak, NTT, sampler, and polynomial memory blocks.

## Simulation

Run from the repository root with QuestaSim on your PATH.

```powershell
cd sim/dilithium
vsim -do run_uvm.do
vsim -do "set DILITHIUM_RUN nist; set DILITHIUM_NIST_CASES full; set DILITHIUM_OPERATION all; do run_uvm.do"
```

The first command runs UVM. The second runs the full NIST suite for supported modes. See the [simulation guide](sim/dilithium/README.md) for dependencies, test selection, and outputs.

## FPGA projects

- [Vivado projects](FPGA/Vivado/) for Xilinx implementation.
- [Quartus core project](FPGA/Quartus/dilithium/dilithium_full.qpf) for Cyclone V implementation.
- [Cyclone V board project](FPGA/Quartus/cyclone_v/README.md) for deployment and benchmarking.

## Documentation

- [Architecture](docs/dilithium_docs/design/ARCHITECTURE.md)
- [FPGA comparison and throughput](docs/dilithium_docs/design/COMPARISION.md)
- [Verification and coverage](docs/dilithium_docs/verification/COVERAGE.md)
- [Past builds](docs/dilithium_docs/design/PAST_BUILDS.md)
