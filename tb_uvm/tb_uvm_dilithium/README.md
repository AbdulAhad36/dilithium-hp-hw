# Complete Dilithium UVM environment

Compile through the launcher: component files are included by the package,
not compiled individually.

The DUT is the production `dilithium` top. Levels 2/3/5 select final
ML-DSA-44/65/87. The default test is `dilithium_regression_test`.

| File | Responsibility |
|---|---|
| `dilithium_if.sv` | Production pins and read-only observation probes |
| `dilithium_types.sv` | Event names and hex-byte helpers |
| `dilithium_transaction.sv` | Command, observed event and checked-result transaction; field automation |
| `dilithium_config.sv` | Input-only fixture loading and agent mode |
| `dilithium_sequencer.sv` | Typed sequencer and shared configuration |
| `dilithium_sequence.sv` | Sends the input cases through sequence items |
| `dilithium_driver.sv` | Drives command/data streams, stalls and reset scenarios |
| `dilithium_monitor.sv` | Independently observes accepted transfers and checks protocol stability |
| `dilithium_scoreboard.sv` | Checks output bytes, framing, ownership, status and retirement, and saves KeyGen output words |
| `dilithium_coverage.sv` | Samples checked outcomes, tails and reset recovery through an analysis export |
| `dilithium_agent.sv` | Active/passive agent; creates driver and sequencer only in active mode |
| `dilithium_env.sv` | Connects monitor -> scoreboard -> coverage |
| `dilithium_tests.sv` | Factory-created full regression test and historical test-name alias |
| `dilithium_uvm_pkg.sv` | Imports and ordered component includes |
| `tb_top.sv` | Clock, interface, production DUT and observation wiring |

```text
sequence -> sequencer -> driver -> DUT pins
                                    |
                                 monitor
                                    |
                                 scoreboard <- expected output file
                                    |
                                 coverage
```

The driver never reads expected keys/signatures. The monitor never trusts
sequence intent as proof that the DUT accepted a transfer. Coverage samples
after the scoreboard validates the output bytes, framing and physical
retirement.
An aborted reset case does not receive normal completion credit. The active
The supported verification-plan tests and individual run commands are listed
in the [simulation README](../../sim/dilithium/README.md).

From the repository root, run in PowerShell:

```powershell
cd .\sim\dilithium\
vsim -do run_uvm.do
```

The default launch loads the testbench once and runs the selected
verification-plan tests as named sequences. The launcher prepares inputs and expected outputs for
each selected suite,
then opens coverage in the GUI and prints functional and code coverage in the
Transcript. Use `vsim -do "set DILITHIUM_FAST 0; do run_uvm.do"` to enable
waveforms.
To check that a bad output is detected, run
`vsim -do "set DILITHIUM_INJECT_BAD_KEY 1; do run_uvm.do"` from the same folder.
The scoreboard reports the mismatch during simulation, before the case earns
coverage credit.

The standalone `NIST_full` test uses `tb/tb_dilithium/tb_main.sv` behind
the same launcher. See the [full NIST PowerShell command](../../sim/dilithium/README.md#full-nist-test).
Focused block tests and reference models are under `tb/tb_dilithium/`.

Current-source coverage requires a fresh run. Internal-message stimulus/coverage
needs extension; saved database percentages are not current API signoff.
