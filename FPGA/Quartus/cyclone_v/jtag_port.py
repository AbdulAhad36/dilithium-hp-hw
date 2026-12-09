"""Byte transport for the DE1-SoC through Quartus System Console."""

from contextlib import contextmanager
import os
from pathlib import Path
import socket
import subprocess


class JtagPort:
    def __init__(self, stream):
        self.stream = stream

    def response(self):
        line = self.stream.readline(17_000).decode("ascii").rstrip("\r\n")
        if not line:
            raise OSError("System Console closed its benchmark connection")
        if line.startswith("ERROR "):
            raise OSError(line.removeprefix("ERROR "))
        return line

    def write(self, data):
        for offset in range(0, len(data), 256):
            chunk = data[offset:offset + 256]
            self.stream.write(f"write {chunk.hex()}\n".encode("ascii"))
            self.stream.flush()
            if self.response() != "OK":
                raise OSError("Unexpected System Console write response")
        return len(data)

    def read(self, count):
        if count == 0:
            return b""
        self.stream.write(f"read {count}\n".encode("ascii"))
        self.stream.flush()
        reply = self.response()
        if not reply.startswith("DATA "):
            raise OSError("Unexpected System Console read response")
        return bytes.fromhex(reply.removeprefix("DATA "))


@contextmanager
def open_jtag_port():
    root = os.environ.get("QUARTUS_ROOTDIR")
    if not root:
        raise OSError("Set QUARTUS_ROOTDIR to the installed Quartus directory")
    console = Path(root) / "sopc_builder/bin/system-console.exe"
    script = Path(__file__).with_name("benchmark_bridge.tcl")
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        listener.listen(1)
        listener.settimeout(25)
        env = dict(os.environ, DILITHIUM_JTAG_BRIDGE_PORT=str(listener.getsockname()[1]))
        with subprocess.Popen(
            [str(console), "--cli", f"--script={script}"],
            env=env, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        ) as process:
            try:
                try:
                    connection, _ = listener.accept()
                except TimeoutError as exc:
                    raise OSError("System Console did not start the JTAG benchmark bridge") from exc
                with connection, connection.makefile("rwb") as stream:
                    connection.settimeout(10)
                    port = JtagPort(stream)
                    if port.response() != "READY":
                        raise OSError("Unexpected System Console startup response")
                    yield port
            finally:
                try:
                    process.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    process.kill()
