from binascii import crc_hqx
from struct import pack

import pytest

from python.hardware.uart import Client, frame


class Port:
    def __init__(self, responses):
        self.responses = iter(responses)
        self.writes = []

    def write(self, data):
        self.writes.append(data)
        self.buf = bytearray(next(self.responses))
        return len(data)

    def flush(self):
        pass

    def read(self, n):
        chunk = self.buf[:n]
        del self.buf[:n]
        return chunk


def test_ping_retry():
    assert crc_hqx(b"123456789", 0xffff) == 0x29b1
    pong = frame(129, 2, pack("<I", 123))
    bad = pong[:-1] + bytes([pong[-1] ^ 1])
    port = Port([b"", b"noise" + bad + frame(129, 1, bytes(4)) + pong])
    assert Client(port, timeout=0.02).ping() == 123
    assert port.writes == [frame(1, 1), frame(1, 2)]


def test_timeout_and_error():
    with pytest.raises(TimeoutError):
        Client(Port([b""]), timeout=0.01, retries=0).ping()
    with pytest.raises(RuntimeError, match="FPGA error 3"):
        Client(Port([frame(255, 1, bytes([3]))])).ping()


def test_result():
    scores = tuple(range(-5, 5))
    port = Port([frame(130, 1, pack("<B10iI", 9, *scores, 77496))])
    client = Client(port)
    with pytest.raises(ValueError):
        client.run(bytes(783))
    assert client.run(bytes(784)) == (9, scores, 77496)
    assert port.writes == [frame(2, 1, bytes(784))]
