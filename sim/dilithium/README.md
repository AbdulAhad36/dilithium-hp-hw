# Dilithium simulation

On a fresh Windows x64 machine, run this from the repository root to set up
Python and GCC for the C golden model. The installer uses WinGet (App
Installer). Install Questa and Quartus separately.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install_dependencies.ps1
```

Open a new PowerShell window after setup, then run `python --version` and
`gcc --version` to confirm both tools are on PATH.

From the repository root in PowerShell, change into the simulation folder and
launch Questa. The second line loads the UVM testbench once and runs the
named verification-plan tests in order. Set `DILITHIUM_UVM_SUITE` to one test
ID to run just that test.

```powershell
cd .\sim\dilithium\
vsim -do run_uvm.do
```

Use the commands below from that same folder. Put each Questa `set` command
inside the quoted `-do` argument. Python must be on PATH. Tests that generate
custom KeyGen keys also use GCC for the C golden model.

## Launcher settings

| Setting | Values and behavior |
|---|---|
| `DILITHIUM_RUN` | `verification` (default) runs UVM only. `nist` runs the standalone NIST test only. `all` runs the standalone test first, followed by UVM. |
| `DILITHIUM_NIST_CASES` | `full` (default) runs all supported cases for the selected operation. `diagnostic` runs a short subset. `protocol` checks command errors and reset recovery. |
| `DILITHIUM_OPERATION` | `all` (default), `keygen`, `sign`, or `verify` selects operations for the standalone NIST test. `protocol` requires `all`. |
| `DILITHIUM_FAST` | `1` (default) skips waveform logging and broad signal access for the integrated runs. `0` enables broad signal access and shows waves in the GUI. Focused UVM tests keep the visibility required by their checks. |
| `DILITHIUM_UVM_SUITE` | Select one test ID or set `all` to run every implemented UVM suite. The no-selector verification run uses the 31 integrated KeyGen suites. |
| `DILITHIUM_UVM_OUT` | Sets an alternate output root for the run. The default is `sim/dilithium/results/`. |
| `DILITHIUM_INJECT_BAD_KEY` | `1` deliberately corrupts an observed key word so the scoreboard reports a mismatch during simulation. |
| `DILITHIUM_UVM_KEYGEN`, `DILITHIUM_UVM_SEED_PATTERNS` | Older shortcuts for KG-C01 and KG-C02. Set one to `1` in verification mode with no explicit `DILITHIUM_UVM_SUITE`. |

Run every implemented UVM suite from PowerShell with the following command.
This includes the integrated KeyGen, Sign, and Verify tests and the focused
UVM tests. Their testbench sources are in `tb_uvm/tb_uvm_dilithium/`.

```powershell
vsim -c -do "set DILITHIUM_UVM_SUITE all; do run_uvm.do; quit -f"
```

## Full NIST test

```powershell
vsim -do "set DILITHIUM_RUN nist; do run_uvm.do"
```

The launcher calls `prepare_nist.py` to write the input and expected files,
then runs `tb_main.sv`. It automatically checks the detailed hardware capture
with `compare_nist_outputs.py`. The full test normally runs all 345 supported
NIST cases. Change `DILITHIUM_OPERATION` inside the quoted command to `keygen`, `sign`, or `verify` to
select one operation, or `all` to restore the full set.

Set `DILITHIUM_NIST_CASES` to `diagnostic` for the 15-case smoke test,
`protocol` for the standalone 88-case transport/error/reset campaign,
or `full` to restore the full NIST selection. The protocol campaign requires
`DILITHIUM_OPERATION all`. Set `DILITHIUM_FAST 0` to enable waveform
debugging in the GUI.

Diagnostic mode also enables Questa DUT code coverage. After the case
comparison passes, read `OVERALL DUT CODE COVERAGE` in the Transcript.
The database and reports are saved as `nist_diagnostic.ucdb`,
`nist_diagnostic_code.rpt`, and `nist_diagnostic_package_code.rpt`
under `results/NIST_board_match/`.

## Match the DE1-SoC benchmark

Full and diagnostic NIST runs automatically use the board's pacing. The
testbench presents preloaded input words as soon as they are available,
accepts output words like the board's capture RAM, and counts from the accepted
start to the accepted completion. JTAG transfers are outside this interval.
All 345 supported cases still go through the usual NIST output comparison.

Open `results/NIST_board_match/cycles.txt` for the Questa counts and
`results/NIST_board_match/board_cycle_comparison.csv` for the per-case comparison
with the saved DE1-SoC run. A positive difference means Questa used more clocks.
The diagnostic run writes `cycles_diagnostic.txt` and
`board_cycle_comparison_diagnostic.csv` in the same folder. Select `protocol` for
the separate campaign with transport stalls, command errors, and reset checks.

## UVM KeyGen NIST cases

```powershell
vsim -do "set DILITHIUM_RUN verification; set DILITHIUM_UVM_SUITE KG-C01; do run_uvm.do"
```

KG-C01 uses 75 KeyGen cases. `prepare_nist.py` reads the published seeds and
expected keys. The scoreboard compares both hardware keys against those bytes as they arrive.

## UVM NIST Sign and Verify cases

```powershell
vsim -do "set DILITHIUM_RUN verification; set DILITHIUM_UVM_SUITE SG-C01; do run_uvm.do"
vsim -do "set DILITHIUM_RUN verification; set DILITHIUM_UVM_SUITE VF-C01; do run_uvm.do"
```

Run one command at a time. SG-C01 checks the published signature bytes for all
180 supported Sign cases. VF-C01 checks the published verdict for all 90
supported Verify cases. Both suites cover all three security levels and both
message interfaces. Each suite keeps its inputs, expected results, and reports
in its own test ID folder under `results/uvm/`.

## UVM Verify verdicts and message hashing

```powershell
vsim -do "set DILITHIUM_UVM_SUITE VF-C02; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE VF-C09; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE VF-C12; do run_uvm.do"
```

VF-C02 checks C-reference verdicts for original and changed messages.
VF-C09 checks the digest at three SHAKE256 block boundaries. VF-C12 checks
that both message interfaces produce the same digest and accept the same
signature. Each test writes to its own folder under `results/uvm/`.

## UVM random KeyGen and repeated Sign

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-C12; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-C03; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-P06; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-C15; do run_uvm.do"
```

Run one command at a time. KG-C12 uses six repeatable random seeds and IDs.
SG-C03 sends the same Sign input twice at each level with a different job ID
and stall profile. Reports are saved to `results/uvm/KG-C12/` and
`results/uvm/SG-C03/`.

SG-P06 checks that Sign holds its completion steady and blocks a new command
while the host delays accepting completion. Its results go to `results/uvm/SG-P06/`.

SG-C15 offers unrelated inputs while Sign runs and checks that the signature
still matches the reference. Its results go to `results/uvm/SG-C15/`.

## UVM invalid Sign commands

```powershell
vsim -do "set DILITHIUM_UVM_SUITE SG-C12; do run_uvm.do"
```

SG-C12 sends invalid command fields, checks that the DUT rejects them before
starting work, and ends with valid Sign jobs. Its results go to `results/uvm/SG-C12/`.

## UVM KeyGen sampler boundaries

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-A04; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-A05; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-A10; do run_uvm.do"
```

These focused tests drive the 64-bit sampler directly. KG-A04 checks matrix
rejection, KG-A05 checks all secret nibble inputs, and KG-A10 checks every
signed secret value at every regrouped position. Each test writes its reports
to its own folder under `results/uvm/`.

## Focused KeyGen batch

From `sim/dilithium`, run these ten suites in one PowerShell loop.

```powershell
$suites = 'KG-A06','KG-A07','KG-A11','KG-A16','KG-A17','KG-A18','KG-M04','KG-M05','KG-M06','KG-M08'
foreach ($suite in $suites) {
    vsim -c -do "set DILITHIUM_UVM_SUITE $suite; do run_uvm.do; quit -f" -l "$suite.log"
    if ($LASTEXITCODE -ne 0) { throw "$suite failed. See $suite.log." }
}
```

All ten tests run in UVM. The focused UVM test class drives module-level
stimulus and checks the resulting transactions. Each suite uses production
RTL and writes its reports or captures to its test-ID folder.

## UVM KeyGen reset and recovery

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-R03; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-R04; do run_uvm.do"
```

KG-R03 resets at three observed live conditions. KG-R04 reuses the canceled
job ID with a different seed, level, or operation. Both use the integrated
UVM testbench.

## UVM Sign message modes

SG-C04 generates separate custom keys and messages at all three levels. The
scoreboard compares the signatures with the C reference, and Python verifies
the captured signatures. Its results go to `results/uvm/SG-C04/`.

```powershell
vsim -do "set DILITHIUM_UVM_SUITE SG-C04; do run_uvm.do"
```

```powershell
vsim -do "set DILITHIUM_UVM_SUITE SG-C06; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-C10; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-C11; do run_uvm.do"
```

SG-C06 checks the bytes entering SHAKE256, the digest, and the signature at
lengths around three block boundaries. Results go to `results/uvm/SG-C06/`.

SG-C10 compares the message digest, retries, and signature from external and
preformatted Sign inputs. Its results go to `results/uvm/SG-C10/`.

SG-C11 changes the mode flag or the first format byte and compares each digest
and signature with the reference. Its results go to `results/uvm/SG-C11/`.

## UVM Sign input framing

```powershell
vsim -do "set DILITHIUM_UVM_SUITE SG-I04; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-I05; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-I06; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-I07; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-I08; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-I09; do run_uvm.do"
```

SG-I04 changes secret-key word indices. SG-I05 varies the byte count and last
flag and offers an extra key word. SG-I06 checks bad message metadata at all
eight tail widths. SG-I07 checks where key and message indices reset to zero.
SG-I08 drives nonzero unused bytes and pauses both input frames. SG-I09
checks truncated frames and retries them after reset. Each result
goes to its own test-ID folder under `results/uvm/`.

## UVM Sign recovery after reset

```powershell
vsim -do "set DILITHIUM_UVM_SUITE SG-Z03; do run_uvm.do"
```

SG-Z03 interrupts a Sign job and reuses its ID for new signing inputs, a
different signing level, or KeyGen. Results go to `results/uvm/SG-Z03/`.

## UVM Sign output

```powershell
vsim -do "set DILITHIUM_UVM_SUITE SG-P01; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-P04; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-P07; do run_uvm.do"
```

SG-P01 decodes captured signatures and checks their fields. SG-P04 stalls
signature words at output boundaries. SG-P07 repeats the
same signatures under four output-ready patterns. Each suite writes to its
own test-ID folder under `results/uvm/`.

## UVM Sign command acceptance

```powershell
vsim -do "set DILITHIUM_UVM_SUITE SG-C14; do run_uvm.do"
```

SG-C14 changes command fields after acceptance and checks a pulsed start and
a held successor while Sign is busy. Results go to `results/uvm/SG-C14/`.

## UVM KeyGen seed patterns

```powershell
vsim -do "set DILITHIUM_RUN verification; set DILITHIUM_UVM_SUITE KG-C02; do run_uvm.do"
```

For KG-C02, `golden.py` makes the seed patterns and generates their C-model
keys. The scoreboard checks both hardware keys before coverage counts the
retired case. Select `all` to run both verification-plan tests.

## UVM same KeyGen seed at all three levels

```powershell
vsim -do "set DILITHIUM_RUN verification; set DILITHIUM_UVM_SUITE KG-C05; do run_uvm.do"
```

For KG-C05, `golden.py` generates separate expected keys at levels 2, 3,
and 5 from the same seed. The scoreboard verifies both keys for each level,
and coverage requires all three levels to pass.

## UVM KeyGen seed expansion and command errors

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-A01; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-A02; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-C09; do run_uvm.do"
```

KG-A01 checks the seed bytes absorbed by SHAKE256. KG-A02 checks the
128 returned bytes and where KeyGen stores them. Both tests also check the
final keys at every level. KG-C09 checks two rejected commands and then a
valid KeyGen job to check recovery.

## UVM KeyGen public-to-secret key switch

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-P02; do run_uvm.do"
```

## UVM KeyGen held completion

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-P09; do run_uvm.do"
```

## UVM KeyGen command fields changed after acceptance

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-C08; do run_uvm.do"
```

## UVM KeyGen NTT schedule, input isolation, public-key hash and job IDs

Run each command separately from `sim/dilithium`.

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-A12; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-C10; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-P07; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-C06; do run_uvm.do"
```

For KG-P07, look for `KG-P07 HASH PASS` after the UVM summary. Python hashes
the public key captured by the monitor and compares it with the `tr` bytes
in the captured secret key.

Each command above opens a separate simulation and writes to its own test-ID
folder.

To run all UVM tests with GUI waveforms and coverage:

```powershell
vsim -do "set DILITHIUM_RUN verification; set DILITHIUM_FAST 0; do run_uvm.do"
```

To run the full NIST test and all UVM suites together:

```powershell
vsim -do "set DILITHIUM_RUN all; set DILITHIUM_NIST_CASES full; set DILITHIUM_OPERATION all; do run_uvm.do"
```

The launcher prepares the selected NIST files first, then calls `golden.py`
for the UVM suites that need it. All preparation finishes before simulation.

## UVM KeyGen field, memory, arithmetic and handshake tests

Run one command at a time from `sim/dilithium`.

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-P03; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-M03; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-A14; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-P10; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-C11; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-C04; do run_uvm.do"
```

Each test writes to `results/uvm/<test-ID>/`. KG-C04 runs six jobs, two at
each level. Each other test in this list runs three jobs, one per level.

## UVM KeyGen stalls, memory reuse and coefficient checks

Run each test separately from `sim/dilithium`.

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-P08; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-M07; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-M02; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-C07; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-P01; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-A09; do run_uvm.do"
```

KG-C07 runs six jobs, two per level. KG-M07 runs levels 5, 2, then 5.
Each other test runs one job per level. Reports go in `results/uvm/<test-ID>/`.

## UVM KeyGen public-key fork, bank roles and Power2Round

Run the test you want from `sim/dilithium`.

```powershell
vsim -do "set DILITHIUM_UVM_SUITE KG-P04; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-P05; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-P06; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-M01; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-A03; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE KG-A15; do run_uvm.do"
```

Each suite checks one KeyGen job per level. KG-A15 first checks Power2Round
over its full coefficient range in a separate instance.

## UVM Sign rejection tests

Run either verification-plan test from `sim/dilithium`.

```powershell
vsim -do "set DILITHIUM_UVM_SUITE SG-R02; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-R03; do run_uvm.do"
```

SG-R02 checks a NIST case that exercises all four signing rejection reasons.
SG-R03 checks a NIST case that requires 64 rejections before a signature is accepted.
The C reference must match the published key and signature hashes before
simulation. The scoreboard checks rejection order, the final signature bytes, and
the retry counters. These are individually selected runs. SG-R03 takes longer
because it exercises 65 hardware signing attempts.

Read `uvm_outputs.txt` in each test's results folder to see the actual rejection
events and transferred signature words. An `R` row contains the case, attempt,
and reason code. An `S` row contains the case, word index, data, byte count, and
last flag. The reason codes are 1 for the `z` norm, 2 for the corrected-low norm,
3 for the `ct0` norm, and 4 for hint weight.

## UVM first-attempt Sign and arithmetic checks

From `sim/dilithium`, run each verification-plan test by its ID.

```powershell
vsim -do "set DILITHIUM_UVM_SUITE SG-R01; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-A05; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-A06; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE SG-A09; do run_uvm.do"
vsim -do "set DILITHIUM_UVM_SUITE VF-A02; do run_uvm.do"
```

Each test uses one NIST case at each of levels 2, 3, and 5. The launcher prepares
the expected results before simulation. The scoreboard checks each case as it
runs. Get the per-test reports in `results/uvm/<test-ID>/`.

## Find the results

| Path under `sim/dilithium/results/` | Files |
|---|---|
| `NIST_board_match/` | Full files use `main_*` and `outputs_hw.txt`. Diagnostic files use `main_diagnostic_*` and `outputs_hw_diagnostic.txt`. |
| `NIST_full/` | Protocol files use `main_protocol_*`. This folder also holds earlier NIST captures. |
| `uvm/<test ID>/` | `uvm_inputs.txt`, `uvm_expected.txt`, `uvm_outputs.txt`, `uvm_checked.csv`, and the coverage files for an individual run |

Integrated cases write checked-case and latency CSVs in their test-ID folders.
The `all` run writes integrated coverage and waveforms to `uvm/all_integrated/`.
A run with the default selection writes those reports to `uvm/default_integrated/`.
Focused tests and individually selected suites write coverage to their test-ID
folders. KG-A10 also writes an expansion coverage report in that folder.

Questa shows when each verification-plan test starts and prints a
`[CHECKED]` line as each case passes. The scoreboard writes the checked-case
CSVs during simulation. The launcher saves the coverage reports after the
selected verification-plan tests pass.

```text
KG-P02 START  Check the public-to-secret key switch (3 cases)
KG-P02 PASS   3/3 cases checked, 3/3 test coverage bins hit
UVM PASS      1 test passed, 3 cases checked
```

For the list of individual cases, open `uvm_checked.csv` in each test's folder.
To recheck a capture in Python, run
`python compare_nist_outputs.py --uvm-dir results/uvm/KG-C02` from this folder.

In the generated UVM input, expected and output files and the standalone NIST input
and capture text files, lines starting with `#` explain the columns or record
types. The first line gives the run token and case count. For UVM, match rows
between the input and expected files using the first column, `case`.

## Compare readable software and hardware files

Generate `outputs_sw.txt` using the same NIST operation selection as the
hardware run. See the [golden model instructions](../../dilithium-sw-model/golden/README.md).
Run this in PowerShell from the repository root.

```powershell
python sim/dilithium/compare_nist_outputs.py --sw dilithium-sw-model/golden/output_compare/outputs_sw.txt --hw sim/dilithium/results/NIST_board_match/outputs_hw.txt
```

Use `--operation keygen`, `sign`, or `verify` to compare only one operation.
The script writes `comparison_hw_sw.txt` by default. To recheck the detailed
NIST capture, use `--capture-dir sim/dilithium/results/NIST_board_match`. Add
`--suite diagnostic` for the diagnostic capture. For the protocol capture, use
`--capture-dir sim/dilithium/results/NIST_full --suite protocol`.
