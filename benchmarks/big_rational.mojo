"""Exact ratio construction, arithmetic and binary64 conversion."""
from std.benchmark import keep
from std.testing import assert_equal
from std.collections import Span
from std.memory import bitcast
from datastructures import BigInt, BigRational
from timing import header, measure


def _length(x: BigRational) -> Int:
    keep(x)
    return x.numerator().bit_length() + x.denominator().bit_length()


def _run(n: Int) raises:
    var payload = List[UInt8](capacity=n)
    var state = UInt64(20261227)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        payload.append(UInt8(state >> 33))
    var a = BigInt.from_magnitude(Span(payload))
    var b = BigInt.from_magnitude(Span(payload), big_endian=False)
    var x = BigRational(a.copy(), b.copy())
    var y = BigRational(b.copy(), a.copy())
    var z = BigRational(BigInt(1), x.denominator().copy())
    assert_equal(x * y, BigRational(1))
    assert_equal((x + y) - y, x)
    var reps = max(2, 2048 // n)
    var light = max(8, 32768 // n)

    def reduce(i: Int) {a, b} -> Int:
        try:
            var c = BigRational(a.copy(), b.copy())
            return _length(c)
        except:
            return -1

    def add(i: Int) {x, y} -> Int:
        return _length(x + y)

    def shared(i: Int) {x, z} -> Int:
        return _length(x + z)

    def product(i: Int) {x, y} -> Int:
        return _length(x * y)

    def approximate(i: Int) {x} -> Int:
        var c = x.to_float64()
        keep(c)
        return Int(bitcast[.uint64](c) & 0xFFFFFFFF)

    measure("reduce", n, "kiln", reps, reduce)
    measure("add", n, "kiln", reps, add)
    measure("shared", n, "kiln", reps, shared)
    measure("cancel", n, "kiln", reps, product)
    measure("approx", n, "kiln", light, approximate)


def main() raises:
    header()
    for n in [7, 65, 257, 1027]:
        _run(n)
