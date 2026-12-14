# Software, hardware and output comparison

Use this guide to run the software reference, run the hardware simulation, and
compare their final outputs. Level names **2 / 3 / 5** mean
**ML-DSA-44 / ML-DSA-65 / ML-DSA-87**.

All PowerShell commands below start from the repository root:

```powershell
cd D:\GitHub\dilithium-hp-hw
```

## 1. Run the software model

The adapter is `dilithium-sw-model/golden/golden.py`. It builds and calls the C
reference under `dilithium-sw-model/ref/`. Python and GCC must be available on
PATH. This adapter does not require OpenSSL or Make. If GCC is elsewhere:

```powershell
$env:CC = 'C:\path\to\gcc.exe'
```

### All supported NIST cases, all levels

```powershell
python dilithium-sw-model/golden/golden.py nist --operation all --level all --out dilithium-sw-model/golden/output_compare --overwrite
```

### Only KeyGen, Sign or Verify

Run the command for the operation you want:

```powershell
python dilithium-sw-model/golden/golden.py nist --operation keygen --level all --out dilithium-sw-model/golden/output_compare --overwrite
python dilithium-sw-model/golden/golden.py nist --operation sign --level all --out dilithium-sw-model/golden/output_compare --overwrite
python dilithium-sw-model/golden/golden.py nist --operation verify --level all --out dilithium-sw-model/golden/output_compare --overwrite
```

These commands reuse the same folder. Each run replaces the named result files;
running all three commands successively leaves the **last operation's** outputs.
Use `--operation all` to keep all three operations in one output file, or use
different `--out` folders to keep separate runs.

### A small run with matrices and intermediate values

```powershell
python dilithium-sw-model/golden/golden.py nist --operation all --level all --limit 1 --trace --out dilithium-sw-model/golden/output_study --overwrite
```

`--limit 1` selects at most one supported case per operation and level.
`--trace` saves actual C matrix/polynomial observations in `traces/`. For
example, a KeyGen trace can contain `A_hat`, `s1`, `s2`, `t1` and `t0`.
Avoid tracing the full batch unless you need it: Sign retries can produce
large trace files. Traces are not independently validated by final-output
NIST comparisons.

### One selected NIST case

```powershell
python dilithium-sw-model/golden/golden.py nist --operation keygen --level 2 --tc-id 1 --trace --out dilithium-sw-model/golden/output_study --overwrite
```

Use the desired operation, level and original `tcId`. To run your own JSON inputs:

```powershell
python dilithium-sw-model/golden/golden.py custom --input dilithium-sw-model/golden/example_inputs.json --trace --out dilithium-sw-model/golden/output_custom --overwrite
```

The hardware NIST launcher does not automatically consume this custom JSON.
For HW/SW comparison, both runs must use the same inputs and case identities.

### Software output files

For the main commands above, open `dilithium-sw-model/golden/output_compare/`:

| File | Contents |
|---|---|
| `outputs_sw.txt` | Full generated public/secret keys, signatures and Verify true/false results |
| `inputs.json` | Exact selected software inputs and original case identities |
| `outputs.json` | Machine-readable software results |
| `expected.json` | Selected expectations copied from the NIST files |
| `comparison.txt` | Software-versus-NIST checks, including first differences |
| `provenance.json` | Recorded source/build hashes and unsupported cases skipped |
| `traces/*.txt` | Matrices/intermediate values when `--trace` is enabled |

`--overwrite` replaces the runner's named outputs. It does not recursively
delete the folder; old trace files may remain when a later run selects fewer
cases. Use the current `inputs.json` to identify the current run.

## 2. Run the hardware model in Questa

From the repository root in PowerShell:

```powershell
cd .\sim\dilithium\
vsim -do "set DILITHIUM_RUN nist; set DILITHIUM_NIST_CASES full; set DILITHIUM_OPERATION all; do run_uvm.do"
```

Edit the settings inside the quoted `-do` argument. Use `keygen`, `sign` or `verify` for `DILITHIUM_OPERATION` to select a
single operation. Use `DILITHIUM_RUN all` to include the UVM suites or
`DILITHIUM_RUN verification` to run only the UVM suites. For a faster
standalone smoke test, set `DILITHIUM_NIST_CASES diagnostic`. The option
Fast mode is the default for both the standalone NIST test and UVM. Add
`set DILITHIUM_FAST 0;` inside the quoted `-do` argument to enable GUI waveforms.

Full and diagnostic captures use board pacing and write to `sim/dilithium/results/NIST_board_match/`.
Protocol captures go to `sim/dilithium/results/NIST_full/`.

| File | Purpose |
|---|---|
| `main_inputs.txt` | Published NIST inputs prepared for the hardware bench |
| `main_expected.json` | Published outputs and independent retry and digest checks |
| `main_outputs.txt` | Detailed RTL capture |
| `outputs_hw.txt` | Readable keys, signatures and Verify verdicts written by the bench |

KeyGen runs first, followed by Sign and Verify. The launcher calls
`compare_nist_outputs.py` after simulation to verify the captured bytes,
verdicts and intermediate checks. A successful full run prints
`NIST comparison PASSED: 345/345 cases matched.` To repeat that comparison without rerunning
the DUT, run:

```powershell
python sim/dilithium/compare_nist_outputs.py --capture-dir sim/dilithium/results/NIST_full
```

## 3. Compare software outputs with hardware outputs

First run **the same operation selection** on both sides, using the same current
NIST inputs. For a full comparison, use `--level all` and no `--limit` on the
software side, and `DILITHIUM_OPERATION all` on hardware.

Then run in PowerShell from the repository root:

```powershell
python sim/dilithium/compare_nist_outputs.py --sw dilithium-sw-model/golden/output_compare/outputs_sw.txt --hw sim/dilithium/results/NIST_board_match/outputs_hw.txt
```

The script works automatically when both files contain only KeyGen, only Sign,
only Verify, or all operations. It matches by **case ID + level + operation**;
file order does not matter. By default, missing or extra cases fail.

To compare one operation from mixed files:

```powershell
python sim/dilithium/compare_nist_outputs.py --sw dilithium-sw-model/golden/output_compare/outputs_sw.txt --hw sim/dilithium/results/NIST_board_match/outputs_hw.txt --operation keygen
```

Use `--operation sign` or `--operation verify` similarly. The option filters
operations, not levels or individual case IDs. A one-case software study run
will therefore not match an entire hardware KeyGen batch without missing-case
failures. The quick hardware diagnostic also chooses its own subset; it is
not automatically the same subset as software `--limit 1`.

### Read the result

The script prints totals and writes **`comparison_hw_sw.txt`** in the current
directory. To choose the report location, append:

```powershell
--report sim/dilithium/comparison_hw_sw.txt
```

| Operation | Compared outputs |
|---|---|
| KeyGen | Every public-key byte and every secret-key byte |
| Sign | Every signature byte |
| Verify | `valid = true` or `valid = false` |

The report lists PASS/FAIL per case. On a byte mismatch it gives both lengths
and the first differing byte, using an index starting at zero. If both KeyGen
keys differ, that counts as **one failed case and two mismatched fields**.
A Verify result of `false` passes comparison when both models return `false`.

Exit codes: **0** means agreement, **1** means differences or missing cases,
and **2** means an input/report error. In PowerShell, inspect `$LASTEXITCODE`.
Neither output file is modified. The comparator does not run the models or
generate expected values. File names are arbitrary: pass their actual paths
with `--sw` and `--hw`; the current writers use `outputs_sw.txt` and
`outputs_hw.txt`.

## Scope and important checks

- Both models support pure external-message and internal-message cases for
  levels 2/3/5. Prehash and external-mu cases are outside this flow; the software
  reports unsupported cases/groups instead of treating them as passing.
- Select the same inputs, context, signing randomness and message mode on both
  sides. Otherwise different signatures can be expected even with the same
  human-readable message.
- Current loaders allow locally edited NIST files without enforcing saved
  provenance hashes. Comparing edited expectations does not establish agreement
  with the original official vectors. Preparation-cache hashes detect changes;
  they do not prohibit those edits.
- HW/SW agreement and agreement with NIST expectations are separate checks.
  Use the software `comparison.txt` and hardware independent comparison as well
  when establishing NIST agreement.
- Wait for hardware capture to finish before comparing. A file from a running
  simulation can be incomplete or missing later cases.

For the original software adapter details, see
[the golden-model README](../../../dilithium-sw-model/golden/README.md). For main
simulation and fast-mode details, see [the simulation README](../../../sim/dilithium/README.md).
