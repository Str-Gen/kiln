"""Exact arithmetic and interchange on deterministic multiword inputs."""
from std.benchmark import keep
from std.testing import assert_equal
from std.collections import Span
from datastructures import BigInt
from timing import header, measure


def _run(n: Int) raises:
    var payload = List[UInt8](capacity=n)
    for i in range(n):
        payload.append(UInt8(33 + 17 * i))
    var a = BigInt.from_magnitude(Span(payload))
    var b = BigInt.from_magnitude(Span(payload), big_endian=False)
    var decimal = a.to_string()
    assert_equal(BigInt.parse(decimal), a)
    var reps = max(8, 65536 // n)
    var wide = max(4, 16384 // n)

    def combine(i: Int) {a, b} -> Int:
        var c = a + b
        keep(c)
        return c.bit_length()

    def product(i: Int) {a, b} -> Int:
        var c = a * b
        keep(c)
        return c.bit_length()

    def parse(i: Int) {decimal} -> Int:
        try:
            var c = BigInt.parse(decimal)
            keep(c)
            return c.bit_length()
        except:
            return -1

    def render(i: Int) {a} -> Int:
        var text = String(a)
        keep(text)
        return len(text.as_bytes())

    def read(i: Int) {payload} -> Int:
        var c = BigInt.from_magnitude(Span(payload))
        keep(c)
        return c.bit_length()

    def write(i: Int) {a} -> Int:
        var bytes = a.magnitude_bytes()
        keep(bytes)
        return len(bytes)

    measure("add", n, "kiln", reps, combine)
    measure("multiply", n, "kiln", wide, product)
    measure("parse", n, "kiln", wide, parse)
    measure("render", n, "kiln", wide, render)
    measure("import", n, "kiln", reps, read)
    measure("export", n, "kiln", reps, write)


def main() raises:
    header()
    for n in [7, 65, 257, 1027]:
        _run(n)
