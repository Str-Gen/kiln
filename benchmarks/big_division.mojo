"""Exact quotient, sign extension and square-root timings."""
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
    var b = BigInt.from_magnitude(Span(payload)[: n // 2])
    var alt = BigInt.from_magnitude(Span(payload)[: n // 2], big_endian=False)
    var x = -a
    var reps = max(8, 65536 // n)
    var wide = max(4, 8192 // n)
    var q, r = x.div_rem(b)
    assert_equal(q * b + r, x)
    var root, residual = a.sqrt_rem()
    assert_equal(root * root + residual, a)

    def divide(i: Int) {x, b} -> Int:
        try:
            var u, v = x.div_rem(b)
            keep(u)
            keep(v)
            return u.bit_length() + v.bit_length()
        except:
            return -1

    def alternate(i: Int) {x, alt} -> Int:
        try:
            var u, v = x.div_rem(alt)
            keep(u)
            keep(v)
            return u.bit_length() + v.bit_length()
        except:
            return -1

    def shift(i: Int) {x} -> Int:
        try:
            var c = x >> 37
            keep(c)
            return c.bit_length()
        except:
            return -1

    def bitwise(i: Int) {x, b} -> Int:
        var c = x ^ b
        keep(c)
        return c.bit_length()

    def square(i: Int) {a} -> Int:
        try:
            var s, t = a.sqrt_rem()
            keep(s)
            keep(t)
            return s.bit_length() + t.bit_length()
        except:
            return -1

    measure("divide", n, "kiln", wide, divide)
    measure("alternate", n, "kiln", wide, alternate)
    measure("shift", n, "kiln", reps, shift)
    measure("xor", n, "kiln", reps, bitwise)
    measure("sqrt", n, "kiln", wide, square)


def main() raises:
    header()
    for n in [7, 65, 257, 1027]:
        _run(n)
