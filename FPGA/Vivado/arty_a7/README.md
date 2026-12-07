# Arty A7-100T Dilithium benchmark

This project targets `xc7a100tcsg324-1` at **100 MHz**. The board top connects the core's wide signals internally. Its physical pins are the oscillator, BTN0, USB-UART RX/TX, and two LEDs. LED0 shows an active operation and LED1 shows a fault. [Digilent master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-100-Master.xdc)

## Build on Windows

From the repository root in PowerShell, use the location of your Vivado installation.

```powershell
& 'F:/Xilinx/Vivado/2018.2/bin/vivado.bat' -mode batch -nolog -nojournal -source FPGA/Vivado/arty_a7/setup_board.tcl -tclargs build
```

The batch build writes timing and utilization reports in `FPGA/Vivado/arty_a7/build/`. After setup and hold pass, it writes `arty_dilithium_top.bit` there and prints `BOARD_BUILD_PASS`. For the GUI, omit `-tclargs build`, open `build/arty_dilithium.xpr`, and use **Generate Bitstream**. Check the routed timing summary before programming. The GUI writes the bitstream under `build/arty_dilithium.runs/impl_1/`.

## Program and test

1. Connect a data-capable Micro-USB cable to **J10**. The board uses it for USB power, USB-JTAG, and USB-UART.
2. In Vivado, select **Hardware Manager → Open Target → Auto Connect → Program Device**. Pick `arty_dilithium_top.bit` from the board build. Press **BTN0** if you need to reset the board test interface.
3. Find the board's COM port in Windows Device Manager. Install `pyserial`, replace `COM5` with your port, and run these commands from the repository root.

```powershell
python -m pip install pyserial
python FPGA/Vivado/arty_a7/benchmark.py --port COM5 --suite ping
python FPGA/Vivado/arty_a7/benchmark.py --port COM5 --suite smoke
python FPGA/Vivado/arty_a7/benchmark.py --port COM5 --suite all --csv FPGA/Vivado/arty_a7/build/board_cycles.csv
```

`smoke` checks one ML-DSA-44 KeyGen case byte for byte. Use `keygen`, `sign`, or `verify` to run just that operation. `all` checks the 345 supported NIST cases, comparing keys and signatures byte for byte and Verify verdicts. The board interface exposes the final Verify verdict. The simulation checker also observes internal digests.

## Send and listen in two terminals

After programming the board, open two PowerShell terminals at the repository root.

**Terminal 1 — Listen on the board's COM port**

```powershell
python FPGA/Vivado/arty_a7/benchmark.py --listen --port COM5 --show-data
```

**Terminal 2 — Send a test request**

```powershell
python FPGA/Vivado/arty_a7/benchmark.py --send --suite smoke
```

The sender passes the request to the listener over localhost. The listener sends the test over UART, checks the FPGA response, and prints the result and cycle count. `--show-data` also prints the returned keys or signature in hex. Omit it for a shorter transcript, especially with `--suite all`. Use `--suite ping` to check the connection first. Press Ctrl+C in the listener to release the COM port.

## Measurements

The host buffers each complete input on the FPGA before launching the core. A second RAM collects output words while the core runs. USB transmission of the result starts after completion. The 32-bit cycle counter measures from command acceptance to the completion handshake. At 100 MHz, latency in microseconds is `cycles / 100`. USB time includes sending the command and receiving the reply. Input pacing can differ from the simulation testbench.

The interface is for public test vectors. It sends the seed, expanded secret keys, and signing randomness over UART in cleartext.
