"""Send supported NIST fixtures to the Cyclone V board and check its results."""

import argparse
import csv
import hashlib
import json
import math
import socket
import struct
import sys
import time
from pathlib import Path


FIXTURES = Path(__file__).resolve().parents[3] / "sim/dilithium/results/NIST_full"
REQUEST = struct.Struct("<2s4B7H32s32s")
REPLY = struct.Struct("<2s6BHHI")
LEVELS = (2, 3, 5)
OPERATIONS = ("keygen", "sign", "verify")
SUITES = ("ping", "smoke", "all", *OPERATIONS)
OUTPUT_FIELDS = (("pk", "sk"), ("signature",), ())
BAUD = 460_800
CORE_CLOCK_MHZ = 100
BRIDGE_ADDRESS = ("127.0.0.1", 8765)


def pad(data):
    return data + b"\xff" * (-len(data) % 8)


def load_cases(folder):
    inputs = (folder / "main_inputs.txt").read_bytes()
    manifest = json.loads((folder / "main_expected.json").read_text(encoding="utf-8"))
    if hashlib.sha256(inputs).hexdigest() != manifest["inputs_sha256"]:
        raise ValueError("The input file and expected-results manifest are from different runs")
    rows = iter(inputs.decode().splitlines())
    token, count = next(rows).split()
    if token != manifest["token"]:
        raise ValueError("Fixture tokens differ")
    expected = manifest["rows"]
    cases = []
    for line in rows:
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        fields = line.split()
        case_id, op, original, level, job_id, ctx, msg, sig, frame_count = map(int, fields[:9])
        lengths = tuple(map(int, fields[9:12]))
        seed, rnd = (bytes.fromhex(value)[::-1] for value in fields[12:14])
        frames = tuple(b"" if value == "-" else bytes.fromhex(value) for value in fields[14:17])
        label, internal = fields[17:19]
        record = expected[len(cases)]
        if (case_id, op, original, level, job_id) != tuple(
            record[name] for name in ("i", "op", "original", "p", "id")
        ):
            raise ValueError(f"{label}: fixture identity mismatch")
        if tuple(map(len, frames)) != lengths or frame_count != (0, 2, 3)[op]:
            raise ValueError(f"{label}: frame length mismatch")
        payload = b"".join(map(pad, frames))
        if len(payload) > 16_384:
            raise ValueError(f"{label}: exceeds the board's input buffer")
        packet = REQUEST.pack(
            b"\xa5\x5a", op, level, int(internal), 0, job_id, ctx, msg, sig,
            *lengths, seed, rnd
        ) + payload
        answers = record["c"]
        data = tuple(bytes.fromhex(answers[name]["hex_bytes"]) for name in OUTPUT_FIELDS[op])
        cases.append((label, op, level, job_id, packet, data, bool(answers.get("valid", False))))
    if len(cases) != int(count) or len(cases) != len(expected):
        raise ValueError("Fixture case count mismatch")
    return cases


def expect_reply(port, packet, job_id, expected=(), accepted=False, ping=False):
    start = time.perf_counter()
    if port.write(packet) != len(packet):
        raise OSError("Short serial write")
    response = port.read(REPLY.size)
    if len(response) != REPLY.size:
        raise OSError("Board response timed out. Check the Standard COM port and press KEY0 before retrying")
    magic, status, code, stage, detail, verdict, version, returned_id, words, cycles = (
        REPLY.unpack(response)
    )
    if magic != b"\x5a\xa5" or version != 1 or returned_id != job_id or words > 1024:
        raise ValueError("Unexpected board reply header")
    data = port.read(words * 8)
    duration_ms = (time.perf_counter() - start) * 1000
    if len(data) != words * 8:
        raise OSError("Board output timed out")
    if status or code or stage or detail:
        raise ValueError(f"Board status {status}, core code {code}, stage {stage}, detail {detail}")
    if verdict != accepted or (cycles == 0) != ping:
        raise ValueError(f"Unexpected verdict {verdict} or cycle count {cycles}")
    offset = 0
    frames = []
    for expected_frame in expected:
        frame = data[offset:offset + len(expected_frame)]
        if frame != expected_frame:
            raise ValueError(f"Output byte mismatch in frame starting at word {offset // 8}")
        frames.append(frame)
        offset += len(pad(expected_frame))
    if offset != len(data):
        raise ValueError("Unexpected number of output words")
    return cycles, duration_ms, frames


def run_suite(port, suite, args):
    ping_id = 0xA710
    ping = REQUEST.pack(b"\xa5\x5a", 3, 0, 0, 0, ping_id, 0, 0, 0, 0, 0, 0,
                        bytes(32), bytes(32))
    expect_reply(port, ping, ping_id, ping=True)
    print("FPGA UART ping passed", flush=True)
    if suite == "ping":
        return

    cases = load_cases(args.fixtures)
    if suite == "smoke":
        cases = [next(case for case in cases if case[1:3] == (0, 0))]
    elif suite in OPERATIONS:
        cases = [case for case in cases if OPERATIONS[case[1]] == suite]

    output = args.csv
    if output:
        output.parent.mkdir(parents=True, exist_ok=True)
    csv_file = output.open("w", newline="", encoding="utf-8") if output else None
    try:
        writer = csv.writer(csv_file) if csv_file else None
        if writer:
            writer.writerow(("case", "operation", "level", "verify_valid", "cycles",
                             f"core_us_{args.clock_mhz:g}mhz", "usb_ms"))
        for label, op, level, job_id, packet, data, accepted in cases:
            try:
                cycles, usb_ms, frames = expect_reply(port, packet, job_id, data, accepted)
            except (OSError, ValueError) as exc:
                raise ValueError(f"{label}: {exc}") from exc
            verdict = f"  {'valid' if accepted else 'invalid'} signature" if op == 2 else ""
            core_us = cycles / args.clock_mhz
            print(f"PASS {label}  {cycles:,} clocks  {core_us:.2f} us core  "
                  f"{usb_ms:.2f} ms USB{verdict}", flush=True)
            if args.show_data:
                for name, frame in zip(OUTPUT_FIELDS[op], frames):
                    print(f"{name} = {frame.hex()}", flush=True)
            if writer:
                writer.writerow((label, OPERATIONS[op], LEVELS[level],
                                 accepted if op == 2 else "", cycles, core_us, usb_ms))
                csv_file.flush()
        print(f"Board comparison passed {len(cases)}/{len(cases)} cases", flush=True)
    finally:
        if csv_file:
            csv_file.close()


def listen(port, args):
    with socket.socket() as server:
        server.bind(BRIDGE_ADDRESS)
        server.listen(1)
        print(f"Listening on {args.port}. Submit a test from the sender terminal.", flush=True)
        while True:
            connection, _ = server.accept()
            with connection:
                connection.settimeout(2)
                try:
                    with connection.makefile("rb") as request:
                        line = request.readline(16)
                    suite = line.removesuffix(b"\n").decode("ascii", errors="replace")
                    if not line.endswith(b"\n") or suite not in SUITES:
                        connection.sendall(b"ERR\n")
                        continue
                    connection.sendall(b"OK\n")
                except OSError:
                    continue
            print(f"Received {suite} request", flush=True)
            run_suite(port, suite, args)


def submit(suite):
    try:
        connection = socket.create_connection(BRIDGE_ADDRESS, timeout=3)
    except ConnectionRefusedError as exc:
        raise OSError("Start the listener in the other terminal first") from exc
    with connection:
        connection.sendall(suite.encode("ascii") + b"\n")
        with connection.makefile("rb") as response:
            if response.readline(16) != b"OK\n":
                raise ValueError("The listener did not accept the test request")
    print(f"Sent {suite} request. FPGA results appear in the listener terminal.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--listen", action="store_true", help="Own the COM port and display results")
    mode.add_argument("--send", action="store_true", help="Submit a test to the local listener")
    mode.add_argument("--check-fixtures", action="store_true", help="Validate fixtures offline")
    parser.add_argument("--port", help="Windows COM port, for example COM5")
    parser.add_argument("--suite", choices=SUITES, default="smoke")
    parser.add_argument("--fixtures", type=Path, default=FIXTURES)
    parser.add_argument("--csv", type=Path, help="Save board cycle counts and USB timings")
    parser.add_argument("--clock-mhz", type=float, default=CORE_CLOCK_MHZ, help="FPGA core clock in MHz")
    parser.add_argument("--show-data", action="store_true", help="Print returned keys and signatures in hex")
    args = parser.parse_args()
    if not math.isfinite(args.clock_mhz) or args.clock_mhz <= 0:
        parser.error("--clock-mhz must be a positive finite value")

    if args.check_fixtures:
        cases = load_cases(args.fixtures)
        print(f"Validated {len(cases)} request packets and their expected results")
        return
    if args.send:
        if (args.port or args.csv or args.show_data or args.fixtures != FIXTURES
                or args.clock_mhz != CORE_CLOCK_MHZ):
            parser.error("Set COM port, clock, fixtures, and output options on the listener")
        submit(args.suite)
        return
    if not args.port:
        parser.error("--port is required for a board run")

    try:
        import serial
    except ImportError as exc:
        raise ValueError("Install pyserial with python -m pip install pyserial") from exc
    with serial.Serial(args.port, BAUD, timeout=5, write_timeout=5, rtscts=False) as port:
        port.reset_input_buffer()
        if args.listen:
            listen(port, args)
        else:
            run_suite(port, args.suite, args)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\nStopped.")
    except (OSError, ValueError, IndexError, KeyError, struct.error) as error:
        sys.exit(f"ERROR: {error}")
