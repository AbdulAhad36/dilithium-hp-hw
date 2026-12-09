# DE1-SoC Rev G JTAG benchmark

Use the onboard **USB-Blaster II** and the provided [programming file](output_files/dilithium_jtag.sof). In Quartus Programmer select **DE-SoC [USB-1]**, set **JTAG** mode, and use **Auto Detect**. Assign the file to the Cyclone V FPGA row, tick **Program/Configure**, and click **Start**. Keep the board powered and USB-Blaster connected. The supplied file is ready to program without compilation.

The core clock is nominally **85 MHz**. The build passed the on-board JTAG ping and 12 NIST checks across levels 2, 3, and 5. The saved TimeQuest summary reports **+1.806 ns setup** and **+0.074 ns hold** worst slack across the four corners. The board clock and JTAG clock are constrained. The timing report lists the external JTAG data and mode pins under unconstrained I/O. [Fitter summary](output_files/dilithium_jtag.fit.summary) · [TimeQuest report](output_files/dilithium_jtag.sta.rpt)

## Receiver and sender

Run this from the repo root in the receiver terminal.

```powershell
python FPGA/Quartus/cyclone_v/benchmark.py --listen
```

In a second terminal, send one built-in example at a time. The receiver prints the actual FPGA public key and secret key, signature, or Verify verdict, along with cycles and elapsed time.

```powershell
$bench = 'FPGA/Quartus/cyclone_v/benchmark.py'
python $bench --send --suite keygen --one
python $bench --send --suite sign --one
python $bench --send --suite verify --one
```

Each example uses its own NIST input. Use custom commands to pass the keys from your KeyGen into Sign and Verify.

## Your own commands

Save each command as a JSON object. The supported levels are `2`, `3`, and `5`. The receiver displays the FPGA output. Add `--reply` to save it as a new JSON file for the next command.

```powershell
@{ operation = 'keygen'; level = 2; job_id = 1 } |
    ConvertTo-Json | Set-Content -Encoding utf8 keygen.json
python $bench --send --request keygen.json --reply keys.json

$keys = Get-Content keys.json -Raw | ConvertFrom-Json
$message = 'My custom message'
$context = 'DE1-SoC'
@{ operation = 'sign'; level = 2; job_id = 2; sk = $keys.sk
   message = $message; context = $context } |
    ConvertTo-Json | Set-Content -Encoding utf8 sign.json
python $bench --send --request sign.json --reply signature.json

$signed = Get-Content signature.json -Raw | ConvertFrom-Json
@{ operation = 'verify'; level = 2; job_id = 3
   pk = $keys.pk; signature = $signed.signature
   message = $message; context = $context } |
    ConvertTo-Json | Set-Content -Encoding utf8 verify.json
python $bench --send --request verify.json --reply verdict.json
```

KeyGen accepts an optional 32-byte hex `seed`. Sign accepts an optional 32-byte hex `rnd`. The runner generates random bytes for either omitted field. Use `message_hex` or `context_hex` for raw bytes. Text fields use UTF-8. Custom commands use the pure ML-DSA external message interface. The padded input frames must fit in 16,384 bytes. Use test keys because the receiver displays them and the reply file stores them in plaintext.

## Benchmark all supported fixtures

Open two PowerShell terminals at the repository root. If a receiver is already running, stop it with **Ctrl+C** before starting the receiver below.

**Terminal 1 — Receiver**

```powershell
python FPGA/Quartus/cyclone_v/benchmark.py --listen --show-data --csv FPGA/Quartus/cyclone_v/output_files/board_cycles.csv
```

**Terminal 2 — Sender**

Wait until the receiver prints `Listening on USB-Blaster JTAG`, then send the full suite.

```powershell
python FPGA/Quartus/cyclone_v/benchmark.py --send --suite all
```

The listener displays each case label and the returned keys or signature in hex, or the Verify verdict. The sender shows one `PASS` line with cycles and timings per case. Both terminals update as each case finishes. A successful run ends with `Board comparison passed 345/345 cases` in the sender. Each suite run replaces `board_cycles.csv`.

### Standalone benchmark

Stop the receiver with **Ctrl+C** to release the JTAG connection before running the suite in one terminal.

```powershell
python FPGA/Quartus/cyclone_v/benchmark.py --suite all --csv FPGA/Quartus/cyclone_v/output_files/board_cycles.csv
```

`cycles` counts core clocks. The core latency column converts cycles using 85 MHz. `usb_ms` measures the host request and reply over JTAG. Press **KEY0** to reset the interface if a transfer is interrupted.

## Build after RTL changes

Open [dilithium_jtag.qpf](dilithium_jtag.qpf) for the Rev G project. To rebuild from the repo root, use the installed Quartus Prime Lite tools.

```powershell
Push-Location FPGA/Quartus/cyclone_v
try {
    & "$env:QUARTUS_ROOTDIR/sopc_builder/bin/qsys-script.exe" --script=make_stream.tcl
    if ($LASTEXITCODE -ne 0) { throw 'Platform Designer setup failed.' }
    & "$env:QUARTUS_ROOTDIR/sopc_builder/bin/qsys-generate.exe" rev_g_stream.qsys --synthesis=VERILOG
    if ($LASTEXITCODE -ne 0) { throw 'JTAG IP generation failed.' }
    & "$env:QUARTUS_ROOTDIR/bin64/quartus_sh.exe" --flow compile dilithium_jtag
    if ($LASTEXITCODE -ne 0) { throw 'Quartus compilation failed.' }
} finally {
    Pop-Location
}
```
