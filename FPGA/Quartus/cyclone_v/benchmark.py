"""Send supported NIST fixtures to the Cyclone V board and check its results."""

import argparse
import csv
import hashlib
import json
import math
import secrets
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
CORE_CLOCK_MHZ = 85
SIZES = ((1312, 2560, 2420), (1952, 4032, 3309), (2592, 4896, 4627))
BRIDGE_ADDRESS = ("127.0.0.1", 8765)
MAX_REQUEST_LINE = 65_536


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


def exchange(port, packet, job_id, output_lengths, ping=False):
    start = time.perf_counter()
    if port.write(packet) != len(packet):
        raise OSError("Short board request write")
    response = port.read(REPLY.size)
    if len(response) != REPLY.size:
        raise OSError("Board response timed out. Check USB-Blaster and press KEY0 before retrying")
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
    if verdict not in (0, 1) or (cycles == 0) != ping:
        raise ValueError(f"Unexpected verdict {verdict} or cycle count {cycles}")
    offset = 0
    frames = []
    for length in output_lengths:
        frames.append(data[offset:offset + length])
        offset += (length + 7) & ~7
    if offset != len(data):
        raise ValueError("Unexpected number of output words")
    return cycles, duration_ms, frames, bool(verdict)


def expect_reply(port, packet, job_id, expected=(), accepted=False, ping=False):
    cycles, ms, frames, verdict = exchange(port, packet, job_id, tuple(map(len, expected)), ping)
    if verdict != accepted or tuple(frames) != expected:
        raise ValueError("FPGA output bytes or Verify verdict differ from the expected result")
    return cycles, ms, frames


def request_bytes(command, field, size):
    value = command.get(field)
    if not isinstance(value, str):
        raise ValueError(f"{field} must be a hex string of {size} bytes")
    data = bytes.fromhex(value)
    if len(data) != size:
        raise ValueError(f"{field} must contain {size} bytes")
    return data


def message_bytes(command, field):
    hex_field = f"{field}_hex"
    if field in command and hex_field in command:
        raise ValueError(f"Specify either {field} or {hex_field}")
    value = command.get(hex_field, command.get(field, ""))
    if not isinstance(value, str):
        raise ValueError(f"{field} must be a string")
    return bytes.fromhex(value) if hex_field in command else value.encode("utf-8")


def custom_request(command):
    if not isinstance(command, dict):
        raise ValueError("The command must be a JSON object")
    operation = command.get("operation")
    level = command.get("level")
    if operation not in OPERATIONS or type(level) is not int or level not in LEVELS:
        raise ValueError("Use operation keygen, sign, or verify, and level 2, 3, or 5")
    op = OPERATIONS.index(operation)
    level_index = LEVELS.index(level)
    pk_size, sk_size, sig_size = SIZES[level_index]
    job = command.get("job_id", 1)
    if type(job) is not int or not 0 <= job <= 65535:
        raise ValueError("job_id must be an integer from 0 to 65535")
    common = {"operation", "level", "job_id"}
    message_fields = {"message", "message_hex", "context", "context_hex"}
    fields = ({"seed"}, {"sk", "rnd"} | message_fields, {"pk", "signature"} | message_fields)
    extra = command.keys() - common - fields[op]
    if extra:
        raise ValueError(f"Unexpected {operation} fields: {', '.join(sorted(extra))}")

    ctx = message_bytes(command, "context")
    msg = message_bytes(command, "message")
    if len(ctx) > 255 or len(msg) > 16384:
        raise ValueError("Input exceeds the context limit or board input buffer")
    seed = rnd = bytes(32)
    if op == 0:
        seed = request_bytes(command, "seed", 32) if "seed" in command else secrets.token_bytes(32)
        frames = (b"", b"", b"")
        lengths = (pk_size, sk_size)
    elif op == 1:
        rnd = request_bytes(command, "rnd", 32) if "rnd" in command else secrets.token_bytes(32)
        frames = (request_bytes(command, "sk", sk_size), ctx + msg, b"")
        lengths = (sig_size,)
    else:
        frames = (request_bytes(command, "pk", pk_size),
                  request_bytes(command, "signature", sig_size), ctx + msg)
        lengths = ()
    payload = b"".join(map(pad, frames))
    if len(payload) > 16_384:
        raise ValueError("Padded input frames exceed the 16,384-byte FPGA buffer")
    packet = REQUEST.pack(b"\xa5\x5a", op, level_index, 0, 0, job, len(ctx), len(msg),
                          sig_size if op else 0, *map(len, frames), seed, rnd) + payload
    return packet, job, lengths


def run_custom(port, command, clock_mhz):
    packet, job, lengths = custom_request(command)
    op = OPERATIONS.index(command["operation"])
    cycles, usb_ms, frames, verdict = exchange(port, packet, job, lengths)
    result = dict(operation=command["operation"], level=command["level"], job_id=job,
                  cycles=cycles, core_us=cycles / clock_mhz, usb_ms=usb_ms)
    result.update((name, frame.hex()) for name, frame in zip(OUTPUT_FIELDS[op], frames))
    if op == 2:
        result["verify_valid"] = verdict
    print(json.dumps(result, indent=2), flush=True)
    return result


def display_case(result):
    print(f"\n{result['case']}", flush=True)
    for name, value in result["data"].items():
        print(f"{name} = {value}", flush=True)


def run_suite(port, suite, args, one=False, report_status=None):
    if report_status is None:
        def report_status(message):
            print(message, flush=True)
    ping_id = 0xA710
    ping = REQUEST.pack(b"\xa5\x5a", 3, 0, 0, 0, ping_id, 0, 0, 0, 0, 0, 0,
                        bytes(32), bytes(32))
    expect_reply(port, ping, ping_id, ping=True)
    report_status("FPGA JTAG ping passed")
    if suite == "ping":
        return 0

    cases = load_cases(args.fixtures)
    if suite == "smoke":
        cases = [next(case for case in cases if case[1:3] == (0, 0))]
    elif suite in OPERATIONS:
        cases = [case for case in cases if OPERATIONS[case[1]] == suite]
    if one:
        cases = cases[:1]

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
            report_status(f"PASS {label}  {cycles:,} clocks  {core_us:.2f} us core  "
                          f"{usb_ms:.2f} ms USB{verdict}")
            if writer:
                writer.writerow((label, OPERATIONS[op], LEVELS[level],
                                 accepted if op == 2 else "", cycles, core_us, usb_ms))
                csv_file.flush()
            if args.show_data or one:
                fields = {name: frame.hex() for name, frame in zip(OUTPUT_FIELDS[op], frames)}
                if op == 2:
                    fields["verify"] = "accepted" if accepted else "rejected"
                display_case({"case": label, "data": fields})
        report_status(f"Board comparison passed {len(cases)}/{len(cases)} cases")
        return len(cases)
    finally:
        if csv_file:
            csv_file.close()


def listen(port, args):
    with socket.socket() as server:
        server.bind(BRIDGE_ADDRESS)
        server.listen(1)
        print("Listening on USB-Blaster JTAG. Submit a command from the sender terminal.", flush=True)
        while True:
            connection, _ = server.accept()
            with connection:
                connection.settimeout(2)
                try:
                    with connection.makefile("rb") as request:
                        line = request.readline(MAX_REQUEST_LINE + 1)
                    if len(line) > MAX_REQUEST_LINE or not line.endswith(b"\n"):
                        raise ValueError("Invalid or oversized listener request")
                    task = json.loads(line)
                    if not isinstance(task, dict):
                        raise ValueError("Invalid listener request")
                    if "command" in task:
                        result = run_custom(port, task["command"], args.clock_mhz)
                        connection.sendall(encode_line({"result": result}))
                        continue
                    suite, one = task.get("suite"), task.get("one", False)
                    if suite not in SUITES or type(one) is not bool or (one and suite not in OPERATIONS):
                        raise ValueError("Invalid benchmark suite")
                    connection.sendall(encode_line({"streaming_status": suite}))
                    print(f"Received {suite} request", flush=True)
                    def send_status(message):
                        connection.sendall(encode_line({"status_line": message}))
                    completed = run_suite(port, suite, args, one, send_status)
                    connection.sendall(encode_line({"completed": completed}))
                except (ValueError, OSError) as exc:
                    print(f"ERROR: {exc}", flush=True)
                    try:
                        connection.sendall(encode_line({"error": str(exc)}))
                    except OSError:
                        pass
                    continue


def encode_line(data):
    return (json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")


def read_response(response):
    line = response.readline(MAX_REQUEST_LINE + 1)
    if not line.endswith(b"\n") or len(line) > MAX_REQUEST_LINE:
        raise OSError("The listener closed before sending a complete reply")
    reply = json.loads(line)
    if "error" in reply:
        raise ValueError(reply["error"])
    return reply


def receive_status(response):
    while True:
        reply = read_response(response)
        if "completed" in reply:
            return
        print(reply["status_line"], flush=True)


def submit(task):
    request = encode_line(task)
    if len(request) > MAX_REQUEST_LINE:
        raise ValueError("Request is too large for the listener")
    try:
        connection = socket.create_connection(BRIDGE_ADDRESS, timeout=3)
    except ConnectionRefusedError as exc:
        raise OSError("Start the listener in the other terminal first") from exc
    with connection:
        connection.settimeout(30)
        connection.sendall(request)
        with connection.makefile("rb") as response:
            reply = read_response(response)
            if "command" in task:
                return reply["result"]
            if "streaming_status" not in reply:
                raise ValueError("Restart the listener to load the status streaming update")
            receive_status(response)


def finish_custom(result, reply_path):
    if reply_path is not None:
        with reply_path.open("x", encoding="utf-8") as output:
            json.dump(result, output, indent=2)
            output.write("\n")
        print(f"Saved FPGA reply to {reply_path}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--listen", action="store_true", help="Own the board connection and display results")
    mode.add_argument("--send", action="store_true", help="Submit a test to the local listener")
    mode.add_argument("--check-fixtures", action="store_true", help="Validate fixtures offline")
    parser.add_argument("--jtag", action="store_true", help=argparse.SUPPRESS)
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--suite", choices=SUITES)
    action.add_argument("--request", type=Path, help="Send a custom command from a JSON file")
    parser.add_argument("--one", action="store_true", help="Run and display the first NIST case for an operation")
    parser.add_argument("--reply", type=Path, help="Save the custom FPGA reply to a new JSON file")
    parser.add_argument("--fixtures", type=Path, default=FIXTURES)
    parser.add_argument("--csv", type=Path, help="Save board cycle counts and USB timings")
    parser.add_argument("--clock-mhz", type=float, help="FPGA core clock in MHz")
    parser.add_argument("--show-data", action="store_true",
                        help="Print returned keys and signatures in hex and Verify verdicts")
    args = parser.parse_args()
    if args.clock_mhz is not None and (not math.isfinite(args.clock_mhz) or args.clock_mhz <= 0):
        parser.error("--clock-mhz must be a positive finite value")
    if args.one and args.suite not in OPERATIONS:
        parser.error("--one requires --suite keygen, sign, or verify")
    if args.reply and not args.request:
        parser.error("--reply requires --request")
    if (args.listen or args.check_fixtures) and (args.request or args.suite):
        parser.error("Specify the request or suite when sending a command or running directly")
    if args.reply and args.reply.exists():
        parser.error(f"Reply file already exists: {args.reply}")

    if args.check_fixtures:
        cases = load_cases(args.fixtures)
        print(f"Validated {len(cases)} request packets and their expected results")
        return
    command = None
    if args.request:
        if args.request.stat().st_size > MAX_REQUEST_LINE:
            parser.error("Request file is too large")
        command = json.loads(args.request.read_text(encoding="utf-8-sig"))
        if not isinstance(command, dict):
            parser.error("The command must be a JSON object")
    suite = args.suite or "smoke"
    if args.send:
        if args.csv or args.show_data or args.fixtures != FIXTURES or args.clock_mhz is not None:
            parser.error("Set clock, fixtures, CSV, and --show-data on the listener")
        if command is not None:
            result = submit({"command": command})
            print("FPGA reply received. Results appear in the listener terminal.")
            finish_custom(result, args.reply)
        else:
            submit({"suite": suite, "one": args.one})
        return
    if args.clock_mhz is None:
        args.clock_mhz = CORE_CLOCK_MHZ

    from jtag_port import open_jtag_port
    with open_jtag_port() as port:
        if args.listen:
            listen(port, args)
        elif command is not None:
            finish_custom(run_custom(port, command, args.clock_mhz), args.reply)
        else:
            run_suite(port, suite, args, args.one)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\nStopped.")
    except (OSError, ValueError, IndexError, KeyError, struct.error) as error:
        sys.exit(f"ERROR: {error}")
