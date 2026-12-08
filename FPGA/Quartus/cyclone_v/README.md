# DE1-SoC Rev H Dilithium board project

Open [dilithium_board.qpf](dilithium_board.qpf) in Quartus Prime Lite. This project wraps the same KeyGen, Sign, and Verify core used by the [core-only project](../dilithium/dilithium_full.qpf). It uses the existing UART packet format, so the same Python benchmark can send tests and check results.

## Board setup

- Confirm **H0** on the PCB. This project selects the Cyclone V `5CSEMA5F31C6` and uses the FPGA UART added in Rev H. [Terasic revision guide](https://www.terasic.com.tw/cgi-bin/page/archive.pl?Language=English&No=886)
- The board's **50 MHz** `CLOCK_50` drives a PLL. The core and UART use its **100 MHz** output by default. `KEY0` resets the design. `LEDR0` indicates an active operation and `LEDR1` indicates a fault.
- UART uses **460,800 baud, 8N1**, with no hardware flow control. The UART divider follows the PLL setting. [CP2105 datasheet](https://www.silabs.com/documents/public/data-sheets/CP2105.pdf#page=12)

## Compile and program

1. Open `dilithium_board.qpf`, run **Processing → Start Compilation**, and check setup and hold in Timing Analyzer.
2. Power the board and connect a USB Type-B data cable to the onboard USB-Blaster II. Use Quartus Programmer to load `output_files_de1_soc/dilithium_board.sof` onto the Cyclone V FPGA. If the FPGA is missing from the JTAG chain, check that `SW17.1 = 1` and `SW17.2 = 0`. [Terasic Rev H manual](https://bytebucket.org/HR_ELEKTRO/hwp01/wiki/docs/DE1-SoC_User_manual_revh.pdf?rev=44bb7ee69ced902cfd8b63c8167a8c0ee27b2d81#page=18)
3. Connect a USB Mini-B data cable to the board's UART port. In Windows Device Manager under **Ports (COM & LPT)**, use the CP2105 **Standard COM Port** for the FPGA benchmark. If the ports are missing, install the [Silicon Labs CP210x driver](https://www.silabs.com/developers/usb-to-uart-bridge-vcp-drivers). [Terasic UART pinout and COM ports](https://bytebucket.org/HR_ELEKTRO/hwp01/wiki/docs/DE1-SoC_User_manual_revh.pdf?rev=44bb7ee69ced902cfd8b63c8167a8c0ee27b2d81#page=47)

If the 100 MHz fit misses timing, set `USE_85_MHZ` to `1` in [dilithium_board.qsf](dilithium_board.qsf) and recompile. Check the PLL output clock in Timing Analyzer's **Clocks** report. Add `--clock-mhz 85` to the benchmark listener when using the 85 MHz bitstream so the printed latency uses the correct frequency.

## Run the benchmark

From the repo root, install `pyserial` with `python -m pip install pyserial`. Replace `COM5` with the board's Standard COM number. In the first PowerShell terminal, start the listener.

```powershell
python FPGA/Quartus/cyclone_v/benchmark.py --listen --port COM5
```

In the second terminal, run `ping` and then `smoke`. The listener prints the FPGA cycle count and checks the returned keys against the expected bytes.

```powershell
python FPGA/Quartus/cyclone_v/benchmark.py --send --suite ping
python FPGA/Quartus/cyclone_v/benchmark.py --send --suite smoke
```
