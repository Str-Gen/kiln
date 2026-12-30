"""Time exact hexadecimal strings, caller buffers and finite-prefix parsing."""
from std.benchmark import keep
from std.memory import bitcast
from std.os import abort
from datastructures import format_hex_float, hex_float_string, parse_hex_float
from timing import header, measure


def _parse[d: DType](tag: String, inputs: List[String], reps: Int):
    comptime word = DType.uint32 if d == DType.float32 else DType.uint64
    comptime for w in [1, 4, 8]:

        def run(i: Int) {imm inputs} -> Int:
            var checksum = 0
            try:
                for s in inputs:
                    var x, n = parse_hex_float[d, w](s.as_bytes())
                    checksum += n + Int(bitcast[word](x) & 65535)
                return checksum
            except:
                abort("parse")

        measure(tag, len(inputs), String("w", w), reps, run)


def _batch[d: DType](values: List[Scalar[d]], integers: List[String]) raises:
    var n = len(values)
    var suffix = String("-32" if d == DType.float32 else "-64")
    var reps = max(2, 8192 // n)
    var canonical = List[String](capacity=n)
    for x in values:
        canonical.append(hex_float_string(x))
    comptime for w in [1, 4, 8]:

        def render(i: Int) {imm values} -> Int:
            var checksum = 0
            try:
                for value in values:
                    var s = hex_float_string[w](value)
                    keep(s)
                    var b = s.as_bytes()
                    checksum += len(b) + Int(b[0]) + Int(b[len(b) - 1])
                return checksum
            except:
                abort("render")

        def bounded(i: Int) {imm values} -> Int:
            var out = Array[UInt8, 66](fill=0)
            var checksum = 0
            try:
                for value in values:
                    var k = format_hex_float[w](value, Span(out)[1:65])
                    keep(out)
                    checksum += k + Int(out[1]) + Int(out[k])
                return checksum
            except:
                abort("bounded")

        measure(String("render", suffix), n, String("w", w), reps, render)
        measure(String("bounded", suffix), n, String("w", w), reps, bounded)
    _parse[d](String("parse", suffix), canonical, reps)
    _parse[d](String("whole", suffix), integers, reps)


def main() raises:
    header()
    for n in [7, 257, 4099]:
        var state = UInt64(20261230)
        var a = List[Float32](capacity=n)
        var b = List[Float64](capacity=n)
        var c = List[String](capacity=n)
        var d = List[String](capacity=n)
        for i in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            var short = UInt32(state >> 32)
            var wide = state
            if short & 0x7F800000 == 0x7F800000:
                short ^= 0x00800000
            if wide & 0x7FF0000000000000 == 0x7FF0000000000000:
                wide ^= 0x0010000000000000
            a.append(bitcast[.float32](short))
            b.append(bitcast[.float64](wide))
            var sign = String("-" if i % 2 else "")
            c.append(String(sign, hex((state >> 32) & 0x7FFFFF, prefix="")))
            d.append(String(sign, hex(state & 0x7FFFFFFFFFFFF, prefix="")))
        _batch(a, c)
        _batch(b, d)
    for digits in [64, 512, 4096]:
        var zeros = String()
        for _ in range(digits):
            zeros += "0"
        var cases = List[String](capacity=257)
        for j in range(257):
            cases.append(String("1.00000000000008", zeros, j % 2, "p+3"))
        _parse[.float64](
            String("sticky-", digits), cases, max(1, 1024 // digits)
        )
