"""Scalar and SIMD decimal classifications and signed decimal arithmetic."""

from std.benchmark import keep
from std.collections import ImmSpan
from std.os import abort
from datastructures import (
    Decimal64,
    ExtendedDecimal64 as D,
    decimal_class_counts,
)
from timing import header, measure


def _draw(mut s: UInt64) -> UInt64:
    s = s * 6364136223846793005 + 1442695040888963407
    return s


def _value(u: UInt64, mixed: Bool) raises -> D:
    var sign = Bool(u >> 63)
    var c = Int(u % 10000000000000000)
    var q = Int((u >> 12) % 768) - 398
    if mixed:
        var k = Int((u >> 37) % 16)
        if k == 0:
            return D.zero(q, negative=sign)
        if k == 1:
            return D.infinity(negative=sign)
        if k == 2 or k == 3:
            return D.nan(c % 1000000000000000, negative=sign, signaling=k == 3)
        if k < 6:
            c %= 1000000000000000
            q = -398
    return D(Decimal64(-c if sign else c, q), negative_zero=sign)


def _classify(data: ImmSpan[D, _], work: StringSpan):
    var n = len(data)
    comptime for w in [1, 2, 4, 8, 16]:

        def classify(i: Int) {imm data} -> Int:
            keep(data)
            var t = decimal_class_counts[w](data)
            return (
                t.zeros
                + 3 * t.subnormals
                + 5 * t.normals
                + 7 * t.infinities
                + 11 * t.quiet_nans
                + 13 * t.signaling_nans
            )

        measure(work, n, String("w", w), max(1, 131072 // n), classify)


def _counts(n: Int) raises:
    for mixed in [False, True]:
        var s = UInt64(20261230)
        var data = List[D](capacity=n + 1)
        data.append(D.zero())
        for _ in range(n):
            data.append(_value(_draw(s), mixed))
        _classify(ImmSpan(data)[1:], "mixed" if mixed else "finite")


def _run() raises:
    comptime n = 4099
    comptime reps = 8
    var a = List[D](capacity=n)
    var b = List[D](capacity=n)
    var left = List[D](capacity=n)
    var right = List[D](capacity=n)
    var coefficients = List[Int](capacity=n)
    var exponents = List[Int](capacity=n)
    var s = UInt64(20261230)
    for i in range(n):
        var u = _draw(s)
        var v = _draw(s)
        a.append(_value(u, True))
        b.append(_value(v, True))
        var c = Int(u % 1000000000000000)
        if u >> 63:
            c = -c
        var q = Int((u >> 12) % 767) - 397
        coefficients.append(c)
        exponents.append(q)
        left.append(D(Decimal64(c, q)))
        if i % 4 == 0:
            right.append(D(Decimal64(10 * c, q - 1)))
        else:
            right.append(_value(v, False))

    def construct(i: Int) {imm coefficients, imm exponents} -> Int:
        var checksum = 0
        try:
            for j in range(n):
                var x = D(Decimal64(coefficients[j], exponents[j]))
                keep(x)
                checksum += Int(x.is_negative())
        except:
            abort("construct")
        return checksum

    def total(i: Int) {imm left, imm right} -> Int:
        keep(left)
        var checksum = 0
        for j in range(n):
            checksum += Int(left[j].total_compare(right[j]) <= 0)
        return checksum

    def numeric(i: Int) {imm a, imm b} -> Int:
        keep(a)
        var checksum = 0
        for j in range(n):
            var x = a[j].numeric_compare(b[j])
            checksum += x.value() if x else 2
        return checksum

    measure("construct", n, "scalar", reps, construct)
    measure("total", n, "scalar", reps, total)
    measure("numeric", n, "scalar", reps, numeric)
    comptime for op in ["add", "multiply", "divide", "fma"]:

        def arithmetic(i: Int) {imm a, imm b, imm left} -> Int:
            var checksum = 0
            for j in range(n):
                var x = a[j]
                var y = b[j]
                var z: D
                comptime if op == "add":
                    z = x + y
                elif op == "multiply":
                    z = x * y
                elif op == "divide":
                    z = x / y
                else:
                    z = x.fma(y, left[j])
                keep(z)
                checksum += (
                    Int(z.is_negative())
                    + 2 * Int(z.is_infinite())
                    + 4 * Int(z.is_nan())
                )
            return checksum

        measure(op, n, "scalar", reps, arithmetic)


def main() raises:
    header()
    for n in [31, 4099, 131075]:
        _counts(n)
    _run()
