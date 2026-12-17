"""Stop-and-wait V1 client. Inputs are already quantized CHW bytes."""
import argparse
from binascii import crc_hqx
from hashlib import sha256
from pathlib import Path
from struct import pack, unpack
from time import monotonic, sleep

MAGIC = b"\xa5\x5a"
MANIFEST = Path(__file__).resolve().parents[2] / "model_artifacts/int8/manifest.json"


def model_id():
    return int(sha256(MANIFEST.read_bytes()).hexdigest()[:8], 16)


def frame(cmd, seq, payload=b""):
    body = pack("<BBHH", 1, cmd, seq, len(payload)) + payload
    return MAGIC + body + pack("<H", crc_hqx(body, 0xffff))


class Client:
    def __init__(self, port, timeout=0.5, retries=1):
        self.port = port
        self.timeout = timeout
        self.retries = retries
        self.seq = 0
        self.crc_errors = 0

    def receive(self, cmd):
        deadline = monotonic() + self.timeout
        buf = bytearray()
        while monotonic() < deadline:
            buf.extend(self.port.read(1))
            while len(buf) >= 8:
                version, response, seq, size = unpack("<BBHH", buf[2:8])
                if (buf[:2] != MAGIC or version != 1 or
                        (response, size) not in ((129, 4), (130, 45), (255, 1))):
                    del buf[0]
                    continue
                if len(buf) < size + 10:
                    break
                if crc_hqx(buf[2:8+size], 0xffff) != int.from_bytes(buf[8+size:10+size], "little"):
                    self.crc_errors += 1
                    del buf[0]
                    continue
                body = bytes(buf[8:8+size])
                del buf[:10+size]
                if seq != self.seq:
                    continue
                if response == 255:
                    raise RuntimeError(f"FPGA error {body[0]}")
                if response == cmd + 128:
                    return body
        raise TimeoutError("No valid matching UART response")

    def request(self, cmd, payload=b""):
        for attempt in range(self.retries + 1):
            self.seq = (self.seq + 1) & 0xffff
            message = frame(cmd, self.seq, payload)
            if self.port.write(message) != len(message):
                raise IOError("Short UART write")
            self.port.flush()
            try:
                return self.receive(cmd)
            except TimeoutError:
                if attempt == self.retries:
                    raise
                sleep(0.025)

    def ping(self):
        return unpack("<I", self.request(1))[0]

    def run(self, pixels):
        if len(pixels) != 784:
            raise ValueError("Expected 784 INT8 bytes")
        values = unpack("<B10iI", self.request(2, pixels))
        return values[0], values[1:11], values[11]


def main():
    import serial
    parser = argparse.ArgumentParser()
    parser.add_argument("port")
    parser.add_argument("--input", type=Path)
    args = parser.parse_args()
    with serial.Serial(args.port, 115200, timeout=0.01, write_timeout=1) as port:
        client = Client(port)
        identity = client.ping()
        print(f"PONG {identity:08x}")
        if identity != model_id():
            raise SystemExit("Model ID mismatch")
        if args.input:
            print(client.run(args.input.read_bytes()))


if __name__ == "__main__":
    main()
